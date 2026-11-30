#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
target=${1:-base}
case "$target" in base|dev|kernel) ;; *) echo "Usage: $0 [base|dev|kernel]" >&2; exit 2;; esac
./scripts/bootstrap.sh
if [[ $target != base ]]; then ./scripts/ccache.sh; fi
docker buildx build --load --platform "linux/$(dpkg --print-architecture)" \
    --target "$target" --tag "openkylin:huanghe-$target" .
./scripts/smoke.sh "$target" "openkylin:huanghe-$target" "$(dpkg --print-architecture)"
