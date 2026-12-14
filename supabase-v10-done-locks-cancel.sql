-- RoadMate v10: once a job is marked done, nobody can cancel it.
-- "Not yet" clears the other person's done mark, which makes Cancel available again.

create or replace function public.cancel_help_request(p_id uuid, p_reason text, p_note text default null)
returns setof public.help_requests
language plpgsql security definer set search_path to 'public' as $function$
declare
  r public.help_requests;
  v_reason text := nullif(left(trim(coalesce(p_reason,'')), 80), '');
  v_note   text := nullif(left(trim(coalesce(p_note,'')), 240), '');
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  select * into r from public.help_requests where id = p_id for update;
  if not found then return; end if;
  if r.requester_id <> auth.uid() then
    raise exception 'only the requester can cancel this request';
  end if;
  if r.status not in ('open','accepted') then
    return next r; return;
  end if;
  if r.status = 'accepted' and (r.done_by_requester_at is not null or r.done_by_helper_at is not null) then
    raise exception 'This job was marked done, so it can''t be cancelled. Tap Not yet if it isn''t finished.';
  end if;
  update public.help_requests
     set status = 'cancelled', closed_at = now(),
         cancel_reason = case when v_reason is null then cancel_reason
                              else v_reason || case when v_note is null then ''
                                                    else ' — ' || v_note end end,
         cancelled_by = auth.uid()
   where id = p_id
   returning * into r;
  return next r;
end $function$;

create or replace function public.helper_cancel_request(p_id uuid, p_reason text, p_note text default null)
returns setof public.help_requests
language plpgsql security definer set search_path to 'public' as $function$
declare
  r public.help_requests;
  v_reason text := nullif(left(trim(coalesce(p_reason,'')), 80), '');
  v_note   text := nullif(left(trim(coalesce(p_note,'')), 240), '');
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if v_reason is null then v_reason := 'Other'; end if;
  select * into r from public.help_requests where id = p_id for update;
  if not found then return; end if;
  if r.helper_id is distinct from auth.uid() then
    raise exception 'only the helper can reopen this request';
  end if;
  if r.status <> 'accepted' then
    return next r; return;
  end if;
  if r.done_by_requester_at is not null or r.done_by_helper_at is not null then
    raise exception 'This job was marked done, so it can''t be cancelled. Tap Not yet if it isn''t finished.';
  end if;
  insert into public.request_exclusions (request_id, driver_id, reason)
  values (p_id, auth.uid(), v_reason)
  on conflict (request_id, driver_id) do update set reason = excluded.reason;
  delete from public.request_locations where request_id = p_id;
  update public.trip_shares set stopped_at = now()
   where request_id = p_id and stopped_at is null;
  update public.help_requests
     set status = 'open', helper_id = null, accepted_at = null,
         closed_at = null, reopened_at = now(),
         cancel_reason = v_reason || case when v_note is null then ''
                                          else ' — ' || v_note end,
         cancelled_by = auth.uid()
   where id = p_id
   returning * into r;
  return next r;
end $function$;

-- "Not yet": the person who did NOT mark it done clears the other person's mark.
create or replace function public.not_done_yet(p_request uuid)
returns public.help_requests
language plpgsql security definer set search_path to 'public' as $function$
declare r public.help_requests; me uuid := auth.uid();
begin
  if me is null then raise exception 'not signed in'; end if;
  select * into r from public.help_requests where id = p_request for update;
  if not found then raise exception 'This request no longer exists.'; end if;
  if r.status <> 'accepted' then return r; end if;
  if me = r.requester_id then
    if r.done_by_requester_at is null then
      update public.help_requests set done_by_helper_at = null where id = p_request returning * into r;
    end if;
  elsif me = r.helper_id then
    if r.done_by_helper_at is null then
      update public.help_requests set done_by_requester_at = null where id = p_request returning * into r;
    end if;
  else
    raise exception 'Only the two people on this request can change this.';
  end if;
  return r;
end $function$;

revoke all on function public.not_done_yet(uuid) from public, anon;
grant execute on function public.not_done_yet(uuid) to authenticated;
