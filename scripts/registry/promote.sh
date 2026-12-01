#!/usr/bin/env bash
# Use the exact indexes that the native verification jobs pulled.
set -euo pipefail
repo=${1:?registry/repository}
refs=${2:?verified digests JSON}
tags=$(regctl tag ls "$repo")
echo '### Image digests before promotion' >> "$GITHUB_STEP_SUMMARY"
for target in base dev kernel; do
    stable="2.0sp2-$target"
    previous='(first publication)'
    if grep -Fxq "$stable" <<< "$tags"; then
        previous=$(regctl manifest head --require-list "$repo:$stable")
    fi
    printf -- '- %s %s\n' "$stable" "$previous" >> "$GITHUB_STEP_SUMMARY"
done
for target in base dev kernel; do
    digest=$(jq -er --arg target "$target" '.[$target] | select(test("^sha256:[0-9a-f]{64}$"))' "$refs")
    for tag in "sha-$GITHUB_SHA-$target" "2.0sp2-$target"; do
        regctl image copy "$repo@$digest" "$repo:$tag"
        test "$(regctl manifest head --require-list "$repo:$tag")" = "$digest"
    done
    printf -- '- Promoted %s@%s (%s)\n' "$repo" "$digest" "$target" >> "$GITHUB_STEP_SUMMARY"
done
