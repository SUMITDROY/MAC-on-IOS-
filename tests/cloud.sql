-- Test-only identities. Never run this fixture against a deployed database.
insert into devices(owner_id,label,platform) values ('alice','Phone','ios'),('bob','Tablet','android');
insert into device_keys(device_id,owner_id,algorithm,public_key)
  select id,owner_id,'ed25519',decode(repeat(case platform when 'ios' then 'ab'
    when 'android' then 'bc' else 'cd' end,32),'hex') from devices;
create temporary view fixture as
  select k.id, d.platform from device_keys k join devices d on k.device_id=d.id;
create function pg_temp.reject_command(command text, expected text) returns void language plpgsql as $$
begin
  begin
    execute command;
  exception when others then
    if sqlstate=expected then return; end if;
    raise;
  end;
  raise exception 'unexpected success: %',command;
end $$;
select pg_temp.reject_command(
  'insert into device_pairings(owner_id,host_key_id,controller_key_id)
    select ''alice'',h.id,c.id from fixture h, fixture c where h.platform=''macos'' and c.platform=''android''','P0001');
insert into device_pairings(owner_id,host_key_id,controller_key_id)
  select 'alice',h.id,c.id from fixture h, fixture c where h.platform='macos' and c.platform='ios';
select pg_temp.reject_command('insert into sessions(owner_id,pairing_id) select owner_id,id from device_pairings','P0001');
update device_pairings set approved_at=now();
select pg_temp.reject_command('update device_pairings set approved_at=now()','P0001');
select pg_temp.reject_command('update device_pairings set can_control=true','P0001');
insert into sessions(owner_id,pairing_id) select owner_id,id from device_pairings;
select pg_temp.reject_command('insert into sessions(owner_id,pairing_id) select owner_id,id from device_pairings','23505');
update sessions set paused_at=now();
update sessions set paused_at=null;
insert into security_events(owner_id,kind) values ('alice','login');
insert into connection_metrics(owner_id,session_id,transport,rtt_ms) select owner_id,id,'lan',10 from sessions;
select pg_temp.reject_command('insert into connection_metrics(owner_id,session_id,transport,rtt_ms)
  select ''bob'',id,''lan'',12 from sessions','23503');
select pg_temp.reject_command('insert into connection_metrics(owner_id,session_id,transport,rtt_ms)
  select owner_id,id,''lan'',-1 from sessions','23514');

set role authenticated;
set bridge.uid='alice';
insert into device_preferences(device_id) select id from devices where platform='ios';
update device_preferences set trackpad=true;
do $$
declare t text; n integer;
begin
  foreach t in array array['devices','device_keys','device_pairings','sessions','session_events',
     'security_events','device_preferences','connection_metrics'] loop
    if has_table_privilege('anon',t,'select,insert,update,delete') then raise exception 'anonymous access %',t; end if;
    execute format('select count(*) from %I',t) into n;
    if n=0 then raise exception 'missing owner records %',t; end if;
    if t not in ('devices','device_preferences') and
      (has_any_column_privilege('authenticated',t,'insert,update') or has_table_privilege('authenticated',t,'delete'))
    then raise exception 'client can forge %',t; end if;
    perform set_config('bridge.uid','bob',false);
    execute format('select count(*) from %I where owner_id=''alice''',t) into n;
    if n<>0 then raise exception 'cross-account access %',t; end if;
    perform set_config('bridge.uid','alice',false);
  end loop;
  delete from devices;
  if found then raise exception 'client erased enrolled device'; end if;
end $$;
reset role;
begin;
insert into device_pairings(owner_id,host_key_id,controller_key_id,requested_at,request_expires_at)
  select owner_id,host_key_id,controller_key_id,now()-interval '3 minutes',now()-interval '1 minute'
  from device_pairings;
select pg_temp.reject_command('update device_pairings set approved_at=now() where approved_at is null','23514');
rollback;
update device_keys set revoked_at=now() where id in (select id from fixture where platform='ios');
do $$ begin
  if exists(select from sessions where end_reason is distinct from 'revoked')
    or exists(select from device_pairings where revoked_at is null)
    or (select array_agg(kind order by occurred_at) from session_events)
       is distinct from array['started','paused','resumed','ended']
  then raise exception 'revocation or session timeline failed'; end if;
end $$;
select pg_temp.reject_command('update sessions set ended_at=null,end_reason=null','P0001');
select pg_temp.reject_command('insert into sessions(owner_id,pairing_id) select owner_id,id from device_pairings','P0001');
delete from auth."user" where id='alice';
do $$ begin
  if (select count(*) from devices)<>1 or exists(select from sessions) or exists(select from security_events)
    or (select count(*) from device_keys)<>1 then raise exception 'account cleanup failed'; end if;
end $$;
