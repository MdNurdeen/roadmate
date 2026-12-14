
-- ===== dry-run checks (everything above and below is undone by the final error) =====
do $t$
declare out text := ''; x uuid; l uuid; r uuid; adm uuid; req uuid; req2 uuid; app jsonb; js jsonb; ph text; n int;
  procedure_ok boolean;
begin
  ph := 'data:image/jpeg;base64,' || repeat('A', 3000);
  select id into adm from auth.users where lower(email)='mohammednurdeen01@gmail.com';
  select id into x from public.profiles where mate_status='none' and id<>adm order by created_at limit 1;
  select id into l from public.profiles where mate_status='legacy' and id<>adm order by created_at limit 1;
  select id into r from public.profiles where id not in (x, l, adm) order by created_at limit 1;
  out := out || format(E'\nusers: new=%s legacy=%s requester=%s', x is not null, l is not null, r is not null);
  select count(*) into n from public.profiles where mate_status='legacy'; out := out || E'\nlegacy helpers: ' || n;
  insert into public.help_requests (requester_id, help_type, offer_amount, exact_lat, exact_lng) values (r,'Battery boost',20,44.65,-63.57) returning id into req;
  insert into public.help_requests (requester_id, help_type, offer_amount, exact_lat, exact_lng) values (r,'Flat tire',30,44.65,-63.57) returning id into req2;

  -- the new person, not approved yet
  perform set_config('request.jwt.claims', json_build_object('sub', x, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  begin perform public.accept_help_request(req); out := out || E'\nFAIL new person took a job';
  exception when others then out := out || E'\nok new person blocked from job: ' || left(sqlerrm, 60); end;
  begin insert into public.counter_offers (request_id, helper_id, amount) values (req, x, 25); out := out || E'\nFAIL new person counter-offered';
  exception when others then out := out || E'\nok new person blocked from counter: ' || left(sqlerrm, 40); end;
  begin update public.profiles set mate_status='approved' where id=x; out := out || E'\nFAIL approved themselves (rows ' || (select mate_status from public.profiles where id=x) || ')';
  exception when others then out := out || E'\nok cannot approve self: ' || left(sqlerrm, 50); end;
  begin perform count(*) from public.mate_docs; out := out || E'\nFAIL read docs table';
  exception when others then out := out || E'\nok docs table closed'; end;
  begin perform count(*) from public.mate_applications; out := out || E'\nFAIL read applications table';
  exception when others then out := out || E'\nok applications table closed'; end;
  begin perform public.submit_mate_application(ph, null, ph); out := out || E'\nFAIL accepted missing selfie';
  exception when others then out := out || E'\nok missing photo refused'; end;
  app := public.submit_mate_application(ph, ph, ph); out := out || E'\nok submitted: ' || app::text;
  js := public.my_mate_status(); out := out || E'\nstatus now: ' || (js->>'status') || ' pending=' || (js->>'pending');
  begin perform public.submit_mate_application(ph, ph, ph); out := out || E'\nFAIL double submit';
  exception when others then out := out || E'\nok no double submit'; end;
  begin perform public.admin_mate_docs((app->>'id')::uuid); out := out || E'\nFAIL non-admin saw docs';
  exception when others then out := out || E'\nok non-admin cannot see docs'; end;
  begin perform public.admin_review_mate((app->>'id')::uuid, true); out := out || E'\nFAIL non-admin approved';
  exception when others then out := out || E'\nok non-admin cannot approve'; end;
  begin perform public.accept_help_request(req); out := out || E'\nFAIL pending person took a job';
  exception when others then out := out || E'\nok pending still blocked'; end;
  execute 'reset role';

  -- admin reviews
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  js := public.admin_mate_applications(); out := out || E'\nadmin sees pending: ' || jsonb_array_length(js);
  js := public.admin_mate_docs((app->>'id')::uuid); out := out || E'\nadmin sees docs: ' || (select string_agg(k, ',') from jsonb_object_keys(js) k);
  begin perform public.admin_review_mate((app->>'id')::uuid, false, ''); out := out || E'\nFAIL reject without reason';
  exception when others then out := out || E'\nok reject needs a reason'; end;
  perform public.admin_review_mate((app->>'id')::uuid, true);
  execute 'reset role';
  select count(*) into n from public.mate_docs where application_id=(app->>'id')::uuid; out := out || E'\nphotos left after review: ' || n;
  out := out || E'\nprofile after approve: ' || (select mate_status || ' verified=' || verified || ' helper=' || is_helper from public.profiles where id=x);

  -- approved person can now take a job
  perform set_config('request.jwt.claims', json_build_object('sub', x, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  begin perform public.accept_help_request(req); out := out || E'\nok approved person took job: ' || (select status from public.help_requests where id=req);
  exception when others then out := out || E'\nFAIL approved blocked: ' || sqlerrm; end;
  execute 'reset role';

  -- a helper from before keeps working
  if l is not null then
    perform set_config('request.jwt.claims', json_build_object('sub', l, 'role', 'authenticated')::text, true);
    execute 'set local role authenticated';
    begin perform public.accept_help_request(req2); out := out || E'\nok legacy helper took job: ' || (select status from public.help_requests where id=req2);
    exception when others then out := out || E'\nFAIL legacy blocked: ' || sqlerrm; end;
    execute 'reset role';
  end if;

  -- anonymous visitors
  execute 'set local role anon';
  begin perform public.my_mate_status(); out := out || E'\nFAIL anon called my_mate_status';
  exception when others then out := out || E'\nok anon refused'; end;
  execute 'reset role';
  raise exception 'TEST RESULTS (all undone):%', out;
end $t$;
