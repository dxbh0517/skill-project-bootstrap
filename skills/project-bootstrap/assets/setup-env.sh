#!/usr/bin/env bash
# scripts/setup-env.sh: called by the `setup` task. Safe to re-run. Prints no secret values.
# 1. Gets this checkout's local database URL (ensure-db.sh).
# 2. Creates .env.local from .env.example if missing, generating local-only secrets.
# 3. Writes DATABASE_URL into .env.local.
# 4. Fails if any local env file still names a remote database.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"; cd "$root"

url="$(bash scripts/ensure-db.sh "$root")"

if [[ ! -f .env.local ]]; then
  cp .env.example .env.local
  # Replace placeholder secrets with fresh local values. Adjust the key list per project.
  for key in AUTH_SECRET BETTER_AUTH_SECRET NEXTAUTH_SECRET SESSION_SECRET CRON_SECRET; do
    grep -q "^$key=" .env.local && sed -i.bak "s|^$key=.*|$key=\"$(openssl rand -base64 32)\"|" .env.local
  done
  grep -q '^ENCRYPTION_KEY=' .env.local && sed -i.bak "s|^ENCRYPTION_KEY=.*|ENCRYPTION_KEY=\"$(openssl rand -hex 32)\"|" .env.local
  rm -f .env.local.bak
  echo "setup-env: created .env.local from .env.example"
fi

if grep -q '^DATABASE_URL=' .env.local; then
  sed -i.bak "s|^DATABASE_URL=.*|DATABASE_URL=\"$url\"|" .env.local && rm -f .env.local.bak
else
  printf 'DATABASE_URL="%s"\n' "$url" >> .env.local
fi
echo "setup-env: DATABASE_URL -> ${url##*/} (local)"

# Any database-looking URL whose host is not local is an error in a local env file.
bad=0
for f in .env .env.local .env.development .env.development.local; do
  [[ -f $f ]] || continue
  while IFS= read -r host; do
    case "$host" in localhost|127.0.0.1|::1|host.docker.internal|"") ;; *)
      echo "setup-env: $f has a database URL pointing at a remote host. Local work must use local services." >&2; bad=1 ;;
    esac
  done < <(grep -E '^[A-Z_]*(DATABASE|POSTGRES|DB)[A-Z_]*=["'"'"']?[a-z+]+://' "$f" \
           | sed -E 's#^[^=]*=["'"'"']?[a-z+]*://##; s#^[^@/]*@##; s#[:/?"'"'"'].*$##')
done
exit $bad
