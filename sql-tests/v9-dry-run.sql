
do $t$ declare drv uuid; mate uuid; req uuid; o text := ''; pc public.price_change_requests; amt numeric;
begin
  select id into drv from public.profiles where mate_status='none' order by created_at limit 1;
  select id into mate from public.profiles where mate_status in ('legacy','approved') and id<>drv order by created_at limit 1;
  insert into public.help_requests (requester_id, help_type, offer_amount, exact_lat, exact_lng) values (drv,'Battery boost',20,44.65,-63.57) returning id into req;
  update public.help_requests set helper_id=mate, status='accepted', accepted_at=now() where id=req;
  -- the driver tries to change it directly
  perform set_config('request.jwt.claims', json_build_object('sub', drv, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  begin perform public.update_matched_price(req, 25); o := o || E'\nFAIL driver changed price directly'; exception when others then o := o || E'\nok direct change refused'; end;
  begin update public.help_requests set offer_amount=25 where id=req; o := o || E'\nFAIL table edit went through'; exception when others then o := o || E'\nok table edit refused'; end;
  select * into pc from public.request_price_change(req, 25); o := o || E'\nok driver asked: ' || pc.status;
  select offer_amount into amt from public.help_requests where id=req; o := o || E'\nprice still: ' || amt;
  begin perform public.respond_price_change(pc.id, true); o := o || E'\nFAIL driver accepted own ask'; exception when others then o := o || E'\nok cannot accept own ask'; end;
  execute 'reset role';
  -- the Mate accepts
  perform set_config('request.jwt.claims', json_build_object('sub', mate, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  perform public.respond_price_change(pc.id, true);
  select offer_amount into amt from public.help_requests where id=req; o := o || E'\nafter Mate accepts: ' || amt;
  -- the Mate asks for more, the driver declines
  select * into pc from public.request_price_change(req, 40); o := o || E'\nok Mate asked: ' || pc.status;
  execute 'reset role';
  perform set_config('request.jwt.claims', json_build_object('sub', drv, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  perform public.respond_price_change(pc.id, false);
  select offer_amount into amt from public.help_requests where id=req; o := o || E'\nafter driver declines: ' || amt;
  execute 'reset role';
  raise exception 'TEST RESULTS (all undone):%', o;
end $t$;
