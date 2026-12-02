import { dialog } from 'electron'

// Local cmdhints builds are replaced by ~/data/orca/local-build (weekly build + install-when-quit), not the in-app updater.
export const LOCAL_BUILD_MANAGES_UPDATES = true

export function showLocalBuildUpdatesNotice(): void {
  void dialog.showMessageBox({
    type: 'info',
    message: 'Local build: in-app updates are off',
    detail:
      'This Orca is a local build. The weekly automation in ~/data/orca/local-build builds new releases. When a build is ready, Orca shows a Restart to Update card.'
  })
}
