import { app } from 'electron'
import { watch, type FSWatcher } from 'node:fs'
import type {
  QuitAndInstallAdmission,
  UpdateStatus
} from '../../../shared/updater/update-status-types'
import {
  resolveLocalBuildInstallPaths,
  type LocalBuildInstallPaths
} from './local-build-install-paths'
import { readLocalBuildReadyOffer, type LocalBuildReadyOffer } from './local-build-ready-file'
import { writeLocalBuildRestartRequest } from './local-build-restart-request'

type PublishStatus = (status: UpdateStatus, options?: { force?: boolean }) => void

const REFRESH_DEBOUNCE_MS = 300
// A quit vetoed by a close guard must not turn a much later ordinary quit into a restart.
const RESTART_REQUEST_TTL_MS = 10 * 60 * 1000

/** Offers a local build that install-when-quit.sh waits to install as the updater's "Restart to Update" card. */
export class LocalBuildInstallOffer {
  private publish: PublishStatus | null = null
  private offer: LocalBuildReadyOffer | null = null
  private watcher: FSWatcher | null = null
  private refreshTimer: ReturnType<typeof setTimeout> | null = null
  private restartRequestedAt: number | null = null

  constructor(
    private readonly paths: LocalBuildInstallPaths = resolveLocalBuildInstallPaths(),
    private readonly currentVersion: () => string = () => app.getVersion()
  ) {}

  /** Idempotent. Checks now, on ready-file changes and on window focus. */
  start(publish: PublishStatus): void {
    if (this.publish) {
      return
    }
    this.publish = publish
    this.refresh()
    this.watchFolder()
    app.on('browser-window-focus', () => this.refresh())
    app.on('will-quit', () => this.handleWillQuit())
  }

  /** Re-shows the card for a menu "Check for Updates". Returns false when no build is ready. */
  showFromMenu(): boolean {
    if (!this.publish) {
      return false
    }
    this.refresh()
    if (!this.offer) {
      return false
    }
    this.publish({ state: 'checking', userInitiated: true })
    this.publish(this.offerStatus(this.offer), { force: true })
    return true
  }

  /** Quits Orca so the waiter installs and reopens it. Returns null when no local build card was shown. */
  requestRestart(): QuitAndInstallAdmission | null {
    const shown = this.offer !== null
    this.refresh()
    if (!this.offer) {
      // The waiter or ready file vanished under the card: refresh hid it; never fall through to the official install.
      return shown ? { accepted: false, reason: 'version-mismatch' } : null
    }
    this.restartRequestedAt = Date.now()
    app.quit()
    return { accepted: true }
  }

  private refresh(): void {
    if (!this.publish) {
      return
    }
    const previous = this.offer
    this.offer = readLocalBuildReadyOffer(this.paths, this.currentVersion())
    if (this.offer) {
      this.publish(this.offerStatus(this.offer))
    } else if (previous) {
      this.publish({ state: 'idle' })
    }
  }

  private offerStatus(offer: LocalBuildReadyOffer): UpdateStatus {
    return { state: 'downloaded', version: offer.version, source: 'local' }
  }

  private watchFolder(): void {
    try {
      this.watcher = watch(this.paths.dir, { persistent: false }, (_event, name) => {
        if (name === null || name.startsWith('ready.json') || name.startsWith('auto-install.pid')) {
          this.scheduleRefresh()
        }
      })
      this.watcher.on('error', () => this.stopWatching())
    } catch {
      // No local-build folder on this machine: focus checks still pick up a later one.
      this.watcher = null
    }
  }

  private scheduleRefresh(): void {
    if (this.refreshTimer) {
      clearTimeout(this.refreshTimer)
    }
    this.refreshTimer = setTimeout(() => {
      this.refreshTimer = null
      this.refresh()
    }, REFRESH_DEBOUNCE_MS)
    this.refreshTimer.unref?.()
  }

  private stopWatching(): void {
    this.watcher?.close()
    this.watcher = null
    if (this.refreshTimer) {
      clearTimeout(this.refreshTimer)
      this.refreshTimer = null
    }
  }

  // will-quit fires only after every close guard let the quit through, and may fire twice.
  private handleWillQuit(): void {
    this.stopWatching()
    const requestedAt = this.restartRequestedAt
    if (requestedAt === null || !this.offer) {
      return
    }
    this.restartRequestedAt = null
    if (Date.now() - requestedAt > RESTART_REQUEST_TTL_MS) {
      return
    }
    try {
      writeLocalBuildRestartRequest(this.paths, this.offer.version)
    } catch (error) {
      console.warn('[local-build] could not write the restart request:', error)
    }
  }
}
