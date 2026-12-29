set role authenticated;
set bridge.uid='bob';
insert into direct_invites(offer) values ('v=0'||repeat('a',40));
set bridge.uid='alice';
do $$ begin
  if exists(select from direct_invites) then raise exception 'offer leaked'; end if;
  update direct_invites set answer='v=0'||repeat('x',40);
  if found then raise exception 'foreign answer'; end if;
end $$;
set bridge.uid='bob';
do $$ begin
  update direct_invites set answer='v=0'||repeat('x',40);
  if not found then raise exception 'missing offer'; end if;
  update direct_invites set answer='v=0'||repeat('y',40);
  if found then raise exception 'answer replay'; end if;
end $$;
reset role;
update direct_invites set expires_at=now()-interval '1 second';
set role authenticated;
do $$ begin
  if exists(select from direct_invites) then raise exception 'expired offer visible'; end if;
end $$;
insert into direct_invites(offer) values ('v=0'||repeat('a',40));
delete from direct_invites;
reset role;
