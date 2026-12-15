-- RoadMate v12: hardening after the launch review.
-- 1. History totals over every job (my_totals).
-- 2. Service area enforced in the database (admins can still test anywhere).
-- 3. ID uploads: the file's real type is checked, not only its label.
-- 4. The new-request alert reads its key from the encrypted secrets store (vault),
--    instead of having it written into the trigger.

-- 1. ---------------------------------------------------------------------------
create or replace function public.my_totals()
returns jsonb
language plpgsql stable security definer set search_path to 'public' as $function$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'not signed in'; end if;
  return jsonb_build_object(
    'asked',  (select count(*) from public.help_requests where requester_id = me),
    'helped', (select count(*) from public.help_requests where helper_id = me),
    'earned', (select coalesce(sum(offer_amount), 0) from public.help_requests
                where helper_id = me and status = 'resolved' and offer_amount > 0),
    'paid',   (select coalesce(sum(offer_amount), 0) from public.help_requests
                where requester_id = me and status = 'resolved' and offer_amount > 0));
end $function$;
revoke all on function public.my_totals() from public, anon;
grant execute on function public.my_totals() to authenticated;

-- 2. ---------------------------------------------------------------------------
-- Same box as LAUNCH_AREA in app.js. Change both together when RoadMate grows.
create or replace function public.rm_in_service_area(p_lat double precision, p_lng double precision)
returns boolean language sql immutable set search_path to 'public' as $function$
  select p_lat between 44.38 and 44.95 and p_lng between -64.05 and -63.15;
$function$;

create or replace function public.guard_service_area()
returns trigger language plpgsql security definer set search_path to 'public' as $function$
begin
  if auth.uid() is not null
     and not public.rm_in_service_area(new.exact_lat, new.exact_lng)
     and not public.rm_is_admin() then
    raise exception 'RoadMate isn''t available there yet. We cover Halifax, Dartmouth, Bedford and nearby for now.';
  end if;
  return new;
end $function$;

drop trigger if exists trg_guard_service_area on public.help_requests;
create trigger trg_guard_service_area before insert on public.help_requests
  for each row execute function public.guard_service_area();

-- 3. ---------------------------------------------------------------------------
-- Looks at the first bytes of the file itself: JPEG, PNG, WebP or PDF must really be that.
create or replace function public.rm_magic_ok(p text)
returns boolean language plpgsql immutable set search_path to 'public' as $function$
declare mime text; head bytea;
begin
  if p is null then return false; end if;
  mime := substring(p from '^data:([a-z/]+);base64,');
  if mime is null then return false; end if;
  begin
    head := decode(substr(p, length('data:' || mime || ';base64,') + 1, 16), 'base64');
  exception when others then return false;
  end;
  return case mime
    when 'image/jpeg'      then substr(head, 1, 3) = '\xffd8ff'::bytea
    when 'image/png'       then substr(head, 1, 4) = '\x89504e47'::bytea
    when 'image/webp'      then substr(head, 1, 4) = '\x52494646'::bytea and substr(head, 9, 4) = '\x57454250'::bytea
    when 'application/pdf' then substr(head, 1, 4) = '\x25504446'::bytea
    else false end;
end $function$;

create or replace function public.rm_doc_ok(p text)
returns boolean language sql immutable set search_path to 'public' as $function$
  select p is not null and (
    (p ~ '^data:image/(jpeg|png|webp);base64,' and length(p) between 2000 and 2500000)
    or (p ~ '^data:application/pdf;base64,' and length(p) between 1000 and 7000000))
    and public.rm_magic_ok(p);
$function$;

create or replace function public.rm_photo_ok(p text)
returns boolean language sql immutable set search_path to 'public' as $function$
  select p is not null and p ~ '^data:image/(jpeg|png|webp);base64,' and length(p) between 2000 and 2500000
    and public.rm_magic_ok(p);
$function$;

-- 4. ---------------------------------------------------------------------------
-- Copy the key out of the old trigger into the vault (only if it isn't there yet).
do $v$
declare k text;
begin
  if not exists (select 1 from vault.secrets where name = 'push_alerts_apikey') then
    select substring(pg_get_triggerdef(t.oid) from '"apikey":"([^"]+)"') into k
      from pg_trigger t where t.tgrelid = 'public.help_requests'::regclass and t.tgname = 'push_alerts_help_requests';
    if k is null then raise exception 'Could not find the alert key in the old trigger.'; end if;
    perform vault.create_secret(k, 'push_alerts_apikey', 'apikey header for the push-alerts edge function');
  end if;
end $v$;

-- Same request the old webhook trigger made, with the key read from the vault.
create or replace function public.push_alerts_on_insert()
returns trigger language plpgsql security definer set search_path to 'public' as $function$
declare k text;
begin
  select decrypted_secret into k from vault.decrypted_secrets where name = 'push_alerts_apikey' limit 1;
  if k is null then return new; end if;
  perform net.http_post(
    url := 'https://wyljntcvemegfogokwbi.supabase.co/functions/v1/push-alerts',
    body := jsonb_build_object('type', TG_OP, 'table', TG_TABLE_NAME, 'schema', TG_TABLE_SCHEMA,
                               'record', to_jsonb(new), 'old_record', null),
    headers := jsonb_build_object('Content-type', 'application/json', 'apikey', k),
    timeout_milliseconds := 5000);
  return new;
exception when others then
  return new;  -- an alert problem must never stop a request from being created
end $function$;
revoke all on function public.push_alerts_on_insert() from public, anon, authenticated;

drop trigger if exists push_alerts_help_requests on public.help_requests;
create trigger push_alerts_help_requests after insert on public.help_requests
  for each row execute function public.push_alerts_on_insert();
