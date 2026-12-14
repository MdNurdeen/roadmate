-- RoadMate v11: one tap of "It's done" closes the job.
-- Either person can close it. The other person is told, rates it, and can report it if it wasn't done.

create or replace function public.confirm_done(p_request uuid)
returns public.help_requests
language plpgsql security definer set search_path to 'public' as $function$
declare r public.help_requests; me uuid := auth.uid();
begin
  if me is null then raise exception 'not signed in'; end if;
  select * into r from public.help_requests where id = p_request for update;
  if not found then raise exception 'This request no longer exists.'; end if;
  if r.status = 'resolved' then return r; end if;
  if r.status <> 'accepted' then raise exception 'This request is not active.'; end if;
  if me = r.requester_id then
    update public.help_requests set done_by_requester_at = coalesce(done_by_requester_at, now())
     where id = p_request returning * into r;
  elsif me = r.helper_id then
    update public.help_requests set done_by_helper_at = coalesce(done_by_helper_at, now())
     where id = p_request returning * into r;
  else
    raise exception 'Only the two people on this request can confirm it.';
  end if;
  -- the existing close function keeps helps_given and history right
  perform public.close_help_request(p_request, 'resolved');
  select * into r from public.help_requests where id = p_request;
  return r;
end $function$;

-- Resolving a job now needs one person's "It's done", not both.
create or replace function public.guard_two_sided_done()
returns trigger
language plpgsql security definer set search_path to 'public' as $function$
begin
  if old.status = 'accepted' and new.status = 'resolved'
     and auth.uid() is not null
     and new.done_by_requester_at is null and new.done_by_helper_at is null then
    raise exception 'Tap It''s done to finish the job.';
  end if;
  return new;
end $function$;
