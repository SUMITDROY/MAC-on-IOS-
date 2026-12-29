-- Preserve existing inventory and require a real Amplify identity for all new rows.
alter table public.devices
  add constraint devices_owner_fk foreign key (owner_id) references auth."user"(id) on delete cascade,
  add constraint devices_owner_device unique (owner_id, id);

create table public.device_keys (
  id uuid primary key default gen_random_uuid(),
  owner_id text not null,
  device_id uuid not null,
  algorithm text not null check (algorithm in ('p256','ed25519')),
  public_key bytea not null unique,
  enrolled_at timestamptz not null default now(),
  revoked_at timestamptz,
  unique (owner_id, id),
  foreign key (owner_id, device_id) references public.devices(owner_id,id) on delete cascade,
  check ((algorithm='p256' and octet_length(public_key)=65 and get_byte(public_key,0)=4)
      or (algorithm='ed25519' and octet_length(public_key)=32)),
  check (revoked_at >= enrolled_at)
);
create unique index one_live_key on public.device_keys(device_id) where revoked_at is null;
create index device_keys_history on public.device_keys(owner_id,device_id);
-- Device owners can remove unenrolled inventory, never erase key or session history.
create policy devices_delete_unenrolled on public.devices as restrictive for delete to authenticated
  using (not exists (select 1 from public.device_keys k where k.device_id=devices.id));

create table public.device_pairings (
  id uuid primary key default gen_random_uuid(),
  owner_id text not null,
  host_key_id uuid not null,
  controller_key_id uuid not null,
  can_control boolean not null default false,
  can_route_audio boolean not null default false,
  can_select_media boolean not null default false,
  requested_at timestamptz not null default now(),
  request_expires_at timestamptz not null default now() + interval '2 minutes',
  approved_at timestamptz,
  revoked_at timestamptz,
  unique (owner_id,id),
  foreign key (owner_id,host_key_id) references public.device_keys(owner_id,id) on delete cascade,
  foreign key (owner_id,controller_key_id) references public.device_keys(owner_id,id) on delete cascade,
  check (host_key_id <> controller_key_id),
  check (request_expires_at > requested_at and request_expires_at <= requested_at + interval '5 minutes'),
  check (approved_at >= requested_at and approved_at < request_expires_at),
  check (revoked_at >= coalesce(approved_at,requested_at))
);
create unique index one_approved_pair on public.device_pairings(host_key_id,controller_key_id)
  where approved_at is not null and revoked_at is null;
create index pairings_controller on public.device_pairings(owner_id,controller_key_id);
create index pairings_host on public.device_pairings(owner_id,host_key_id);

create table public.sessions (
  id uuid primary key default gen_random_uuid(),
  owner_id text not null,
  pairing_id uuid not null,
  started_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '8 hours',
  paused_at timestamptz,
  ended_at timestamptz,
  end_reason text check (end_reason in ('closed','expired','revoked','lost','error')),
  unique (owner_id,id),
  foreign key (owner_id,pairing_id) references public.device_pairings(owner_id,id) on delete cascade,
  check (expires_at > started_at and expires_at <= started_at + interval '8 hours'),
  check (paused_at >= started_at and paused_at < expires_at),
  check ((ended_at is null) = (end_reason is null)),
  check (ended_at >= started_at and (ended_at is null or paused_at is null))
);
create index sessions_by_pair on public.sessions(owner_id,pairing_id,started_at desc);
create unique index one_open_session on public.sessions(pairing_id) where ended_at is null;

create table public.session_events (
  id uuid primary key default gen_random_uuid(),
  owner_id text not null,
  session_id uuid not null,
  occurred_at timestamptz not null default now(),
  kind text not null check (kind in ('started','paused','resumed','ended','network_changed')),
  foreign key (owner_id,session_id) references public.sessions(owner_id,id) on delete cascade
);
create index session_timeline on public.session_events(owner_id,session_id,occurred_at);

