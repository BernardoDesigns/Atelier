# Failures: Layout and type

Traps about CSS, grids, spacing, sizes, fonts and optical alignment. One page of the trap ledger: the index and the rules for every item are in `failures.md`.

### F9
Name: Offscreen only at scrollTop 0
Trap: "Translated offscreen" only holds at scrollTop 0. Scroll anchoring moves `overflow:hidden` pages on resize, so closed sheets drift into view.
Shows up as: A closed sheet or panel peeking into view after a resize or rotation.
Instead: Use `overflow: clip`, reset scrollTop on resize, and set `visibility: hidden` on closed sheets.
Source: log:E2
Status: draft
Verify: scroll anchoring on `overflow:hidden` pages still behaves as described in current browsers.

### F13
Name: Background shorthand wipes the image
Trap: The CSS `background` shorthand resets `background-image`, so a hover rule written with it removes the image.
Shows up as: An image or gradient that vanishes on hover.
Instead: Use `background-color` in hover states.
Source: log:E15
Status: checked

### F14
Name: Bold on a font with weight gaps
Trap: Semantic `strong` silently falls back when the font family has weight gaps, so the bold is faked or missing.
Shows up as: Emphasis that looks smeared or does not change at all.
Instead: Set the font weight explicitly to one the family ships.
Source: log:E15
Status: checked

### F15
Name: Unscoped CSS order leaks
Trap: Unscoped rules depend on source order, so a later rule changes elements it was never meant to touch.
Shows up as: A style change in one component that moves something in another.
Instead: Scope the rules to a parent selector.
Source: log:E15
Status: checked

### F16
Name: Tailwind v4 buttons lose the pointer cursor
Trap: Tailwind v4 preflight gives buttons `cursor: default`.
Shows up as: Icon triggers and custom buttons with an arrow cursor on hover.
Instead: Add `cursor-pointer` to icon triggers.
Source: log:E15
Status: checked

### F17
Name: Orphaned CSS after deleting an element
Trap: Deleting a DOM element without its styles leaves dead rules behind that can match something later.
Shows up as: Unused base, hover or reduced-motion rules for a node that no longer exists.
Instead: Sweep the element's CSS in the same change: base, hover and reduced-motion rules.
Source: log:E15
Status: checked

### F28
Name: Centered story hides how a wide component behaves when narrow
Source: wrap:2026-11-19 finding 7
Check: The definition-of-done check `guardrails/dod-check.sh` (overflow) fails a build when any shot has overflowX above 0, tested by `guardrails/tests/fixtures/dod-gate/overflow-sm`.
Status: retired

### F41
Name: Centred on the line box, high to the eye
Trap: An icon beside a label is centred on the line box (1lh, align-items: center) and the Critic passes it as centred, but it still reads high next to the letters.
Shows up as: The owner sees the icon sit high on one-line tags after the Critic called it centred on every pass.
Instead: Judge icon and label alignment optically, against the text's cap or x-height, in the `@2x` still, not from the CSS box. The render plan makes one when the state's target has `"scale": 2`; the shot's `path2x` in the manifest names it.
Source: wrap:2026-12-05
Status: checked

### F51
Name: An optical measure taken in the wrong font
Trap: A script that measures cap or x-height builds its canvas font from the computed `font` shorthand, which Chrome can return empty, so it silently measures a fallback such as `10px sans-serif`.
Shows up as: Numbers that move when the ruler changes, an icon that shifts between two refreshes the owner compares, and nothing failing loudly.
Instead: Build the font from its computed parts, wait for `document.fonts.ready`, assert the family's `FontFace.status` is `loaded`, and print the font the measure used. Name the icon centre you measure (drawn box or ink centroid), because they differ by shape. Never change the ruler under a look the owner has already seen without saying so first.
Source: plan
Status: checked

### F57
Name: A minimum size on fitted type
Trap: A minimum font size on type fitted to the width makes the page scroll sideways on screens narrower than the smallest one in the SPEC.
Shows up as: Every rendered shot reports no overflow, because none is narrower than the SPEC's smallest width, and the page scrolls sideways on a narrower phone.
Instead: Let fitted type keep shrinking below the smallest named width, and check overflow there.
Source: wrap:2026-12-08 assumption A6
Status: checked

### F58
Name: A new ground under out-of-scope text
Trap: Changing the page ground breaks the contrast of text in sections the SPEC puts out of scope.
Shows up as: Text in a section the build never touched drops below AA on the new ground, and no state the SPEC names renders it.
Instead: When a build changes the ground, out-of-scope text stays at AA contrast on the new ground, and the SPEC says so.
Source: wrap:2026-12-08 assumption A14
Status: checked

### F81
Name: An inline link around an image
Trap: A link wraps an image but stays inline, so its focus ring draws around one text line.
Shows up as: The focus ring or hover outline hugs a line box at the image's foot, not the picture.
Instead: Make the anchor a block the size of the image.
Source: wrap:2026-12-12
Status: checked

