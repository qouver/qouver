# Qouver

Umbrella home for systems and ideas: the official monorepo for [qouver.com](https://qouver.com).

A pre-rendered SvelteKit site backed by a Nim HTTP API on
[Qummy](https://github.com/qouver/qummy): the marketing site, the project showcase, the journal and
the status pages, and the API they read from. Presentation and logic stay split across `apps/web`
(complete static HTML before any script runs) and `apps/api` (compiled Nim, low memory, predictable
latency), with the OpenAPI 3.1 file in `packages/contracts` as the source of truth for the API.

It is not a CMS. Content lives in the repository as Markdown and JSON and a release publishes it;
there is no admin surface and no runtime editing.

| Part | Language | Version |
|---|---|---|
| API | Nim + Qummy | `qouver.nimble` requires `nim >= 2.2.6 & < 2.5.0`; CI pins 2.4.2 |
| Web | SvelteKit, Svelte 5 runes, TypeScript | see `apps/web/package.json` |
| Database | PostgreSQL | 18 |

`qouver.nimble` declares version `0.1.0`. qouver.com runs from `main`: a push deploys it, and the
repository carries no tags.

## Quickstart

Nim inside the `qouver.nimble` range, Node with pnpm, and libpq (or Homebrew libpq on macOS).

```sh
nimble install -y -d
pnpm install --frozen-lockfile
./task build
```

Every developer and CI command goes through `./task`:

| Command | What it does |
|---|---|
| `./task check` | format, static analysis, and OpenAPI contract sync |
| `./task test` | unit and contract tests (Nim backend, TypeScript packages) |
| `./task e2e` | Playwright and axe-core WCAG 2.2 AA suite |
| `./task build` | Nim release binary and pre-rendered site |
| `./task ci-fast` | check + test + build, no browsers (the CI `verify` job) |
| `./task ci` | the full gate before a pull request |
| `./task release` | bump, run the gate, commit, annotated tag; pushes only with `--push` |

CI runs `./task e2e` as its own job, so a slow browser install cannot cancel the Nim half of the gate.

## Configuration

The API reads `QOUVER_DATABASE_URL`, `QOUVER_HOST`, `QOUVER_PORT` and `QOUVER_ENV`
(`apps/api/src/config.nim`). The deploy script reads `QOUVER_APP_DIR`, `QOUVER_HEALTH_URL`,
`QOUVER_WEB_HEALTH_URL`, `QOUVER_IMAGE_WAIT_ATTEMPTS` and `BUILD_MODE`; the web build reads
`QOUVER_API_TARGET` (`apps/web/vite.config.ts`). Template: `ops/env/qouver-prod.env.example`. No real
value is committed.

## Deployment

A push to `main` delivers a signed webhook; CI builds and keyless-signs both images; then
`ops/scripts/deploy-vps.sh` pulls them, checks the revision label and the cosign signature, rotates
`:local` / `:prev`, and gates on `/healthz` before it reports success, restoring the previous image
and web assets if the gate fails. The script, the Quadlet units, the Caddy block and the environment
template live in `ops/`, and that is the production contract.

## More

Architecture, the design tokens behind the site's look, and the full directory tree:
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md). Vulnerability reporting: [`SECURITY.md`](SECURITY.md),
never a public issue. Build steps and what a change must pass: [`CONTRIBUTING.md`](CONTRIBUTING.md).
[`LICENSE`](LICENSE) covers the code only; the Qouver name, brand and site content are carved out.
