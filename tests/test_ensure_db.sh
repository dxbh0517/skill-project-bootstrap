#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2086,SC2329  # ok/bad helpers never fail; runner strings split on purpose; trap-invoked cleanup
# Test for skills/project-bootstrap/scripts/ensure-db.sh against a throwaway
# Postgres container (removed afterwards). Skips when Docker is unavailable.
# Set TEST_PG_IMAGE to choose the image (default postgres:17-alpine).
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd -P)"
script="$here/skills/project-bootstrap/scripts/ensure-db.sh"
docker info >/dev/null 2>&1 || { echo "skip: docker not available"; exit 0; }
image="${TEST_PG_IMAGE:-postgres:17-alpine}"
name="ensure-db-test-$$"
t="$(mktemp -d)"
cleanup() { docker rm -f "$name" >/dev/null 2>&1 || true; rm -rf "$t"; }
trap cleanup EXIT
docker run -d --name "$name" -e POSTGRES_PASSWORD=pw -P "$image" >/dev/null
for _ in $(seq 1 60); do docker exec "$name" pg_isready -U postgres >/dev/null 2>&1 && break; sleep 0.5; done
sleep 1
export DEV_PG_CONTAINER="$name" DEV_PG_PASSWORD=pw DEV_PG_PORT=5999
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
fail=0
ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }

mkdir -p "$t/My App"; git -c init.defaultBranch=main init -q "$t/My App"
(cd "$t/My App" && touch x && git add x && git commit -qm x && git worktree add -q "$t/wt1" -b feature)

url="$(bash "$script" "$t/My App" 2>/dev/null)"
[[ $url == "postgres://postgres:pw@127.0.0.1:5999/my_app" ]] && ok "main checkout url ($url)" || bad "main url: $url"
url2="$(bash "$script" "$t/My App" 2>/dev/null)"
[[ $url2 == "$url" ]] && ok "idempotent" || bad "not idempotent"

docker exec "$name" psql -U postgres -d my_app -qc "create table marker(id int); insert into marker values (42);"
wurl="$(bash "$script" "$t/wt1" 2>/dev/null)"
wdb="${wurl##*/}"
[[ $wdb =~ ^my_app_wt_[0-9a-f]{8}$ ]] && ok "worktree db name ($wdb)" || bad "worktree name: $wdb"
v="$(docker exec "$name" psql -U postgres -d "$wdb" -tAc 'select id from marker')"
[[ $v == 42 ]] && ok "worktree db cloned from main" || bad "worktree db not cloned"

bash "$script" --list "$t/My App" 2>/dev/null | grep -q "$wdb.*in use" && ok "--list marks live worktree" || bad "--list live"
git -C "$t/My App" worktree remove "$t/wt1"
bash "$script" --list "$t/My App" 2>/dev/null | grep -q "$wdb.*no worktree" && ok "--list marks orphaned db" || bad "--list orphan"

DEV_PG_HOST=db.example.com bash "$script" "$t/My App" >/dev/null 2>&1 && bad "remote host accepted" || ok "remote host refused"

echo no | bash "$script" --drop "$t/My App" >/dev/null 2>&1 && bad "drop without confirmation" || ok "drop needs typed confirmation"
docker exec "$name" psql -U postgres -tAc "select 1 from pg_database where datname='my_app'" | grep -q 1 && ok "db still there after refused drop" || bad "db dropped without confirmation"
bash "$script" --drop --yes "$t/My App" >/dev/null 2>&1
docker exec "$name" psql -U postgres -tAc "select 1 from pg_database where datname='my_app'" | grep -q 1 && bad "--drop --yes did not drop" || ok "--drop --yes drops"

# setup-env.sh (project-bootstrap asset) end to end in a scratch repo
r="$t/proj"; mkdir -p "$r/scripts"; git -c init.defaultBranch=main init -q "$r"
cp "$script" "$r/scripts/ensure-db.sh"; cp "$here/skills/project-bootstrap/assets/setup-env.sh" "$r/scripts/"
cp "$here/skills/project-bootstrap/assets/env.example" "$r/.env.example"
(cd "$r" && bash scripts/setup-env.sh >/dev/null 2>&1) && ok "setup-env succeeds" || bad "setup-env failed"
grep -q '^DATABASE_URL="postgres://postgres:pw@127.0.0.1:5999/proj"' "$r/.env.local" && ok "setup-env writes the local URL" || bad "setup-env URL"
grep -Eq '^AUTH_SECRET=".{40,}"' "$r/.env.local" && ok "setup-env generates a local secret" || bad "setup-env secret"
printf 'DATABASE_URL=postgres://u:x@ep-a.neon.tech/db\n' > "$r/.env"
(cd "$r" && bash scripts/setup-env.sh >/dev/null 2>&1) && bad "remote URL in .env accepted" || ok "setup-env refuses a remote URL in .env"
exit $fail
