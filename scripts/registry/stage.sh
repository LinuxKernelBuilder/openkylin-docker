#!/usr/bin/env bash
# Each layout contains exactly the images exported after native smoke tests.
set -euo pipefail
repo=${1:?registry/repository}
layouts=${2:?directory containing images-amd64 and images-arm64}
output=${3:?output JSON file}
refs='{}'
for target in base dev kernel; do
    candidate="$repo:candidate-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT-$target"
    amd="ocidir://$layouts/images-amd64:$target"
    arm="ocidir://$layouts/images-arm64:$target"
    regctl index create "$candidate" --ref "$amd" --ref "$arm"
    digest=$(regctl manifest head --require-list "$candidate")
    [[ $digest =~ ^sha256:[0-9a-f]{64}$ ]]
    regctl manifest get "$repo@$digest" --format raw-body | jq -e \
        --arg amd "$(regctl manifest head "$amd")" --arg arm "$(regctl manifest head "$arm")" '
        [.manifests[] | [.platform.os, .platform.architecture, .digest]] | sort ==
        [["linux", "amd64", $amd], ["linux", "arm64", $arm]]' >&2
    refs=$(jq -c --arg target "$target" --arg digest "$digest" '. + {($target): $digest}' <<< "$refs")
done
printf '%s\n' "$refs" > "$output"
