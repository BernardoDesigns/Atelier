import { expect, mock, test } from 'claude-code/testing'
import type { MockClock } from 'claude-code/testing'

const ROW = {
  plugin: 'cache-clock',
  component: 'AbovePrompt',
  props: {
    hasSurvey: false,
    isWorking: false,
    maxRows: 10,
    bodyColumns: 140,
    scroll: { offset: 0, bodyRows: 10 },
    view: {},
    isCollapsed: false,
  },
} as const

const TURN = {
  answer: 'ok', durationMs: 1, isAborted: false, turnId: 't1', reason: 'answer',
  usage: { model: 'claude-opus-5-5', input_tokens: 1, output_tokens: 1, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 },
} as any

// The mocked clock moves only when a test advances it; store stands in for the
// store across sessions.
function stubEngine(on: any, store: Record<string, unknown> = {}, compacted: string[] = []): MockClock {
  const clock = mock.clock(on, { now: 1_000_000 })
  on('command.register', () => ({ value: { command: 'cache-clock' } }))
  on('store.get', (_: unknown, e: any) => ({ value: store[e.key] }))
  on('store.set', (_: unknown, e: any) => {
    store[e.key] = e.value
    return { value: undefined }
  })
  on('session.usage', () => ({
    value: { startedAt: 0, context: { tokens: 182_000, window: 1_000_000, percent: 18 }, rateLimits: [] },
  }))
  on('session.compact', () => {
    compacted.push('yes')
    return { skip: 'test' }
  })
  on('session.start', (_: unknown, e: any) => ({ cwd: e.cwd }))
  on('turn.complete', () => ({ text: 'ok' }))
  on('command.run', () => ({ text: '' }))
  return clock
}

test('nothing shows before the first answer', async ($, on) => {
  const clock = stubEngine(on)
  await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })
  const ui = await $.ui.mount({ ...ROW, surface: 'terminal' })
  expect(await ui.find({ type: 'Text', text: /cache/ })).toBeFalsy()
  await ui.unmount()
})

test('counts down from an hour after an answer, on terminal and desktop', async ($, on) => {
  const clock = stubEngine(on)
  await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })
  await $.turn.complete(TURN)
  await clock.advance(17 * 60_000 + 50_000)

  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...ROW, surface })
    expect((await ui.find({ type: 'Text', text: /cache ▸/ }))?.text).toContain('42:10 left (1h)')
    await ui.unmount()
  }
})

test('goes cold after the hour and offers Compact', async ($, on) => {
  const compacted: string[] = []
  const clock = stubEngine(on, {}, compacted)
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  await $.turn.complete(TURN)
  await clock.advance(61 * 60_000)

  const ui = await $.ui.mount({ ...ROW, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /cold/ }))?.text).toContain('re-reads ~182k tokens')
  await ui.press({ key: 'compact' })
  expect(compacted.length).toBe(1)
  await ui.unmount()
})

test('/cache-clock off hides it and the choice is remembered', async ($, on) => {
  const store: Record<string, unknown> = {}
  stubEngine(on, store)
  await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })
  await $.turn.complete(TURN)

  const off = await $.command.run({ command: 'cache-clock', args: 'off' } as any)
  expect(off.text).toContain('off')
  expect(store.isOn).toBe(false)
  const ui = await $.ui.mount({ ...ROW, surface: 'terminal' })
  expect(await ui.find({ type: 'Text', text: /cache/ })).toBeFalsy()
  await ui.unmount()

  await $.command.run({ command: 'cache-clock', args: 'on' } as any)
  const back = await $.ui.mount({ ...ROW, surface: 'terminal' })
  expect(await back.find({ type: 'Text', text: /cache ▸/ })).toBeTruthy()
  await back.unmount()
})

test('/cache-clock ttl 5m switches the assumption', async ($, on) => {
  const clock = stubEngine(on)
  await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })
  await $.turn.complete(TURN)
  const r = await $.command.run({ command: 'cache-clock', args: 'ttl 5m' } as any)
  expect(r.text).toContain('5m')
  await clock.advance(60_000)
  const ui = await $.ui.mount({ ...ROW, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /cache ▸/ }))?.text).toContain('4:00 left (5m)')
  await ui.unmount()
})
