#!/usr/bin/env bash
# 설치된 Orca.app 을 로컬 빌드로 바꾸거나(install) 백업한 앱으로 되돌린다(restore). 사용법은 같은 폴더의 README.md.
# 사용법: swap.sh install [--yes] [빌드한 앱 경로] | restore [백업 폴더]
# 환경 변수(시험용): BASE_DIR, INSTALLED_APP, USER_DATA, BACKUP_ROOT, KEEP_BACKUPS(기본 3), OFFICIAL_TEAM_ID.
set -euo pipefail

BASE_DIR="${BASE_DIR:-$HOME/data/orca/local-build}"
INSTALLED_APP="${INSTALLED_APP:-/Applications/Orca.app}"
USER_DATA="${USER_DATA:-$HOME/Library/Application Support/orca}"
BACKUP_ROOT="${BACKUP_ROOT:-$BASE_DIR/backup}"
KEEP_BACKUPS="${KEEP_BACKUPS:-3}"
OFFICIAL_TEAM_ID="${OFFICIAL_TEAM_ID:-6CX3WHS9HZ}"

log() { printf '[swap %s] %s\n' "$(date '+%F %T')" "$*"; }
die() { printf '[swap] 중단: %s\n' "$*" >&2; exit 1; }

# root로 실행하면 백업과 앱 파일의 소유자가 root가 된다. /Applications/Orca.app은 사용자 소유라 sudo가 필요 없다.
[[ "$(id -u)" -ne 0 ]] || die "sudo 없이 실행한다: $0 ${1:-install}"

