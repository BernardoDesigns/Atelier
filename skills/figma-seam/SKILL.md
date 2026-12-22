---
name: figma-seam
description: The one way Atelier talks to Figma. Load it before any Figma MCP call in a host build, a sketch round, a spec interview or a direction sitting, whether reading frames in as direction or drawing built work back onto the canvas for comments. It holds the route the portfolio proved, the rules on both sides, Code Connect notes and the known gotchas.
---

# Figma seam

Every Figma read and write in Atelier goes through this skill. Eames, Rand, the Design Director, the spec skill and the sketch round load it first and follow it. When Figma ships a better way in (live code, a new MCP tool), this file changes and nothing else does.

The route below is the one the portfolio used by hand in December 2026: home layouts drawn in Figma and built from, then the approved case study states and editor parts drawn back from the built site. Phase 5 is done when one prototype makes that trip both ways without anyone redrawing by hand.

## Before any call

1. Find the file key in the host's `docs/figma.md` (see "The host's record" below). No record and no link from the owner: ask for the link. Never guess a file.
2. Open a Figma session for that file and reuse it for the whole task, reads included. The Figma MCP's own instructions say how.
3. Load the Figma skill each tool asks for before its first call: `figma-use` before `use_figma`, `figma-design-to-code` before `get_design_context`, `figma-generate-design` when a whole page goes onto the canvas.
4. Say which way the trip goes, in one line, before the first call: in (Figma to SPEC) or out (build to canvas).

## In: Figma to SPEC

A frame comes in as direction, never as pixels to copy. The one exception is a host that started in Figma (see "When Figma is the source of truth" below).

- Read with `get_metadata` for structure and `get_design_context` for one frame at a time. Take `get_screenshot` for the still.
- The still is what the build is judged against, so it goes in the repo. Commit it in the sketch round's folder, `docs/sketches/<surface>/`, and point `Source:` at it. A Figma link alone is not a source: it can change after the pick, and the Critic can't open it (`disciplines/sketch-round.md`).
- The SPEC's Visual baseline keeps the Figma link exactly as given, with the committed still beside it.
- Values in the frame lose to the host. A color, size or spacing that the host's tokens already name is written as the token. A value the host has no token for is an assumption line in the SPEC, never a new token made up to match the frame.
- What the frame can't say goes in the SPEC as a question for the owner: states it doesn't draw, how it moves, what happens on a phone when only a desktop frame exists. The five states rule still asks for every state in full.
- A brand file read for Rand feeds `docs/direction.md`. It does not replace it.

## When Figma is the source of truth

Only for a host whose `docs/atelier-host.md` says `- Source of truth: figma <file key>`, on the owner's word. The owner drew it there first, and Atelier's job is to honor that work, not to redesign it.

- Build each part from its frame. Layout, order, type and spacing follow the frame, not Atelier's taste.
- Tokens still name the values. When the frame's value and the token's differ, that is a contradiction between the file and the code: ask the owner which one holds, and write the ruling in the host file. Never pick one quietly.
- What the frames don't draw (a state, a width, how it moves) is still a question for the owner. The frame never answers it by silence.

### A polished frame or a messy sketch

Frames come in two kinds, and the file doesn't say which. The owner may draw either, or have Claude draw one from a prompt.

- A polished frame is a blueprint. It has real words, real type and color, and one clear width. It goes in the list below and the build is compared with it.
- A messy sketch is direction. Its order and intent count, its pixels don't. It never goes in the list, and it comes in through "In: Figma to SPEC" above.
- A messy sketch doesn't have to be a Figma file. A phone photo of a pen drawing is enough. Keep the owner's message with it, word for word: a sketch can't show motion, sound or what happens after a tap, so that half of the brief is in the words.
- When work built from a messy sketch is handed over, say what came from the sketch, what came from the owner's words and what was added. The additions are the part the owner hasn't seen yet.
- Say which one you read it as, in one line, before building. When it could be either, ask the owner. A direction read as a blueprint copies accidents, and a blueprint read as a direction loses the work.

Auto layout is not needed for either. A frame without it gives plain positions, and the build turns them into rows, columns and spacing. Never ask the owner to add it, and never add it to their file.

A frame placed by hand has small wobbles: a title 1px higher than its neighbors, one gap of 22px in a row of 18px. Don't copy them, and don't fix them quietly.

- Put the parts on one even grid, and list every nudge in the PR: the part, where the frame has it, where the build has it.
- A nudge is a few pixels and never changes the order, the size of a part or what it says. Anything bigger is a question for the owner.
- Evening a row out raises the drift number, because an evened wobble and a mistake look the same to it. Open the picture and match every marked area to a line in the list. A mark with no line is a mistake to fix.

