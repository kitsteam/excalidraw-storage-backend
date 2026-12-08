ARG NODE_VERSION=24.22.3
ARG ALPINE_VERSION=3.24
ARG PNPM_VERSION=12.25.1

FROM node:${NODE_VERSION}-alpine${ALPINE_VERSION} AS base

ENV APP_PATH=/home/node/app
WORKDIR $APP_PATH

RUN corepack enable \
 && chown node:node $APP_PATH

USER node

ARG PNPM_VERSION
RUN corepack prepare pnpm@${PNPM_VERSION} --activate


FROM base AS builder

COPY --chown=node:node package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile

COPY --chown=node:node . ./
RUN pnpm run build


FROM base AS development


# The production image starts from plain Alpine and receives only what the
# container runs. The official Node.js image also carries npm and yarn, which
# nothing here calls, and scanners report their CVEs for every release.
FROM alpine:${ALPINE_VERSION} AS production

ENV APP_PATH=/home/node/app

# libstdc++ is the C++ runtime the node binary links against. The user and the
# group match the ones of the official Node.js image.
# The upgrade installs the patched zlib, OpenSSL and BusyBox packages, because
# the base image still contains the releases before the security fixes.
RUN apk upgrade --no-cache zlib libssl3 libcrypto3 busybox busybox-binsh ssl_client \
 && apk add --no-cache libstdc++ tini postgresql-client \
 && addgroup -g 1000 node \
 && adduser -u 1000 -G node -s /bin/sh -D node \
 && install -d -o node -g node $APP_PATH

# The binary the build stages ran, so NODE_VERSION sets the version once.
COPY --from=base /usr/local/bin/node /usr/local/bin/node

# The entrypoint runs its scripts through pnpm. Corepack is the pnpm command,
# and it loads the pnpm that the base stage stored in the home directory of the
# user.
COPY --from=base /usr/local/lib/node_modules/corepack/ /usr/local/lib/node_modules/corepack/
COPY --from=base --chown=node:node /home/node/.cache/node/corepack/ /home/node/.cache/node/corepack/
RUN ln -s ../lib/node_modules/corepack/dist/pnpm.js /usr/local/bin/pnpm

USER node

ENV NODE_ENV=production
# pnpm installs missing dependencies before it runs a script. The image
# contains the complete installation, and a container start must not wait for
# the package registry.
ENV pnpm_config_verify_deps_before_run=false
WORKDIR $APP_PATH

COPY --chown=node:node package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile --prod

COPY --from=builder --chown=node:node $APP_PATH/dist ./dist

COPY --chown=node:node --chmod=755 entrypoint.prod.sh ./

ENTRYPOINT ["/sbin/tini", "--"]
CMD ["./entrypoint.prod.sh"]
