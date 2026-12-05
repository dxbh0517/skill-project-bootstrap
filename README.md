# skill-project-bootstrap

Pinned versions, one package manager, a task contract, local services, a database per worktree.

Part of [dxbh-skills](https://github.com/dxbh0517/dxbh-skills). Browse all skills at
[skills.dxbh.dev](https://skills.dxbh.dev).

## What it does

Standardise a repository so any person or coding agent can run it the same way in any clone or worktree - pinned tool versions, one package manager, a fixed task contract (setup, dev, check, test:unit, test:int, test:e2e, db:migrate, db:deploy, db:seed), shared local services in containers, and a private database per git worktree. Detects the language, package manager and task runner (mise, just, make, npm/pnpm/yarn/bun scripts, uv, poetry, cargo, go) and adapts instead of imposing one stack.

Goal: `setup`, `dev` and `check` mean the same thing in every repo, and a brand-new worktree is usable after one command without touching anyone else's data.

## Install

```sh
# 1. skills CLI
npx skills add dxbh0517/skill-project-bootstrap

# 2. hub installer
git clone https://github.com/dxbh0517/dxbh-skills && ./dxbh-skills/install.sh project-bootstrap

# 3./4. manual: clone and symlink into your harness's skills folder
git clone https://github.com/dxbh0517/skill-project-bootstrap
ln -s "$PWD/skill-project-bootstrap/skills/project-bootstrap" ~/.claude/skills/project-bootstrap   # Claude Code
# or ~/.agents/skills/project-bootstrap, ~/.cursor/skills/project-bootstrap, ~/.codex/skills/project-bootstrap
```

## Triggers

Use when the user says "set up this repo", "standardise the scripts", "add mise", "pin node/python versions", "one lockfile", "make worktrees work out of the box", "set the worktree setup command", "local postgres for every project", or "agents keep breaking each other's database".

Not for git hooks and CI (quality-gates), environment and data separation in the cloud (environment-model), or secrets (secrets-hygiene).

Works alongside [quality-gates](https://skills.dxbh.dev/skills/quality-gates), [workspace-cleanup](https://skills.dxbh.dev/skills/workspace-cleanup), [environment-model](https://skills.dxbh.dev/skills/environment-model) if installed; it does not need them.

## Requirements

- `git`
- `sh`
- `bash`
- `docker (optional)`
- Harnesses: Claude Code, Codex, Cursor, T3 Code.

## Privacy

`scripts/detect-stack.sh` prints providers, never credentials. `scripts/ensure-db.sh` talks only to the local Postgres you point it at and refuses hosted hosts; it prints the local connection URL it created.

## Development

```sh
python3 tools/check_skill.py
bash tests/run.sh
```

## License

MIT
