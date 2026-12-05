# Multi-target Dockerfile for a Jekyll site.
#
#   base  - Ruby, build tools, Bundler, and installed gems (shared by dev and build)
#   dev   - live-reload development server (build with --target dev)
#   build - generates the static site with JEKYLL_ENV=production
#   prod  - nginx serving the generated site (last stage, so it is the default)
#
# Adapt the Ruby version, Bundler version, and system packages to your site.

# ---- base: toolchain and gems ----
FROM ruby:3.4.10-slim-bookworm AS base

ARG DEBIAN_FRONTEND=noninteractive
# Use the version recorded under "BUNDLED WITH" in Gemfile.lock.
ARG BUNDLER_VERSION=4.0.3

# build-essential compiles native gems; git is needed for gems sourced from git.
# Add site-specific packages only if your Gemfile needs them, for example:
#   jekyll-imagemagick: imagemagick libmagickwand-dev pkg-config
#   jekyll-terser or other ExecJS users: nodejs
# The official Ruby image already sets LANG=C.UTF-8, which Jekyll needs, so no
# locale setup is required.
RUN apt-get update \
    && apt-get install -y --no-install-recommends build-essential git \
    && rm -rf /var/lib/apt/lists/*

# Fail the install if Gemfile and Gemfile.lock disagree.
ENV BUNDLE_FROZEN=true

RUN gem install bundler -v "${BUNDLER_VERSION}" --no-document

WORKDIR /usr/src/app

# Copy dependency manifests first to improve build cache reuse.
COPY Gemfile Gemfile.lock ./
RUN --mount=type=cache,target=/usr/local/bundle/cache \
    bundle install --jobs 4 --retry 3

# ---- dev: live-reload development server ----
FROM base AS dev

# Match these to your host user so files written to bind mounts are yours.
ARG APP_UID=1000
ARG APP_GID=1000

# inotify-tools lets the entrypoint restart Jekyll when the config file changes.
RUN apt-get update \
    && apt-get install -y --no-install-recommends inotify-tools \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd --gid "${APP_GID}" jekyll \
    && useradd --uid "${APP_UID}" --gid jekyll \
        --home-dir /usr/src/app --no-create-home \
        --shell /usr/sbin/nologin jekyll

COPY --chown=jekyll:jekyll . .

# Jekyll writes .jekyll-metadata into the project directory, so the directory
# itself must be writable. Change ownership of just these paths (no -R): a
# recursive chown copies every file into a new image layer.
RUN mkdir -p .jekyll-cache _site \
    && chown jekyll:jekyll . .jekyll-cache _site

COPY --chmod=0755 bin/dev-entrypoint.sh /usr/local/bin/dev-entrypoint.sh

USER jekyll

# Jekyll and LiveReload ports.
EXPOSE 4000 35729

ENTRYPOINT ["/usr/local/bin/dev-entrypoint.sh"]

# ---- build: generate the static site ----
FROM base AS build

ENV JEKYLL_ENV=production

COPY . .

# Add --baseurl "/path" here if the site is served from a sub-path.
RUN bundle exec jekyll build

# ---- prod: serve the generated site ----
FROM nginxinc/nginx-unprivileged:1.28-alpine AS prod

COPY nginx/default.conf /etc/nginx/conf.d/default.conf
COPY --from=build --chown=nginx:nginx /usr/src/app/_site/ /usr/share/nginx/html/

# nginx-unprivileged listens on 8080 and runs as a non-root user.
EXPOSE 8080

# A static site's index page is a reliable signal that nginx is serving.
# Shell form is intentional: `|| exit 1` guarantees the exit code Docker expects.
# hadolint ignore=DL3025
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -q --spider http://127.0.0.1:8080/ || exit 1
