import { expect, test } from 'claude-code/testing'

import PROFILES_JSON from './profiles.generated'
import { EXEMPT, STALE_MS, WAKE_AFTER_MS, clockTime, holdDecision } from '../hooks/hold'
import { readings } from '../hooks/register'
import type { Shared } from '../types'

// Auto-pause: a limit at its pause point holds every tool call until the reset.
const PROFILES = PROFILES_JSON as Record<string, { showAt: Record<string, number>; pauseAt: Record<string, number> }>
const UNATTENDED = { profile: 'unattended', ...PROFILES.unattended!, snooze: {} }
const PAUSE_5H = UNATTENDED.pauseAt['5h']!
const PAUSE_7D = UNATTENDED.pauseAt['7d']!

const NOW = Date.now()
const at = (hours: number) => new Date(NOW + hours * 3600_000).toISOString()
const RESET_5H = at(0.5)
const RESET_7D = at(63.2)

// The shared file as the billboard leaves it after a reading.
const file = (fiveHour: number, sevenDay: number, extra: Shared = {}): Shared => ({
  v: 1,
  updatedAt: NOW,
  fiveHour: { percent: fiveHour, resetsAt: RESET_5H },
  sevenDay: { percent: sevenDay, resetsAt: RESET_7D },
  ...UNATTENDED,
  ...extra,
})
// What the hook does with a file: zero any window past its reset, then decide.
const decide = (shared: Shared, tool = 'Bash', now = NOW) =>
  holdDecision(shared, readings(shared.fiveHour, shared.sevenDay, now), tool, now)

test('unattended pauses at 95% on both limits', () => {
  expect(UNATTENDED.pauseAt).toEqual({ '5h': 95, '7d': 95 })
})

test('1. under the pause point: allow', () => {
  expect(decide(file(PAUSE_5H - 1, PAUSE_7D - 1))).toEqual({ hold: false, why: 'clear' })
})

test('2. at the pause point: hold', () => {
  expect(decide(file(PAUSE_5H, 10)).hold).toBe(true)
  expect(decide(file(10, PAUSE_7D)).hold).toBe(true)
})

test('3. past it: the message names the limit, percent and reset time plus 2 minutes', () => {
  const d = decide(file(PAUSE_5H + 3, 10))
  if (!d.hold) throw new Error('expected a hold')
  const reset = Date.parse(RESET_5H)
  expect(d.message).toContain(`Paused by Aurora: 5h at ${PAUSE_5H + 3}% (pause point ${PAUSE_5H}%, resets ${clockTime(reset, NOW)})`)
  expect(d.message).toContain(`Schedule a wakeup for ${clockTime(reset + WAKE_AFTER_MS, NOW)} (the reset plus 2 minutes)`)
  // 30 minutes to the reset, plus 2: inside ScheduleWakeup's one hour.
  expect(d.message).toContain('ScheduleWakeup with delaySeconds 1920.')
  expect(d.message).toContain("Don't start new work")
  expect(d.message).toContain('end your turn')
  expect(d.notice).toBe(`⏸ Paused at 5h at ${PAUSE_5H + 3}%, resuming ~${clockTime(reset + WAKE_AFTER_MS, NOW)}`)
})

test('3b. a reset past the one-hour wakeup asks for a one-shot cron, or hourly re-checks', () => {
  const d = decide(file(10, PAUSE_7D + 1))
  if (!d.hold) throw new Error('expected a hold')
  const wake = new Date(Date.parse(RESET_7D) + WAKE_AFTER_MS)
  expect(d.message).toContain(`CronCreate with cron "${wake.getMinutes()} ${wake.getHours()} ${wake.getDate()} ${wake.getMonth() + 1} *" and recurring false`)
  expect(d.message).toContain('ScheduleWakeup with delaySeconds 3600')
  expect(d.message).toContain('sleep again while it is still held')
})

test('4. reset passed: allow, the window reads zero', () => {
  const afterReset = Date.parse(RESET_5H) + WAKE_AFTER_MS
  // The file still says 99%: no response has reported the new window yet.
  expect(decide(file(99, 10), 'Bash', afterReset)).toEqual({ hold: false, why: 'clear' })
})

test('5. a reading older than 15 minutes: allow, flagged stale', () => {
  const shared = file(99, 10)
  expect(decide(shared, 'Bash', NOW + STALE_MS).hold).toBe(true)
  expect(decide(shared, 'Bash', NOW + STALE_MS + 1)).toEqual({ hold: false, why: 'stale' })
})

test('6. override set for this window: allow', () => {
  expect(decide(file(95, 10, { override: { '5h': RESET_5H } }))).toEqual({ hold: false, why: 'override' })
  // It lifts only the limit it names.
  expect(decide(file(95, 95, { override: { '5h': RESET_5H } })).hold).toBe(true)
})

test('7. override from the previous window: ignored, hold again', () => {
  expect(decide(file(95, 10, { override: { '5h': at(-4.5) } })).hold).toBe(true)
})

test('8. no pause points at 99%: allow', () => {
  // A file no profile has been applied to, or one with its pause points emptied.
  expect(decide(file(99, 99, { pauseAt: {} }))).toEqual({ hold: false, why: 'clear' })
  expect(decide(file(99, 99, { pauseAt: undefined }))).toEqual({ hold: false, why: 'clear' })
})

