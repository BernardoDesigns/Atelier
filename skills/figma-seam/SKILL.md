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

A frame comes in as direction, never as pixels to copy.

- Read with `get_metadata` for structure and `get_design_context` for one frame at a time. Take `get_screenshot` for the still.
- The still is what the build is judged against, so it goes in the repo. Commit it in the sketch round's folder, `docs/sketches/<surface>/`, and point `Source:` at it. A Figma link alone is not a source: it can change after the pick, and the Critic can't open it (`disciplines/sketch-round.md`).
- The SPEC's Visual baseline keeps the Figma link exactly as given, with the committed still beside it.
- Values in the frame lose to the host. A color, size or spacing that the host's tokens already name is written as the token. A value the host has no token for is an assumption line in the SPEC, never a new token made up to match the frame.
- What the frame can't say goes in the SPEC as a question for the owner: states it doesn't draw, how it moves, what happens on a phone when only a desktop frame exists. The five states rule still asks for every state in full.
- A brand file read for Rand feeds `docs/direction.md`. It does not replace it.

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
- A cloud container can't download from figma.com or the MCP's upload address. Check visuals with a node screenshot inside `use_figma`. Get a small image in as base64 in chunks of about 6,000 characters, then make the image inside Figma.

## What this skill can't see

- Whether the owner's Figma file changed since the still was committed. The still is the record. A newer frame is a new pick.
- Whether a component on the canvas still matches its code. Code Connect only says which is which.
