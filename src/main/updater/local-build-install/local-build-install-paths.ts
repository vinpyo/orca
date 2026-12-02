import { homedir } from 'node:os'
import { join } from 'node:path'

/** Files shared with ~/data/orca/local-build/install-when-quit.sh; see that folder's README.md. */
export type LocalBuildInstallPaths = {
  dir: string
  readyFile: string
  restartRequestFile: string
  waiterPidFile: string
}

/** ORCA_LOCAL_BUILD_DIR overrides the folder so dev profiles can test without the real waiter. */
export function resolveLocalBuildInstallPaths(
  env: NodeJS.ProcessEnv = process.env
): LocalBuildInstallPaths {
  const dir = env.ORCA_LOCAL_BUILD_DIR || join(homedir(), 'data', 'orca', 'local-build')
  return {
    dir,
    readyFile: join(dir, 'ready.json'),
    restartRequestFile: join(dir, 'restart-requested'),
    waiterPidFile: join(dir, 'auto-install.pid')
  }
}