test('8b. the default profile holds at 95%, like the others', () => {
  const asDefault = { profile: 'default', ...PROFILES.default! }
  expect(PROFILES.default!.pauseAt).toEqual({ '5h': 95, '7d': 95 })
  expect(decide(file(94, 94, asDefault))).toEqual({ hold: false, why: 'clear' })
  expect(decide(file(95, 10, asDefault)).hold).toBe(true)
  expect(decide(file(10, 95, asDefault)).hold).toBe(true)
})

test('9. the tools that book the resume pass while held', () => {
  expect(EXEMPT).toEqual(['ScheduleWakeup', 'CronCreate', 'PushNotification'])
  for (const tool of EXEMPT) expect(decide(file(95, 95), tool)).toEqual({ hold: false, why: 'exempt' })
  expect(decide(file(95, 95), 'Read').hold).toBe(true)
})

// ---- Through the mod ----
const SHARED = '/home/test/.claude/aurora-usage.json'
const usageAt = (fiveHour: number, sevenDay: number) => ({
  startedAt: 0,
  context: { tokens: 1, window: 1_000_000, percent: 0 },
  rateLimits: [
    { kind: 'five_hour', percentUsed: fiveHour, resetsAt: RESET_5H },
    { kind: 'seven_day', percentUsed: sevenDay, resetsAt: RESET_7D },
  ],
  cost: { usd: 0 },
})

// The engine beneath the mod. ran counts the tool calls that got through.
function stubEngine(on: any, usage: any, files: Record<string, string>, notes: string[] = []) {
  const ran: string[] = []
  on('env.get', () => ({ value: '/home/test' }))
  on('fs.read', (_: unknown, e: any) => {
    if (files[e.path] === undefined) throw new Error('ENOENT')
    return { value: files[e.path] }
  })
  on('fs.write', (_: unknown, e: any) => {
    files[e.path] = e.text
    return { value: undefined }
  })
  on('command.register', () => ({ value: { command: 'billboard' } }))
  on('store.get', () => ({ value: undefined }))
  on('session.usage', () => ({ value: usage }))
  on('clock.every', () => ({ value: undefined }))
  on('clock.now', () => ({ value: Date.now() }))
  on('session.start', (_: unknown, e: any) => ({ cwd: e.cwd }))
  on('ui.toast', () => ({ value: undefined }))
  on('ui.notify', (_: unknown, e: any) => {
    notes.push(e.text)
    return { value: { isSent: true, channel: 'client' } }
  })
  on('tool.call', (_: unknown, e: any) => {
    ran.push(e.tool)
    return { result: {} }
  })
  return ran
}
const start = ($: any) => $.session.start({ cwd: '/', surface: 'terminal', isInteractive: true })
const bash = ($: any) => $.tool.call({ tool: 'Bash', command: 'ls' })

test('10. a held Bash call is denied with the reschedule message', async ($, on) => {
  const ran = stubEngine(on, usageAt(10, PAUSE_7D + 1), { [SHARED]: JSON.stringify({ v: 1, ...UNATTENDED }) })
  await start($)

  const res = await bash($)
  expect(res.deny).toContain(`Paused by Aurora: 7d at ${PAUSE_7D + 1}% (pause point ${PAUSE_7D}%`)
  expect(res.deny).toContain('Schedule a wakeup for')
  expect(res.deny).toContain('Then end your turn')
  expect(ran).toEqual([])

  await $.tool.call({ tool: 'ScheduleWakeup', delaySeconds: 3600, reason: 'paused', prompt: 'carry on' } as any)
  expect(ran).toEqual(['ScheduleWakeup'])
})

test('11. one pause notice across held calls, one resume notice on the first call after', async ($, on) => {
  const files = { [SHARED]: JSON.stringify({ v: 1, ...UNATTENDED }) }
  const notes: string[] = []
  const ran = stubEngine(on, usageAt(PAUSE_5H + 1, 10), files, notes)
  await start($)

  for (let i = 0; i < 3; i++) expect((await bash($)).deny).toContain('Paused by Aurora')
  expect(notes).toHaveLength(1)
  expect(notes[0]).toContain(`⏸ Paused at 5h at ${PAUSE_5H + 1}%, resuming ~`)

  // The window resets: a new reading lands in the file.
  const shared = JSON.parse(files[SHARED]!)
  files[SHARED] = JSON.stringify({ ...shared, fiveHour: { percent: 2, resetsAt: at(5) } })
  expect((await bash($)).deny).toBeUndefined()
  await bash($)
  expect(ran).toEqual(['Bash', 'Bash'])
  expect(notes).toEqual([notes[0], '▶ Resumed: the limit reset.'])
})

test('12. a guard that throws fails open: the tool runs', async ($, on) => {
  const files = { [SHARED]: JSON.stringify({ v: 1, ...UNATTENDED }) }
  const ran = stubEngine(on, usageAt(PAUSE_5H + 1, 10), files)
  await start($)
  expect((await bash($)).deny).toContain('Paused by Aurora')

  files[SHARED] = 'null' // parses, but is no object: reading it throws inside the guard
  expect((await bash($)).deny).toBeUndefined()
  expect(ran).toEqual(['Bash'])
})
