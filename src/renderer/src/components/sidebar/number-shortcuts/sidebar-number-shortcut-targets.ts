import { useAppStore } from '@/store'
import { selectIsSleepingWorktree } from '../workspace-actions/sleep/use-worktree-sleep-state'
import {
  getVisibleWorktreeShortcutTargets,
  type VisibleWorktreeShortcutTarget
} from '../worktree-list/listing/visible-worktrees'

/** The digit ranges that number sidebar rows, in the order main resolves a shared chord. */
export const SIDEBAR_NUMBER_SHORTCUT_ACTION_IDS = [
  'workspace.selectByIndex',
  'bot.selectByIndex'
] as const

export type SidebarNumberShortcutActionId = (typeof SIDEBAR_NUMBER_SHORTCUT_ACTION_IDS)[number]

/** A bot row as the Bots section lists it; `open` does what clicking the row does. */
export type BotNumberShortcutTarget = {
  entryKey: string
  open: () => void
}

// null while the Bots section is unmounted; [] while it is folded or searching.
let publishedBotTargets: readonly BotNumberShortcutTarget[] | null = null

export function setBotNumberShortcutTargets(
  targets: readonly BotNumberShortcutTarget[] | null
): void {
  publishedBotTargets = targets
}

/** The listed bot rows `bot.selectByIndex` addresses, in shown order. */
export function getBotNumberShortcutTargets(): readonly BotNumberShortcutTarget[] {
  return publishedBotTargets ?? []
}

/** The awake workspace-list rows `workspace.selectByIndex` addresses, in shown order; sleeping rows get no number. */
export function getWorkspaceNumberShortcutTargets(): VisibleWorktreeShortcutTarget[] {
  const state = useAppStore.getState()
  return getVisibleWorktreeShortcutTargets().filter(
    (target) => !selectIsSleepingWorktree(state, target.id)
  )
}

export function workspaceRowNumberHintKey(rowKey: string): string {
  return `row:${rowKey}`
}

export function botRowNumberHintKey(entryKey: string): string {
  return `bot:${entryKey}`
}

/** The keys the range's rows render their numbers under, by shortcut index; null where no row is mounted. */
export function getSidebarNumberHintKeys(
  actionId: SidebarNumberShortcutActionId
): (string | null)[] {
  if (actionId === 'bot.selectByIndex') {
    return getBotNumberShortcutTargets().map((target) => botRowNumberHintKey(target.entryKey))
  }
  return getWorkspaceNumberShortcutTargets().map((target) =>
    target.rowKey ? workspaceRowNumberHintKey(target.rowKey) : null
  )
}
