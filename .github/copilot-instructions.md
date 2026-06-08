# Copilot Quick Instructions

## Scope

- Concise Copilot instructions for the .Stat Suite Docker Compose stack.
- Canonical guidance is in `CLAUDE.md`, the shared `ai/stat-suite-common.md`, and
  `README.md` / `Architecture.md`.

## Essentials

- Builds no application source (neither the .NET backend services nor the JS
  frontend apps) — work here is Docker Compose YAML, `.env`, configuration, and
  shell scripts. It spins up a full .Stat Suite environment from release-tagged
  images.
- Entry point is `demo/start.sh` (with `demo/docker-compose-demo-*.yml`); tear
  down with `demo/stop.sh`.

## Validate

- Bring the stack up from `demo/` with `./start.sh` (or
  `DATABASE_TYPE=SqlServer ./start.sh`) and verify the services start; tear down
  with `./stop.sh`.
