#!/usr/bin/env bash
# Orca 본체가 종료되면 빌드한 앱을 swap.sh install --yes 로 설치한다. 스스로 떼어 백그라운드에서 기다린다. 설명은 README.md.
# 사용법: install-when-quit.sh <빌드한 앱 경로>
# 이미 기다리는 인스턴스가 있으면 새로 띄우지 않고, 그 인스턴스가 설치할 앱만 바꾼다.
# 환경 변수(시험용): BASE_DIR, INSTALLED_APP, LOG_FILE, POLL_SECONDS(기본 5), MAX_WAIT_SECONDS(기본 7일), NOTIFY=0(알림 끄기), SWAP_SH, REOPEN_CMD(기본 open -a).
set -euo pipefail

BASE_DIR="${BASE_DIR:-$HOME/data/orca/local-build}"
INSTALLED_APP="${INSTALLED_APP:-/Applications/Orca.app}"
LOG_FILE="${LOG_FILE:-$BASE_DIR/logs/auto-install.log}"
POLL_SECONDS="${POLL_SECONDS:-5}"
MAX_WAIT_SECONDS="${MAX_WAIT_SECONDS:-604800}"
PID_FILE="$BASE_DIR/auto-install.pid"
TARGET_FILE="$BASE_DIR/auto-install.target"
# Orca(로컬 빌드)가 이 파일을 읽어 "재시작해서 업데이트" 카드를 띄운다. 카드의 버튼은 RESTART_FILE 을 쓰고 Orca 를 끈다.
READY_FILE="$BASE_DIR/ready.json"
RESTART_FILE="$BASE_DIR/restart-requested"
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
SWAP_SH="${SWAP_SH:-$(dirname "$SELF")/swap.sh}"
export BASE_DIR INSTALLED_APP

