#!/bin/zsh
# Usage: press-main.sh <digit> <modifiers...>  — sends <mods>+<digit> through the main window's real input path (before-input-event).
# Needs the dev main process inspector on 9229 (kill -USR1 <main pid>).
DIGIT=$1; shift
MODS=$(printf "'%s'," "$@")
node "${MAIN_EVAL:-$HOME/data/orca/cmd-number-hints/scripts/main-eval.mjs}" "(async () => {
  const { BrowserWindow } = require('electron')
  const w = BrowserWindow.getAllWindows().find((x) => !x.isDestroyed() && x.webContents.getURL().includes('localhost')).webContents
  const mods = [$MODS]
  const keyName = { meta: 'Meta', alt: 'Alt', shift: 'Shift', control: 'Control' }
  const held = []
  for (const m of mods) { held.push(m); w.sendInputEvent({ type: 'keyDown', keyCode: keyName[m], modifiers: [...held] }) }
  w.sendInputEvent({ type: 'keyDown', keyCode: '$DIGIT', modifiers: mods })
  await new Promise((r) => setTimeout(r, 80))
  w.sendInputEvent({ type: 'keyUp', keyCode: '$DIGIT', modifiers: mods })
  for (const m of [...mods].reverse()) { held.pop(); w.sendInputEvent({ type: 'keyUp', keyCode: keyName[m], modifiers: [...held] }) }
  return 'sent ' + mods.join('+') + '+$DIGIT'
})()"
