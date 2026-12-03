// What the clock knows: when the model last answered (ms since epoch, 0 for
// not yet), the cache lifetime it assumes, and whether it is switched on.
export type Clock = { lastAt: number; ttlMs: number; isOn: boolean; contextTokens?: number }

declare module 'claude-code' {
  interface PluginState {
    'cache-clock': {
      clock: Shaped<Clock>
      now: number
    }
  }
}
