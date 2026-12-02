#!/usr/bin/env bash
# 설치된 Orca보다 새 공식 릴리스가 있으면 0, 없으면 1로 끝난다. 주간 자동 업데이트 자동화의 사전 검사.
set -euo pipefail
installed="$(defaults read /Applications/Orca.app/Contents/Info.plist CFBundleShortVersionString)"
latest="$(gh release view -R stablyai/orca --json tagName -q .tagName)"
latest="${latest#v}"
[[ "$latest" != "$installed" ]] || exit 1
[[ "$(printf '%s\n%s\n' "$installed" "$latest" | sort -V | tail -n 1)" == "$latest" ]] || exit 1
echo "새 릴리스: $installed -> $latest"
