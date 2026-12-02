// Holds Meta, then adds Alt in one CDP session; records which rows are numbered at each step and screenshots.
const SHOTS = process.env.SHOTS ?? `${process.env.HOME}/data/orca/local-build/shots-v2`
const hints = (page) =>
  page.evaluate(() =>
    [...document.querySelectorAll('[data-sidebar-number-hint]')].map((e) => {
      const row = e.parentElement
      return `${e.dataset.sidebarNumberHint}:${e.innerText.replace(/\s+/g, '')}:${(row?.innerText ?? '').split('\n')[0].trim()}`
    })
  )
export default async (page) => {
  await page.emulateMedia({ colorScheme: 'light' })
  await page.waitForTimeout(500)
  const log = {}
  await page.keyboard.down('Meta')
  await page.waitForTimeout(700)
  log.meta = await hints(page)
  await page.screenshot({ path: `${SHOTS}/01-cmd-held-workspaces.png` })
  await page.keyboard.down('Alt')
  await page.waitForTimeout(150)
  log.metaAlt = await hints(page)
  await page.screenshot({ path: `${SHOTS}/02-cmd-option-held-bots.png` })
  await page.keyboard.up('Alt')
  await page.waitForTimeout(150)
  log.altReleased = await hints(page)
  await page.keyboard.up('Meta')
  await page.waitForTimeout(150)
  log.released = await hints(page)
  // Option first, then Cmd.
  await page.keyboard.down('Alt')
  await page.keyboard.down('Meta')
  await page.waitForTimeout(700)
  log.altThenMeta = await hints(page)
  await page.keyboard.up('Meta')
  await page.keyboard.up('Alt')
  return log
}
