# Orca 로컬 빌드 (공식 릴리스 + ⌘ 번호 힌트)

로컬 빌드는 공식 릴리스 태그에 `local` 브랜치의 커밋을 얹은 arm64 빌드다. 지금 설치된 빌드는 `Orca-1.4.316-cmdhints.app`(태그 `local-v1.4.316`)이다.

## 브랜치와 포크

`local` 브랜치가 곧 패치 목록이다. 따로 둔 커밋 목록 파일(`patches.txt`)은 없앴다.

- `local` 은 공식 태그(지금은 `v1.4.324`) 위에 커밋을 쌓는다. 기준 태그는 `local` 의 `package.json` 버전이다. 패치 커밋은 이 버전을 바꾸지 않는다.
- `git log v<기준 버전>..local` 이 얹은 커밋을 보인다.
- 공개 포크 `vinpyo/orca` 의 `local` 브랜치가 이 브랜치를 보관한다. 빌드할 때마다 `build.sh` 가 force-with-lease 로 올린다.
- 포크의 `main` 은 원본 `stablyai/orca` 의 `main` 을 따라가게 둔다. 로컬 빌드는 포크의 `main` 을 쓰지 않는다. `local` 만 쓴다.
- 태그 `local-v<버전>` 은 각 빌드의 커밋을 가리킨다. `build.sh` 가 포크에 같이 올린다.
- 포크에 올리는 커밋의 author 와 committer 는 `vinpyo <164876777+vinpyo@users.noreply.github.com>` 이다. `build.sh` 는 다른 메일이 남아 있으면, 그 커밋을 이 계정으로 다시 쓴다.
- 원본 PR(stablyai/orca#49484)의 브랜치 `feat/cmd-number-hints` 는 이 흐름과 따로 둔다. `build.sh` 는 그 브랜치를 읽지도 올리지도 않는다.

`local` 의 커밋은 아래 다섯 개다(위에서부터 순서대로 얹는다).

1. `feat(sidebar): show Cmd/Ctrl+1–9 row numbers while held, and number bots`(PR stablyai/orca#49484 의 커밋): ⌘ 를 누르고 있는 동안 사이드바 행에 1–9 번호를 보인다.
2. `feat(sidebar): number bots on their own Mod+Alt+1–9 range, and skip sleeping workspaces`: 봇은 ⌘⌥1–9(`bot.selectByIndex`)로 따로 연다. ⌘ 를 누르면 워크트리에만, ⌘⌥ 를 누르면 봇에만 번호가 보인다. 잠든 워크트리(달 아이콘)는 번호를 받지 않는다. 잠든 워크트리는 ⌘1–9 이동 대상에서도 빠진다.
3. `chore(local-build): turn off the in-app updater ...`(로컬 빌드 전용): 앱 안 업데이트를 끈다. 아래 "앱 안 업데이트"에 설명이 있다. 이 커밋은 PR 브랜치에 넣지 않는다.
4. `chore(local-build): offer ready local builds through the update card`(로컬 빌드 전용): 준비된 로컬 빌드를 앱 안 업데이트 카드로 알린다. 아래 "로컬 빌드 업데이트 카드"에 설명이 있다. 이 커밋은 PR 브랜치에 넣지 않는다.
5. `chore(local-build): keep the local build scripts on the local branch`: 이 폴더(`local-build/`)를 더한다.

## 파일의 자리

스크립트와 이 README 는 저장소의 `local-build/` 에 있다. 런타임 파일은 `~/data/orca/local-build/` 에 있다.

- 저장소 쪽: `local` 을 체크아웃한 작업 공간 `~/orca/workspaces/orca/local-build-cmdhints` 의 `local-build/` 다. `build.sh` 는 이 작업 공간에서 rebase 하고 빌드한다.
- 실행 경로: `~/data/orca/local-build/` 의 `build.sh`, `swap.sh`, `install-when-quit.sh`, `precheck-new-release.sh`, `README.md`, `tests/test-swap-and-wait.sh`, `scripts/` 는 저장소 쪽 같은 파일을 가리키는 심볼릭 링크다. 그래서 `~/data/orca/local-build/install-when-quit.sh` 같은 경로를 그대로 쓴다.
- 런타임 파일: 빌드한 앱, `logs/`, `backup/`, `ready.json`, `auto-install.pid`, `auto-install.target`, `restart-requested` 는 `~/data/orca/local-build/` 에 남는다. 이 파일은 저장소에 올리지 않는다.

rebase 가 충돌로 멈춘 동안에는, 작업 공간에 `local-build/` 폴더가 없을 수 있다. rebase 가 이 폴더를 더하는 커밋을 아직 얹지 않았기 때문이다. 그동안 `~/data/orca/local-build/` 의 링크는 끊긴다. 충돌을 고칠 때는 작업 공간에서 git 명령을 직접 쓴다.

## 버전별 충돌 기록

아래 커밋 해시는 이 Mac 의 저장소에만 있는 옛 브랜치(`local-build/cmdhints-v<버전>`)의 해시다.

- v1.4.279: 봇 번호 커밋이 `src/shared/keybindings/definitions.ts` 에서 충돌했다. v1.4.279 가 `DIGIT_INDEX_ACTION_IDS` 를 `definitions-support.ts` 로 옮겼기 때문이다. `bot.selectByIndex` 를 `definitions-support.ts` 의 목록에 넣어 고쳤다. 고친 커밋은 4b2fb3f1a01 이다.
- v1.4.283: 번호 힌트 커밋이 두 파일에서 충돌했다. 고친 커밋은 46d3d6f9326 이다.
  - `SidebarBotsSection.tsx`: v1.4.283 은 `BOT_MENU_ROW` 를 `BotSidebarNewMenu.tsx` 로 옮겼다. 두 쪽의 import 를 모두 남기고 `BOT_MENU_ROW` 는 뺐다.
  - `use-selection.ts`: v1.4.283 은 lineage 칩이 없으면 `chipKeysByIdentity` 를 읽지 않는다. 그 조건을 남기고, 번호 힌트가 쓰는 `renderedRows` 와 `rowKey` 를 썼다.
- v1.4.284: 충돌이 없었다. v1.4.284 는 네이티브 도우미 `Orca Menu Bar.app` 을 더했다. electron-builder 는 이 도우미가 없으면 멈춘다. 그래서 `build.sh` 에 `native-menu-bar` 단계를 더했다.
- 2026-12-02: 커밋 목록 파일 대신 `local` 브랜치를 쓴다. 이때 커밋 네 개의 author 와 committer 를 포크 계정으로 다시 썼다. 트리는 바뀌지 않았다.
- v1.4.293: 커밋 세 개가 충돌했다. 각 충돌에서 v1.4.293 의 코드를 남기고, 패치의 변경만 다시 얹었다.
  - 번호 힌트 커밋, `BotRow.tsx`: v1.4.293 은 봇 공유(`BotShareMark`, `BotTeamShareDialogHost`)를 더하고 행을 `<>...</>` 로 감쌌다. v1.4.293 의 코드를 남기고, `botRowNumberHintKey` import 와 `numberHintKey` prop 을 다시 넣었다.
  - 업데이트 끄기 커밋, `updater-menu-checks.ts`: v1.4.293 의 import(`ReleaseFeedPreflightError`, `UpdateCheckVariant`)를 남기고, `local-build-updates` import 를 더했다.
  - 업데이트 끄기 커밋, `updater-nudge.ts`: v1.4.293 은 넛지 관문에 `areBackgroundUpdateChecksEnabled()` 를 더했다. 관문을 `this.inAppUpdatesOff() || !this.areBackgroundUpdateChecksEnabled()` 로 고쳤다.
  - 업데이트 카드 커밋, `UpdateCardStateContent.tsx` 와 `UpdateDownloadCardContent.tsx`: v1.4.293 은 `automaticInstallHeld` prop 을 더했다. 이 prop 과 패치의 `localBuild` prop 을 둘 다 남겼다.
  - v1.4.293 은 Rust 도우미 `orca-sidecar` 와 `orca-terminal-host` 를 더했다. electron-builder 의 beforePack 이 cargo 로 이 도우미를 빌드한다. 그래서 `build.sh` 에 단계를 더하지 않았다.
  - 고친 뒤 `pnpm tc:node`, `pnpm tc:web`, 패치의 테스트 두 파일이 통과했다.
- v1.4.309: 커밋 두 개가 충돌했다.
  - 번호 힌트 커밋, `SidebarBotsSection.tsx`: v1.4.309 는 같은 자리에 `appStoreActions` 와 `bots-keyboard-cycle-publication` import 를 더했다. 이 import 와 패치의 `useBotNumberShortcutTargets` import 를 모두 남겼다.
  - 업데이트 끄기 커밋, `updater-nudge.ts`: v1.4.309 는 넛지 관문에서 `areBackgroundUpdateChecksEnabled()` 를 뺐다. 업데이트를 꺼도 `nudge.json` 의 rollout 플래그를 받기 위해서다. 관문을 `this.inAppUpdatesOff()` 로 고쳤다.
  - 로컬 빌드는 전과 같이 `nudge.json` 을 받지 않는다. 그래서 rollout 플래그는 빌드에 든 기본값이나 캐시에 남은 값을 쓴다. Orca 팀이 원격으로 끈 기능도 이 빌드에서는 꺼지지 않는다.
  - v1.4.309 는 `.gitignore` 에서 `.anti-slop-plugin/` 을 뺐다. 옛 빌드가 만든 이 폴더가 작업 공간에 남으면, `build.sh` 가 커밋하지 않은 변경으로 보고 멈춘다. 그래서 이 폴더를 작업 공간 밖으로 옮겼다.
  - 업데이터 테스트 네 파일이 로컬 빌드 스위치 때문에 실패했다. 이 파일에도 `LOCAL_BUILD_MANAGES_UPDATES` 를 `false` 로 mock 했다.
- v1.4.316: 커밋 세 개가 충돌하거나 깨졌다. v1.4.316 은 여러 창(봇 창, 프로젝트 창)과 단축키 라우팅을 바꿨다.
  - 번호 힌트 커밋, `main-window-shortcut-routing.ts`: v1.4.316 은 `before-input-event` 의 맨 앞에서 `event.defaultPrevented` 를 확인한다. 이 확인을 패치의 감싼 처리기로 옮기고, 그 안에서 `routeInput` 을 부른다.
  - 번호 힌트 커밋, `SidebarBotsSection.tsx`: v1.4.316 은 본문을 `SidebarBotsSectionContent.tsx` 로 옮겼다. `useBotNumberShortcutTargets` 호출과 import 를 그 파일로 옮겼다. 대상은 전과 같이 `entries` 다. 접힌 폴더 안의 봇은 `entries` 에 없다.
  - 번호 힌트 커밋, `sidebar/index.tsx`: v1.4.316 의 import 와 섹션 순서 코드를 남기고, `useSidebarNumberHintKeys` 를 다시 넣었다.
  - 번호 힌트 커밋, `use-selection.ts` 와 `visible-worktrees.ts`: v1.4.316 은 단축키 대상을 `buildShortcutTargetsFromRenderedRows` 로 만든다. 이 함수가 워크트리 행과 폴더 행에 `rowKey` 를 넣게 고쳤다. 프로젝트 창 표시 행(`focusWindowKey`)에는 `rowKey` 가 없다. 그래서 이 행은 ⌘ 번호를 받지만 번호가 보이지 않는다.
  - 번호 힌트 커밋과 봇 번호 커밋, `workspace-shortcut-ipc-bridge.ts`: v1.4.316 은 처리기를 내보내는 함수로 나눴다. `jumpToWorktreeIndexFromShortcut` 이 `getWorkspaceNumberShortcutTargets()` 를 읽게 하고, `jumpToBotIndexFromShortcut` 을 더했다. 보조 창 라우터(`secondary-window-shortcut-routing.ts`)에도 `jumpToBotIndex` 를 더했다.
  - 봇 번호 커밋, 키 반복: v1.4.316 은 반복 키 처리를 `window-shortcut-dispatch.ts` 로 옮겼다. `jumpToBotIndex` 의 반복도 그 파일에서 막는다. `window-shortcut-policy.ts` 는 lint 의 300줄 제한에 걸려서 봇 범위 확인을 한 줄로 줄였다.
  - 업데이트 카드 커밋: v1.4.316 은 `quitAndInstall` 이 `QuitAndInstallAdmission` 을 돌려주게 바꿨다. `requestRestart` 는 카드를 띄우지 않았으면 `null` 을, 카드가 사라졌으면 거절(`version-mismatch`)을, Orca 를 끄면 `{ accepted: true }` 를 돌려준다. 종료 확인에서 취소하면, 렌더러는 전과 같이 `window:unload-prevented` 로 알게 된다.
  - v1.4.316 은 봇 창에서 ⌘1–9 가 봇 행을 열게 했다(`useBotWindowShortcutTargetsSync`). 이 기능은 패치의 `bot.selectByIndex` 와 따로 있다. 둘 다 남겼다.
  - 새 업데이터 테스트 두 파일(`electron-updater-proxy-session.test.ts`, `updater-mac-deferred-restart.test.ts`)이 로컬 빌드 스위치 때문에 실패했다. 이 파일에도 `LOCAL_BUILD_MANAGES_UPDATES` 를 `false` 로 mock 했다.
- v1.4.324: 커밋 다섯 개가 충돌하거나 깨졌다. v1.4.324 는 봇 파일을 기능 폴더로 옮기고, 업데이터의 상속 클래스를 작은 객체들로 나눴다.
  - 번호 힌트 커밋, 봇 파일: v1.4.324 는 `SidebarBotsSectionContent.tsx`, `BotRow.tsx`, `BotSidebarRow.tsx` 를 `bots/sidebar/` 아래로 옮겼다. v1.4.324 의 import 를 남기고, 패치의 import 와 호출을 다시 넣었다. `use-bot-number-shortcut-targets.ts` 도 `bots/sidebar/ordering/` 으로 옮겼다.
  - 번호 힌트 커밋, `visible-worktrees.ts`: v1.4.324 는 폴더 행에 `lineageGroupKey` 를 더했다. 이 값과 패치의 `rowKey` 를 모두 남겼다.
  - 번호 힌트 커밋, `virtual-row-dispatch.tsx`: 고정한 폴더 행의 번호 키가 단축키 대상의 `rowKey` 와 달라서 번호가 보이지 않았다. 두 곳이 모두 `workspaceRowKey` 를 쓰게 고쳤다. 이 결함은 v1.4.316 빌드에도 있다.
  - 봇 번호 커밋, `browser-guest-shortcut-dispatch.ts`: v1.4.324 는 긴 `else if` 를 `sendOrcaAction` 으로 나눴다. `jumpToBotIndex` 를 이 함수에 넣었다.
  - 봇 번호 커밋, 대화 상자: v1.4.324 는 대화 상자가 열려 있으면 ⌘1–9 이동을 막는다(`isModalBackdropShown`). 봇 이동과 번호 표시에도 같은 조건을 넣었다.
  - 봇 번호 커밋, `sidebar-number-shortcut-targets.ts`: `selectIsSleepingWorktree` 가 `@/lib/workspace/sleep/` 으로 옮겨져서 import 를 고쳤다.
  - 업데이트 끄기 커밋: 관문 5곳이 `update-checks.ts`, `chosen-build-checks.ts`, `update-check-monitors.ts`, `remote-server-updates.ts`, `updater-setup.ts` 로 옮겨졌다. 공통 부모 클래스가 없어져서, `inAppUpdatesOff()` 를 함수로 만들었다.
  - 업데이트 카드 커밋: `LocalBuildUpdaterSetup` 은 이제 `this.updater.status.send` 로 상태를 보낸다. 그래서 `UpdaterSetup` 의 `updater` 를 `protected` 로 바꿨다.
  - v1.4.324 는 패치가 mock 을 넣었던 업데이터 테스트 여섯 파일을 지웠다. 이 파일은 함께 지웠다. `restart-while-staging.test.ts` 와 `src/main/runtime/` 으로 옮겨진 `remote-server-updater-policy-gate.test.ts` 에 `LOCAL_BUILD_MANAGES_UPDATES` 를 `false` 로 mock 했다.
  - v1.4.324 는 Bun AOT 런타임(`orca-runtime`, CLI 와 데몬을 미리 컴파일한 실행 파일)을 앱에 넣을 수 있다. `ORCA_BUNDLED_BUN_AOT_RUNTIME` 이 없으면 넣지 않는다. 원본의 `build:mac` 도 기본값이 같다. `build.sh` 는 이 값을 주지 않는다.
  - 새 도우미 `orca-process-query` 는 electron-builder 의 beforePack 이 빌드한다. 그래서 `build.sh` 에 단계를 더하지 않았다.
  - Rust 도우미는 Cargo 1.101 이상이 필요하다(`trim-paths`). Homebrew 의 cargo 는 1.100 이어서 electron-builder 가 멈췄다. `build.sh` 에 `rust-toolchain` 단계를 더했다.

## 이 빌드가 공식 앱과 다른 점

- 서명: ad-hoc 서명이다(`Signature=adhoc`, `TeamIdentifier=not set`). identifier 는 공식 앱과 같은 `com.stablyai.orca` 다.
- 키체인: `orca Safe Storage` 키는 공식 서명만 허용한다. 그래서 새 빌드를 처음 실행할 때마다 키체인 창이 한 번 뜬다.
- macOS 권한: 손쉬운 사용, 화면 기록, 폴더 접근 같은 권한은 서명에 묶인다. 이 빌드에서는 그 권한을 다시 묻는다.
- SSH 원격 호스트: 이 빌드에는 `orcad-template` 이 없다. `orcad-template` 은 Orca 가 SSH 원격 호스트에 설치하는 서버 묶음이다. CI 가 9개 플랫폼에서 따로 만들기 때문에 이 Mac 에서는 만들 수 없다. 그래서 이 빌드에서는 SSH 원격 호스트에 연결하지 못한다. 로컬 워크트리와 터미널은 영향이 없다.
- 앱 안 업데이트: 1.4.284 부터 꺼져 있다. 새 릴리스는 아래 "자동 업데이트 흐름"으로 다시 빌드한다. 새 빌드가 준비되면, 앱 안 업데이트 카드가 그 빌드를 알린다.

## 앱 안 업데이트

로컬 빌드는 공식 업데이트를 확인하지 않는다. 업데이트는 주간 자동화가 맡는다. 3번 커밋이 아래와 같이 끈다.

- `src/main/updater/local-build-updates.ts` 의 `LOCAL_BUILD_MANAGES_UPDATES` 가 `true` 다.
- `src/main/updater/lifecycle/in-app-updates.ts` 의 `inAppUpdatesOff()` 는 개발 빌드이거나 이 값이 `true` 이면 `true` 를 돌려준다. updater 는 개발 빌드에서 쓰던 관문 5곳에서 이 함수를 쓴다.
- 그래서 시작할 때의 확인, 주기 확인, 깨어날 때의 확인, 넛지, 버전 고정 빌드, 자동 다운로드가 돌지 않는다. 업데이트 카드와 팝업도 뜨지 않는다.
- 메뉴나 설정에서 "업데이트 확인"을 누를 때, 준비된 로컬 빌드가 없으면 macOS 안내 창이 "Local build: in-app updates are off" 를 보인다. 준비된 로컬 빌드가 있으면, 아래 "로컬 빌드 업데이트 카드"를 다시 띄운다.
- 실제 업데이트 흐름을 시험하는 업데이터 테스트는 이 값을 `false` 로 mock 한다.

## 로컬 빌드 업데이트 카드

4번 커밋은 준비된 로컬 빌드를 공식 업데이트와 같은 카드("재시작해서 업데이트")로 알린다. 카드 제목은 "로컬 빌드 준비 완료"다. 코드는 `src/main/updater/local-build-install/` 에 있다.

Orca 와 `install-when-quit.sh` 는 `~/data/orca/local-build/` 의 파일 세 개로 소통한다.

- `ready.json`: `install-when-quit.sh` 가 설치할 앱을 정할 때 쓴다. 내용은 `{"version": "<버전>", "appPath": "<앱 경로>"}` 다. 기다리는 프로세스가 끝날 때 지운다.
- `auto-install.pid`: 기다리는 프로세스의 pid 다.
- `restart-requested`: 카드의 버튼이 쓴다. 기다리는 프로세스는 설치 뒤 이 파일을 보고 Orca 를 다시 켠다.

Orca 는 아래 조건이 모두 맞을 때만 카드를 띄운다.

- `ready.json` 의 버전이 지금 앱의 버전보다 높다.
- `appPath` 의 앱이 있다.
- `auto-install.pid` 의 프로세스가 살아 있다. 기다리는 프로세스가 없으면, 버튼을 눌러도 설치가 되지 않기 때문이다.

Orca 는 이 조건을 세 때에 확인한다. 업데이터를 설정할 때(앱 시작 뒤), 이 폴더의 `ready.json` 이나 `auto-install.pid` 가 바뀔 때(`fs.watch`), 창이 포커스를 받을 때다. 조건이 맞지 않게 되면, 카드를 닫는다.

카드의 "업데이트하려면 다시 시작하세요" 버튼은 아래 순서로 동작한다.

1. Orca 가 조건을 다시 확인한다. 조건이 맞지 않으면, 카드를 닫고 아무것도 하지 않는다. 공식 설치로 넘어가지 않는다.
2. Orca 가 `app.quit()` 으로 종료를 시작한다. 열린 작업의 종료 확인이 있으면, 그 확인을 그대로 거친다.
3. 종료가 진행되면(`will-quit`), Orca 가 `restart-requested` 를 쓴다. 종료 확인에서 취소하면, `will-quit` 가 오지 않으므로 파일을 쓰지 않는다. 버튼을 누른 때부터 10분이 지난 뒤의 종료는 재시작 요청으로 보지 않는다.
4. 기다리는 프로세스가 앱을 바꾸고 Orca 를 다시 켠다.

`ORCA_LOCAL_BUILD_DIR` 환경 변수는 이 폴더를 바꾼다. 개발 프로필에서 가짜 `ready.json` 으로 시험할 때 쓴다. 2026-12-01 의 확인 스크린샷은 `~/data/orca/local-build/shots-popup/` 에 있다.

## 자동 업데이트 흐름

주간 자동화가 아래 순서로 새 릴리스를 빌드하고 설치를 예약한다. Orca 는 켜 둔 채로 둔다.

1. `precheck-new-release.sh` 를 실행한다. 설치된 버전보다 새 공식 릴리스가 없으면, 여기서 끝낸다.
2. `build.sh latest` 를 실행한다. `build.sh` 는 `gh release view -R stablyai/orca` 로 최신 버전을 찾는다. 그다음 `git rebase --onto v<새 버전> v<기준 버전> local` 로 `local` 을 새 태그 위에 다시 쌓고 앱을 빌드한다. 빌드가 성공하면 `local` 과 태그 `local-v<새 버전>` 을 포크에 올린다.
3. `build.sh` 가 종료 코드 3 으로 끝나면, rebase 가 충돌한 것이다. 아래 "충돌을 고치기"를 따른다.
4. `build.sh` 가 종료 코드 4 로 끝나면, 빌드는 성공했고 포크 push 만 실패한 것이다. 앱은 설치해도 된다. `logs/<버전>/push.log` 를 보고 아래 "포크에 다시 올리기"를 따른다.
5. `install-when-quit.sh ~/data/orca/local-build/Orca-<버전>-cmdhints.app` 을 실행한다. 이 스크립트는 스스로 백그라운드로 떨어지고 곧바로 끝난다.
6. Orca 가 "로컬 빌드 준비 완료" 카드를 띄운다. 이 카드는 5 가 쓴 `ready.json` 을 읽는다.
7. 사용자가 카드의 버튼을 누르거나 Orca 를 종료(⌘Q)하면, 기다리던 프로세스가 `swap.sh install --yes <앱>` 을 실행한다.
8. 설치가 끝나면, macOS 알림이 "Orca <버전> 설치됨" 을 보인다. 사용자가 카드의 버튼으로 종료했으면, 기다리던 프로세스가 Orca 를 다시 켠다. ⌘Q 로 종료했으면, Orca 를 다시 켜지 않는다.
9. 키체인 창이 뜨면, 로그인 암호를 넣고 "항상 허용"을 누른다.

`build.sh` 의 규칙:

- 사용법은 `build.sh [--dry-run] <버전 | latest>` 다.
- `--dry-run` 은 rebase 만 시험한다. 임시 워크트리(detached HEAD)에서 `git rebase --onto v<새 버전> v<기준 버전> HEAD` 를 실행한다. 다시 쌓은 커밋이나 충돌 파일을 보이고, 임시 워크트리를 지운다. `local`, 작업 공간, 포크는 바꾸지 않는다. 충돌이 나면 3 으로 끝난다.
- 같은 버전의 앱(`Orca-<버전>-cmdhints.app`)이 이미 있으면, 다시 빌드하지 않고 0 으로 끝난다. 이때는 포크에 올리지 않는다. `FORCE=1` 이면 다시 빌드한다.
- 작업 공간은 `local` 브랜치여야 하고, 커밋하지 않은 변경이 없어야 한다. 아니면 멈춘다.
- rebase 전에 포크의 `local` 을 확인한다. 포크의 `local` 에 이 작업 공간의 `local` 에 없는 커밋이 있으면 멈춘다. force push 가 그 커밋을 지우기 때문이다. 확인한 값은 `logs/<버전>/fork-lease` 에 쓰고, push 의 force-with-lease 기대값으로 쓴다.
- rebase 의 committer 는 포크 계정이다. 다시 쌓은 커밋에 다른 메일이 있으면, 빌드 전에 포크 계정으로 다시 쓴다.
- 기준 버전과 새 버전이 같으면 rebase 하지 않는다. 새 버전이 기준 버전보다 낮으면 멈춘다.
- 빌드한 앱의 서명(`codesign --verify --deep --strict`)과 버전을 검사한다. 검사가 실패하면 0 이 아닌 코드로 끝난다.
- 빌드가 성공하면, 로컬 태그 `local-v<버전>` 을 HEAD 에 만든다. 그다음 `local` 과 그 태그를 한 번의 push(`--atomic`)로 포크에 올린다. push 는 `gh auth token --user vinpyo` 의 토큰을 `GH_TOKEN` 으로 넘기고, git 의 credential helper 를 `gh auth git-credential` 하나로 바꿔서 한다. 토큰은 URL 과 로그에 남지 않는다.
- `NO_PUSH=1` 이면 포크에 올리지 않는다. 이때 `logs/<버전>/fork-lease` 를 지우지 않는다. 나중에 "포크에 다시 올리기"로 올릴 때 이 파일의 값을 기대값으로 쓴다.
- 빌드 앱은 버전이 가장 높은 2개만 남긴다(`KEEP_APPS`).
- 마지막 줄은 `앱: <경로>` 다.

`install-when-quit.sh` 의 규칙:

- Orca 본체(`/Applications/Orca.app/Contents/MacOS/Orca`)가 끝나기를 5초 간격으로 확인한다.
- 이미 같은 버전이 설치되어 있으면, 아무것도 하지 않는다. 시작할 때와 설치하기 전에 두 번 확인한다.
- 이미 기다리는 프로세스(`auto-install.pid`)가 있으면, 새로 띄우지 않는다. 기다리는 프로세스가 설치할 앱(`auto-install.target`)만 바꾼다.
- 7일이 지나도 Orca 가 종료되지 않으면, 설치하지 않고 끝난다. 7일은 마지막으로 대상을 정한 때부터 센다.
- 대상을 정할 때 `ready.json` 을 쓴다. 임시 파일에 쓴 뒤 이름을 바꾸므로, Orca 가 반쯤 쓴 파일을 읽지 않는다. 기다리는 프로세스는 끝날 때 `ready.json` 을 지운다.
- 기다리는 프로세스는 시작할 때 남은 `restart-requested` 를 지운다. 그래서 앞 실행이 남긴 파일이 다음 종료를 재시작으로 바꾸지 않는다.
- Orca 가 종료된 뒤 `restart-requested` 가 있으면, 그 파일을 지우고 `open -a /Applications/Orca.app` 으로 Orca 를 다시 켠다. 설치가 성공해도, 실패해도, 이미 같은 버전이어도 같다. 설치가 실패하면 기존 앱이 다시 켜진다.
- 이전 버전은 macOS 대화 창(`display dialog`)으로 준비를 알렸다. 지금은 대화 창을 띄우지 않는다. 그 일은 Orca 의 카드가 한다.
- 기다리는 프로세스는 새 세션(setsid)에서 돈다. 그래서 Orca 가 종료할 때 터미널과 함께 끝나지 않는다.
- 기다리는 프로세스는 설치할 때 자기 옆의 `swap.sh` 를 실행한다. rebase 충돌로 링크가 끊긴 동안 Orca 를 종료하면, 설치가 실패하고 기존 앱이 남는다.
- 로그는 `logs/auto-install.log` 에 남는다.

`swap.sh install --yes` 의 규칙:

- 묻지 않는다. Orca Agents 데몬은 그대로 둔다.
- 데이터 폴더는 백업하지 않는다. 지금 설치된 앱만 `backup/<시각>/Orca-official.app` 으로 복사한다. 이름은 restore 와 맞추려고 그대로 쓴다. 안의 앱은 공식 앱이 아닐 수 있다.

## 충돌을 고치기

1. 작업 공간 `~/orca/workspaces/orca/local-build-cmdhints` 로 간다.
2. 충돌 파일을 고친다. 충돌 파일 목록은 `~/data/orca/local-build/logs/<버전>/rebase.log` 의 끝에 있다.
3. `git add` 로 고친 파일을 올린다.
4. `git rebase --continue` 를 실행한다. 다음 커밋이 다시 충돌하면, 2 로 돌아간다. committer 가 git 설정의 메일로 남아도 된다. 5 의 `build.sh` 가 포크 계정으로 다시 쓴다.
5. `pnpm tc:web` 과 `pnpm tc:node` 를 실행한다.
6. `RESUME=1 ~/data/orca/local-build/build.sh <버전>` 을 실행한다. `RESUME=1` 은 태그를 다시 받지 않고 rebase 도 하지 않는다. 지금 HEAD 로 빌드하고 포크에 올린다.
7. 이 README 의 "버전별 충돌 기록"에 고친 내용을 적고 커밋한다. 다음 빌드가 이 커밋을 포크에 올린다.

고친 커밋은 `local` 에 남는다. 그래서 다음 릴리스에서 같은 충돌이 다시 나지 않는다.

## 포크에 다시 올리기

`build.sh` 가 종료 코드 4 로 끝났을 때 쓴다.

1. `logs/<버전>/push.log` 에서 실패 원인을 본다.
2. 원인을 고친다. 예: `gh auth login` 으로 vinpyo 계정을 다시 로그인한다.
3. 작업 공간에서 아래 명령을 실행한다. `<기대값>` 은 `logs/<버전>/fork-lease` 의 내용이다. 내용이 비어 있으면, 포크에 `local` 이 없다는 뜻이다.

```sh
GH_TOKEN="$(gh auth token --user vinpyo)" git -c credential.helper= -c 'credential.helper=!gh auth git-credential' \
  push --atomic --force-with-lease=refs/heads/local:<기대값> https://github.com/vinpyo/orca.git \
  refs/heads/local:refs/heads/local +refs/tags/local-v<버전>:refs/tags/local-v<버전>
```

## 손으로 설치하기

1. Orca 를 완전히 종료한다(⌘Q).
2. 터미널(Orca 밖의 Terminal.app)에서 `~/data/orca/local-build/swap.sh install [앱 경로]` 을 실행한다. 앱 경로를 빼면, 버전이 가장 높은 빌드 앱을 설치한다. 스크립트는 데이터 폴더와 지금 설치된 앱을 `backup/<시각>/` 에 복사한 뒤 앱을 바꾼다.
3. Orca 를 실행한다.
4. 키체인 창이 뜨면, 로그인 암호를 넣고 "항상 허용"을 누른다.
5. ⌘ 를 길게 누른다. 깨어 있는 워크트리 행에 1–9 번호가 보이는지 확인한다.
6. ⌘⌥ 를 길게 누른다. 봇 행에 1–9 번호가 보이는지 확인한다.

두 install 모드 모두 앱을 같은 방법으로 바꾼다. 먼저 새 앱을 `/Applications/Orca.app.swap-new` 로 복사한다. 그다음 이름 바꾸기 두 번으로 바꾼다. 그래서 앱이 없는 시간은 이름 바꾸기 두 번 사이뿐이다.

## 되돌리기

1. Orca 를 완전히 종료한다(⌘Q).
2. `~/data/orca/local-build/swap.sh restore [백업 폴더]` 를 실행한다. 백업 폴더를 빼면, 가장 최근 백업의 `Orca-official.app` 을 `/Applications/Orca.app` 으로 되돌린다.
3. 스크립트가 데이터 폴더도 되돌릴지 물으면, 되돌릴 때만 `y` 를 넣는다. 되돌리면 지금 데이터 폴더는 백업 폴더 안 `userData-replaced-<시각>` 으로 옮겨 둔다.

가장 최근 백업은 바로 앞 로컬 빌드일 수 있다. 공식 서명 앱으로 되돌리려면, 공식 앱 백업 폴더를 인자로 준다. 2026-11-30 에 공식 앱 백업은 `backup/20261127-155923/`(공식 1.4.277, `TeamIdentifier=6CX3WHS9HZ`)이다.

`swap.sh install` 은 백업 폴더를 최근 3개만 남긴다(`KEEP_BACKUPS`). 단, 공식 서명 앱이 든 가장 오래된 백업 폴더 하나는 항상 남긴다. `backup/20261127-155739/` 는 sudo 로 만들어져 root 소유다. 그래서 스크립트가 지우지 못하고 경고만 남긴다.

## 시험

`tests/test-swap-and-wait.sh` 는 `swap.sh` 와 `install-when-quit.sh` 를 가짜 경로(임시 폴더의 가짜 `Orca.app`)로 시험한다. 실제 `/Applications` 와 데이터 폴더는 건드리지 않는다.

- 시험은 자기 위 폴더의 `swap.sh` 와 `install-when-quit.sh` 를 쓴다. 저장소 쪽에서 실행해도, `~/data/orca/local-build/tests/` 의 링크로 실행해도 된다.
- 시험은 환경 변수 `BASE_DIR`, `INSTALLED_APP`, `USER_DATA`, `BACKUP_ROOT`, `LOG_FILE`, `POLL_SECONDS`, `MAX_WAIT_SECONDS`, `NOTIFY=0`, `REOPEN_CMD` 로 경로와 시간을 바꾼다. `REOPEN_CMD` 는 `open -a` 대신 다시 켜기를 기록만 하는 스크립트다.
- 백업 정리 시험은 `~/data/orca/local-build/backup/` 의 공식 앱 백업 하나를 복제해서 쓴다(`LIVE_BACKUP_ROOT` 로 바꾼다). 공식 앱 백업이 없으면, ad-hoc 서명 가짜 앱을 공식 앱으로 본다(`OFFICIAL_TEAM_ID="not set"`).
- 시험은 `ready.json` 의 내용, 재시작 요청이 있을 때와 없을 때, 남은 재시작 요청, 설치 실패 때의 다시 켜기를 확인한다.

2026-12-02 결과는 PASS 44, FAIL 0 이다(`~/data/orca/local-build/logs/test-swap-and-wait-local-branch.out`).

## 빌드 환경

- 이 Mac 에는 Xcode 가 없다. Swift 도우미 4개는 `--single-arch` 로 arm64 만 빌드한다. `computer-macos` 와 `menu-bar-macos` 는 Command Line Tools 로 universal 빌드가 된다. `menu-bar-macos` 의 x86_64 쪽은 링크 경고(`libswiftCompatibilityPacks.a`)를 남긴다. 이 Mac 은 arm64 쪽만 쓴다.
- Rust 도우미(`orca-sidecar`, `orca-terminal-host`)는 `native/rust-toolchain.toml` 이 고정한 Rust 로 빌드한다. `build.sh` 의 `rust-toolchain` 단계가 rustup(Rust 버전 관리 도구)과 그 Rust 를 `~/data/orca/local-build/rust/` 에 설치한다. 홈 폴더의 `~/.cargo` 와 Homebrew 의 cargo 는 바꾸지 않는다.
- 각 단계의 로그는 `~/data/orca/local-build/logs/<버전>/` 에 남는다. `build.out` 은 `build.sh` 의 전체 출력이다. `rebase.log` 는 rebase 출력, `push.log` 는 포크 push 출력이다.

## 파일

저장소의 `local-build/`:

- `build.sh`: rebase, 빌드, 포크 push
- `swap.sh`: 설치와 되돌리기
- `install-when-quit.sh`: Orca 종료 뒤 자동 설치
- `precheck-new-release.sh`: 새 공식 릴리스가 있는지 확인
- `tests/test-swap-and-wait.sh`: 가짜 경로 시험
- `scripts/`: 1.4.279 개발 때 번호 힌트를 CDP 로 확인한 스크립트. `press-main.sh` 는 저장소 밖의 `main-eval.mjs`(`MAIN_EVAL`)가 있어야 돈다.

`~/data/orca/local-build/`:

- 위 파일의 심볼릭 링크
- `Orca-<버전>-cmdhints.app`: 빌드한 앱
- `rust/`: `build.sh` 가 쓰는 rustup 과 Rust
- `logs/<버전>/`: 각 빌드의 단계별 로그와 `codesign.txt`
- `logs/auto-install.log`: 자동 설치 로그
- `backup/`: `swap.sh install` 이 만드는 백업
- `shots-v2/`, `shots-popup/`: 확인 스크린샷
- `ready.json`, `auto-install.pid`, `auto-install.target`, `restart-requested`: 위 "로컬 빌드 업데이트 카드"의 파일
- `spec*.md`, `tests/last-run.txt`, `keybindings.json.bak-*`: 작업 기록. 저장소에 올리지 않는다.
