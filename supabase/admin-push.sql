-- Stage 1: private notification outbox. Run after member-insights.sql.
begin;
create table if not exists public.admin_push_events (
 id bigint generated always as identity primary key,
 kind text not null check (kind in ('registration','online')),
 online_count integer,
 created_at timestamptz not null default now(),
 check ((kind='registration' and online_count is null) or (kind='online' and online_count > 0))
);
alter table public.admin_push_events enable row level security;
revoke all on public.admin_push_events from public, anon, authenticated;
grant select, delete on public.admin_push_events to service_role;
create or replace function public.admin_push_capture()
returns trigger language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
 if TG_TABLE_NAME = 'profiles' then
   insert into public.admin_push_events(kind) values ('registration');
 else
   if TG_OP = 'UPDATE' then
     if OLD.last_seen_at > NEW.last_seen_at - interval '75 seconds' then return NEW; end if;
   end if;
   perform pg_catalog.pg_advisory_xact_lock(82734192);
   select count(*)::integer into n from public.member_presence
     where last_seen_at > NEW.last_seen_at - interval '75 seconds';
   if n > 0 then
     insert into public.admin_push_events(kind,online_count) values ('online',n);
   end if;
 end if;
 return NEW;
end;
$$;
revoke all on function public.admin_push_capture() from public, anon, authenticated;
-- Triggers intentionally not activated until a delivery worker is configured.
commit;
