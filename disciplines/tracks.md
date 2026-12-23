# Tracks

Before any work starts, it goes down one of two tracks. The track says what the work is **for**. The lanes in `~/.claude/atelier/disciplines/lanes.md` say how much checking a real build gets by its **size**, and they live only inside the second track. Think of a painter's studio: the sketchbook is where most ideas are tried and most are left, and only the few that hold up become the commissioned piece.

| Track | For | What it makes | Where it lives |
|---|---|---|---|
| Sketch | Finding out whether an idea is worth building | Something that works well enough to try and share. Its code only has to work | Off main: an artifact, a preview link, or a hosted project of its own |
| Build for real | An idea that already won, or a change to something people use | Production-grade work, through `/build` and its lanes | A PR into the host's main |

Most work starts as a Sketch. Source: the holiday card on 2026-12-22 went from a photo of a pen drawing to a working card in about 8 minutes and was live the same morning, with no SPEC, Critic or PR. The owner, 2026-12-23: "I imagine 90% of the work will be this way, and once an idea is validated, then we build it for real."

## Which track

- Whoever starts the work, Eames or Rand, names the track they would take and why, in one line, and waits: `Track: Sketch, because nothing relies on this yet. Say "build for real" to switch.` A message that names the track skips the question.
- Lean Sketch when the idea is new and nothing relies on it yet, when the owner wants to see it before deciding, or when the ask says try, rough, quick, mock up or prototype.
- Lean Build for real when the work changes something people already use, touches content or data somebody keeps, or a Sketch of it already won.
- `/build` is Build for real only. When its message asks for a Sketch, it says so in one line and stops: the Sketch track is run by Eames or Rand.
- With nobody to ask, take Build for real.

## The Sketch track

- **Who.** Eames or Rand makes it, in their own voice, in this session. There is no SPEC, no Builder, no Critic, no walk, no session marker and no PR.
- **What it starts from.** Anything: the owner's words, a photo of a pen drawing, a Figma frame. A messy start only sets the direction, as `skills/figma-seam` says.
- **The hard rule still holds.** UI that already exists is never redrawn by hand (`sketch-round.md`). A Sketch on an existing product uses the real components.
- **Code.** It only has to work. Shortcuts are expected. Name the ones that matter in the hand-over, one `Faked:` line each, such as `Faked: the sleigh flies one fixed path`, so nobody mistakes them later.
- **Its small floor.** Before it is shown, it opens with nothing red in the console and works at a phone width (390) and a desktop width (1280). The hand-over ends with one `Could not test:` line, in the floor's words. Nothing else is required.
- **Several at once.** A sketch round (`sketch-round.md`) is the Sketch track with two or more options side by side. One working sketch is the same track with one.

### Hosting a Sketch

When the owner wants to share a Sketch, host it. Hosting is part of the track, not a step toward production.

- A Sketch with no host project gets a hosted project of its own, named for the Sketch, deployed from its files. A private artifact is enough when only the owner needs it.
- A Sketch for an existing product goes on a branch named `sketch/<name>`, shared by its preview link. That branch never merges.
- Never the host's production address, and never the host's main.
- It may go public as its own thing, as the holiday card did. Ask before the first public link, because a link can be copied and cached.
- A hosted Sketch reads no real user data and writes nowhere anyone keeps content.

### When it is validated

The owner looks first, and other people may try it after, on the owner's word. A Sketch is validated only when the owner says so. A passing test or another person's yes is not that.

## How a Sketch ends

Every Sketch ends one of three ways, and gets one row in `~/.claude/atelier/sketches/log.md`:

- **Kept as it is.** It does its job as a sketch and stays where it is hosted.
- **Promoted.** The owner wants it built for real. See below.
- **Dropped.** It leaves a one-line lesson: what was tried and why it didn't work, three words or more. That line is the paper trail, so the next try starts from it.

The thread that ran the Sketch adds the row through a text-only Atelier PR, `Lane: quick fix`. One PR can carry a day's rows. A row about private work names no client: `a private dashboard`, not the company.

## Promoting a Sketch

A promoted Sketch is rebuilt, never hardened. Its code is a reference only: the Builder may read it and never copies a file out of it, because its shortcuts would come along.

1. **Save it as the picked sketch.** Stills of each screen it shows, at phone and desktop width, go in `docs/sketches/<surface>/` in the host repo, with `sketch.md` from the template and `Kind: promoted`. Its one option is the Sketch, its `Source:` and `Sheet:` are where it is hosted, and every value the owner tuned is a `Setting:` line. The owner's reply that promoted it goes through the kill-lines parser as `keep opt-1`. `guardrails/sketch-check.py` accepts one option only for this kind.
2. **It counts as a polished frame** (`skills/figma-seam`): a blueprint for what the owner validated in it, which is its structure, order, behaviour, words and tuned settings. The build is compared with its stills. Its look is a blueprint only when its `Finish:` is `polished` and its `Look:` names one. A rough-looking Sketch writes `Look: structure only`.
3. **The SPEC still lists every state.** A sketch settles feel, not edges. The empty, crowded and failed states it never had are asked in full, and each `Faked:` line becomes an assumption the SPEC settles.
4. **It runs sketch first on its heavy setting,** as `lanes.md` says for a playable sketch.

## Words

These words sit close together, so each one means one thing.

| Word | Means |
|---|---|
| Sketch | The track, and a thing made in it: a working try to see if an idea is worth it |
| Build for real | The other track: `/build`, its three lanes and its floor |
| Sketch round | Two or more options side by side, one way to run a Sketch |
| Messy sketch | A rough drawing to start from, such as a pen photo. It sets the direction in either track |
| Picked sketch | The one the owner chose. A promoted Sketch becomes one |
| Sketch first | The Build for real lane that builds from a picked sketch |
| Lane | Only the size of a real build: quick fix, logic, sketch first, heavy |