create table public.device_preferences (
  device_id uuid primary key,
  owner_id text not null default auth.uid(),
  max_height integer not null default 1440 check (max_height in (720,1080,1440,2160)),
  max_fps integer not null default 30 check (max_fps in (15,24,30,60)),
  fit_desktop boolean not null default false,
  trackpad boolean not null default false,
  audio_output text not null default 'mac' check (audio_output in ('mac','phone')),
  microphone text not null default 'mac' check (microphone in ('mac','phone')),
  camera text not null default 'mac' check (camera in ('mac','phone')),
  foreign key (owner_id,device_id) references public.devices(owner_id,id) on delete cascade
);
create index preferences_by_owner on public.device_preferences(owner_id);

create table public.security_events (
  id uuid primary key default gen_random_uuid(),
  owner_id text not null references auth."user"(id) on delete cascade,
  device_id uuid,
  occurred_at timestamptz not null default now(),
  kind text not null check (kind in ('login','login_denied','key_enrolled','key_revoked',
    'pairing_requested','pairing_approved','pairing_revoked','access_denied','replay_rejected')),
  foreign key (owner_id,device_id) references public.devices(owner_id,id) on delete no action
    deferrable initially deferred
);
create index security_timeline on public.security_events(owner_id,occurred_at desc);
create index security_by_device on public.security_events(owner_id,device_id);

create table public.connection_metrics (
  owner_id text not null,
  session_id uuid not null,
  sampled_at timestamptz not null default now(),
  transport text not null check (transport in ('lan','direct','relay')),
  rtt_ms numeric(10,3) not null check (rtt_ms between 0 and 60000),
  fps numeric(6,2) check (fps between 0 and 240),
  packet_loss_pct numeric(6,3) check (packet_loss_pct between 0 and 100),
  bitrate_kbps integer check (bitrate_kbps between 0 and 1000000),
  primary key (owner_id,session_id,sampled_at),
  foreign key (owner_id,session_id) references public.sessions(owner_id,id) on delete cascade
);
create index metrics_expiry on public.connection_metrics(sampled_at);

-- Only trusted backend code may write authority, audit or telemetry records.
do $$
declare t text;
begin
  foreach t in array array['device_keys','device_pairings','sessions','session_events',
    'device_preferences','security_events','connection_metrics'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format('create policy read_own on public.%I for select to authenticated using (owner_id = (select auth.uid()))', t);
  end loop;
end $$;
grant insert (device_id,max_height,max_fps,fit_desktop,trackpad,audio_output,microphone,camera),
  update (max_height,max_fps,fit_desktop,trackpad,audio_output,microphone,camera),
  delete on public.device_preferences to authenticated;
create policy change_own on public.device_preferences for all to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));

-- Lock parents while validating transitions. Trigger functions run with caller privileges.
create function public.bridge_pair_guard() returns trigger language plpgsql
set search_path = pg_catalog as $$
begin
  if tg_op = 'UPDATE' then
    if old.revoked_at is not null or
       (new.id,new.owner_id,new.host_key_id,new.controller_key_id,new.requested_at,new.request_expires_at,
        new.can_control,new.can_route_audio,new.can_select_media) is distinct from
       (old.id,old.owner_id,old.host_key_id,old.controller_key_id,old.requested_at,old.request_expires_at,
        old.can_control,old.can_route_audio,old.can_select_media)
       or (old.approved_at is not null and new.approved_at is distinct from old.approved_at)
    then raise exception 'immutable pairing'; end if;
    if new.revoked_at is not null then
      if new.approved_at is distinct from old.approved_at then raise exception 'invalid revocation'; end if;
      new.revoked_at := clock_timestamp();
      update public.sessions set ended_at=new.revoked_at, paused_at=null, end_reason='revoked'
        where pairing_id=new.id and ended_at is null;
      return new;
    end if;
    if new.approved_at is null or old.approved_at is not null then raise exception 'invalid approval'; end if;
  elsif new.approved_at is not null or new.revoked_at is not null then
    raise exception 'pairing must start pending';
  end if;
  perform 1 from public.device_keys k join public.devices d on d.id=k.device_id
    where k.id=new.host_key_id and k.owner_id=new.owner_id and k.revoked_at is null
      and d.platform='macos' for update of k;
  if not found then raise exception 'invalid host key'; end if;
  perform 1 from public.device_keys k join public.devices d on d.id=k.device_id
    where k.id=new.controller_key_id and k.owner_id=new.owner_id and k.revoked_at is null
      and d.platform in ('ios','android') for update of k;
  if not found then raise exception 'invalid controller key'; end if;
  if tg_op='UPDATE' then new.approved_at := clock_timestamp(); end if;
  return new;
