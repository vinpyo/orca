import { expect, it } from 'vitest'
import { heldDigitIndexAction, holdsDigitIndexModifiers } from './digit-index-modifier-hold'
import { resolveWindowShortcutAction } from './window-shortcut-policy'

const held = (input: {
  metaKey?: boolean
  ctrlKey?: boolean
  altKey?: boolean
  shiftKey?: boolean
}) => input

it('follows the platform Mod, remapped chords, and an unbound action', () => {
  const id = 'workspace.selectByIndex'
  expect(holdsDigitIndexModifiers(id, held({ metaKey: true }), 'darwin')).toBe(true)
  expect(holdsDigitIndexModifiers(id, held({ ctrlKey: true }), 'darwin')).toBe(false)
  expect(holdsDigitIndexModifiers(id, held({ metaKey: true, shiftKey: true }), 'darwin')).toBe(
    false
  )
  expect(holdsDigitIndexModifiers(id, held({ ctrlKey: true }), 'linux')).toBe(true)
  expect(holdsDigitIndexModifiers(id, held({ ctrlKey: true }), 'win32')).toBe(true)

  const remapped = { [id]: ['Ctrl+Alt+1'] }
  expect(holdsDigitIndexModifiers(id, held({ metaKey: true }), 'darwin', remapped)).toBe(false)
  expect(
    holdsDigitIndexModifiers(id, held({ ctrlKey: true, altKey: true }), 'darwin', remapped)
  ).toBe(true)

  const unbound = { [id]: [] }
  expect(holdsDigitIndexModifiers(id, held({ metaKey: true }), 'darwin', unbound)).toBe(false)
  expect(holdsDigitIndexModifiers(id, held({ ctrlKey: true }), 'linux', unbound)).toBe(false)
})

it('keeps the workspace and bot 1–9 ranges apart, held and pressed, under any remap', () => {
  const ranges = ['workspace.selectByIndex', 'bot.selectByIndex'] as const
  const cmdOption = { metaKey: true, altKey: true }
  expect(heldDigitIndexAction(ranges, held({ metaKey: true }), 'darwin')).toBe(
    'workspace.selectByIndex'
  )
  expect(heldDigitIndexAction(ranges, held(cmdOption), 'darwin')).toBe('bot.selectByIndex')
  expect(heldDigitIndexAction(ranges, held({ ctrlKey: true, altKey: true }), 'linux')).toBe(
    'bot.selectByIndex'
  )
  expect(heldDigitIndexAction(ranges, held({ metaKey: true, shiftKey: true }), 'darwin')).toBe(null)
  // Option composes the digit on macOS, so main must match the physical key.
  expect(
    resolveWindowShortcutAction(
      { type: 'keyDown', key: '™', code: 'Digit2', meta: true, alt: true },
      'darwin'
    )
  ).toEqual({ type: 'jumpToBotIndex', index: 1 })
  expect(
    resolveWindowShortcutAction({ type: 'keyDown', key: '2', code: 'Digit2', meta: true }, 'darwin')
  ).toEqual({ type: 'jumpToWorktreeIndex', index: 1 })

  const remapped = { 'bot.selectByIndex': ['Ctrl+Alt+1'] }
  expect(
    heldDigitIndexAction(ranges, held({ ctrlKey: true, altKey: true }), 'darwin', remapped)
  ).toBe('bot.selectByIndex')
  expect(heldDigitIndexAction(ranges, held(cmdOption), 'darwin', remapped)).toBe(null)
  expect(
    resolveWindowShortcutAction(
      { type: 'keyDown', key: '™', code: 'Digit2', control: true, alt: true },
      'darwin',
      remapped
    )
  ).toEqual({ type: 'jumpToBotIndex', index: 1 })
})
