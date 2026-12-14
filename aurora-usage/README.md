# Aurora Usage

Two gauges wired to one fuel tank: a thin-line usage billboard inside Claude Code, and a floating HUD that comes up over the Claude desktop app, so you catch a limit running high while you brainstorm in Chat and Projects. Both stay quiet about your limits until one crosses its line.

```
5h ━━━━━━━━━━━━ 31% ⏰1h38m │ 7d ━━━━━━━━━━━━ 64% ⏰2d15h │ Opus 5.5 ━━━━━━━━━━━━ 42% 420.0k/1.0M │ $1.42
```

Each bar cell is colored by its *position*, so a fuller bar literally reaches further into the hot end of the spectrum.

## What's inside

| Folder | What it is | Runs in |
| --- | --- | --- |
| `aurora-billboard/` | Claude Code mod: the band above your prompt, plus `/billboard` theme picker and threshold toasts | Terminal + desktop app's Code tab |
| `aurora-hud/` | Native macOS floating panel (one Swift file) | Anywhere on your desktop, all Spaces |

## Install

It ships as part of [Atelier](../README.md), so the repo's `setup.sh` installs both pieces:

```bash
bash setup.sh            # wires the mod into ~/.claude/settings.json, builds the HUD, starts it at login
bash setup.sh --no-hud   # same, without the HUD
```

Restart Claude Code and the desktop app afterwards. If setup says swiftc is missing, run `xcode-select --install` once and re-run it.

To try the mod for one session without installing anything:

```bash
claude --plugin-dir ~/LocalDev/Atelier/aurora-usage/aurora-billboard
```

## Using it

**Billboard (in Claude Code)**

| Command | Does |
| --- | --- |
| `/billboard` | Lists themes, shows the current one |
| `/billboard theme aurora` | Green to amber to coral (default) |
| `/billboard theme ember` | Sand to Claude orange to brick |
| `/billboard theme tide` | Teal to blue to violet |
| `/billboard theme mono` | Quiet grays, white when hot |
| `/billboard bars block` | Chunky ■ cells instead of thin ━ |
| `/billboard show 5h 75` | When a limit shows: a percent, `always`, or `off` |
| `/billboard hide` | Hide the limits until the next step or the reset |

When either window passes 100% the band adds `⚡ using credits`. A window whose reset time has passed drops back to 0% right away instead of waiting for the next response.

The band adapts to width: bars shrink on narrow windows, token counts drop off under 110 columns, and the context and cost segments drop off under 70.

## When it shows

The 5h and 7d limits work like a low-fuel light, in both the band and the HUD. They stay out of sight until a limit crosses its own line. Then both limits show, with the one under its line dimmed. The two share their lines and snoozes through `~/.claude/aurora-usage.json`, so changing one changes the other within 30 seconds.

**In the band**, that's the 5h and 7d segments, in the terminal and the Code tab. Model, context, and cost have no line, so they always show. `⚡ using credits` always shows too, even for a limit that's snoozed or off, because that's money.

**The HUD** also only comes up while the Claude desktop app is open. It starts at login and waits in the background. The band doesn't care whether the app is open, so you still get the warning in a terminal-only session.

| Limit | Shows at | Why |
| --- | --- | --- |
| 5h | 75% | Burns fast, so you want the early warning |
| 7d | 90% | Climbs slowly, and a lower line would keep the HUD up for days |

**Profiles.** A profile swaps in a whole set of lines at once, plus optional pause points. They live in [`profiles.json`](profiles.json), and `setup.sh` puts the `aurora` command on your PATH:

```bash
aurora profile             # list profiles, mark the active one
aurora profile fable-run   # switch
aurora profile default     # back to the everyday lines
aurora resume              # lift an auto-pause hold until the reset
```

| Profile | 5h heads-up | 5h pause | 7d heads-up | 7d pause |
| --- | --- | --- | --- | --- |
| `default` | 75% | 95% | 90% | 95% |
| `fable-run` | 70% | 95% | 45% | 95% |
| `unattended` | 75% | 95% | 90% | 95% |

The usage data has no separate Fable gauge: every response reports one 5-hour and one weekly window, account-wide. Fable's allowance caps at 50% of weekly, so `fable-run` warns on 7d at 45% to land before that cap. `/usage` has the real per-model split.

Switching writes the lines into the shared file and clears any snoozes. Both pieces pick it up within 30 seconds. A `/billboard show` or HUD menu change still adjusts a single line on top of the profile.

`profiles.json` is the only place these numbers are set. After editing it, run `aurora profile <name>` again to apply the new numbers, since the shared file keeps the ones from the last switch. The billboard tests read a generated copy, so also run `bash tests/aurora-profiles/check.sh --write` from the repo root.

**Pause points** mean stop, not look. At one:

- The band leads with `⏸ Time to stop · 7d hit 95%` in bold, ahead of everything else
- The HUD comes up, its border glows hot, and the footer says the same thing in words. Collapsed, the pill reads `⏸ Stop · 7d 96%`
- A `⏸ Pause point` toast fires once per window
- A snooze or an Off line can't hide it, and `/billboard hide` explains why. It clears at the reset

A snooze on a heads-up waits for the next step up: 90, 95, or the pause point if that comes sooner.

## Auto-pause

A pause point also stops the work. While a limit sits at or past its pause point, the billboard mod holds every tool call in every Claude Code session, so nobody has to watch the HUD.

