// Presses Cmd+Option+<digit> (default 2) and screenshots; reports the active tab title before and after.
const SHOTS = process.env.SHOTS ?? `${process.env.HOME}/data/orca/local-build/shots-v2`
const active = (page) =>
  page.evaluate(
    () =>
      `${document.title} | ${[
        ...document.querySelectorAll('[role="tab"][aria-selected="true"], [data-active-tab="true"]')
      ]
        .map((e) => e.textContent.trim())
        .join(' / ')}`
  )
export default async (page) => {
  const digit = process.env.DIGIT ?? '2'
  const before = await active(page)
  await page.keyboard.down('Meta')
  await page.keyboard.down('Alt')
  await page.keyboard.press(`Digit${digit}`)
  await page.keyboard.up('Alt')
  await page.keyboard.up('Meta')
  await page.waitForTimeout(2000)
  const after = await active(page)
  await page.screenshot({ path: `${SHOTS}/03-cmd-option-${digit}-opened-bot.png` })
  return { before, after }
}
