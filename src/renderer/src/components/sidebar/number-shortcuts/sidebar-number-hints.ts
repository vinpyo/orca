import { useSyncExternalStore } from 'react'
import {
  getSidebarNumberHintKeys,
  type SidebarNumberShortcutActionId
} from './sidebar-number-shortcut-targets'

const DIGIT_ADDRESSABLE_ROWS = 9

type ShownHints = {
  actionId: SidebarNumberShortcutActionId
  indexByKey: ReadonlyMap<string, number>
}

let shown: ShownHints | null = null
const listeners = new Set<() => void>()

function publish(next: ShownHints | null): void {
  if (next === shown) {
    return
  }
  shown = next
  for (const listener of listeners) {
    listener()
  }
}

/** Numbers the first nine rows of the range from the same list its 1–9 shortcut jumps through. */
export function showSidebarNumberHints(actionId: SidebarNumberShortcutActionId): void {
  const indexByKey = new Map<string, number>()
  getSidebarNumberHintKeys(actionId)
    .slice(0, DIGIT_ADDRESSABLE_ROWS)
    .forEach((key, index) => {
      if (key !== null) {
        indexByKey.set(key, index)
      }
    })
  publish({ actionId, indexByKey })
}

export function hideSidebarNumberHints(): void {
  publish(null)
}

/** The range whose numbers are shown, or null while hidden. */
export function shownSidebarNumberHintAction(): SidebarNumberShortcutActionId | null {
  return shown?.actionId ?? null
}

function subscribe(listener: () => void): () => void {
  listeners.add(listener)
  return () => listeners.delete(listener)
}

/** The 0-based shortcut index shown on this row, or null while hints are hidden or the row has none. */
export function useSidebarNumberHint(hintKey: string): number | null {
  return useSyncExternalStore(subscribe, () => shown?.indexByKey.get(hintKey) ?? null)
}
