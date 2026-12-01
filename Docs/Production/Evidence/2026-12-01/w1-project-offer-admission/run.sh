#!/usr/bin/env bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
env_dir=$(mktemp -d)
trap 'rm -rf -- "$env_dir"' EXIT
XDG_CACHE_HOME="$env_dir/cache" XDG_CONFIG_HOME="$env_dir/config" XDG_DATA_HOME="$env_dir/data" godot --headless --path "$(realpath "$1")" --script "$d/probe.gd" -- "$(realpath "$2")"
