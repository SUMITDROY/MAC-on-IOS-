#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
node -e 'const c=JSON.parse(require("fs").readFileSync("amplify.jsonc"));require("assert")(c.backend.auth.emailAndPassword.disableSignUp===true && c.deploy.output_directory==="site")'
test -f site/index.html
tmp=$(mktemp -d /tmp/bridge-pg.XXXXXXXX)
cleanup() {
  pg_ctl -D "$tmp/db" -m immediate stop >/dev/null 2>&1 || true
  rm -rf "$tmp"
}
trap cleanup EXIT
initdb -D "$tmp/db" --auth-local=trust --auth-host=reject --no-locale -E UTF8 >/dev/null
pg_ctl -D "$tmp/db" -l "$tmp/log" -o "-k $tmp -c listen_addresses=''" -w start >/dev/null
psql -X -h "$tmp" -d postgres -v ON_ERROR_STOP=1 <<'SQL'
create role anon;
create role authenticated;
create schema auth;
create table auth."user" (id text primary key);
insert into auth."user" values ('alice'),('bob');
create function auth.uid() returns text language sql stable as $$ select current_setting('bridge.uid') $$;
grant usage on schema auth to authenticated;
\i migrations/20261229064256_create_devices.sql
do $$ begin
  if has_table_privilege('anon','devices','select') or
     has_any_column_privilege('anon','devices','insert') or
     has_column_privilege('authenticated','devices','owner_id','update') or
     has_column_privilege('authenticated','devices','owner_id','insert')
  then raise exception 'unexpected privileges'; end if;
end $$;
set role authenticated;
set bridge.uid='alice';
insert into devices(label,platform) values ('Laptop','macos');
set bridge.uid='bob';
do $$ begin
  if exists(select from devices) then raise exception 'cross-account read'; end if;
  delete from devices;
  if found then raise exception 'cross-account delete'; end if;
end $$;
set bridge.uid='alice';
do $$ begin
  update devices set label='Renamed';
  if not found then raise exception 'owner update failed'; end if;
end $$;
reset role;
\i migrations/20261229065648_bridge_schema.sql
\i migrations/20261229070718_direct_invites.sql
\i tests/cloud.sql
\i tests/direct.sql
SQL