### The list of frames

The frames a build is held to are listed in `docs/figma/frames.json`, with each still beside it:

```
{ "limit": 1,
  "frames": [
    { "name": "product-card", "node": "12:34", "still": "product-card.png",
      "width": 320, "height": 240, "theme": "light", "bp": "lg" } ] }
```

- One entry per part, not per page: a small slip in a card is lost in a whole screen. Add the screen's own frame when layout matters too.
- `width` and `height` are the node's size from `get_metadata`, in px at 1x. Export the still with its background on, at 2x when the export allows it, and commit it. The Figma MCP's `get_screenshot` stops at 1x, which is enough. It also leaves out the background of a part that has none of its own, so take the whole screen once and crop each part out of it. A cropped part's `width` and `height` are the crop's.
- `theme` and `bp` say which render the frame was drawn for. A frame drawn between two of the host's breakpoints goes with the nearest one, and a part that stretches is better listed at the width it was drawn for.
- `limit` is the percent of the part that may differ before the render says so, `1` unless the owner says otherwise.
- Expect a little drift from lettering alone. The browser's copy of a font is rarely the exact version Figma has, so a line can end 1px to 4px early or late. On the first real screen that came to 0% to 2.2% of a part, with everything placed as drawn.
- The content has to match: the build renders the same words and the same image the frame shows, through a story or a fixture. Otherwise the check measures the sample text.

The render compares each part a plan names (`render/README.md`, `frames`). A part over the limit is a warning with a picture, answered in the assumptions log like any other. It never fails a build. The owner may move on in Figma: a newer frame is a new still, exported and committed, never a reason to ignore the old one.

## Out: build to canvas

What goes back onto the canvas is the real thing, so comments land on what was built.

- Draw with real components only: the host's Figma library instance, or a capture of the running build. A lookalike made of boxes and text is a redraw, and a redraw drifts (portfolio finding P47). Hand drawing is only for parts that don't exist yet, and they are labeled as new.
- Every addition goes inside a Section or a Frame, never on the open canvas.
- An edit frame keeps three layers so the clean state is one click away: Page, Editor chrome, Annotations.
- Colors bind to the file's variables, not raw hex. Dark frames are clones rebound to the dark mode, not repainted.
- Never remove and recreate a node the owner has touched. Patch the properties in place (`conventions.md`).
- Leave everything already on the page as it was. New work goes on a new page or below what is there.
- Check each frame with a screenshot and fix what is off, three rounds at most, then report what is still wrong.
- Hand back the page name and every frame's node id, so comments can be answered by id.

## Code Connect

Code Connect links a Figma component to the code component it stands for, so design context comes back with the real import.

- Use it only when the host has a Figma library whose components match code components one to one. A host with no library skips it and says so in `docs/figma.md`.
- Start from `get_code_connect_suggestions`, confirm each pair with the owner, then save it with `add_code_connect_map`. Never map a component to a lookalike.
- The confirmed map is copied into `docs/figma.md`, so a session without the Figma MCP can still read it.

## The host's record

Each host that uses Figma keeps one file, `docs/figma.md`:

```
# Figma

File: <name>, <link>
Pages: <page name>: <what it holds>, one line each
Library: <name and link>, or none
Code Connect: <component> = <import path>, one line each, or none
Last round trip: <yyyy-mm-dd>, <surface>, in <frame id> / out <frame id>
```

A session that learns a new page, frame or mapping updates it in the same PR.

## Gotchas the portfolio paid for

- Binding a fill to a variable drops the paint's opacity. Bind first, then read the fills back and set the opacity again.
- A cloned instance's inner layers only take a variable rebind in a second `use_figma` call after the clone. Pair the layers by child index, not by search order, when copying values across.
- In an auto-layout frame, anything laid on top needs `layoutPositioning` set to absolute, or the layout swallows it.
- An export through `use_figma` (`exportAsync` with `SVG_STRING`) brings icons and graphs in as real vectors when the download address is blocked. A group with only hidden layers refuses to export: export its visible children. One return holds about 64 KB.
- A cloud container can't download from figma.com or the MCP's upload address. Check visuals with a node screenshot inside `use_figma`. Get a small image in as base64 in chunks of about 6,000 characters, then make the image inside Figma.

## What this skill can't see

- Whether the owner's Figma file changed since the still was committed. The still is the record. A newer frame is a new pick.
- Whether a component on the canvas still matches its code. Code Connect only says which is which.
