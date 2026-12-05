# Task runners and the contract

Pick by what the repo already has; add the contract to it. Introduce a new
runner only when there is none, or when a polyglot repo needs one front door.

| Repo has | Use | Contract lives in |
| --- | --- | --- |
| `package.json` only | package scripts (`pnpm run`, `npm run`, `yarn`, `bun run`) | `package.json` `scripts` |
| mise already | mise tasks (also pins versions, loads env) | `mise.toml` `[tasks.*]`, calling package scripts |
| `justfile` | just | recipes `setup`, `dev`, `check`, `test-unit` (just recipe names cannot contain `:`) |
| `Makefile` | make | `.PHONY` targets; keep them thin wrappers |
| Python only | `uv run` / `poetry run` via just or make, or `[tool.poe.tasks]` | justfile or pyproject |
| Go / Rust only | make or just wrapping `go test` / `cargo` | Makefile or justfile |
| Taskfile.yml | go-task | `tasks:` |

## Mapping examples

| Contract | JS (pnpm) | Python (uv) | Go | Rust |
| --- | --- | --- | --- | --- |
| setup | `pnpm install && <hooks> && ensure-db && pnpm db:deploy && pnpm db:seed` | `uv sync && <hooks> && ensure-db && uv run alembic upgrade head && uv run python -m app.seed` | `go mod download && <hooks> && ensure-db && migrate up` | `cargo fetch && <hooks> && ensure-db && sqlx migrate run` |
| check | `pnpm lint && pnpm typecheck && pnpm test:unit && pnpm test:int` | `uv run ruff check && uv run mypy . && uv run pytest` | `go vet ./... && golangci-lint run && go test ./...` | `cargo clippy -- -D warnings && cargo test` |
| test:unit | `vitest run` | `pytest -m "not integration"` | `go test -short ./...` | `cargo test --lib` |
| test:int | `vitest run -c vitest.int.config.ts` | `pytest -m integration` | `go test -run Integration ./...` | `cargo test --test '*'` |
| db:check | `prisma migrate diff ... --exit-code` / `drizzle-kit check` | `alembic check` / `manage.py makemigrations --check --dry-run` | atlas `migrate diff` / goose status | `sqlx migrate info` |

## Rules

- Tasks call the project's own tools; they do not hide logic. Anything longer
  than a few lines goes into `scripts/` with `--help`.
- `check` must be runnable offline and must equal what the pre-push hook runs.
- Paths inside tasks are relative to the repo (`{{config_root}}` in mise) and
  never point into one person's home directory.
