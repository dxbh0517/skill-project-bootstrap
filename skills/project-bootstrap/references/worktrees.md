# Worktrees for agents

Agent tools create one git worktree per task. Each needs dependencies, hooks,
env and a database of its own, created by one command.

## Setup command per tool

Most agent harnesses let you set a command that runs when a worktree is
created (a "setup script" or "worktree setup" setting in the project config).
Set it to the repo's `setup` task (`mise run setup`, `just setup`,
`make setup`, `pnpm run setup`). Check the harness's current docs for where
the setting lives; do not edit harness config without the user's consent.

Where worktrees typically live (always confirm with `git worktree list`):
a harness data folder in the home directory (for example under `~/.t3`,
`~/.codex` or `~/.cursor`), or a folder inside the repo such as
`.claude/worktrees/` (git-ignore it).

## Things that break in fresh worktrees

| Problem | Cause | Fix |
| --- | --- | --- |
| Hooks do not run | `core.hooksPath` set by an old tool (husky `.husky/_`) is shared by all worktrees | `lefthook install --reset-hooks-path` or `git config --unset core.hooksPath`, once per clone |
| Missing `.env.local` | env files are untracked | `setup` creates it from `.env.example` with local secrets |
| Two worktrees fight over a database | both use the dev database | `ensure-db.sh` gives each its own |
| Port already in use | two dev servers | read `PORT` from env, let `dev` pick a free one, or document `PORT=3001 dev` |
| Huge disk use | full `node_modules`/`.venv`/`target` per worktree | content-addressed stores (pnpm, uv) hard-link; Rust: shared `CARGO_TARGET_DIR` only if builds do not collide |
| ORM client missing | generated code is git-ignored | generate in `postinstall`/`setup` |
| Wrong clone | the harness project points at an old duplicate clone | repoint the harness project before cleaning up (workspace-cleanup) |

## When the worktree goes

Drop its database (`ensure-db.sh --drop`, or `--list` to find orphans), and
remove the worktree with `git worktree remove` (never `--force` on work you
have not inspected).
