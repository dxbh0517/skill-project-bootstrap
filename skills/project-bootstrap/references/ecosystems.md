# Versions and package managers per ecosystem

| Ecosystem | Pin runtime with | One package manager | Lockfile | Notes |
| --- | --- | --- | --- | --- |
| Node/TS | `mise.toml` `[tools] node`, or `.nvmrc` + `engines` | `packageManager` field + Corepack, or mise | one of pnpm-lock / package-lock / yarn.lock / bun.lock | match the host's Node major; delete extra lockfiles after `pnpm import` or equivalent |
| Python | `.python-version` or mise | uv (fast, lockfile), or poetry | `uv.lock` / `poetry.lock` | `requirements.txt` alone is not a lock; `uv pip compile` or migrate to `uv` |
| Go | `go.mod` `go` + `toolchain` lines | go modules | `go.sum` | `GOTOOLCHAIN=auto` fetches the pinned toolchain |
| Rust | `rust-toolchain.toml` | cargo | `Cargo.lock` (commit it for apps) | |
| Ruby | `.ruby-version` or mise | bundler | `Gemfile.lock` | |
| PHP | mise / asdf | composer | `composer.lock` | |
| Dart/Flutter | `.fvmrc` (fvm) or mise | pub | `pubspec.lock` | |
| Java/Kotlin | mise (java), Gradle toolchains | Gradle wrapper | `gradle.lockfile` if enabled | commit `gradlew` |
| .NET | `global.json` | dotnet | `packages.lock.json` with `RestorePackagesWithLockFile` | |

## Switching package manager safely (JS example)

1. Record before: test count, `typecheck` result, build result.
2. `pnpm import` (reads the old lockfile), `pnpm install`, delete the old lockfile.
3. Set `packageManager` and, for pnpm 10+, `onlyBuiltDependencies` for packages
   that need install scripts (ORM engines, esbuild, native modules).
4. Check the host: most hosts pick the manager from the lockfile; remove any
   hard-coded `npm install` in host config.
5. Record after; numbers must match. Commit as its own change.

## Mobile

- iOS builds need macOS; on Linux keep iOS builds in a hosted macOS CI
  (Xcode Cloud, Codemagic, EAS, GitHub macOS runners, which cost more minutes).
- Pin Xcode / Android SDK / JDK versions in the build config, not on a laptop.
- `setup` for mobile: install deps, generate native projects if the framework
  does (Expo prebuild), and select the debug environment's API URL.
