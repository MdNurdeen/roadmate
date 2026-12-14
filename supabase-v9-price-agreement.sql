-- RoadMate v9: every price change after matching is an agreement.
-- Either person can ask for a new price; it only takes effect when the other person accepts.
-- Before this, the person who asked for help could change the price directly. Safe to run more than once.

create or replace function public.request_price_change(p_request uuid, p_amount numeric)
returns setof public.price_change_requests language plpgsql security definer set search_path = public as $$
declare
  r public.help_requests;
  pc public.price_change_requests;
  v_amount numeric(8,2) := round(p_amount, 2);
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if v_amount is null or v_amount < 0 or v_amount > 1000 then
    raise exception 'Enter a price between $0 and $1000.';
  end if;
  select * into r from public.help_requests where id = p_request for update;
  if not found then raise exception 'This request no longer exists.'; end if;
  if r.helper_id is distinct from auth.uid() and r.requester_id is distinct from auth.uid() then
    raise exception 'Only the two matched people can ask for a new price.';
  end if;
  if r.status <> 'accepted' then
    raise exception 'Price can only change while you are matched. This request has ended.';
  end if;
  if coalesce(r.offer_amount,0) = v_amount then
    raise exception 'That is already the agreed price.';
  end if;
  -- a new ask replaces any earlier one that's still waiting
  update public.price_change_requests
     set status = 'superseded', responded_at = now()
   where request_id = p_request and status = 'pending';
  insert into public.price_change_requests (request_id, requested_by, from_amount, to_amount)
  values (p_request, auth.uid(), coalesce(r.offer_amount,0), v_amount)
  returning * into pc;
  return next pc;
end $$;

-- the old "set it directly" path now refuses, so no app version can skip the other person's yes
create or replace function public.update_matched_price(p_request uuid, p_amount numeric)
returns setof public.help_requests language plpgsql security definer set search_path = public as $$
begin
  raise exception 'Price changes need the other person to accept. Send a price request instead.';
end $$;

revoke all on function public.request_price_change(uuid,numeric), public.update_matched_price(uuid,numeric) from public, anon;
grant execute on function public.request_price_change(uuid,numeric), public.update_matched_price(uuid,numeric) to authenticated;