### F82
Name: A size pinned from hand geometry
Trap: A criterion pins a size worked out by hand from one assumed height.
Shows up as: The build measures something else and the criterion cannot be met as written.
Instead: Pin the rule (which box wins where) and measure the number in the story before it goes in the SPEC.
Source: wrap:2026-12-12 (my generalisation)
Status: checked

### F88
Name: A second copy of a layout rule
Trap: A second surface gets its own copy of a layout rule.
Shows up as: The two surfaces match on the day and drift on the next edit.
Instead: Widen the one rule to name both parents, and test that no rule names one without the other.
Source: wrap:2026-12-16
Status: checked

### F89
Name: A nested grid that counts its own columns
Trap: A nested grid repeats its parent's column count.
Shows up as: The tracks only line up while the nested box has no padding or border.
Instead: Make the nested box a subgrid of the parent's tracks.
Source: wrap:2026-12-16
Status: checked

### F90
Name: Margins that leaned on collapsing
Trap: A stack moves from margins to a grid gap.
Shows up as: Negative margins written to fold into the old margin stop working, because grid items do not collapse margins.
Instead: List every margin that leaned on the old model and add a state for each.
Source: wrap:2026-12-16
Status: checked

### F92
Name: A dimmed state given as a fraction
Trap: A dimmed state is given as a fraction of strength.
Shows up as: Small type in that state falls under 4.5:1, and axe does not see it through an opacity.
Instead: Give the dimmed state as the lowest strength the direction allows for text, and compute the contrast from the tokens before the build.
Source: wrap:2026-12-16 (my generalisation)
Status: checked

### F113
Name: A size change checked in one state
Trap: A build changes a component's size and checks it in the one state and width it was asked about.
Shows up as: The new size breaks the component in another state (loading, error, long text) or at a narrow width nobody opened.
Instead: When a size changes, list every state and breakpoint the component shows in, check each, and test the narrowest one.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F114
Name: A library nav width kept without measuring
Trap: A build keeps a component library's default width for a side nav or menu.
Shows up as: The longest label wraps or is cut off, often only in one language or with one real name.
Instead: Before keeping the default, measure the longest real label at the default width and size the nav from it.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F125
Name: Two rules that switch at two widths
Trap: A default layout starts at one breakpoint and the rule that overrides it starts at a wider one.
Shows up as: Between the two widths the override is ignored. Pages set to be centered sit off center on an upright iPad mini (744px) and look right at 375 and at 768.
Instead: Change rules that depend on each other at one breakpoint. If two breakpoints leave a gap, give the gap a layout of its own and look at a shot inside it.
Source: wrap:2026-12-22 (my generalisation)
Status: approved

### F134
Name: A part no picture is wide enough to show
Trap: Something on the page only appears on a window wider than the widest picture anyone takes.
Shows up as: Every shot passes, and the first person to see the part is whoever opens the page on a big screen.
Instead: Look at the `wide` shots, which the render adds when the page's CSS or code says it changes further out. A part placed by a measured width gives no such sign, so say its width in the SPEC and open it there by hand.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F144
Name: A drawer stuck inside its section's layer
Trap: A drawer is fixed to the screen with a high `z-index`, but it is drawn inside a section with a layer of its own (`isolation`, `transform`, `z-index`).
Shows up as: The part of the page that follows the section, often the footer, shows through the drawer.
Instead: Open it with the last parts of the page behind it and check what is on top across its whole surface, not only at its middle.
Source: wrap:2026-12-25 (my generalisation)
Status: approved

### F153
Name: A wrapper that cuts off a style
Trap: An element gets a wrapper, and a rule that named it as a direct child (`>`) stops matching.
Shows up as: Nothing looks wrong until the layer has to flip or scroll. A Settings panel ran off the bottom of the window (portfolio PR 296).
Instead: Search the styles for each child selector that named the element, and test a layer where it has to flip.
Source: wrap:2026-12-28 (my generalisation)
Status: approved

### F154
Name: A part that follows from another layer
Trap: A part drawn in the outer window follows a block inside an editor's canvas or a scrolling page.
Shows up as: It trails the block on every scroll by a frame or more. A test in a hidden browser can't see it.
Instead: Draw it inside the block's own frame. When it can't live there, the script that places it also has to make the scroll: moving it in the scroll event still left it a frame behind (portfolio PRs 305 and 306).
Source: wrap:2026-12-28 (my generalisation)
Status: draft
Verify: on the owner's trackpad, that the menu no longer flutters when the script makes the scroll.

### F164
Name: A neighbour found by its place
Trap: Code reads the next or previous element, or a child by its number, to find another part of the page.
Shows up as: A later build puts something in between. Back to top took a closed, empty layer for the footer, so its arrow showed on pages nobody had scrolled (portfolio PR 340).
Instead: Name the part you need, with an id, a ref or a data attribute. Test it on the real page, at rest and after a scroll. A build that adds something to a shared layout looks for code that reads its neighbours.
Source: wrap:2026-12-30 (my generalisation)
Status: approved
