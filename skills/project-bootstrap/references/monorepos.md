# Monorepos

- Run the contract at the root; the root task fans out with the workspace
  tool (`pnpm -r`, `turbo run`, `nx run-many`, `cargo test --workspace`,
  `go test ./...` over `go.work`, `uv run --all-packages`).
- Turborepo/Nx: declare `lint`, `typecheck`, `test:unit` as cacheable tasks so
  hooks and CI reuse results. A remote cache shared by laptops, CI and the host
  makes pre-push fast; it is optional and may be paid. Never put secrets in
  task inputs that get hashed into cache keys.
- One database per **app** that owns a schema, not per package. Name them
  `<repo>_<app>`; `ensure-db.sh --name <repo>_<app> apps/<app>` does that.
- Hosts with several projects from one repo (web + API) need an "ignored build
  step" so a change in one app does not rebuild the other (`npx turbo-ignore`,
  `nx-ignore`, or a `git diff --quiet HEAD^ HEAD -- apps/api` check).
- Preview environments of the two apps should talk to each other's preview,
  not the production API; derive the API URL from the branch where the host
  gives stable per-branch URLs.
