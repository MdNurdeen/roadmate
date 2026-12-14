
do $t$ declare drv uuid; mate uuid; req uuid; o text := ''; pc public.price_change_requests; amt numeric;
  procedure_note text;
begin
  select id into drv from public.profiles where mate_status='none' order by created_at limit 1;
  select id into mate from public.profiles where mate_status in ('legacy','approved') and id<>drv order by created_at limit 1;
  insert into public.help_requests (requester_id, help_type, offer_amount, exact_lat, exact_lng) values (drv,'Battery boost',20,44.65,-63.57) returning id into req;
  update public.help_requests set helper_id=mate, status='accepted', accepted_at=now() where id=req;
  perform set_config('request.jwt.claims', json_build_object('sub', drv, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  select * into pc from public.request_price_change(req, 25); select offer_amount into amt from public.help_requests where id=req;
  o := o || E'\ndriver raises 20 to 25: ' || pc.status || ', price ' || amt;
  select * into pc from public.request_price_change(req, 15); select offer_amount into amt from public.help_requests where id=req;
  o := o || E'\ndriver lowers 25 to 15: ' || pc.status || ', price ' || amt;
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', mate, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  perform public.respond_price_change(pc.id, true); select offer_amount into amt from public.help_requests where id=req;
  o := o || E'\n  Mate accepts: price ' || amt;
  select * into pc from public.request_price_change(req, 30); select offer_amount into amt from public.help_requests where id=req;
  o := o || E'\nMate raises 15 to 30: ' || pc.status || ', price ' || amt;
  select * into pc from public.request_price_change(req, 12); select offer_amount into amt from public.help_requests where id=req;
  o := o || E'\nMate lowers 15 to 12: ' || pc.status || ', price ' || amt;
  select count(*)::text into procedure_note from public.price_change_requests where request_id=req and status='pending';
  o := o || E'\n  pending asks left: ' || procedure_note;
  begin perform public.update_matched_price(req, 50); o := o || E'\nFAIL old shortcut worked'; exception when others then o := o || E'\nold shortcut still refused'; end;
  execute 'reset role';
  raise exception 'TEST RESULTS (all undone):%', o;
end $t$;
