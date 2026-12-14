// Auto-pause: what makes a pause point real. While a limit sits at or past its
// pause point, every tool call is held, so a session stops spending on its own
// and picks up again after the reset. Pure: register.tsx reads the shared file
// and the clock and hands them in. pausedLimits() is the same rule the band and
// the HUD use, so a shared file with no pause points can never hold.

import type { Gate, LimitKey, Shared } from '../types'
import { pauseOf, pausedLimits, type Readings } from './gate'

export const STALE_MS = 15 * 60_000 // an older reading is not trusted to hold on
export const WAKE_AFTER_MS = 2 * 60_000 // wake this long after the reset
// ScheduleWakeup sleeps one hour at most: the runtime clamps it to 60..3600 s.
export const MAX_WAKEUP_S = 3600
// The way out of a hold. Blocking these would stop a session booking its own resume.
export const EXEMPT: readonly string[] = ['ScheduleWakeup', 'CronCreate', 'PushNotification']

export type HoldDecision =
  | { hold: false; why: 'exempt' | 'clear' | 'override' | 'stale' }
  // key names the held windows, so a notice fires once per window.
  | { hold: true; key: string; message: string; notice: string }

const resetOf = (s: Shared, k: LimitKey) => (k === '5h' ? s.fiveHour : s.sevenDay)?.resetsAt

// "2:02 PM" today, "Thu, Dec 17, 2:02 PM" on another day. Local time.
export function clockTime(at: number, now: number): string {
  const d = new Date(at)
  const time = d.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' })
  if (d.toDateString() === new Date(now).toDateString()) return time
  return `${d.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' })}, ${time}`
}

export function holdDecision(shared: Shared, r: Readings, tool: string, now: number): HoldDecision {
  if (EXEMPT.includes(tool)) return { hold: false, why: 'exempt' }
  const g: Gate = { showAt: shared.showAt ?? {}, pauseAt: shared.pauseAt ?? {}, snooze: shared.snooze ?? {} }
  const paused = pausedLimits(g, r)
  if (paused.length === 0) return { hold: false, why: 'clear' }
  // `aurora resume` lifts a limit for one window, named by that window's reset
  // time. After the reset the times differ, so an old override does nothing.
  const held = paused.filter(k => !resetOf(shared, k) || shared.override?.[k] !== resetOf(shared, k))
  if (held.length === 0) return { hold: false, why: 'override' }
  if (now - (shared.updatedAt ?? now) > STALE_MS) return { hold: false, why: 'stale' }

  const resets = held.map(k => Date.parse(resetOf(shared, k) ?? ''))
  const wakeAt = resets.every(Number.isFinite) ? Math.max(...resets) + WAKE_AFTER_MS : undefined
  const what = held.map(k => `${k} at ${Math.round(r[k] ?? 0)}%`).join(' and ')
  const lines = held.map((k, i) => {
    const reset = Number.isFinite(resets[i]) ? `resets ${clockTime(resets[i]!, now)}` : 'reset time unknown'
    return `${k} at ${Math.round(r[k] ?? 0)}% (pause point ${pauseOf(g, k)}%, ${reset})`
  })
  return {
    hold: true,
    key: held.map(k => `${k}:${resetOf(shared, k) ?? ''}`).join('|'),
    notice: `⏸ Paused at ${what}, resuming ${wakeAt ? `~${clockTime(wakeAt, now)}` : 'after the reset'}`,
    message:
      `Paused by Aurora: ${lines.join(' and ')}. Don't start new work and don't retry this call. ` +
      `${wakeStep(wakeAt, now)} Then end your turn. When you wake, carry on where you stopped. ` +
      `Only the user can lift the hold early, by running: aurora resume`,
  }
}

// How to book the wakeup. Past ScheduleWakeup's one hour, a one-shot cron
// reaches the reset itself; without it, sleep an hour at a time and re-check.
function wakeStep(wakeAt: number | undefined, now: number): string {
  const hourly =
    `call ScheduleWakeup with delaySeconds ${MAX_WAKEUP_S} (its longest sleep), and each time you wake, ` +
    `try one tool call and sleep again while it is still held.`
  if (wakeAt === undefined) return `The reset time isn't known, so ${hourly}`
  const seconds = Math.max(60, Math.ceil((wakeAt - now) / 1000))
  const at = `Schedule a wakeup for ${clockTime(wakeAt, now)} (the reset plus 2 minutes)`
  if (seconds <= MAX_WAKEUP_S) return `${at}: call ScheduleWakeup with delaySeconds ${seconds}.`
  const d = new Date(wakeAt)
  const cron = `${d.getMinutes()} ${d.getHours()} ${d.getDate()} ${d.getMonth() + 1} *`
  return `${at}: call CronCreate with cron "${cron}" and recurring false. If you only have ScheduleWakeup, ${hourly}`
}
