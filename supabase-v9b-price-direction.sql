-- RoadMate v9b: a price change only needs the other person's yes when it's against them.
--   The driver (who pays) raising it, or the Mate (who gets paid) lowering it: applies right away.
--   The driver lowering it, or the Mate raising it: waits for the other person to accept.
-- Every change is kept in price_change_requests, so both people see it in the chat. Safe to run more than once.
create or replace function public.request_price_change(p_request uuid, p_amount numeric)
returns setof public.price_change_requests language plpgsql security definer set search_path = public as $$
declare
  r public.help_requests;
  pc public.price_change_requests;
  v_amount numeric(8,2) := round(p_amount, 2);
  v_now numeric(8,2);
  v_direct boolean;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if v_amount is null or v_amount < 0 or v_amount > 1000 then
    raise exception 'Enter a price between $0 and $1000.';
  end if;
  select * into r from public.help_requests where id = p_request for update;
  if not found then raise exception 'This request no longer exists.'; end if;
  if r.helper_id is distinct from auth.uid() and r.requester_id is distinct from auth.uid() then
    raise exception 'Only the two matched people can change the price.';
  end if;
  if r.status <> 'accepted' then
    raise exception 'Price can only change while you are matched. This request has ended.';
  end if;
  v_now := coalesce(r.offer_amount, 0);
  if v_now = v_amount then raise exception 'That is already the agreed price.'; end if;
  -- in the other person's favour: no need to ask
  v_direct := (r.requester_id = auth.uid() and v_amount > v_now) or (r.helper_id = auth.uid() and v_amount < v_now);
  update public.price_change_requests
     set status = 'superseded', responded_at = now()
   where request_id = p_request and status = 'pending';
  if v_direct then
    perform set_config('roadmate.price_rpc', '1', true);
    update public.help_requests set offer_amount = v_amount where id = p_request;
    perform set_config('roadmate.price_rpc', '', true);
    insert into public.price_change_requests (request_id, requested_by, from_amount, to_amount, status, responded_by, responded_at)
    values (p_request, auth.uid(), v_now, v_amount, 'accepted', auth.uid(), now())
    returning * into pc;
  else
    insert into public.price_change_requests (request_id, requested_by, from_amount, to_amount)
    values (p_request, auth.uid(), v_now, v_amount)
    returning * into pc;
  end if;
  return next pc;
end $$;
revoke all on function public.request_price_change(uuid,numeric) from public, anon;
grant execute on function public.request_price_change(uuid,numeric) to authenticated;
