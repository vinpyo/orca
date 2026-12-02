import type { BrowserWindow } from 'electron'
import type {
  QuitAndInstallAdmission,
  UpdateCheckOptions
} from '../../../shared/updater/update-status-types'
import { UpdaterSetup, type UpdaterSetupOptions } from '../lifecycle/updater-setup'
import type { UpdateInstallTrigger } from '../lifecycle/updater-state'
import type { LocalBuildInstallOffer } from './local-build-install-offer'

/** Updater for local cmdhints builds: a ready local build takes over the update card, menu check and restart. */
export class LocalBuildUpdaterSetup extends UpdaterSetup {
  constructor(private readonly localBuildInstallOffer: LocalBuildInstallOffer) {
    super()
  }

  override setupAutoUpdater(mainWindow: BrowserWindow | null, opts?: UpdaterSetupOptions): void {
    super.setupAutoUpdater(mainWindow, opts)
    const { settings, status } = this.updater
    if (settings.installMode === 'interactive') {
      this.localBuildInstallOffer.start((next, options) => status.send(next, options))
    }
  }

  override checkForUpdatesFromMenu(options?: UpdateCheckOptions): void {
    if (!this.localBuildInstallOffer.showFromMenu()) {
      super.checkForUpdatesFromMenu(options)
    }
  }

  override quitAndInstall(
    trigger: UpdateInstallTrigger,
    isCurrentTeamRestart?: () => boolean
  ): QuitAndInstallAdmission {
    return (
      this.localBuildInstallOffer.requestRestart() ??
      super.quitAndInstall(trigger, isCurrentTeamRestart)
    )
  }
}
