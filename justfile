set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

run: prepare-default-config
    SIMPLE_PTT_CONFIG="./config.toml" cargo run

run-config config_path="config.toml":
    if [ "{{ config_path }}" = "config.toml" ] || [ "{{ config_path }}" = "./config.toml" ]; then just prepare-default-config; fi
    SIMPLE_PTT_CONFIG="{{ config_path }}" cargo run

run-simulated-error error_msg="deepgram connection failed": prepare-default-config
    SIMPLE_PTT_SIMULATE_ERROR="{{ error_msg }}" SIMPLE_PTT_CONFIG="./config.toml" cargo run

run-xdg:
    cargo run

# Overlay tuner: the overlay with live controls for every glass setting (dev tool).
debug-overlay:
    cargo run -- --debug

bundle-release:
    cargo build --locked --release
    ./scripts/build-macos-app.sh "target/release/simple-ptt" "dist/simple-ptt.app"

bundle-dmg:
    just bundle-release
    ./scripts/build-macos-dmg.sh "dist/simple-ptt.app" "dist/simple-ptt.dmg"

# Developer ID distribution; requires signing and notarization environment.
bundle-notarized dmg_path evidence_dir:
    cargo build --locked --release --target aarch64-apple-darwin
    ./scripts/build-notarized-dmg.sh "target/aarch64-apple-darwin/release/simple-ptt" "{{ dmg_path }}" "{{ evidence_dir }}"

install-app app_dir="$HOME/Applications":
    just bundle-release
    mkdir -p "{{ app_dir }}"
    rm -rf "{{ app_dir }}/simple-ptt.app"
    ditto "dist/simple-ptt.app" "{{ app_dir }}/simple-ptt.app"

# Stop the app, reset its macOS permissions, and reinstall without launching.
reinstall-and-reset app_dir="$HOME/Applications":
    ./scripts/clear-macos-permissions.sh
    just install-app "{{ app_dir }}"

start app_path="$HOME/Applications/simple-ptt.app":
    test -d "{{ app_path }}"
    open -g "{{ app_path }}"

test-update:
    ./scripts/test-sparkle-update.sh

list-devices app_path="$HOME/Applications/simple-ptt.app":
    test -x "{{ app_path }}/Contents/MacOS/simple-ptt"
    "{{ app_path }}/Contents/MacOS/simple-ptt" --list-devices

# Prepare dependencies for local development.
setup:
    test "$(uname -s)" = Darwin && test "$(uname -m)" = arm64 || { echo 'simple-ptt requires macOS 26 or later on Apple Silicon' >&2; exit 1; }
    cargo fetch --locked
    just prepare-default-config

# Create the local development config without overwriting existing edits.
prepare-default-config:
    if [ ! -f config.toml ]; then cp config.example.toml config.toml; fi

# Remove ignored, reinstallable outputs and expired scratch files
clean:
    #!/bin/sh
    set -eu
    git config --no-includes --file .cleanup --list >/dev/null
    targets=$(git config --no-includes --file .cleanup --get-all clean.path) || test "$?" -eq 1
    printf '%s\n' "$targets" | while IFS= read -r target; do
        case "$target" in
            '') continue ;;
            /*|../*|*/../*|*/..|..|.|./*|*/./*) exit 1 ;;
            */) [ -d "$target" ] && [ ! -L "${target%/}" ] || continue ;;
            *) [ -f "$target" ] && [ ! -L "$target" ] || continue ;;
        esac
        git --literal-pathspecs clean -fdX -- "$target"
    done
    if [ -d .tmp ] && [ ! -L .tmp ] && git check-ignore -q -- .tmp/; then
        find .tmp -xdev -mindepth 1 -maxdepth 1 -type f -mtime +0 -ctime +0 \
            -exec git --literal-pathspecs clean -fX -- {} +
    fi
