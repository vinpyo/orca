import { useEffect } from 'react'
import { useAppStore } from '@/store'
import { selectWorkspaceListOpen } from '@/components/app-rail/app-rail-layout'
import { addAppKeyListener, removeAppKeyListener } from '@/lib/keyboard/app-keyboard-router'
import { isModalBackdropShown } from '@/lib/overlay-interaction/visible-overlay'
import { shortcutPlatform } from '../../../app-shell/chrome/app-window-chrome'
import { heldDigitIndexAction } from '../../../../../shared/keybindings/digit-index-modifier-hold'
import {
  hideSidebarNumberHints,
  showSidebarNumberHints,
  shownSidebarNumberHintAction
} from './sidebar-number-hints'
import {
  SIDEBAR_NUMBER_SHORTCUT_ACTION_IDS,
  type SidebarNumberShortcutActionId
} from './sidebar-number-shortcut-targets'

// Long enough that a quick Cmd/Ctrl+digit or Cmd/Ctrl+C never flashes the numbers.
const HINT_DELAY_MS = 400
const MODIFIER_KEYS = new Set(['Meta', 'Control', 'Alt', 'Shift'])

/** Same gates the jump itself passes (workspace-shortcut-ipc-bridge), so a shown number always acts. */
function canShowHints(actionId: SidebarNumberShortcutActionId): boolean {
  const state = useAppStore.getState()
  // A hidden list has no rows to number.
  if (
    !selectWorkspaceListOpen(state) ||
    state.activeView !== 'terminal' ||
    state.activeModal === 'worktree-palette' ||
    isModalBackdropShown()
  ) {
    return false
  }
  if (actionId !== 'workspace.selectByIndex') {
    return true
  }
  // A focused floating panel routes the workspace digits to its own tabs.
  const focused = document.activeElement
  return !(focused instanceof Element && focused.closest('[data-floating-terminal-panel]'))
}

/** Shows sidebar row numbers while a 1–9 range's modifiers are held alone, switching ranges as modifiers are added or released. */
export function useSidebarNumberHintKeys(): void {
  useEffect(() => {
    let timer: ReturnType<typeof setTimeout> | null = null
    let pendingActionId: SidebarNumberShortcutActionId | null = null
    const cancel = (): void => {
      if (timer !== null) {
        clearTimeout(timer)
        timer = null
      }
      pendingActionId = null
      hideSidebarNumberHints()
    }
    const active = (): boolean => timer !== null || shownSidebarNumberHintAction() !== null
    const show = (actionId: SidebarNumberShortcutActionId): void => {
      if (canShowHints(actionId)) {
        showSidebarNumberHints(actionId)
      } else {
        hideSidebarNumberHints()
      }
    }
    const track = (actionId: SidebarNumberShortcutActionId | null): void => {
      if (actionId === null) {
        cancel()
        return
      }
      const shownActionId = shownSidebarNumberHintAction()
      // Already held past the delay, so a changed range shows its numbers at once.
      if (shownActionId !== null) {
        if (shownActionId !== actionId) {
          show(actionId)
        }
        return
      }
      pendingActionId = actionId
      if (timer === null) {
        timer = setTimeout(() => {
          timer = null
          if (pendingActionId !== null) {
            show(pendingActionId)
          }
        }, HINT_DELAY_MS)
      }
    }
    const held = (event: KeyboardEvent | PointerEvent): SidebarNumberShortcutActionId | null =>
      heldDigitIndexAction(
        SIDEBAR_NUMBER_SHORTCUT_ACTION_IDS,
        event,
        shortcutPlatform,
        useAppStore.getState().keybindings
      )
    const onKeyDown = (event: KeyboardEvent): void => {
      if (!MODIFIER_KEYS.has(event.key)) {
        cancel()
        return
      }
      if (!event.repeat) {
        track(held(event))
      }
    }
    const onKeyUp = (event: KeyboardEvent): void => {
      if (MODIFIER_KEYS.has(event.key)) {
        // Releasing one of several modifiers can leave another range held; after another key, it starts nothing.
        if (active()) {
          track(held(event))
        }
        return
      }
      // A digit's keyup after a jump keeps the numbers while the modifiers are still held.
      if (held(event) === null) {
        cancel()
      }
    }
    // A release while a page has focus never reaches this window; the next pointer move carries the real state.
    const onPointerMove = (event: PointerEvent): void => {
      if (active()) {
        track(held(event))
      }
    }
    const onVisibilityChange = (): void => {
      if (document.hidden) {
        cancel()
      }
    }
    // Observes only, so it runs first and still sees keys a later owner stops.
    addAppKeyListener('keydown', onKeyDown, { first: true })
    addAppKeyListener('keyup', onKeyUp, { first: true })
    const unsubscribeConsumed = window.api.ui.onModifierChordConsumed(cancel)
    window.addEventListener('blur', cancel)
    window.addEventListener('pointerdown', cancel, { capture: true })
    window.addEventListener('pointermove', onPointerMove, { capture: true, passive: true })
    document.addEventListener('visibilitychange', onVisibilityChange)
    return () => {
      removeAppKeyListener('keydown', onKeyDown)
      removeAppKeyListener('keyup', onKeyUp)
      unsubscribeConsumed()
      window.removeEventListener('blur', cancel)
      window.removeEventListener('pointerdown', cancel, { capture: true })
      window.removeEventListener('pointermove', onPointerMove, { capture: true })
      document.removeEventListener('visibilitychange', onVisibilityChange)
      cancel()
    }
  }, [])
}
