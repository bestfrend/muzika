begin;
create table if not exists public.admin_push_devices (
 endpoint text primary key check (length(endpoint) between 20 and 2048),
 subscription jsonb not null,
 registrations boolean not null default true,
 online boolean not null default true,
 created_at timestamptz not null default now()
);
alter table public.admin_push_devices enable row level security;
revoke all on public.admin_push_devices from public, anon, authenticated;
grant select, delete on public.admin_push_devices to service_role;
create or replace function public.admin_push_save(p_code text,p_subscription jsonb,p_registrations boolean,p_online boolean)
returns void language plpgsql security definer set search_path='' as $$
declare ep text := p_subscription->>'endpoint';
begin
 if not public.admin_code_is_valid(p_code) then raise exception 'Invalid administrator code' using errcode='42501'; end if;
 if ep is null or ep !~ '^https://fcm[.]googleapis[.]com/' or length(ep)>2048
 or coalesce(length(p_subscription->'keys'->>'p256dh'),0) not between 80 and 100
 or coalesce(length(p_subscription->'keys'->>'auth'),0) not between 20 and 30 then
 raise exception 'Unsupported push subscription' using errcode='22023'; end if;
 insert into public.admin_push_devices(endpoint,subscription,registrations,online)
 values(ep,p_subscription,p_registrations,p_online)
 on conflict(endpoint) do update set subscription=excluded.subscription, registrations=excluded.registrations, online=excluded.online;
end; $$;
create or replace function public.admin_push_remove(p_code text,p_endpoint text)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.admin_code_is_valid(p_code) then raise exception 'Invalid administrator code' using errcode='42501'; end if;
 delete from public.admin_push_devices where endpoint=p_endpoint;
end; $$;
revoke all on function public.admin_push_save(text,jsonb,boolean,boolean), public.admin_push_remove(text,text) from public;
grant execute on function public.admin_push_save(text,jsonb,boolean,boolean), public.admin_push_remove(text,text) to anon,authenticated;
commit;
