# Sketch: edit-bar

## Inputs

- User: The site owner fixing a typo on a live page from a laptop
- Arrives from: the live page, through the edit link in the footer, signed in
- Options: 3
- Finish: wireframe
- Surface: the edit bar on every page
- Real components: PublishBar, ExitLink
- Look: structure only
- Kind: flat
- Sheet: https://www.figma.com/design/fixture/edit-bar?node-id=1-2

## Options

- opt-1 | structure: one bar at the top, exit on the left, publish on the right | assumes: the page title is already on screen; nobody edits two pages at once
- opt-2 | structure: publish floats bottom right, exit moves into the page menu | assumes: the page menu stays open while editing
- opt-3 | structure: a side rail with exit first, then publish, then the page's settings | assumes: the screen is at least 1024 wide

## Existing UI

- PublishBar | from: src/components/PublishBar.tsx | states: draft, saving, failed, published
- ExitLink | from: src/components/ExitLink.tsx | states: default, focus

## Pick

- Pick: opt-1
- Shot: pick-draft.png
- Shot: pick-failed.png
- Source: https://www.figma.com/design/fixture/edit-bar?node-id=1-3
- Settings: none
