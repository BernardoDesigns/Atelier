import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Clock } from '../types'

// The prompt cache keeps the conversation warm for a while after each answer.
// On a Claude subscription that's 1 hour, with an API key it's 5 minutes. The
// mod can't tell which applies, so it assumes the subscription and says so;
// /cache-clock ttl 5m switches it.
const HOUR = 60 * 60_000
const FIVE_MIN = 5 * 60_000
// Under this much time left, the row turns from a whisper into a nudge.
const WARN_MS = 10 * 60_000

const DEFAULT: Clock = { lastAt: 0, ttlMs: HOUR, isOn: true }

// Bump the shape tag when Clock's fields change, so a stale value from an
// earlier version is declined after a reload instead of breaking the row.
const clock = atom({ plugin: 'cache-clock', key: 'clock' } as const, DEFAULT, { shape: 'clock-1' })
const now = atom({ plugin: 'cache-clock', key: 'now' } as const, 0)

// 42:10, or 1:00:00 for a full hour
export function fmtLeft(ms: number): string {
  const s = Math.max(0, Math.ceil(ms / 1000))
  const h = Math.floor(s / 3600)
  const m = Math.floor((s % 3600) / 60)
  const sec = String(s % 60).padStart(2, '0')
  return h > 0 ? `${h}:${String(m).padStart(2, '0')}:${sec}` : `${m}:${sec}`
}

function fmtTokens(n: number): string {
  return n >= 1000 ? `${Math.round(n / 1000)}k` : String(n)
}

const ttlLabel = (ttlMs: number) => (ttlMs === FIVE_MIN ? '5m, API key' : '1h, subscription')

// On/off and the TTL live in the store, so they hold across sessions and projects.
async function loadPrefs($: EngineInterface): Promise<Pick<Clock, 'isOn' | 'ttlMs'>> {
  const on = await $.store.get('isOn')
  const ttl = await $.store.get('ttlMs')
  return {
    isOn: on === false ? false : true,
    ttlMs: ttl === FIVE_MIN ? FIVE_MIN : HOUR,
  }
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const prefs = await loadPrefs($)
    await update($, clock, c => ({ ...c, ...prefs }))

    await $.command.register({
      name: 'cache-clock',
      description: 'Prompt-cache countdown: /cache-clock on|off|ttl 1h|5m|status',
    })

    const ran = await next(e)
    // Redraw the countdown every 15s between turns.
    $.clock.every(15_000, async () => {
      await update($, now, () => Date.now())
    })
    return ran
  })

  // Every answer from the model re-warms the cache, so the clock restarts here.
  on('turn.complete', async ($, e, next) => {
    const t = await $.clock.now()
    let contextTokens: number | undefined
    try {
      contextTokens = (await $.session.usage()).context.tokens
    } catch {}
    await update($, clock, c => ({ ...c, lastAt: t, contextTokens: contextTokens ?? c.contextTokens }))
    return next(e)
  })

  on('command.run', { command: 'cache-clock' }, async ($, e) => {
    const [sub, value] = e.args.trim().split(/\s+/)
    if (sub === 'off') {
      await $.store.set('isOn', false)
      await update($, clock, c => ({ ...c, isOn: false }))
      return { text: 'Cache clock off, in every session, until /cache-clock on.' }
    }
    if (sub === 'on') {
      await $.store.set('isOn', true)
      await update($, clock, c => ({ ...c, isOn: true }))
      return { text: 'Cache clock on.' }
    }
    if (sub === 'ttl' && (value === '1h' || value === '5m')) {
      const ttlMs = value === '5m' ? FIVE_MIN : HOUR
      await $.store.set('ttlMs', ttlMs)
      await update($, clock, c => ({ ...c, ttlMs }))
      return { text: `Cache clock assumes ${ttlLabel(ttlMs)}.` }
    }
    const c = await read($, clock)
    const left = c.lastAt ? c.lastAt + c.ttlMs - (await $.clock.now()) : NaN
    const state = !c.isOn
      ? 'off'
      : !c.lastAt
        ? 'waiting for the first answer'
        : left > 0
          ? `${fmtLeft(left)} left`
          : 'cold'
    return {
      text:
        `Cache clock: ${state} (assumes ${ttlLabel(c.ttlMs)})\n\n` +
        `/cache-clock off   hide it everywhere\n` +
        `/cache-clock on    show it again\n` +
        `/cache-clock ttl 1h|5m   1h on a subscription, 5m with an API key`,
    }
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    if (e.props.hasSurvey || e.props.isWorking) return next(e)
    const c = await read($, clock)
    if (!c.isOn || !c.lastAt) return next(e)

    const { Box, Text, Button } = $.ui.resolve(e)
    // Reading `now` makes the 15s tick redraw this row; the time itself comes
    // from the clock, so the countdown is right whenever the row is drawn.
    await read($, now)
    const t = await $.clock.now()
    const left = c.lastAt + c.ttlMs - t
    const assumed = c.ttlMs === FIVE_MIN ? '5m' : '1h'

    if (left > 0) {
      const warm = left <= WARN_MS
      return (
        <Box>
          <Text dimColor={!warm} color={warm ? 'yellow' : undefined} tabular>
            cache ▸ {fmtLeft(left)} left ({assumed})
          </Text>
        </Box>
      )
    }

    // Gone cold: the next message re-reads the whole conversation at full price.
    const size = c.contextTokens ? ` · next message re-reads ~${fmtTokens(c.contextTokens)} tokens` : ''
    return (
      <Box>
        <Text color="red">cache ▸ cold{size} </Text>
        <Button
          key="compact"
          label="Compact"
          onPress={async () => {
            await $.session.compact()
          }}
        />
      </Box>
    )
  })
}
