# Ruby / Jekyll Example

A multi-target setup for a Jekyll site: **one Dockerfile and two Compose override files**, producing a live-reload development image and a small nginx production image.

Jekyll's built-in server is a development server. It is not the recommended production web server, so production builds the site in a build stage and serves the generated output with nginx.

## Files

| File | Purpose |
|---|---|
| `Dockerfile` | Four stages: `base` (Ruby, build tools, gems), `dev`, `build`, `prod` |
| `compose.yaml` | Shared settings |
| `compose.dev.yaml` | Development: bind-mounted source, live reload, non-root user |
| `compose.prod.yaml` | Production: nginx on loopback, log rotation, `no-new-privileges`, `cap_drop: [ALL]` |
| `bin/dev-entrypoint.sh` | Dev entrypoint: runs `jekyll serve` and restarts it when `_config.yml` changes |
| `nginx/default.conf` | Minimal nginx config: custom 404 page, gzip, asset caching |
| `.dockerignore` | Keeps secrets, caches, and container files out of the build context |

Copy these into the root of your Jekyll project, next to `Gemfile` and `Gemfile.lock`.

## Usage

```bash
# Development: http://localhost:4000 with live reload
docker compose -f compose.yaml -f compose.dev.yaml up --build

# Production: http://localhost:8080
docker compose -f compose.yaml -f compose.prod.yaml up -d --build
```

`docker build .` with no target builds the last stage, `prod`. Build the development image directly with `docker build --target dev .`.

## Why this shape

- **The production image has no Ruby, compiler, Node, or ImageMagick.** Everything needed to generate the site stays in the build stage, and only the generated `_site` is copied into nginx.
- **Dev and prod are separate image tags** (`jekyll-site:dev` and `jekyll-site:prod`). Without them, both targets would share one default image name and building one would overwrite the other.
- **Ownership is not changed recursively.** The dev stage changes ownership of the project directory and the two paths Jekyll writes to, instead of running `chown -R` over the whole tree, which would copy every file into a new layer. The directory itself must be writable because Jekyll writes `.jekyll-metadata` there.
- **Ports bind to loopback.** Docker-published ports can bypass host firewalls such as ufw. See [Container Security](../../docs/security.md).

## Adapt it to your site

- **Versions:** set the Ruby tag and `BUNDLER_VERSION` (the `BUNDLED WITH` value in `Gemfile.lock`).
- **System packages:** add what your plugins need to the `base` stage, for example `imagemagick libmagickwand-dev pkg-config` for `jekyll-imagemagick` or `nodejs` for plugins that use ExecJS. These stay out of the production image.
- **Keep container files out of the published site.** Jekyll copies files that are not excluded into `_site`. Add `Dockerfile`, `compose*.yaml`, `bin/`, and `nginx/` to `exclude:` in `_config.yml`.
- **Sub-path hosting:** if the site is served from a path such as `/guides/`, pass `--baseurl` in the `build` stage.
- **Line endings:** shell scripts with CRLF line endings fail at startup. Enforce LF in `.gitattributes`, for example `*.sh text eol=lf`.
- **Behind a reverse proxy or tunnel:** if the proxy runs in another container on the same Docker network, remove `ports` from `compose.prod.yaml` and point the proxy at `site:8080`.
- **Docker Desktop on Windows or macOS:** file-change events for the config watcher may not cross the bind mount. Jekyll's own polling still works, but restart the container after editing `_config.yml` if the automatic restart does not trigger.

## Status

Reviewed with `hadolint` and `shellcheck`, `docker compose config` checks on both environments, and a stubbed test of the entrypoint's signal handling and config-restart loop. The images have not been built, so build and run both targets against your site before relying on them.