end $$;
create trigger pairing_guard before insert or update on public.device_pairings
  for each row execute function public.bridge_pair_guard();

create function public.bridge_key_guard() returns trigger language plpgsql
set search_path = pg_catalog as $$
begin
  if old.revoked_at is not null or new.revoked_at is null or
    (new.id,new.owner_id,new.device_id,new.algorithm,new.public_key,new.enrolled_at) is distinct from
    (old.id,old.owner_id,old.device_id,old.algorithm,old.public_key,old.enrolled_at)
    then raise exception 'keys can only be revoked'; end if;
  new.revoked_at := clock_timestamp();
  update public.device_pairings set revoked_at=new.revoked_at
    where (host_key_id=old.id or controller_key_id=old.id) and revoked_at is null;
  return new;
end $$;
create trigger key_guard before update on public.device_keys
  for each row execute function public.bridge_key_guard();

create function public.bridge_session_guard() returns trigger language plpgsql
set search_path = pg_catalog as $$
begin
  if tg_op='UPDATE' then
    if old.ended_at is not null or
      (new.id,new.owner_id,new.pairing_id,new.started_at,new.expires_at) is distinct from
      (old.id,old.owner_id,old.pairing_id,old.started_at,old.expires_at)
      then raise exception 'immutable or ended session'; end if;
    if new.ended_at is not null then
      new.ended_at := clock_timestamp();
      new.paused_at := null;
      return new;
    end if;
    if old.paused_at is not null and (new.paused_at is not null or
      clock_timestamp() >= old.paused_at + interval '5 minutes') then raise exception 'invalid resume'; end if;
    if new.paused_at is not null then new.paused_at := clock_timestamp(); end if;
  else
    if new.paused_at is not null or new.ended_at is not null then raise exception 'invalid start'; end if;
    perform 1 from public.device_pairings where id=new.pairing_id and owner_id=new.owner_id
      and approved_at is not null and revoked_at is null and approved_at <= new.started_at for update;
    if not found then raise exception 'pairing not approved'; end if;
    update public.sessions set ended_at=clock_timestamp(), end_reason='expired'
      where pairing_id=new.pairing_id and ended_at is null and
        (expires_at <= clock_timestamp() or paused_at + interval '5 minutes' <= clock_timestamp());
  end if;
  if new.expires_at <= clock_timestamp() then raise exception 'expired session'; end if;
  return new;
end $$;
create trigger session_guard before insert or update on public.sessions
  for each row execute function public.bridge_session_guard();
revoke execute on function public.bridge_pair_guard(), public.bridge_key_guard(),
  public.bridge_session_guard() from public, anon, authenticated;

create function public.bridge_session_event() returns trigger language plpgsql
set search_path = pg_catalog as $$
declare event_kind text;
begin
  if tg_op='INSERT' then event_kind := 'started';
  elsif new.ended_at is not null then event_kind := 'ended';
  elsif new.paused_at is not null then event_kind := 'paused';
  elsif old.paused_at is not null then event_kind := 'resumed';
  else return new;
  end if;
  insert into public.session_events(owner_id,session_id,occurred_at,kind)
    values (new.owner_id,new.id,clock_timestamp(),event_kind);
  return new;
end $$;
revoke execute on function public.bridge_session_event() from public, anon, authenticated;
create trigger session_event after insert or update on public.sessions
  for each row execute function public.bridge_session_event();