app_version() { /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$1/Contents/Info.plist" 2>/dev/null || echo '?'; }
team_id() { codesign -dv "$1" 2>&1 | sed -n 's/^TeamIdentifier=//p'; }
orca_main_running() { pgrep -a -f "^$INSTALLED_APP/Contents/MacOS/Orca( |\$)" >/dev/null 2>&1; }

latest_built_app() {
  find "$BASE_DIR" -mindepth 1 -maxdepth 1 -type d -name 'Orca-*-cmdhints.app' |
    sed -E 's/^.*Orca-([0-9.]+)-cmdhints\.app$/\1 &/' | sort -V -k1,1 | tail -n 1 | cut -d' ' -f2-
}

require_orca_stopped() {
  local assume_yes="$1"
  orca_main_running && die "Orca 가 켜져 있다. Orca 를 완전히 종료(⌘Q)한 뒤 다시 실행한다."
  log "Orca 본체가 꺼져 있다."
  if pgrep -f "Orca Agents.app" >/dev/null 2>&1; then
    log "터미널 데몬(Orca Agents)이 아직 돌고 있다. 이 데몬이 열린 터미널을 유지한다. 데몬은 그대로 둔다."
    if [[ "$assume_yes" != 1 ]]; then
      read -r -p "[swap] 데몬을 둔 채 계속할까? 새 앱이 켜질 때 데몬에 다시 붙는다. [y/N] " answer
      [[ "$answer" == "y" || "$answer" == "Y" ]] || die "사용자가 취소했다."
    fi
  fi
}

# 같은 폴더에 먼저 복사한 뒤 이름만 바꾼다. 앱이 없는 시간은 rename 두 번 사이뿐이다.
replace_installed_app() {
  local source_app="$1"
  local staging="$INSTALLED_APP.swap-new" old="$INSTALLED_APP.swap-old"
  rm -rf "$staging" "$old"
  log "$source_app 을 $staging 으로 복사한다."
  ditto "$source_app" "$staging"
  codesign --verify --deep --strict "$staging" || { rm -rf "$staging"; die "복사한 앱의 서명 검사가 실패했다."; }
  log "$INSTALLED_APP 을 새 앱으로 바꾼다."
  if [[ -e "$INSTALLED_APP" ]]; then mv "$INSTALLED_APP" "$old"; fi
  if ! mv "$staging" "$INSTALLED_APP"; then
    if [[ -e "$old" ]]; then mv "$old" "$INSTALLED_APP"; fi
    die "새 앱을 옮기지 못했다. 앞 앱을 되돌렸다."
  fi
  rm -rf "$old"
  log "설치된 앱의 서명:"
  codesign -dv "$INSTALLED_APP" 2>&1 | grep -E '^(Identifier|Signature|TeamIdentifier)=' | sed 's/^/[swap]   /'
  log "설치된 앱의 버전: $(app_version "$INSTALLED_APP")"
}

# 최근 KEEP_BACKUPS 개와, 공식 서명 앱이 든 가장 오래된 백업 하나를 남긴다.
prune_backups() {
  local dirs=() dir official=""
  while IFS= read -r dir; do dirs+=("$dir"); done < <(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | sort)
  for dir in "${dirs[@]}"; do
    if [[ -d "$dir/Orca-official.app" && "$(team_id "$dir/Orca-official.app")" == "$OFFICIAL_TEAM_ID" ]]; then
      official="$dir"
      break
    fi
  done
  [[ -n "$official" ]] && log "공식 앱 백업은 항상 남긴다: $official"
  local remove=$(( ${#dirs[@]} - KEEP_BACKUPS ))
  for (( i = 0; i < remove; i++ )); do
    dir="${dirs[i]}"
    [[ "$dir" == "$official" ]] && continue
    log "오래된 백업을 지운다: $dir"
    rm -rf "$dir" 2>/dev/null || log "경고: 지우지 못했다(권한?): $dir"
  done
}

cmd_install() {
  local assume_yes=0 built_app=""
  for arg in "$@"; do
    case "$arg" in
      --yes | -y) assume_yes=1 ;;
      *) built_app="$arg" ;;
    esac
  done
  [[ -n "$built_app" ]] || built_app="$(latest_built_app)"
  [[ -n "$built_app" && -d "$built_app" ]] || die "빌드한 앱이 없다: ${built_app:-$BASE_DIR/Orca-*-cmdhints.app}"
  [[ -d "$INSTALLED_APP" ]] || die "설치된 앱이 없다: $INSTALLED_APP"
  require_orca_stopped "$assume_yes"
  codesign --verify --deep --strict "$built_app" || die "빌드한 앱의 서명 검사가 실패했다."
  log "빌드한 앱 $(app_version "$built_app") 의 서명 검사를 통과했다: $built_app"

  local backup_dir
  backup_dir="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$backup_dir"
  log "백업 폴더: $backup_dir"
  if [[ "$assume_yes" == 1 ]]; then
    log "--yes: 데이터 폴더 백업은 건너뛴다."
  else
    [[ -d "$USER_DATA" ]] || die "데이터 폴더가 없다: $USER_DATA"
    log "데이터 폴더를 복사한다 ($(du -sh "$USER_DATA" | cut -f1)): $USER_DATA -> $backup_dir/userData"
    # 소켓(daemon/*.sock)은 복사할 수 없고, 데몬이 다시 만들므로 뺀다.
    rsync -a --exclude='*.sock' "$USER_DATA/" "$backup_dir/userData/"
  fi
  log "지금 설치된 앱 $(app_version "$INSTALLED_APP") 을 복사한다: $INSTALLED_APP -> $backup_dir/Orca-official.app"
  ditto "$INSTALLED_APP" "$backup_dir/Orca-official.app"

  replace_installed_app "$built_app"
  prune_backups
  log "완료. Orca 를 실행한다. 키체인 창이 뜨면 로그인 암호를 넣고 '항상 허용'을 누른다."
}

cmd_restore() {
  local backup="${1:-}"
  if [[ -z "$backup" ]]; then
    backup="$(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort | tail -n 1)"
  fi
  [[ -n "$backup" ]] || die "백업이 없다: $BACKUP_ROOT"
  [[ -d "$backup/Orca-official.app" ]] || die "백업에 앱이 없다: $backup/Orca-official.app"
  log "되돌릴 백업: $backup ($(app_version "$backup/Orca-official.app"), TeamIdentifier=$(team_id "$backup/Orca-official.app"))"
  require_orca_stopped 0

  replace_installed_app "$backup/Orca-official.app"

  if [[ ! -d "$backup/userData" ]]; then
    log "백업에 데이터 폴더가 없다. 데이터 폴더는 그대로 둔다."
    return
  fi
  read -r -p "[swap] 데이터 폴더도 백업 시점으로 되돌릴까? 백업 뒤에 바뀐 설정과 기록은 사라진다. [y/N] " answer
  if [[ "$answer" != "y" && "$answer" != "Y" ]]; then
    log "데이터 폴더는 그대로 둔다."
    return
  fi
  local replaced="$backup/userData-replaced-$(date +%Y%m%d-%H%M%S)"
  log "지금 데이터 폴더를 옮겨 둔다: $USER_DATA -> $replaced"
  mv "$USER_DATA" "$replaced"
  log "백업 데이터 폴더를 되돌린다: $backup/userData -> $USER_DATA"
  ditto "$backup/userData" "$USER_DATA"
  log "완료."
}

case "${1:-}" in
  install) shift; cmd_install "$@" ;;
  restore) shift; cmd_restore "$@" ;;
  *)
    echo "사용법: $0 install [--yes] [빌드한 앱 경로] | restore [백업 폴더]" >&2
    exit 2
    ;;
esac
