#!/usr/bin/env bash
# 공식 릴리스 태그 위로 `local` 브랜치를 다시 쌓고, 이 Mac(arm64)용 Orca.app 을 빌드한 뒤 포크에 올린다. 설치된 앱은 건드리지 않는다. 설명은 README.md.
# 사용법: build.sh [--dry-run] <버전 | latest>
#   --dry-run: rebase 만 임시 워크트리에서 시험한다. `local` 브랜치, 작업 공간, 포크는 바꾸지 않는다.
# 종료 코드: 0 성공(이미 빌드된 앱이 있으면 다시 빌드하지 않는다), 3 rebase 충돌, 4 빌드 성공 뒤 포크 push 실패, 그 밖은 실패.
# 환경 변수: WORKTREE(`local` 을 체크아웃한 작업 공간, 기본은 이 스크립트가 든 저장소), BASE_DIR(빌드 앱·로그 폴더),
#   RESUME=1(충돌을 고치고 rebase 를 끝낸 HEAD 로 빌드), FORCE=1(이미 있어도 다시 빌드), NO_PUSH=1(포크에 올리지 않는다),
#   KEEP_APPS(남길 빌드 앱 수, 기본 2), FORK_REPO(기본 vinpyo/orca), FORK_GH_USER(기본 vinpyo), FORK_NAME, FORK_EMAIL.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$(realpath "$0")")" && pwd)"
BASE_DIR="${BASE_DIR:-$HOME/data/orca/local-build}"
WORKTREE="${WORKTREE:-$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel)}"
KEEP_APPS="${KEEP_APPS:-2}"
BRANCH=local
UPSTREAM_REPO="stablyai/orca"
FORK_REPO="${FORK_REPO:-vinpyo/orca}"
FORK_URL="https://github.com/$FORK_REPO.git"
FORK_GH_USER="${FORK_GH_USER:-vinpyo}"
FORK_NAME="${FORK_NAME:-vinpyo}"
FORK_EMAIL="${FORK_EMAIL:-164876777+vinpyo@users.noreply.github.com}"

