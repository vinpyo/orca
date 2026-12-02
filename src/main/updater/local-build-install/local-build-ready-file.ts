import { existsSync, readFileSync } from 'node:fs'
import { compareVersions, isValidVersion } from '../releases/updater-fallback'
import type { LocalBuildInstallPaths } from './local-build-install-paths'

export type LocalBuildReadyOffer = { version: string; appPath: string }

/**
 * Returns the build install-when-quit.sh is waiting to install, or null when there is nothing to offer:
 * no or malformed ready.json, a version not newer than `currentVersion`, a missing app, or no live waiter.
 */
export function readLocalBuildReadyOffer(
  paths: LocalBuildInstallPaths,
  currentVersion: string
): LocalBuildReadyOffer | null {
  const offer = parseReadyFile(paths.readyFile)
  if (
    !offer ||
    compareVersions(offer.version, currentVersion) <= 0 ||
    !existsSync(offer.appPath) ||
    !isWaiterAlive(paths.waiterPidFile)
  ) {
    return null
  }
  return offer
}

function parseReadyFile(file: string): LocalBuildReadyOffer | null {
  let raw: unknown
  try {
    raw = JSON.parse(readFileSync(file, 'utf8'))
  } catch {
    return null
  }
  if (typeof raw !== 'object' || raw === null || !('version' in raw) || !('appPath' in raw)) {
    return null
  }
  const { version, appPath } = raw
  if (typeof version !== 'string' || !isValidVersion(version) || typeof appPath !== 'string') {
    return null
  }
  return { version, appPath }
}

function isWaiterAlive(pidFile: string): boolean {
  let pid: number
  try {
    pid = Number.parseInt(readFileSync(pidFile, 'utf8').trim(), 10)
  } catch {
    return false
  }
  if (!Number.isInteger(pid) || pid <= 0) {
    return false
  }
  try {
    process.kill(pid, 0)
    return true
  } catch (error) {
    return error instanceof Error && 'code' in error && error.code === 'EPERM'
  }
}
