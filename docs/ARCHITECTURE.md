# Architecture

What the README used to carry in full. Read this if you need the wire diagram, the directory tree at
directory-granularity, or the design tokens; the README only points here.

## Layers

```mermaid
flowchart LR
    subgraph Clients ["Web & API Clients"]
        Browser["Desktop & Mobile Browsers"]
        APIClient["API Consumers"]
    end

    subgraph Edge ["VPS Edge (Caddy 2)"]
        Caddy["Caddy Host Server\n(TLS • Zstd • Gzip)"]
    end

    subgraph Presentation ["Static Presentation Layer"]
        StaticFiles["/srv/qouver/apps/qouver/web\n(SvelteKit SSG • HTML • CSS • Fonts)"]
    end

    subgraph Services ["Application Runtime (Podman Quadlet)"]
        NimAPI["qouver-api\n(Nim • Qummy • Port 8091)"]
    end

    subgraph Persistence ["Data Layer"]
        Postgres[("qouver-postgres:5432\n(PostgreSQL 18)")]
    end

    Browser -->|HTTPS GET /| Caddy
    Browser -->|API Requests /api/*| Caddy
    APIClient -->|/api/* & /healthz| Caddy

    Caddy -->|Serve Static HTML/Assets| StaticFiles
    Caddy -->|Reverse Proxy :8091| NimAPI
    NimAPI -->|libpq connection| Postgres
```

- Decoupled backend and frontend: presentation and logic are cleanly split across `apps/web` and
  `apps/api`.
- Static-first pre-rendering: every marketing, project showcase, journal and status route pre-renders
  to static HTML at build time with `@sveltejs/adapter-static`. The HTML is complete before any
  script runs; a small SvelteKit bundle then hydrates client-side navigation and the contact form.
- Contract-driven development: the OpenAPI 3.1 specification in `packages/contracts` is the single
  source of truth, and compiles into typed clients for the web app and for consumers.
- Native efficiency: the backend runs on compiled Nim using the evented Qummy server, with a low
  memory footprint and predictable latency.
- WCAG 2.2 AA: continuous automated accessibility verification with Playwright and
  `@axe-core/playwright`.

## Design system

The site reads like facility signage and an equipment register: condensed display type, black and
yellow bands that code state, and rows laid out like a departure board. Reading pages drop to a
quieter sub-system in Public Sans.

| Token | Value | Role |
|---|---|---|
| White | `#FFFFFF` | Page background and panels |
| Ink | `#0A0A0A` | Text, rules, and structural borders |
| Grey | `#E9E9E6` | Quiet panels and archived rows |
| Muted | `#4A4A4A` | Secondary captions and metadata |
| Yellow | `#FFD400` | Status code for the operating state, never decoration |
| Display font | `Anton` | Self-hosted condensed face for headlines |
| Interface font | `Public Sans` | Self-hosted variable sans for body copy |

Type is eight roles with nothing below 14px, and spacing comes off the 4/8/12/16/24/32/48/64/96/128
ladder. Tokens are declared once, in `apps/web/static/styles.css`, and mirrored in `packages/ui`.

## Directory tree

```text
qouver/
├── apps/
│   ├── api/                 # Nim HTTP backend (Qummy + db_postgres)
│   │   ├── src/             # Handlers, configuration, and data access
│   │   └── tests/           # Contract parity and API unit test suites
│   └── web/                 # SvelteKit presentation app (Svelte 5 runes)
│       ├── src/routes/      # Pre-rendered routes (/, /about, /projects, /journal, /contact)
│       ├── static/          # Fonts, styles.css, robots.txt, llms.txt
│       └── tests/           # Playwright e2e & Axe accessibility tests
├── packages/
│   ├── contracts/           # OpenAPI 3.1 specification (qouver-api.yaml)
│   ├── api-client/          # Auto-generated TypeScript client (openapi-fetch)
│   └── ui/                  # Shared Direction C design tokens & constants
├── shared/
│   └── kernel/              # Shared types, models, and domain definitions
├── ops/
│   ├── scripts/             # Deploy, rollback, smoke and contract-check scripts
│   ├── systemd/             # Podman Quadlet units (qouver-api, qouver-web)
│   ├── caddy/               # Caddyfile block for qouver.com
│   ├── env/                 # Production environment template
│   └── webhook/             # VPS GitHub push webhook definitions
├── tools/                   # Validation, contract generation, and audit tools
├── task                     # POSIX single-door task runner
└── qouver.nimble            # Nim package specification and dependencies
```

## Deployment pipeline

1. GitHub push webhook: pushes to `main` deliver an HMAC-SHA256 authenticated event.
2. CI builds and keyless-signs both images in the same run. The host builds nothing by default;
   `BUILD_MODE=host ./ops/scripts/deploy-vps.sh` is the manual escape hatch for the day GitHub or
   the registry is down.
3. `ops/scripts/deploy-vps.sh` pulls `ghcr.io/qouver/qouver-api:sha-<short>` and
   `ghcr.io/qouver/qouver-web:sha-<short>`, checks each image's revision label against the pushed
   commit and its cosign signature, then retags to `:local` / `:prev`. Web assets are extracted from
   the verified web image and swapped atomically into `/srv/qouver/apps/qouver/web`.
4. Health gate and rollback: the script polls `http://127.0.0.1:8093/healthz` for web and
   `http://127.0.0.1:8091/healthz` for the API, each required to report the revision being deployed.
   If unhealthy, the previous image and web assets are restored automatically.
5. Caddy: `/api/*` and `/healthz` are reverse-proxied to internal port `8091`. The static tree is
   served by the `qouver-web` nginx container on `127.0.0.1:8093` (since 2026-11-19); the file_server
   block is the rollback shape, reached by switching Caddy back to `root *` and disabling
   `qouver-web`. The copy of the block in `ops/caddy/Caddyfile.qouver.com` still shows the
   file_server form and does not match the host yet.

A new host needs one credential first: the images are private, so the deploy user needs a GHCR
credential with `read:packages` in `~/.config/containers/auth.json`. The script pulls as that user,
and a pull that fails on auth aborts at once instead of waiting for a missing tag.
