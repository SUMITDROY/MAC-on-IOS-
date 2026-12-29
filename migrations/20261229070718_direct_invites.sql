-- One short-lived, attended offer per account. No remote-control authority.
create table public.direct_invites (
  owner_id text primary key default auth.uid() references auth."user"(id) on delete cascade,
  id uuid unique not null default gen_random_uuid(),
  offer text not null check (octet_length(offer) between 32 and 65536 and left(offer,3)='v=0'),
  answer text check (octet_length(answer) between 32 and 65536 and left(answer,3)='v=0'),
  expires_at timestamptz not null default now() + interval '2 minutes'
);
alter table public.direct_invites enable row level security;
revoke all on public.direct_invites from public, anon, authenticated;
grant select, delete, insert(offer,id), update(answer) on public.direct_invites to authenticated;
create policy invite_read on public.direct_invites for select to authenticated
  using (owner_id=(select auth.uid()) and expires_at>now());
create policy invite_publish on public.direct_invites for insert to authenticated
  with check (owner_id=(select auth.uid()) and answer is null);
create policy invite_answer on public.direct_invites for update to authenticated
  using (owner_id=(select auth.uid()) and expires_at>now() and answer is null)
  with check (owner_id=(select auth.uid()) and expires_at>now() and answer is not null);
create policy invite_remove on public.direct_invites for delete to authenticated
  using (owner_id=(select auth.uid()));
-- An expired row is hidden by RLS, so replace it on the next insert.
create function public.expire_direct_invite() returns trigger language plpgsql
security definer set search_path=pg_catalog as $$
begin
  delete from public.direct_invites where owner_id=auth.uid() and expires_at<=now();
  return new;
end $$;
revoke execute on function public.expire_direct_invite() from public,anon,authenticated;
create trigger recycle_direct_invite before insert on public.direct_invites
  for each row execute function public.expire_direct_invite();
