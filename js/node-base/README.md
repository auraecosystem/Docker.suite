# dotstatsuite Node base image

Shared Docker base image (`siscc/dotstatsuite-node-base`) for the dotstatsuite JS
components (data-explorer, data-lifecycle-manager, sfs, share, url-shortener, …).

## Why

The JS components' Dockerfiles were near-identical. Everything that is common and
not repo-specific now lives here, so the recurring maintenance — bumping Node,
patching the base OS, changing a shared runtime setting — happens in **one place**
instead of being copy-pasted (and drifting) across every repo.

## What it contains

- `node:24-alpine` (pinned Node runtime)
- Corepack enabled (Yarn 4, version resolved from each repo's `packageManager`)
- Shared runtime env: `NODE_ENV=production`, `TZ=UTC`
- Standard `WORKDIR /opt` and `EXPOSE 80`

Anything repo-specific stays in each component's own Dockerfile: source COPY,
prod-only dependency install, app-specific env (e.g. `DEBUG`), per-build
`GIT_HASH`/`GIT_TAG`, and `CMD`.

## Consuming it

```dockerfile
FROM siscc/dotstatsuite-node-base:latest

COPY src /opt/src
# ... COPY build artifacts + manifests ...
RUN YARN_ENABLE_IMMUTABLE_INSTALLS=true yarn workspaces focus --production
CMD ["node", "src/server"]
```

## Publishing

The `build-node-base` job in the repo's `.gitlab-ci.yml` builds and pushes this
image. It runs **only when `js/node-base/Dockerfile` changes** on `develop` or
`master`, since this repo also holds unrelated docker-compose / demo assets. It
publishes the `latest`, short-SHA and branch tags, following the same convention
as the component repos.

> Note: the pilot consumers pin `FROM …:latest`. Pinning to a version tag (e.g. the
> Node major) for reproducibility is a possible follow-up.
