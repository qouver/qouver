# Changelog

All notable changes to Qouver are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html). An entry is written in
the same commit as the change it describes. Releasing cuts this file automatically: `./task
release` moves everything under `[Unreleased]` beneath the new version heading.

History before this file was added is not reconstructed here. The git history is the record for
those commits.

## [Unreleased]

### Changed

- The API builds on Qummy 0.9.1: `qouver.nimble` pins `#0.9.1` instead of `#0.6.1`, which still
  requires Nim 2.2.6, so the Docker builder and the CI pin are unchanged. Three spots had to follow
  the library: `Router.routes` went private in 0.8.0, so the router test reads `routeCount()`; the
  loopback regression test now reads the receive-buffer shifts from `qummy/http_conn.nim` and
  `qummy/ws_conn.nim` instead of the single-file `qummy.nim`, which 0.8.0 reduced to a facade; and
  CORS moved from hand-rolled headers on every handler to `corsMiddleware`.
- The contact form's rate limit is Qummy's token bucket (`qummy/ratelimit`) instead of a hand-rolled
  `Table` + `Lock` with a manual expiry sweep: five submissions per five minutes per IP, refilled
  continuously, bounded by `maxKeys`. The old sweep only ran past 1024 tracked addresses, so the
  table could outgrow it under a spray of unique clients.
- CORS is one router middleware (`corsMiddleware`) with the previous policy: wildcard origin, `GET,
  POST, OPTIONS`, `Content-Type, Authorization`, plus `Access-Control-Max-Age: 600`. The headers now
  land on every response the router writes, `404` and `405` included, where the old `respondJson`
  only covered handler output. An unknown path now answers `404` instead of `405` (`OPTIONS /**`
  used to make every path a known route) and `405` carries an `Allow` header per RFC 9110.
- `/healthz`, the JSON routes, preflight, `405` and the contact rate limit answer as before. The rest
  of the 0.9.x surface (`static_files`, `serveUnix`, cookies, Prometheus metrics, `requestId` and
  `recovery` middleware) stays unused; `clientIp()` was considered for the contact limit and
  rejected, because it reads only `X-Forwarded-For` and this deployment sits behind Cloudflare, so
  the limit would collapse onto edge addresses instead of visitors.
- A root `config.nims` restores the module paths (`shared`, `apps/api/src`) for every `nim`
  invocation rooted in the repository, not just `./task`. Without it, `nim check apps/api/src/db.nim`
  and the editor's nimsuggest could not resolve `kernel/types`, so every file under `apps/api/src`
  showed a wall of cascading "undeclared identifier" errors while `./task` was green. Paths only;
  dependencies stay declared once in `qouver.nimble`.
- The README is a front page again: what the project is, quickstart, the `./task` table, configuration
  and deployment. The architecture diagram, the directory tree and the Direction C token table moved
  to `docs/ARCHITECTURE.md`, which the README links. The stale `deploy/` path, gone since `63ee28f`,
  is corrected to `ops/` in the README and `SECURITY.md`, and the README no longer claims the deploy
  script reads `QOUVER_API_TARGET`.
- The Nim floor is `>= 2.2.6` instead of `>= 2.2.0`, matching Qummy 0.6.1's own requirement, so a
  toolchain below 2.2.6 fails at the declared floor instead of inside Qummy.
- The API builds on Qummy 0.6.1: `qouver.nimble` pins `#0.6.1` instead of `#0.5.1`, and the Docker
  builder moves from `nimlang/nim:2.2.4-alpine` to `2.2.6-alpine-regular` behind the image digest
  Qummy CI builds with, because 0.6.1 requires Nim 2.2.6 or newer. No runtime behaviour change.
- The API runs on Qummy 0.5.1, our fork of Mummy, installed from its published git tag. The vendored
  copy and `config.nims` are gone, so `qouver.nimble` is the only place a dependency is declared, and
  the loopback regression test now fails unless the imported module resolves to the installed package.
  No runtime behaviour change.
- Site and API copy now match the repositories: Majadu is a Nim 2.4 API on Mummy, not Go;
  its rating model is rolling points, not Glicko; SDS edits in place with an activity log;
  and archived Skyward and M-DEF sit at the bottom of the register.
- `/api/systems/status` no longer lists Skyward (archived, host does not resolve) and reports
  latency as 0 (unmeasured) instead of inventing milliseconds.
- About page credits Fredi, and the README describes the shipped Direction C design system.
- The e2e and a11y suite runs in Chromium, Firefox and WebKit: `apps/web/playwright.config.ts`
  declares the three projects and CI installs all three browsers.

## [0.1.0] - 2026-11-20

### Changed

- CI/CD v2.0: one local gate (`./task gate`, `./task gate-full`), one release mechanism
  (`./task release`, no push without `--push`), the golden contract job renamed to `preflight`
  and required by every expensive job, and a `VERSION` file that release owns.
- The vendored `ops/scripts/contract-check.sh` is refreshed to the single shared blob.
