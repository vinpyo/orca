import { renameSync, writeFileSync } from 'node:fs'
import type { LocalBuildInstallPaths } from './local-build-install-paths'

/** Writes the marker that tells install-when-quit.sh to reopen Orca after it installs. Throws on I/O failure. */
export function writeLocalBuildRestartRequest(
  paths: LocalBuildInstallPaths,
  version: string
): void {
  const temp = `${paths.restartRequestFile}.tmp-${process.pid}`
  writeFileSync(temp, `${JSON.stringify({ version, requestedAt: new Date().toISOString() })}\n`)
  renameSync(temp, paths.restartRequestFile)
}