log() { printf '[build %s] %s\n' "$(date '+%F %T')" "$*"; }
die() { log "중단: $1"; exit "${2:-1}"; }
# 포크는 공개 저장소다. 다시 쓰는 커밋의 committer 는 git 설정 대신 포크 계정으로 남긴다.
fork_git() {
  GIT_COMMITTER_NAME="$FORK_NAME" GIT_COMMITTER_EMAIL="$FORK_EMAIL" git -c core.hooksPath=/dev/null "$@"
}
app_version() { /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$1/Contents/Info.plist" 2>/dev/null || true; }
rebase_in_progress() {
  [[ -d "$(git rev-parse --git-path rebase-merge)" || -d "$(git rev-parse --git-path rebase-apply)" ]]
}
# `local` 의 package.json 버전이 기준 태그다. 패치 커밋은 버전을 바꾸지 않는다.
base_version() { git show "$1:package.json" | node -p 'JSON.parse(require("fs").readFileSync(0, "utf8")).version'; }
ensure_tag() {
  git rev-parse -q --verify "refs/tags/$1" >/dev/null || git fetch -q origin tag "$1"
  git rev-parse -q --verify "refs/tags/$1" >/dev/null || die "태그를 받지 못했다: $1"
}
fork_branch_sha() { git -c credential.helper= ls-remote "$FORK_URL" "refs/heads/$BRANCH" | cut -f1; }

# 포크의 `local` 이 이 작업 공간의 `local` 에 없는 커밋을 가지면, force push 가 그 커밋을 지운다. 그래서 먼저 멈춘다.
check_fork_lease() {
  local sha="$1"
  [[ -n "$sha" ]] || return 0
  git cat-file -e "$sha^{commit}" 2>/dev/null || git fetch -q "$FORK_URL" "refs/heads/$BRANCH"
  git merge-base --is-ancestor "$sha" "$BRANCH" ||
    die "포크의 $BRANCH($sha)에 이 작업 공간의 $BRANCH 에 없는 커밋이 있다. 그 커밋을 먼저 가져온다."
}

print_conflicts() {
  git diff --name-only --diff-filter=U | sed 's/^/[build]   충돌: /'
  log "멈춘 커밋: $(git rev-parse --short REBASE_HEAD 2>/dev/null || echo '?') $(git log -1 --format=%s REBASE_HEAD 2>/dev/null || true)"
}

# 다시 쌓은 커밋의 author 와 committer 가 모두 포크 계정인지 본다. 아니면 포크 계정으로 다시 쓴다.
normalize_identity() {
  local base="$1" emails
  emails="$(git log --format='%ae%n%ce' "$base..HEAD" | sort -u)"
  [[ "$emails" == "$FORK_EMAIL" ]] && return 0
  log "포크 계정이 아닌 author/committer 가 있다. 포크 계정으로 다시 쓴다: $(tr '\n' ' ' <<<"$emails")"
  GIT_AUTHOR_NAME="$FORK_NAME" GIT_AUTHOR_EMAIL="$FORK_EMAIL" fork_git rebase -q --force-rebase "$base" \
    --exec "git -c core.hooksPath=/dev/null commit -q --amend --no-edit --reset-author"
}

DRY_RUN_WORKTREE=""
remove_dry_run_worktree() {
  [[ -n "$DRY_RUN_WORKTREE" ]] || return 0
  git -C "$WORKTREE" worktree remove --force "$DRY_RUN_WORKTREE" >/dev/null 2>&1 || rm -rf "$DRY_RUN_WORKTREE"
  git -C "$WORKTREE" worktree prune
}

dry_run_rebase() {
  local old="$1" new="$2" tmp status=0
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/orca-local-rebase.XXXX")"
  rmdir "$tmp"
  DRY_RUN_WORKTREE="$tmp"
  trap remove_dry_run_worktree EXIT
  log "마른 실행: 임시 워크트리 $tmp 에서 git rebase --onto v$new v$old 를 $BRANCH($(git rev-parse --short "$BRANCH"))의 사본으로 시험한다."
  git worktree add -q --detach "$tmp" "$BRANCH"
  if (cd "$tmp" && fork_git rebase -q --onto "v$new" "v$old" HEAD >/dev/null 2>&1); then
    log "충돌 없음. 다시 쌓은 커밋:"
    git -C "$tmp" log --format='[build]   %h %s' "v$new..HEAD"
    [[ "$(cd "$tmp" && node -p 'require("./package.json").version')" == "$new" ]] || { log "package.json 버전이 $new 이 아니다."; status=1; }
  else
    log "충돌이 난다."
    (cd "$tmp" && print_conflicts)
    (cd "$tmp" && git rebase --abort) || true
    status=3
  fi
  log "마른 실행 끝. $BRANCH($(git rev-parse --short "$BRANCH"))와 작업 공간은 바뀌지 않았다."
  return "$status"
}

# Rust 도우미는 native/rust-toolchain.toml 이 고정한 버전으로 빌드한다. rustup 은 BASE_DIR 안에만 둔다.
install_rust_toolchain() {
  local url=https://static.rust-lang.org/rustup/dist/aarch64-apple-darwin/rustup-init init="$RUSTUP_HOME/rustup-init"
  if [[ ! -x "$CARGO_HOME/bin/rustup" ]]; then
    mkdir -p "$RUSTUP_HOME" &&
      curl -fsSL --retry 3 -o "$init" "$url" &&
      [[ "$(shasum -a 256 "$init" | cut -d' ' -f1)" == "$(curl -fsSL --retry 3 "$url.sha256" | cut -d' ' -f1)" ]] &&
      chmod +x "$init" &&
      "$init" -y --no-modify-path --profile minimal --default-toolchain none || return 1
    rm -f "$init"
  fi
  (cd native && rustup toolchain install && cargo --version)
}

prune_old_apps() {
  local apps=() app
  while IFS= read -r app; do apps+=("$app"); done < <(
    find "$BASE_DIR" -mindepth 1 -maxdepth 1 -type d -name 'Orca-*-cmdhints.app' | sed -E 's/^.*Orca-([0-9.]+)-cmdhints\.app$/\1 &/' | sort -V -k1,1 | cut -d' ' -f2-
  )
  local remove=$(( ${#apps[@]} - KEEP_APPS ))
  for (( i = 0; i < remove; i++ )); do
    log "오래된 빌드 앱을 지운다: ${apps[i]}"
    rm -rf "${apps[i]}"
  done
}

push_fork() {
  local version="$1" lease="$2" token
  token="$(gh auth token --user "$FORK_GH_USER" 2>/dev/null)" || { log "gh 에 $FORK_GH_USER 토큰이 없다."; return 1; }
  log "포크 $FORK_REPO 에 $BRANCH(force-with-lease, 기대값 ${lease:-없음})와 태그 local-v$version 을 올린다."
  GH_TOKEN="$token" git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push -q --atomic \
    --force-with-lease="refs/heads/$BRANCH:$lease" "$FORK_URL" \
    "refs/heads/$BRANCH:refs/heads/$BRANCH" "+refs/tags/local-v$version:refs/tags/local-v$version"
}

main() {
  local dry_run=0
  if [[ "${1:-}" == --dry-run ]]; then dry_run=1; shift; fi
  local version="${1:?버전이나 latest 를 준다. 예: build.sh latest}"
  if [[ "$version" == latest ]]; then
    version="$(gh release view -R "$UPSTREAM_REPO" --json tagName -q .tagName)"
  fi
  version="${version#v}"
  [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "버전 형식이 아니다: $version"

  cd "$WORKTREE"
  if (( dry_run )); then
    local old
    old="$(base_version "$BRANCH")"
    ensure_tag "v$old"
    ensure_tag "v$version"
    local fork_sha
    fork_sha="$(fork_branch_sha || echo '확인 실패')"
    log "기준 태그 v$old, 새 태그 v$version. 포크의 $BRANCH: ${fork_sha:-없음}"
    dry_run_rebase "$old" "$version"
    return
  fi

  local log_dir="$BASE_DIR/logs/$version" out_app="$BASE_DIR/Orca-$version-cmdhints.app"
  mkdir -p "$log_dir"
  exec > >(tee -a "$log_dir/build.out") 2>&1
  step() { local name="$1"; shift; log "$name"; "$@" >"$log_dir/$name.log" 2>&1 || die "$name 실패. 로그: $log_dir/$name.log"; }
  verify_app() {
    codesign --verify --deep --strict "$1" || die "서명 검사 실패: $1"
    [[ "$(app_version "$1")" == "$version" ]] || die "앱 버전이 $version 이 아니다: $(app_version "$1") ($1)"
  }

  log "버전 $version, 작업 공간 $WORKTREE, 브랜치 $BRANCH"
  if [[ -d "$out_app" && "${FORCE:-0}" != 1 && "${RESUME:-0}" != 1 ]]; then
    verify_app "$out_app"
    log "이미 빌드된 앱이 있다. 다시 빌드하지 않는다(FORCE=1 이면 다시 빌드한다)."
    log "앱: $out_app"
    exit 0
  fi

  local start lease_file="$log_dir/fork-lease" lease
  start=$(date +%s)
  if [[ "${RESUME:-0}" == 1 ]]; then
    rebase_in_progress && die "rebase 가 아직 끝나지 않았다. 충돌을 고치고 git rebase --continue 를 먼저 한다."
    [[ "$(git branch --show-current)" == "$BRANCH" ]] || die "작업 공간이 $BRANCH 브랜치가 아니다: $WORKTREE"
    [[ -z "$(git status --porcelain)" ]] || die "작업 공간에 커밋하지 않은 변경이 있다: $WORKTREE"
    if [[ -f "$lease_file" ]]; then
      lease="$(cat "$lease_file")"
    else
      lease="$(fork_branch_sha)"
      log "경고: $lease_file 이 없다. 지금 포크의 값(${lease:-없음})을 기대값으로 쓴다."
    fi
    log "RESUME=1: 지금 HEAD($(git rev-parse --short HEAD))로 빌드한다."
  else
    rebase_in_progress && die "앞 빌드의 rebase 충돌이 남아 있다: $WORKTREE. 고치고 RESUME=1 로 실행하거나 git rebase --abort 한다."
    [[ "$(git branch --show-current)" == "$BRANCH" ]] || die "작업 공간이 $BRANCH 브랜치가 아니다: $WORKTREE"
    [[ -z "$(git status --porcelain)" ]] || die "작업 공간에 커밋하지 않은 변경이 있다: $WORKTREE"
    local old
    old="$(base_version "$BRANCH")"
    ensure_tag "v$old"
    ensure_tag "v$version"
    git merge-base --is-ancestor "v$old" "$BRANCH" || die "$BRANCH 가 기준 태그 v$old 위에 있지 않다."
    lease="$(fork_branch_sha)"
    check_fork_lease "$lease"
    printf '%s\n' "$lease" >"$lease_file"
    if [[ "$old" == "$version" ]]; then
      log "$BRANCH 는 이미 v$version 위에 있다. rebase 하지 않는다."
    else
      [[ "$(printf '%s\n%s\n' "$old" "$version" | sort -V | tail -n 1)" == "$version" ]] ||
        die "새 태그 v$version 이 기준 태그 v$old 보다 낮다."
      log "rebase: git rebase --onto v$version v$old $BRANCH ($(git rev-parse --short "$BRANCH"))"
      if ! fork_git rebase --onto "v$version" "v$old" "$BRANCH" >"$log_dir/rebase.log" 2>&1; then
        {
          echo "--- 충돌 파일 ---"
          git diff --name-only --diff-filter=U
        } >>"$log_dir/rebase.log"
        print_conflicts
        log "충돌을 고치는 동안 local-build/ 폴더가 작업 공간에 없을 수 있다. 그동안 $BASE_DIR 의 링크는 끊긴다."
        die "충돌 파일은 $log_dir/rebase.log 에 있다. $WORKTREE 에서 고치고 git add 와 git rebase --continue 를 한 뒤, RESUME=1 $WORKTREE/local-build/build.sh $version 을 실행한다." 3
      fi
    fi
  fi
  [[ "$(node -p 'require("./package.json").version')" == "$version" ]] || die "package.json 버전이 $version 이 아니다."
  normalize_identity "v$version"
  log "$BRANCH -> $(git rev-parse --short HEAD)"
  git log --format='[build]   %h %s' "v$version..HEAD"

  step install pnpm install --frozen-lockfile
  step mobile-install pnpm -C mobile install --frozen-lockfile
  step build-desktop pnpm run build:desktop
  for helper in keyboard-layout process-footprint socket-owner notification-status; do
    step "native-$helper" node "config/scripts/native-build/macos/build-$helper-macos.mjs" --single-arch
  done
  step native-computer node config/scripts/native-build/macos/build-computer-macos.mjs
  if [[ -f config/scripts/native-build/macos/build-menu-bar-macos.mjs ]]; then
    step native-menu-bar node config/scripts/native-build/macos/build-menu-bar-macos.mjs
  fi
  export RUSTUP_HOME="$BASE_DIR/rust/rustup" CARGO_HOME="$BASE_DIR/rust/cargo"
  export PATH="$CARGO_HOME/bin:$PATH"
  step rust-toolchain install_rust_toolchain
  step ensure-runtime pnpm run ensure:electron-runtime
  rm -rf dist/mac-arm64
  step electron-builder env ORCA_BUILD_COMMIT="$(git rev-parse --short=12 HEAD)" \
    pnpm exec electron-builder --config config/electron-builder.config.cjs --mac --dir --arm64 -c.mac.identity=-

  rm -rf "$out_app"
  ditto dist/mac-arm64/Orca.app "$out_app"
  verify_app "$out_app"
  codesign -dv "$out_app" >"$log_dir/codesign.txt" 2>&1
  log "서명 검사 통과, 버전 $(app_version "$out_app")."
  prune_old_apps

  local status=0
  git tag -f "local-v$version" HEAD >/dev/null
  if [[ "${NO_PUSH:-0}" == 1 ]]; then
    log "NO_PUSH=1: 포크에 올리지 않았다. 나중에 올릴 때의 기대값은 $lease_file 에 남긴다."
  elif push_fork "$version" "$lease" >"$log_dir/push.log" 2>&1; then
    rm -f "$lease_file"
    log "포크에 올렸다: https://github.com/$FORK_REPO/tree/$BRANCH"
  else
    log "포크 push 실패. 앱은 쓸 수 있다. 로그: $log_dir/push.log"
    status=4
  fi
  log "완료 ($(( $(date +%s) - start ))초)."
  log "앱: $out_app"
  exit "$status"
}

# rebase 가 이 파일을 바꿔도, bash 는 main 을 끝까지 읽은 뒤에 실행한다.
main "$@"; exit
