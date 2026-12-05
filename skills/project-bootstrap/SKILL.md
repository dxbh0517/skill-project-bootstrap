---
name: project-bootstrap
description: Standardise a repository so any person or coding agent can run it the same way in any clone or worktree - pinned tool versions, one package manager, a fixed task contract (setup, dev, check, test:unit, test:int, test:e2e, db:migrate, db:deploy, db:seed), shared local services in containers, and a private database per git worktree. Detects the language, package manager and task runner (mise, just, make, npm/pnpm/yarn/bun scripts, uv, poetry, cargo, go) and adapts instead of imposing one stack. Use when the user says "set up this repo", "standardise the scripts", "add mise", "pin node/python versions", "one lockfile", "make worktrees work out of the box", "set the worktree setup command", "local postgres for every project", or "agents keep breaking each other's database". Not for git hooks and CI (quality-gates), environment and data separation in the cloud (environment-model), or secrets (secrets-hygiene).
---

# Project bootstrap

Goal: `setup`, `dev` and `check` mean the same thing in every repo, and a
brand-new worktree is usable after one command without touching anyone
else's data.

## Workflow

### 1. Detect

```bash
sh <this skill>/scripts/detect-stack.sh [project-dir]
```

Note the package managers (and the "N JavaScript lockfiles" warning), version
pins, task runners, monorepo tool, ORM, and env files. Then read only what
applies:

- Task runner choice and contract mapping: [references/task-runners.md](references/task-runners.md)
- Version pinning and package managers per language (JS, Python, Go, Rust, Ruby, PHP, Dart, mobile): [references/ecosystems.md](references/ecosystems.md)
- Shared local services (Postgres, Redis, mail, S3, emulators): [references/local-services.md](references/local-services.md)
- Worktrees for agents (setup command, hooks, ports, databases): [references/worktrees.md](references/worktrees.md)
- Monorepos: [references/monorepos.md](references/monorepos.md)

### 2. Agree the contract

Every repo exposes these names through its task runner. Missing ones are
added as honest stubs (`echo "no integration tests yet"`), not deleted,
so hooks and CI can call them everywhere.

| Task | Does | Never |
| --- | --- | --- |
| `setup` | install deps, install git hooks, create this checkout's local database, write `.env.local` from `.env.example`, migrate, seed | touch a remote database |
| `dev` | run the app against local services | need production credentials |
| `check` | lint + typecheck + unit + integration (same as pre-push) | hit the network |
| `test:unit` | pure tests, no DB, no network | — |
| `test:int` | tests against a throwaway local database | use the dev database |
| `test:e2e` | browser/API tests against `BASE_URL` | default to production |
| `db:migrate` | create a new migration (dev only) | run outside local |
| `db:deploy` | apply migrations | run from a laptop against a remote host |
| `db:seed`, `db:reset` | fake data; drop + recreate + seed | run against a remote host |
| `db:check` | fail if schema and migrations disagree | — |

Show the user the mapping for their stack (for example `pnpm test:unit` →
`vitest run`, or `just test-unit` → `uv run pytest -m "not integration"`)
before editing.

### 3. Pin versions and pick one package manager

- Pin the runtime the **host** runs, not whatever is installed globally.
- One lockfile per ecosystem. Before switching package manager, record the
  test count and build result; after switching, they must match. Import the
  old lockfile where the tool supports it (`pnpm import`, `uv` from
  `requirements.txt`), so versions do not jump.
- Lifecycle scripts: newer package managers block dependency install scripts
  by default (pnpm 10 `onlyBuiltDependencies`); list the ones the repo needs.
- If the ORM generates a client, run generation in `postinstall` or `setup`
  so a bare install in CI or a fresh worktree can typecheck.

### 4. Local services

Use one shared compose project for all repos (Postgres, Redis, mail catcher,
S3-compatible storage), bound to `127.0.0.1`, with health checks, in its own
compose project name so stopping it never touches unrelated stacks. Template:
[assets/compose.dev.yaml](assets/compose.dev.yaml). Check for port clashes
first (`ss -ltn` / `lsof -iTCP -sTCP:LISTEN`); move the dev stack's host
ports rather than stopping something the user runs.

### 5. A database per checkout and per worktree

```bash
DEV_PG_CONTAINER=<postgres container> DEV_PG_PORT=<host port> \
  bash <this skill>/scripts/ensure-db.sh .        # prints postgres://.../<name> or <name>_wt_<hash>
bash <this skill>/scripts/ensure-db.sh --list .   # worktree databases, marks orphans
bash <this skill>/scripts/ensure-db.sh --drop .   # asks you to type the name
```

It refuses non-local hosts. A worktree's database is cloned from the main
checkout's database when that one is idle, else created empty and filled by
migrations and seed. Copy the script into the repo (`scripts/ensure-db.sh`)
or into a shared tools folder; do not reference this skill's path from
project files.

`setup` then writes the URL into `.env.local` (creating it from
`.env.example`, generating local-only secrets; starter: [assets/env.example](assets/env.example)) and **fails if any env file
still names a remote database**. Template: [assets/setup-env.sh](assets/setup-env.sh).

### 6. Wire the task runner

Templates: [assets/mise.toml](assets/mise.toml), [assets/justfile](assets/justfile),
[assets/Makefile](assets/Makefile). Keep the existing runner if the repo has
one; add the contract to it rather than introducing a second runner.

Known traps (from real migrations):
- mise's `[env] _.file = ".env.local"` loads values **over** variables given
  on the command line inside tasks, so `DATABASE_URL=x mise run test` can
  silently use `.env.local`. Set per-task overrides inside the task, or call
  `mise exec --` with explicit env, and document it.
- Tools that auto-load env files when you `cd` (mise, direnv) put every value
  in `.env.local` into every agent command run there. One more reason local
  env files must never contain production credentials.
- Steps that write `.env.local` and steps that read it should run as separate
  processes (`mise exec -- pnpm db:deploy`) so the new values are seen.

### 7. Verify from zero

In a fresh worktree (or a scratch clone), run only `setup`, then `check`,
then `dev` and load one page or endpoint. All must work with no manual step
and no network access to production. Record what you ran and the result.
Then set that `setup` command as the worktree setup hook in the user's agent
tool (see [references/worktrees.md](references/worktrees.md)).

## Safety

- Never delete lockfiles, env files or databases without showing the user
  what and why, and never drop a non-local database.
- Do not overwrite an existing `.env.local`; merge missing keys and leave
  existing values (print key names only).
- Commit nothing unless asked.

## Hand-offs

Hooks and CI: **quality-gates**. Cloud environments and preview data:
**environment-model**. Env validation and guards: **secrets-hygiene**.
Removing old worktrees and their databases: **workspace-cleanup**.
