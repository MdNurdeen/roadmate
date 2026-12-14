
do $t$ declare x uuid; o text := ''; ph text; pdf text; app jsonb;
begin
  ph := 'data:image/jpeg;base64,' || repeat('A', 3000);
  pdf := 'data:application/pdf;base64,' || repeat('B', 5000);
  select id into x from public.profiles where mate_status='none' order by created_at limit 1;
  perform set_config('request.jwt.claims', json_build_object('sub', x, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
  begin perform public.submit_mate_application(ph, pdf, ph); o := o || E'\nFAIL pdf selfie accepted'; exception when others then o := o || E'\nok pdf selfie refused'; end;
  begin perform public.submit_mate_application('data:text/html;base64,' || repeat('C', 3000), ph, ph); o := o || E'\nFAIL html accepted'; exception when others then o := o || E'\nok other file types refused'; end;
  app := public.submit_mate_application(pdf, ph, pdf); o := o || E'\nok pdf licence + insurance accepted: ' || (app->>'status');
  execute 'reset role';
  raise exception 'TEST RESULTS (all undone):%', o;
end $t$;
