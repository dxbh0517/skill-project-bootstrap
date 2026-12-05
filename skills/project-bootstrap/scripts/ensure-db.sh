#!/usr/bin/env bash
# ensure-db.sh: give this checkout (or this git worktree) its own database on a
# LOCAL Postgres, and print its connection URL on stdout. Idempotent.
#
# Usage:
#   ensure-db.sh [--name NAME] [--drop] [--list] [project-dir]
#
#   (default)  create the database if missing, print postgres://.../<db>
#   --drop     drop this checkout's database (asks for confirmation unless --yes)
#   --list     list this repo's worktree databases (<base>_wt_<id>) and mark
#              the ones whose worktree no longer exists
#   --name     base name instead of the main checkout's folder name
#   --yes      skip the --drop confirmation (for scripts)
#
# Naming: main checkout -> <base>; linked worktree -> <base>_wt_<8-char hash of
# its path>. A worktree database is cloned from <base> (CREATE DATABASE ...
# TEMPLATE) when <base> exists and has no open connections; otherwise it is
# created empty and your migrations/seed fill it.
#
# Connection (libpq-style, all optional):
#   DEV_PG_HOST (127.0.0.1)  DEV_PG_PORT (5432)  DEV_PG_USER (postgres)
#   DEV_PG_PASSWORD (postgres)  DEV_PG_CONTAINER (unset)
# With DEV_PG_CONTAINER set, psql runs inside that Docker container, so no
# local psql is needed. Otherwise a local `psql` is used.
#
# Safety: refuses any host that is not local (localhost, 127.0.0.1, ::1, or a
# Docker container). This script must never create or drop databases on a
# shared or hosted server.
set -euo pipefail

name="" drop=0 list=0 yes=0 dir="."
while [[ $# -gt 0 ]]; do
  case "$1" in
    --name) name="$2"; shift 2 ;;
    --drop) drop=1; shift ;;
    --list) list=1; shift ;;
    --yes) yes=1; shift ;;
    -h|--help) sed -n '2,29p' "$0"; exit 0 ;;
    -*) echo "ensure-db: unknown option $1" >&2; exit 2 ;;
    *) dir="$1"; shift ;;
  esac
done

host="${DEV_PG_HOST:-127.0.0.1}"
port="${DEV_PG_PORT:-5432}"
user="${DEV_PG_USER:-postgres}"
pass="${DEV_PG_PASSWORD:-postgres}"
container="${DEV_PG_CONTAINER:-}"
log() { printf 'ensure-db: %s\n' "$*" >&2; }

case "$host" in
  localhost|127.0.0.1|::1|"[::1]") ;;
  *) log "refusing non-local host '$host'. This tool only manages local development databases."; exit 1 ;;
esac

sanitize() { # accents -> ASCII, lowercase, non-alphanumerics -> _, no leading digit, max 40 chars
  local s
  s="$(printf '%s' "$1" | { iconv -f UTF-8 -t ASCII//TRANSLIT 2>/dev/null || cat; } \
       | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C sed -E 's/[^a-z0-9]+/_/g; s/^_+//; s/_+$//')"
  [[ $s =~ ^[0-9] ]] && s="db_$s"
  printf '%s' "${s:-db}" | cut -c1-40
}
hash8() { if command -v sha1sum >/dev/null; then printf '%s' "$1" | sha1sum | cut -c1-8; else printf '%s' "$1" | shasum | cut -c1-8; fi; }

dir="$(cd "$dir" && pwd -P)"
main_dir="$dir" wt_id=""
if git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  top="$(git -C "$dir" rev-parse --show-toplevel)"
  gd="$(git -C "$top" rev-parse --path-format=absolute --git-dir)"
  cd_="$(git -C "$top" rev-parse --path-format=absolute --git-common-dir)"
  main_dir="$top"
  if [[ $gd != "$cd_" ]]; then main_dir="$(dirname "$cd_")"; wt_id="$(hash8 "$top")"; fi
fi
base="$(sanitize "${name:-$(basename "$main_dir")}")"
db="$base"; [[ -n $wt_id ]] && db="${base}_wt_${wt_id}"

psql_q() {
  if [[ -n $container ]]; then
    docker exec -i -e PGPASSWORD="$pass" "$container" psql -U "$user" -d postgres -v ON_ERROR_STOP=1 -qtAX "$@"
  else
    PGPASSWORD="$pass" psql -h "$host" -p "$port" -U "$user" -d postgres -v ON_ERROR_STOP=1 -qtAX "$@"
  fi
}
if [[ -n $container ]]; then
  docker inspect -f '{{.State.Running}}' "$container" 2>/dev/null | grep -q true \
    || { log "container $container is not running; start your local services first"; exit 1; }
else
  command -v psql >/dev/null || { log "psql not found; install it or set DEV_PG_CONTAINER"; exit 1; }
fi
psql_q -c 'select 1' >/dev/null || { log "cannot reach Postgres at $host:$port as $user"; exit 1; }
exists() { [[ "$(psql_q -c "select 1 from pg_database where datname = '$1'")" == 1 ]]; }

if [[ $list -eq 1 ]]; then
  # Worktree databases of this repo, marked by whether their worktree still exists.
  declare -A live=()
  if [[ -n ${cd_:-} ]]; then
    while IFS= read -r l; do live["${base}_wt_$(hash8 "${l#worktree }")"]=1; done \
      < <(git --git-dir="$cd_" worktree list --porcelain | grep '^worktree ')
  fi
  psql_q -c "select datname from pg_database where datname like '${base}\_wt\_%' order by 1" |
    while IFS= read -r d; do
      if [[ -n ${live[$d]:-} ]]; then printf '%s\tin use\n' "$d"; else printf '%s\tno worktree (drop with: dropdb %s)\n' "$d" "$d"; fi
    done
  exit 0
fi

if [[ $drop -eq 1 ]]; then
  exists "$db" || { log "database $db does not exist"; exit 0; }
  if [[ $yes -ne 1 ]]; then
    read -r -p "Drop local database $db on $host:$port? Type the name to confirm: " ans
    [[ $ans == "$db" ]] || { log "not confirmed; nothing dropped"; exit 1; }
  fi
  psql_q -c "drop database \"$db\"" >/dev/null && log "dropped $db"
  exit 0
fi

if exists "$db"; then
  log "database $db already exists"
elif [[ -n $wt_id ]] && exists "$base"; then
  if psql_q -c "create database \"$db\" template \"$base\"" >/dev/null 2>&1; then
    log "created $db as a copy of $base"
  else
    log "could not copy $base (open connections?); creating empty $db"
    psql_q -c "create database \"$db\"" >/dev/null
  fi
else
  psql_q -c "create database \"$db\"" >/dev/null
  log "created empty database $db"
fi
printf 'postgres://%s:%s@%s:%s/%s\n' "$user" "$pass" "$host" "$port" "$db"
