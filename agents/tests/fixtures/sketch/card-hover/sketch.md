# Sketch: card-hover

## Inputs

- User: A recruiter skimming the case study index on a laptop between calls
- Arrives from: a link in an email to the home page, no sign-in
- Options: 2
- Finish: polished
- Surface: the project card on hover
- Real components: none, everything is new
- Look: docs/direction.md
- Kind: interactive
- Sheet: sheet.html

## Options

- opt-1 | structure: the caption slides up over the image from its bottom edge | assumes: every card has a caption
- opt-2 | structure: the image shrinks and uncovers the caption under it | assumes: the row can keep its height

## Existing UI

none, everything is new

## Pick

- Pick: opt-2
- Shot: pick.png
- Source: sheet.html
- Setting: duration = 240ms
- Setting: easing = cubic-bezier(0.2, 0, 0, 1)
- Setting: image scale = 0.92