log() { printf '[auto-install %s] %s\n' "$(date '+%F %T')" "$*" >>"$LOG_FILE"; }
app_version() { /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$1/Contents/Info.plist" 2>/dev/null || echo '?'; }
orca_main_running() { pgrep -a -f "^$INSTALLED_APP/Contents/MacOS/Orca( |\$)" >/dev/null 2>&1; }
waiter_pid() {
  local pid
  pid="$(cat "$PID_FILE" 2>/dev/null || true)"
  if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then echo "$pid"; fi
}
notify() {
  [[ "${NOTIFY:-1}" == 1 ]] || return 0
  osascript -e "display notification \"$1\" with title \"Orca 로컬 빌드\"" >/dev/null 2>&1 || true
}
json_string() {
  local s="${1//\\/\\\\}"
  printf '"%s"' "${s//\"/\\\"}"
}

# 같은 폴더에 임시 파일을 쓰고 이름을 바꾼다. Orca 가 반쯤 쓴 파일을 읽지 않는다.
write_ready_file() {
  local tmp="$READY_FILE.tmp-$$"
  printf '{"version":%s,"appPath":%s}\n' "$(json_string "$1")" "$(json_string "$2")" >"$tmp"
  mv "$tmp" "$READY_FILE"
}

# 사용자가 카드의 버튼으로 끈 경우에만 Orca 를 다시 켠다. 그냥 끈 경우는 켜지 않는다.
reopen_if_requested() {
  [[ -e "$RESTART_FILE" ]] || return 0
  rm -f "$RESTART_FILE"
  log "재시작 요청이 있다. Orca 를 다시 켠다: $INSTALLED_APP"
  ${REOPEN_CMD:-open -a} "$INSTALLED_APP" >>"$LOG_FILE" 2>&1 || log "Orca 를 다시 켜지 못했다."
}

wait_and_install() {
  ( set -o noclobber; echo $$ >"$PID_FILE" ) 2>/dev/null || { log "다른 인스턴스가 먼저 pid 파일을 만들었다. 끝낸다."; exit 0; }
  trap 'if [[ "$(cat "$PID_FILE" 2>/dev/null)" == "$$" ]]; then rm -f "$PID_FILE" "$READY_FILE"; fi' EXIT
  # 앞 실행이 남긴 요청으로 다음 종료를 재시작으로 착각하지 않는다.
  rm -f "$RESTART_FILE"
  log "pid $$: Orca 본체($INSTALLED_APP) 종료를 ${POLL_SECONDS}초 간격으로 기다린다. 대상: $(cat "$TARGET_FILE")"

  while orca_main_running; do
    # 대상 파일을 다시 쓰면 기한도 그때부터 다시 센다.
    if (( $(date +%s) - $(stat -f %m "$TARGET_FILE") > MAX_WAIT_SECONDS )); then
      log "${MAX_WAIT_SECONDS}초가 지나도 Orca 가 종료되지 않았다. 설치하지 않고 끝낸다."
      rm -f "$TARGET_FILE"
      exit 0
    fi
    sleep "$POLL_SECONDS"
  done
  # 종료할 때 공식 업데이터(ShipIt)가 앱을 바꾸는 중이면 끝날 때까지 기다린다(최대 2분).
  for _ in $(seq 1 24); do
    pgrep -f "ShipIt" >/dev/null 2>&1 || break
    log "ShipIt 이 돌고 있다. 끝나기를 기다린다."
    sleep 5
  done

  local app version
  app="$(cat "$TARGET_FILE")"
  rm -f "$TARGET_FILE"
  version="$(app_version "$app")"
  log "Orca 본체가 종료되었다. 설치한다: $app ($version)"
  if [[ "$(app_version "$INSTALLED_APP")" == "$version" ]]; then
    log "이미 $version 이 설치되어 있다. 아무것도 하지 않는다."
    reopen_if_requested
    exit 0
  fi
  if "$SWAP_SH" install --yes "$app" >>"$LOG_FILE" 2>&1; then
    log "설치 성공: $version"
    rm -f "$READY_FILE"
    notify "Orca $version 설치됨. 다음 실행 때 키체인 창이 뜨면 '항상 허용'을 누른다."
    reopen_if_requested
  else
    log "설치 실패. 위 swap 로그를 본다."
    rm -f "$READY_FILE"
    notify "Orca $version 자동 설치 실패. 로그: $LOG_FILE"
    reopen_if_requested
    exit 1
  fi
}

mkdir -p "$(dirname "$LOG_FILE")"
if [[ "${1:-}" == --detached ]]; then
  wait_and_install
  exit
fi

APP="${1:?빌드한 앱 경로를 준다. 예: install-when-quit.sh ~/data/orca/local-build/Orca-1.4.283-cmdhints.app}"
[[ -d "$APP" ]] || { echo "앱이 없다: $APP" >&2; exit 1; }
APP="$(cd "$APP" && pwd)"
VERSION="$(app_version "$APP")"
if [[ "$(app_version "$INSTALLED_APP")" == "$VERSION" ]]; then
  log "이미 $VERSION 이 설치되어 있다. 기다리지 않는다: $APP"
  echo "이미 $VERSION 이 설치되어 있다."
  exit 0
fi

echo "$APP" >"$TARGET_FILE.tmp" && mv "$TARGET_FILE.tmp" "$TARGET_FILE"
write_ready_file "$VERSION" "$APP"
log "준비 파일을 썼다: $READY_FILE ($VERSION)"
pid="$(waiter_pid)"
if [[ -n "$pid" ]]; then
  log "이미 기다리는 인스턴스(pid $pid)가 있다. 대상만 바꾼다: $APP ($VERSION)"
  echo "이미 기다리는 인스턴스(pid $pid)가 있다. 대상을 $VERSION 으로 바꿨다."
  exit 0
fi
rm -f "$PID_FILE"

# 새 세션으로 떼어야 Orca 가 종료할 때 터미널의 프로세스 그룹과 함께 죽지 않는다.
nohup perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV or die "exec: $!"' "$SELF" --detached </dev/null >>"$LOG_FILE" 2>&1 &
for _ in 1 2 3 4 5 6 7 8 9 10; do
  pid="$(waiter_pid)"
  [[ -n "$pid" ]] && break
  sleep 0.2
done
echo "기다리기 시작했다(pid ${pid:-?}). 로그: $LOG_FILE"
