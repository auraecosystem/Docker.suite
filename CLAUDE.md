# DotStat Suite Docker Compose — Project Instructions

<!-- Shared .Stat Suite guidance. This repo orchestrates the whole suite (both the
     .NET backend services and the JS frontend apps) from release images and builds
     no application source, so the stack-specific files (e.g. the .NET one) are
     intentionally not imported. Assumes sibling clone layout; a missing file is
     skipped. -->
@../dotstatsuite-quality-assurance/ai/stat-suite-common.md

## Repository Overview

- Docker Compose sample stack to spin up a whole .Stat Suite environment
  (backend services, NSI web service, gateway, auth/Keycloak, databases, and the
  web UI) for development, tests, pilots, and demos. It runs **release-tagged
  container images**, not local source.
- This builds **no application source** (neither the .NET backend services nor
  the JS frontend apps) — work here is Docker Compose YAML, `.env`, configuration,
  and shell scripts.
- `README.md` and `Architecture.md` are the detailed references (quick start,
  customization, architecture).

## Project Layout

- `demo/` — the runnable stack:
  - `start.sh` / `stop.sh` (and `start-sqlserver.sh` / `stop-sqlserver.sh`) — bring
    the environment up/down.
  - `docker-compose-demo-dotnet.yml`, `docker-compose-demo-keycloak.yml`,
    `docker-compose-demo-js.yml` — the compose files.
  - `.env` — environment variables (image tags, ports, etc.).
  - `config/`, `kong-config/`, `nginx/`, `proxy/`, `realm/`, `tenants.json` —
    service configuration.
- `Architecture.md`, `images/`, `js/` — docs and assets.

## Usage

- From `demo/`: `./start.sh` brings the stack up (default back-end), and
  `DATABASE_TYPE=SqlServer ./start.sh` selects SQL Server. `./stop.sh` tears it
  down. See `README.md` "Quick start" for prerequisites and details.
- Intended for one-time demo/dev environments; for a new .Stat Suite version,
  prefer a fresh install with the latest release-tagged images.
