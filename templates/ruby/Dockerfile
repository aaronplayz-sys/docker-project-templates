# Adapt this template to your Ruby framework and deployment model.
# Pin the Ruby version to the version supported by your application.
#
# Two stages: gems are compiled in "build", where a C toolchain is available,
# and only the installed gems are copied into the runtime image. The runtime
# image does not contain compilers or build headers.

# ---- Build stage: install gems ----
FROM ruby:3.4-slim-bookworm AS build

# BUNDLE_DEPLOYMENT makes Bundler install exactly what Gemfile.lock records and
# fail if the Gemfile and lockfile disagree.
ENV BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_DEPLOYMENT=1 \
    BUNDLE_WITHOUT="development:test"

# Toolchain for gems with native extensions. Add -dev packages for the gems you
# use (for example libpq-dev for pg) and git if the Gemfile pulls gems from git.
RUN apt-get update \
    && apt-get install -y --no-install-recommends build-essential \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy dependency manifests first to improve build cache reuse.
# If your Gemfile uses `gemspec`, copy the .gemspec file here as well.
# Deployment mode requires Gemfile.lock to list the platform this image builds
# for. If the build fails with a platform error, run (and commit the result):
#   bundle lock --add-platform x86_64-linux    # add aarch64-linux for ARM hosts
COPY Gemfile Gemfile.lock ./
RUN bundle install \
    && rm -rf "$BUNDLE_PATH"/ruby/*/cache

# ---- Runtime stage ----
FROM ruby:3.4-slim-bookworm

ENV BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_DEPLOYMENT=1 \
    BUNDLE_WITHOUT="development:test"

# Runtime libraries only (not -dev packages). Native gems link against shared
# libraries, so add the ones yours need (for example libpq5 for pg).
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd --system app \
    && useradd --system --gid app --create-home --home-dir /app app

WORKDIR /app

# Bring in the installed gems from the build stage.
COPY --from=build /usr/local/bundle /usr/local/bundle

# Copy application source with runtime ownership.
COPY --chown=app:app . .

# Create only paths that the application needs to write.
RUN mkdir -p /app/tmp /app/log \
    && chown app:app /app/tmp /app/log

USER app

# Replace the port and command with those required by your application.
EXPOSE 3000
CMD ["bundle", "exec", "ruby", "app.rb"]
