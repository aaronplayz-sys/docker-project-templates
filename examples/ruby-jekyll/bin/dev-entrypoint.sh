#!/usr/bin/env bash
# Development entrypoint: serves the site with live reload and restarts Jekyll
# when the config file changes (Jekyll does not reload _config.yml on its own).
set -Eeuo pipefail

CONFIG_FILE="${JEKYLL_CONFIG_FILE:-_config.yml}"
CONFIG_DIR="$(dirname "$CONFIG_FILE")"
CONFIG_NAME="$(basename "$CONFIG_FILE")"
JEKYLL_PID=""
WATCH_PID=""

# Verify that dependencies were installed when the image was built.
echo "Verifying Ruby gems..."
if ! bundle check; then
    echo "ERROR: Ruby dependencies are missing. Rebuild the image to install them." >&2
    exit 1
fi

stop_pid() {
    local pid="$1"

    if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
        kill -TERM "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi
}

start_jekyll() {
    echo "Starting Jekyll in development mode..."

    bundle exec jekyll serve \
        --host 0.0.0.0 \
        --port 4000 \
        --livereload \
        --force_polling \
        "$@" &

    JEKYLL_PID=$!
}

cleanup() {
    trap - INT TERM
    echo "Caught shutdown signal, stopping..."

    stop_pid "$WATCH_PID"
    stop_pid "$JEKYLL_PID"
    exit 0
}

trap cleanup INT TERM

start_jekyll "$@"

echo "Watching ${CONFIG_FILE} for changes..."

while true; do
    # Run the watcher in the background and wait on it. A foreground command
    # would delay the signal trap until the command returned, so a stop request
    # would hang until Docker killed the container.
    # The pattern also matches the directory prefix that inotifywait reports.
    inotifywait -q \
        -e close_write,moved_to,create,delete \
        --include "(^|/)${CONFIG_NAME}\$" \
        "$CONFIG_DIR" >/dev/null &

    WATCH_PID=$!

    if ! wait "$WATCH_PID"; then
        echo "Configuration watcher stopped unexpectedly." >&2
        stop_pid "$JEKYLL_PID"
        exit 1
    fi

    echo "Configuration change detected. Restarting Jekyll..."

    stop_pid "$JEKYLL_PID"
    start_jekyll "$@"
done