- **The hold.** The call is refused before it runs, so no file is left half-written. Claude is told which limit, the percent and the reset time, and to schedule its own wakeup for the reset plus 2 minutes, end the turn and start nothing new
- **The resume.** At the wakeup the window has reset and reads 0%, so the next tool call goes through and the work carries on where it stopped
- **Two pushes.** One on pause (`⏸ Paused at 7d at 93%, resuming ~2:02 PM`) and one on resume, once per window per session. They go through Claude Code's own notifications, so with Remote Control on they reach your phone
- **Every profile stops at 95%.** `default`, `fable-run` and `unattended` all pause at 95% on both 5h and 7d, under 100% so they stop before credits. The pause points come from the shared file, so a file no profile has been applied to has none and never holds: run `aurora profile default` once to turn the stop on
- **The escape hatch.** `aurora resume` lifts the hold for the limits paused right now, until their windows reset. Use it when you decide to spend credits anyway. The hold comes back by itself in the next window

Good to know:

- **Long waits.** `ScheduleWakeup` sleeps one hour at most. For a reset further out, Claude is told to book a one-shot `CronCreate` at the wake time, or to wake hourly, try a call and sleep again. Both live in the session, so a session that's closed doesn't wake
- **A stale reading doesn't hold.** If the last reading is over 15 minutes old the call goes through, with one toast saying so. Same if the mod can't read the file: it fails open instead of freezing a session
- **`ScheduleWakeup`, `CronCreate` and `PushNotification` are never held**, or a paused session couldn't book its own way back
- **Chat usage shows up one step late**, so after a heavy Chat stretch the hold can trip a step late. The pause points sit under 100% to leave room for that

**Changing a line.** Use whichever is handy:

- In Claude Code: `/billboard show 5h 75`, or `/billboard show 7d always`, or `/billboard show 7d off`. Plain `/billboard` lists the current lines
- On the HUD: right-click for **Show 5h at** and **Show 7d at**, with Always, 50%, 75%, 90%, and Off. The footer shows the current lines, like `Shows at 5h 75% · 7d 90%`

When everything's hidden, the `/billboard` command is the way in, since the HUD has nothing to right-click.

**Dimming.** A limit under its line fades back, so a glance tells you which one raised the readout.

**Snoozing.** `/billboard hide` or the HUD's **Hide until…**. It names whatever is holding things up, like `5h hits 90%`. Each snooze waits for the next step, 90 then 95, and past 95 it waits for the reset. A limit dropping back under its line clears its snooze.

**Toasts.** Claude Code gives you a toast when a limit crosses its line and again at 95%, once per window. A limit set to Off stays quiet.

**HUD only.** The border glows in the theme's hot color once either limit hits 90%. The ✕ hides the HUD until the next time you open the Claude desktop app, which is separate from snoozing and doesn't touch the band.

**The rest of the panel**

- **Refresh button** (bottom right) pulls a fresh reading. If the last one is over 15 minutes old, the footer says how old in amber
- **Minimize / maximize button** collapses it into a small pill and back. The pill keeps the buttons, and a click anywhere else on the panel toggles too
- **Hover** any icon for a tooltip saying what it does
- **Drag** to park it anywhere; it remembers the spot
- **Right-click** also has Refresh now (⌘R), Theme, Block bars, and Quit
- Theme and bar style are shared with the billboard, so switching either one switches both

## Good to know

- **One source for both.** The billboard writes every reading to `~/.claude/aurora-usage.json` and the HUD reads it, so the two always agree.
- **Chat counts, but only shows up on the next reading.** The 5h and 7d limits are account-wide, so they include everything you do in Chat and Projects. A new reading arrives whenever any Claude Code session gets a response (terminal or Code tab). During a Chat-only stretch, click refresh if the HUD is up.
- **A hidden HUD can go blind in Chat-only stretches.** With no Claude Code responses there are no new readings, and a hidden HUD has no refresh button, so the light can't come on. Refreshing on a timer would spend your plan in the background, so it doesn't. Any Claude Code response catches it up, or set a line to 0 to keep the HUD up during a long Chat session.
- **Refresh costs one small request.** It runs `claude -p` once on Haiku with no tools and no MCP servers, and saves no session. That's one request toward your plan, so it only happens when you click, never on a timer.
- **No context bar in the HUD.** Chat conversations don't expose their length to anything outside the app, so the HUD sticks to the plan limits it can read honestly.

## What each piece touches (the security bit)

| | Network | Login token | Files | Auto-update |
| --- | --- | --- | --- | --- |
| Billboard mod | None | None | Writes one file: `~/.claude/aurora-usage.json` | None |
| HUD | None of its own (Refresh launches the `claude` CLI, which makes one request) | None | Reads and writes that same file | None |

The mod only uses Claude Code's own `$.session.usage()` and its file API. The shared file holds percentages, reset times, a timestamp, the theme, and your lines and snoozes: nothing personal, no tokens. The HUD is plain AppKit and Foundation, no third-party code. Every line is yours to read.

## Uninstall

- **Mod:** remove this folder's `aurora-billboard` path from `env.CLAUDE_CODE_PLUGIN_DIRS` in `~/.claude/settings.json`
- **HUD:** `aurora-hud/remove.sh` (stops it and removes the login item), then delete `~/Applications/AuroraHUD` if you want it fully gone
- **Shared file:** delete `~/.claude/aurora-usage.json`
