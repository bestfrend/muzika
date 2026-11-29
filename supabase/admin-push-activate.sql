begin;
create extension if not exists pg_cron;
create extension if not exists pg_net;
create or replace function public.admin_push_capture()
returns trigger language plpgsql security definer set search_path='' as $$
declare n integer;
begin
 if TG_TABLE_NAME='profiles' then
 if exists(select 1 from public.admin_push_devices where registrations) then
 insert into public.admin_push_events(kind) values('registration');
 end if;
 else
 if TG_OP='UPDATE' then
 if OLD.last_seen_at > NEW.last_seen_at - interval '75 seconds' then return NEW; end if;
 end if;
 if not exists(select 1 from public.admin_push_devices where online) then return NEW; end if;
 perform pg_catalog.pg_advisory_xact_lock(82734192);
 select count(*)::integer into n from public.member_presence where last_seen_at > NEW.last_seen_at - interval '75 seconds';
 if n>0 then insert into public.admin_push_events(kind,online_count) values('online',n); end if;
 end if;
 return NEW;
end; $$;
drop trigger if exists admin_push_registration on public.profiles;
create trigger admin_push_registration after insert on public.profiles for each row execute function public.admin_push_capture();
drop trigger if exists admin_push_online on public.member_presence;
create trigger admin_push_online after insert or update of last_seen_at on public.member_presence for each row execute function public.admin_push_capture();
select cron.schedule('admin-push-dispatch','* * * * *',$job$
select net.http_post(
 url := 'https://hsqsjxnotqpoodvnxecv.supabase.co/functions/v1/admin-push',
 headers := jsonb_build_object('Content-Type','application/json','x-worker-secret',(select decrypted_secret from vault.decrypted_secrets where name='admin_push_worker_secret')),
 body := '{}'::jsonb,
 timeout_milliseconds := 55000
) where exists(select 1 from public.admin_push_events);
$job$);
commit;
