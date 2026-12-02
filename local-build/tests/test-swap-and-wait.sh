#!/usr/bin/env bash
# swap.sh 와 install-when-quit.sh 를 가짜 경로로 시험한다. 실제 /Applications 와 데이터 폴더는 건드리지 않는다.
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"
LIVE_BACKUP_ROOT="${LIVE_BACKUP_ROOT:-$HOME/data/orca/local-build/backup}"
T="$(mktemp -d "${TMPDIR:-/tmp}/orca-swap-test.XXXX")"
export BASE_DIR="$T/base" INSTALLED_APP="$T/Applications/Orca.app" USER_DATA="$T/userdata" BACKUP_ROOT="$T/base/backup"
mkdir -p "$BASE_DIR/logs" "$T/Applications" "$USER_DATA" "$BACKUP_ROOT"
pass=0; fail=0
ok() { echo "PASS $*"; pass=$((pass+1)); }
ng() { echo "FAIL $*"; fail=$((fail+1)); }
check() { local name="$1"; shift; if "$@"; then ok "$name"; else ng "$name"; fi; }
ver() { /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$1/Contents/Info.plist"; }

make_app() { # make_app <경로> <버전>
  mkdir -p "$1/Contents/MacOS"
  cp /bin/sleep "$1/Contents/MacOS/Orca"
  cat >"$1/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Orca</string><key>CFBundleIdentifier</key><string>test.orca.fake</string><key>CFBundleShortVersionString</key><string>$2</string></dict></plist>
PL
  codesign -s - --force --deep "$1" >/dev/null 2>&1
}

make_app "$INSTALLED_APP" 1.0.0
make_app "$BASE_DIR/Orca-1.0.1-cmdhints.app" 1.0.1
make_app "$BASE_DIR/Orca-1.0.2-cmdhints.app" 1.0.2
echo data >"$USER_DATA/x"

# 백업 정리: 가장 오래된 폴더에 공식 서명 앱(클론)을 두고, 오래된 폴더 4개를 더 둔다.
# 실제 공식 앱 백업이 없으면, ad-hoc 서명 가짜 앱을 공식 앱으로 본다(TeamIdentifier=not set).
OFFICIAL_SRC="$(ls -d "$LIVE_BACKUP_ROOT"/*/Orca-official.app 2>/dev/null | head -1 || true)"
mkdir -p "$BACKUP_ROOT/20200101-000000"
if [[ -n "$OFFICIAL_SRC" ]]; then
  cp -cR "$OFFICIAL_SRC" "$BACKUP_ROOT/20200101-000000/Orca-official.app"
else
  make_app "$BACKUP_ROOT/20200101-000000/Orca-official.app" 0.1.0
  export OFFICIAL_TEAM_ID="not set"
fi
for d in 20200102-000000 20200103-000000 20200104-000000 20200105-000000; do mkdir -p "$BACKUP_ROOT/$d"; done

# 1) Orca 가 켜져 있으면 install --yes 가 거부한다.
"$INSTALLED_APP/Contents/MacOS/Orca" 600 & fake=$!
sleep 0.5
check "켜져 있으면 거부" bash -c '! "$0/swap.sh" install --yes "$1" >/dev/null 2>&1' "$SRC" "$BASE_DIR/Orca-1.0.1-cmdhints.app"
kill $fake; wait $fake 2>/dev/null || true

# 2) install --yes: 묻지 않고 설치, 데이터 폴더 백업 없음, 이전 앱 백업 있음.
"$SRC/swap.sh" install --yes "$BASE_DIR/Orca-1.0.1-cmdhints.app" </dev/null >"$T/install1.log" 2>&1 && ok "install --yes 성공" || { ng "install --yes"; cat "$T/install1.log"; }
check "설치 버전 1.0.1" test "$(ver "$INSTALLED_APP")" = 1.0.1
newest="$(ls -d "$BACKUP_ROOT"/2* | sort | tail -1)"
check "이전 앱 백업 1.0.0" test "$(ver "$newest/Orca-official.app")" = 1.0.0
check "데이터 폴더 백업 없음" test ! -e "$newest/userData"
check "staging 남지 않음" test ! -e "$INSTALLED_APP.swap-new" -a ! -e "$INSTALLED_APP.swap-old"

# 3) 앱 경로를 빼면 가장 높은 버전(1.0.2)을 설치한다. 백업 정리 확인.
sleep 1
"$SRC/swap.sh" install --yes </dev/null >"$T/install2.log" 2>&1 && ok "install --yes (기본 앱)" || { ng "install 기본 앱"; cat "$T/install2.log"; }
check "설치 버전 1.0.2" test "$(ver "$INSTALLED_APP")" = 1.0.2
kept="$(ls "$BACKUP_ROOT" | tr '\n' ' ')"
echo "  남은 백업: $kept"
check "백업 4개(최근 3 + 공식)" test "$(ls "$BACKUP_ROOT" | wc -l | tr -d ' ')" = 4
check "공식 백업 남음" test -d "$BACKUP_ROOT/20200101-000000/Orca-official.app"
check "오래된 빈 백업 지움" test ! -e "$BACKUP_ROOT/20200102-000000"

# 4) restore: 가장 최근 백업(1.0.1)으로 되돌린다. 데몬 질문에 y, 데이터 폴더는 백업에 없어 묻지 않는다.
printf 'y\n' | "$SRC/swap.sh" restore >"$T/restore.log" 2>&1 && ok "restore 성공" || { ng "restore"; cat "$T/restore.log"; }
check "restore 후 1.0.1" test "$(ver "$INSTALLED_APP")" = 1.0.1

# 5) install-when-quit: 같은 버전이면 기다리지 않는다.
export NOTIFY=0 POLL_SECONDS=1 LOG_FILE="$BASE_DIR/logs/auto-install.log"
# 다시 켜기는 실제 open 대신 기록만 남긴다.
printf '#!/bin/sh\necho "$@" >>"%s"\n' "$T/reopened" >"$T/reopen.sh"; chmod +x "$T/reopen.sh"
export REOPEN_CMD="$T/reopen.sh"
READY="$BASE_DIR/ready.json" RESTART="$BASE_DIR/restart-requested"
ready_field() { python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$READY" "$1"; }
wait_gone() { for _ in $(seq 1 30); do kill -0 "$1" 2>/dev/null || return 0; sleep 0.5; done; return 1; }
out="$("$SRC/install-when-quit.sh" "$BASE_DIR/Orca-1.0.1-cmdhints.app")"
check "같은 버전이면 안 기다림" grep -q "이미 1.0.1" <<<"$out"
check "pid 파일 없음" test ! -e "$BASE_DIR/auto-install.pid"

# 6) Orca 가 켜져 있는 동안 기다리고, 두 번째 호출은 새로 띄우지 않고 대상만 바꾼다. 종료되면 설치한다.
"$INSTALLED_APP/Contents/MacOS/Orca" 600 & fake=$!
sleep 0.5
"$SRC/install-when-quit.sh" "$BASE_DIR/Orca-1.0.1-cmdhints.app" >/dev/null 2>&1 || true   # 같은 버전 → 즉시 끝
out1="$("$SRC/install-when-quit.sh" "$BASE_DIR/Orca-1.0.0-x.app" 2>&1 || true)"
check "없는 앱은 거부" grep -q "앱이 없다" <<<"$out1"
make_app "$BASE_DIR/Orca-0.9.0-cmdhints.app" 0.9.0
out1="$("$SRC/install-when-quit.sh" "$BASE_DIR/Orca-0.9.0-cmdhints.app")"
pid1="$(cat "$BASE_DIR/auto-install.pid")"
check "첫 호출이 떠서 기다림" kill -0 "$pid1"
check "떼어 낸 프로세스 그룹(setsid)" test "$(ps -o pgid= -p "$pid1" | tr -d ' ')" = "$pid1"
check "준비 파일 0.9.0" test "$(ready_field version)" = 0.9.0
out2="$("$SRC/install-when-quit.sh" "$BASE_DIR/Orca-1.0.2-cmdhints.app")"
check "두 번째 호출은 대상만 바꿈" grep -q "대상을 1.0.2" <<<"$out2"
check "준비 파일 1.0.2 로 바뀜" test "$(ready_field version)" = 1.0.2
check "준비 파일 appPath" test "$(ready_field appPath)" = "$(cd "$BASE_DIR/Orca-1.0.2-cmdhints.app" && pwd)"
check "준비 파일 임시 파일 없음" bash -c '! ls "$0"/ready.json.tmp-* >/dev/null 2>&1' "$BASE_DIR"
check "같은 pid" test "$(cat "$BASE_DIR/auto-install.pid")" = "$pid1"
sleep 2
check "켜져 있는 동안 설치 안 함" test "$(ver "$INSTALLED_APP")" = 1.0.1
kill $fake; wait $fake 2>/dev/null || true
for _ in $(seq 1 30); do kill -0 "$pid1" 2>/dev/null || break; sleep 0.5; done
check "종료 뒤 인스턴스 끝남" bash -c '! kill -0 '"$pid1"' 2>/dev/null'
check "종료 뒤 1.0.2 설치" test "$(ver "$INSTALLED_APP")" = 1.0.2
check "pid 파일 지움" test ! -e "$BASE_DIR/auto-install.pid"
check "설치 뒤 준비 파일 지움" test ! -e "$READY"
check "재시작 요청 없으면 안 켬" test ! -e "$T/reopened"

# 7) 기한이 지나면 스스로 끝난다.
"$INSTALLED_APP/Contents/MacOS/Orca" 600 & fake=$!
sleep 0.5
MAX_WAIT_SECONDS=2 "$SRC/install-when-quit.sh" "$BASE_DIR/Orca-0.9.0-cmdhints.app" >/dev/null
pid2="$(cat "$BASE_DIR/auto-install.pid")"
for _ in $(seq 1 20); do kill -0 "$pid2" 2>/dev/null || break; sleep 0.5; done
check "기한 지나면 끝남" bash -c '! kill -0 '"$pid2"' 2>/dev/null'
check "기한 지나면 설치 안 함" test "$(ver "$INSTALLED_APP")" = 1.0.2
kill $fake; wait $fake 2>/dev/null || true

check "기한 지나면 준비 파일 지움" test ! -e "$READY"

# 8) 카드 버튼(재시작 요청)으로 끄면, 설치 뒤 새 앱을 다시 켜고 요청 파일을 지운다.
"$INSTALLED_APP/Contents/MacOS/Orca" 600 & fake=$!
sleep 0.5
"$SRC/install-when-quit.sh" "$BASE_DIR/Orca-1.0.1-cmdhints.app" >/dev/null
pid3="$(cat "$BASE_DIR/auto-install.pid")"
echo '{"version":"1.0.1"}' >"$RESTART"
kill $fake; wait $fake 2>/dev/null || true
wait_gone "$pid3" || true
check "재시작 요청: 1.0.1 설치" test "$(ver "$INSTALLED_APP")" = 1.0.1
check "재시작 요청: 다시 켬" test "$(cat "$T/reopened" 2>/dev/null)" = "$INSTALLED_APP"
check "재시작 요청 파일 지움" test ! -e "$RESTART"
check "재시작 요청: 준비 파일 지움" test ! -e "$READY"
rm -f "$T/reopened"

# 9) 앞 실행이 남긴 재시작 요청은 대기를 시작할 때 지운다. 그냥 끄면 다시 켜지 않는다.
echo stale >"$RESTART"
"$INSTALLED_APP/Contents/MacOS/Orca" 600 & fake=$!
sleep 0.5
"$SRC/install-when-quit.sh" "$BASE_DIR/Orca-1.0.2-cmdhints.app" >/dev/null
pid4="$(cat "$BASE_DIR/auto-install.pid")"
check "남은 재시작 요청 지움" test ! -e "$RESTART"
kill $fake; wait $fake 2>/dev/null || true
wait_gone "$pid4" || true
check "그냥 끄면: 1.0.2 설치" test "$(ver "$INSTALLED_APP")" = 1.0.2
check "그냥 끄면: 안 켬" test ! -e "$T/reopened"

# 10) 설치가 실패해도 재시작 요청이 있으면 지금 앱을 다시 켠다.
"$INSTALLED_APP/Contents/MacOS/Orca" 600 & fake=$!
sleep 0.5
SWAP_SH=/usr/bin/false "$SRC/install-when-quit.sh" "$BASE_DIR/Orca-1.0.1-cmdhints.app" >/dev/null
pid5="$(cat "$BASE_DIR/auto-install.pid")"
touch "$RESTART"
kill $fake; wait $fake 2>/dev/null || true
wait_gone "$pid5" || true
check "설치 실패: 1.0.2 그대로" test "$(ver "$INSTALLED_APP")" = 1.0.2
check "설치 실패: 다시 켬" test "$(cat "$T/reopened" 2>/dev/null)" = "$INSTALLED_APP"
check "설치 실패: 요청·준비 파일 지움" test ! -e "$RESTART" -a ! -e "$READY"
check "osascript 대화 창 코드 없음" bash -c '! grep -q "display dialog" "$0/install-when-quit.sh"' "$SRC"

echo "--- auto-install.log ---"; grep '^\[auto-install' "$LOG_FILE"
echo "결과: PASS $pass, FAIL $fail (시험 폴더 $T)"
(( fail == 0 )) && rm -rf "$T"
(( fail == 0 ))
