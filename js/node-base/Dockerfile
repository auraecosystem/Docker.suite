# Shared Node base image for the dotstatsuite JS components.
#
# Holds only what is common and NOT repo-specific: the pinned Node runtime,
# Corepack (Yarn 4), the shared runtime env and the standard workdir/port.
# Bump Node or change a shared setting HERE and every downstream image picks it
# up on its next build, instead of editing each component's Dockerfile.
#
# Downstream usage:
#   FROM siscc/dotstatsuite-node-base:latest
#   COPY src /opt/src
#   ... COPY build artifacts + manifests, install prod deps ...
#   CMD ["node", "src/server"]
FROM node:24-alpine

ENV NODE_ENV=production
ENV TZ=UTC

# Standard working directory for every dotstatsuite JS service.
WORKDIR /opt

# Activate the Yarn version pinned via each repo's `packageManager` field.
RUN corepack enable

EXPOSE 80
