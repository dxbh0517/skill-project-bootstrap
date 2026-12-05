# Shared local services

One compose project serves every repo on the machine. Each repo gets its own
database inside the shared Postgres (and each worktree its own copy), instead
of one Postgres container per repo.

## Services and emulators

| Need | Local service | App config |
| --- | --- | --- |
| Postgres | `postgres:<major>-alpine` | `postgres://dev:dev@127.0.0.1:<port>/<db>` |
| MySQL | `mysql:8` or `mariadb` | per-repo database |
| Redis protocol | `redis:7-alpine` or `valkey` | `redis://127.0.0.1:<port>` |
| Upstash REST clients | `hiett/serverless-redis-http` in front of the Redis above | `UPSTASH_REDIS_REST_URL=http://127.0.0.1:8079`, token = the emulator's token |
| Email | Mailpit | SMTP `127.0.0.1:1025`, UI `:8025` |
| S3 | an S3-compatible server (MinIO or a maintained rebuild, Garage, LocalStack S3) | endpoint `http://127.0.0.1:9000`, path-style |
| Queues | local dev servers (QStash CLI dev, Inngest dev, LocalStack SQS) | per tool |
| Payments | provider CLI webhook forwarding (for example `stripe listen`) | test-mode keys |
| Neon serverless driver | a local HTTP/WebSocket proxy for Postgres, or switch the driver locally | only if the app uses the HTTP driver |

## Rules

- Bind to `127.0.0.1`, never `0.0.0.0`; use dev-only credentials.
- Give the compose project a fixed name (`name: devservices`) and keep it apart
  from other stacks on the machine (AI models, monitoring). Never `down` a
  compose project you did not create without asking.
- Before choosing host ports, list what already listens. Move the dev stack's
  ports instead of stopping the user's services.
- Health checks on every service so `docker compose up -d --wait` returns when ready.
- Container images move: some upstream images stop being published or need
  auth. Pin a tag that pulls today and note the reason in a comment.
- Postgres 18+ images keep data under `/var/lib/postgresql/<major>/...`; mount
  the volume at `/var/lib/postgresql`, not `/var/lib/postgresql/data`.

## Prisma and other shadow-database tools

`prisma migrate dev` and `prisma migrate diff --from-migrations` need a
**shadow database** that Prisma wipes on each run. Point `SHADOW_DATABASE_URL`
at a throwaway `<db>_shadow` on the local server, never at a database with data
and never at a hosted one.
