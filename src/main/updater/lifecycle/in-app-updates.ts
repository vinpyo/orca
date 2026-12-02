import { app } from 'electron'
import { LOCAL_BUILD_MANAGES_UPDATES } from '../local-build-updates'

export function inAppUpdatesOff(): boolean {
  return !app.isPackaged || LOCAL_BUILD_MANAGES_UPDATES
}
