-- Inventory only. A row never authorizes remote control.
create table public.devices (
  id uuid primary key default gen_random_uuid(),
  owner_id text not null default auth.uid(),
  label text not null check (char_length(trim(label)) between 1 and 80),
  platform text not null check (platform in ('macos', 'ios', 'android')),
  created_at timestamptz not null default now()
);
create index devices_owner_idx on public.devices (owner_id);
alter table public.devices enable row level security;
revoke all on public.devices from public, anon, authenticated;
grant select, delete on public.devices to authenticated;
grant insert (label, platform), update (label) on public.devices to authenticated;
create policy devices_owner on public.devices for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));
