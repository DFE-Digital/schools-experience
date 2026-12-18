# syntax=docker/dockerfile:1

# Multi-stage build, modelled on DFE-Digital/rails-template:
#   node       - official Node image, only used to copy a pinned Node into build stages
#   base       - shared runtime configuration
#   build-base - base plus Node, yarn and compilers (never shipped)
#   builder    - production gems and compiled assets (never shipped)
#   production - final image: no Node, no compilers, no test/dev gems (default target)
#   ci         - production-like image plus test tooling (chromium, dev/test gems), used by CI

# Keep NODE_VERSION in sync with .tool-versions and package.json (engines)
ARG NODE_VERSION=24.13.0
ARG RUBY_VERSION=4.0.10

FROM docker.io/library/node:${NODE_VERSION}-alpine3.23 AS node

FROM docker.io/library/ruby:${RUBY_VERSION}-alpine3.23 AS base

ENV RAILS_ENV=production \
    NODE_ENV=production \
    RAILS_SERVE_STATIC_FILES=true \
    RAILS_LOG_TO_STDOUT=true \
    RACK_TIMEOUT_SERVICE_TIMEOUT=60 \
    BUNDLE_BUILD__SASSC=--disable-march-tune-native

WORKDIR /app

# zlib is a transitive dependency (Ruby's zlib ext + libxml2), so it can't be removed, only
# patched. Alpine 3.23 ships zlib 1.3.2-r0, still vulnerable to CVE-2026-85091 (High),
# so pin the patched build: https://security.snyk.io/vuln/SNYK-ALPINE323-ZLIB-20541565
# Upgrade BusyBox and its companion packages to the patched build:
# https://security.snyk.io/vuln/SNYK-ALPINE323-BUSYBOX-24543459
# hadolint ignore=DL3018
RUN apk add -U --no-cache "zlib>=1.3.2-r1" "libexpat>=2.10.0-r0" \
    "busybox>=1.37.0-r34" "busybox-binsh>=1.37.0-r34" "ssl_client>=1.37.0-r34" \
    bash tzdata libxml2 gcompat postgresql-libs yaml

FROM base AS build-base

# Pinned Node from the official image. Only used to build assets; never copied to production.
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
# hadolint ignore=DL3018
RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && apk add --no-cache libstdc++ build-base git libxml2-dev libffi-dev yaml-dev postgresql-dev

COPY package.json yarn.lock .yarnrc.yml ./
RUN npm install -g corepack@0.35.0 \
    && corepack enable \
    && yarn install --immutable \
    && yarn cache clean

COPY .ruby-version Gemfile Gemfile.lock ./

FROM build-base AS builder

# hadolint ignore=SC2046
RUN BUNDLER_VERSION="$(awk '/^BUNDLED WITH$/ { getline; gsub(/^[[:space:]]+|[[:space:]]+$/, ""); print; exit }' Gemfile.lock)" && \
    test -n "$BUNDLER_VERSION" && \
    gem install bundler --version="$BUNDLER_VERSION" && \
    bundle config set --local without 'development test' && \
    bundle install --jobs=$(nproc --all) && \
    rm -rf /root/.bundle/cache /usr/local/bundle/cache

COPY . .
RUN bundle exec rake assets:precompile SECRET_KEY_BASE=stubbed \
    && rm -rf node_modules .yarn /root/.yarn /root/.cache tmp/* log/*

# CI image: everything production has, plus test tooling and the full bundle.
FROM build-base AS ci

# dbus-libs (pulled in by chromium) is pinned to the patched build:
# https://security.snyk.io/vuln/SNYK-ALPINE323-DBUS-24222324
# hadolint ignore=DL3018
RUN apk add --no-cache "dbus-libs>=1.16.6-r0" chromium chromium-chromedriver

RUN addgroup -S appgroup -g 20001 && adduser -S appuser -G appgroup -u 10001

# hadolint ignore=SC2046
RUN BUNDLER_VERSION="$(awk '/^BUNDLED WITH$/ { getline; gsub(/^[[:space:]]+|[[:space:]]+$/, ""); print; exit }' Gemfile.lock)" && \
    test -n "$BUNDLER_VERSION" && \
    gem install bundler --version="$BUNDLER_VERSION" && \
    bundle install --jobs=$(nproc --all) && \
    rm -rf /root/.bundle/cache /usr/local/bundle/cache

COPY script/docker-entrypoint.sh .
RUN chmod +x /app/docker-entrypoint.sh

COPY . .
RUN bundle exec rake assets:precompile SECRET_KEY_BASE=stubbed

ARG COMMIT_SHA
ENV SHA=${COMMIT_SHA}
RUN echo "sha-${SHA}" > /etc/school-experience-sha

RUN mkdir -p /app/tmp /app/out /app/log /app/coverage /tmp/prometheus/ && \
    chown -R appuser:appgroup /app/tmp /app/out /app/log /app/coverage /tmp /tmp/prometheus/ && \
    chmod -R u+rwX /app/tmp /app/out /app/log /app/coverage /tmp /tmp/prometheus/

USER 10001

EXPOSE 3000
ENTRYPOINT [ "/app/docker-entrypoint.sh"]
CMD ["-m", "--frontend" ]

# Final stage, so a plain `docker build` produces the production image
FROM base AS production

RUN addgroup -S appgroup -g 20001 && adduser -S appuser -G appgroup -u 10001

COPY --from=builder /usr/local/bundle /usr/local/bundle
COPY --from=builder /app /app

COPY script/docker-entrypoint.sh .
RUN chmod +x /app/docker-entrypoint.sh

ARG COMMIT_SHA
ENV SHA=${COMMIT_SHA}
RUN echo "sha-${SHA}" > /etc/school-experience-sha

RUN mkdir -p /app/tmp /app/out /app/log /app/coverage /tmp/prometheus/ && \
    chown -R appuser:appgroup /app/tmp /app/out /app/log /app/coverage /tmp /tmp/prometheus/ && \
    chmod -R u+rwX /app/tmp /app/out /app/log /app/coverage /tmp /tmp/prometheus/

USER 10001

EXPOSE 3000
ENTRYPOINT [ "/app/docker-entrypoint.sh"]
CMD ["-m", "--frontend" ]
