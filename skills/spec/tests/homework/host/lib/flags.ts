// Flags are kebab-case names, off by default, and read with isOn("name").
// A new screen ships behind its own flag and the flag goes away once it is live.
export const flags = {
  "settings-v2": true,
  "rentals": false,
} as const

export function isOn(name: keyof typeof flags): boolean {
  return flags[name]
}
