# Conventions

Literal standards. Each item is one rule with an exact value or pattern, and a Check line a reviewer can answer yes or no. `taste.md` holds the judgment calls.

Each item is a `### C<n>` heading, the one-line rule, then `Source:`, `Check:`, `Status:` and, optionally, `Verify:`.

`Status:` says who stands behind an item. `approved`: the owner said yes to it. `checked`: Claude checked it on the owner's word (2026-12-22), and it is in use without waiting for the owner. `draft`: something in it is still unproven, and its `Verify:` line says what.

### C1
Prose that carries a live count has separate phrasings for many, one and zero. At zero, the whole clause is rewritten, including its lead-in, instead of swapping the digit.
Source: log:A4
Check: Does every sentence with a live count have distinct many, one and zero phrasings, with zero rewriting the lead-in?
Status: checked

### C2
When a section only matters if it is included, one switch controls both inclusion and disclosure.
Source: log:A8
Check: Is there a single control for include-and-open, with no reachable open-but-excluded state?
Status: checked

### C3
When a scroll target cannot be reached, add exactly the missing scroll length for that action and remove it when the action is undone. No permanent spacer.
Source: log:A12
Check: Is the extra scroll room added per action and removed on undo, rather than a permanent spacer?
Status: checked

### C4
In a segmented control, the default option is the first segment.
Source: log:A13
Check: Is the default the first segment in every segmented control?
Status: checked

### C6
A treatment that spans a region edge to edge is its own fixed or absolute layer sized to the viewport, not a `::before` trapped by the container's padding.
Source: log:E3
Check: Is each edge-to-edge treatment a separate fixed or absolute layer sized to the viewport?
Status: checked

### C7
Over a backdrop whose color is not fixed, content fades with `mask-image`, not a gradient painted in the background color.
Source: log:E3
Check: Do fades over a variable backdrop use `mask-image` rather than a background-colored gradient?
Status: checked

### C8
A tooltip branches on `pointerType`. A mouse hovers (`pointerenter` and `pointerleave`). Touch and pen tap-toggle on `pointerdown`.
Source: log:E4
Check: Does the tooltip branch on `pointerType`, with mouse on hover and touch and pen on `pointerdown` toggle?
Status: checked

### C9
The tooltip bubble is `pointer-events: none`, switching to `auto` only under `pointer:coarse`, so it never blocks desktop hover.
Source: log:E4
Check: Is the bubble `pointer-events: none` except under `pointer:coarse`?
Status: checked

### C10
The tooltip caret is anchored to the trigger, and the bubble is positioned independently of it.
Source: log:E4
Check: Is the caret positioned from the trigger while the bubble has its own position?
Status: checked

### C11
When the border is the only selection signal, the selected state uses a 2px saturated border. A color change on a 1px translucent border reads as ambient.
Source: log:E7
Check: Is a border-only selected state 2px and saturated?
Status: checked

### C12
A persistent selected state layers `ring-1` over the 1px border instead of switching to `border-2`, which shifts content each cycle.
Source: log:E7
Check: Does the selected state use `ring-1` over a 1px border, with no switch to `border-2`?
Status: checked

### C13
Tap targets smaller than 44px grow to 44px using `p-2` and `-m-2`, so layout does not move.
Source: log:E7
Check: Is every tap target at least 44px, grown with `p-2` and `-m-2`?
Status: checked

### C14
Touch swipes record the start point, judge the whole gesture once at `pointerup`, and set `touch-action: pan-y`.
Source: log:E7
Check: Is each swipe judged once at `pointerup`, with `touch-action: pan-y` set?
Status: checked

### C15
Trackpad swipes use a module-level lock that engages before the DOM swap and releases when wheel events go silent, not on a fixed cooldown, because momentum runs 300 to 600ms.
Source: log:E7
Check: Does the trackpad lock engage before the DOM swap and release on wheel silence rather than a timer?
Status: draft
Verify: trackpad momentum timing and `pointercancel` behavior on current browsers.

### C16
Fitted layouts are sized with `svh`, never `dvh` or `vh`, plus `env(safe-area-inset-bottom)`.
Source: log:E8, log:A10
Check: Are fitted layouts sized in `svh` with `env(safe-area-inset-bottom)`, and no `dvh` or `vh`?
Status: checked

### C17
Height-driven layouts are tested at the visible viewport height, not the screen height. Browser bars can take about 20% of a phone, so a layout that works at 844 can fail at 664.
Source: log:E8, log:A10
Check: Was each height-driven layout tested at the visible viewport height, for example 664 on an 844 phone?
Status: checked

### C18
When content is bounded to the viewport height, the visual is the flex-shrink target and the controls are `shrink-0`.
Source: log:E8
Check: Is the visual the shrinking item and every control `shrink-0`?
Status: checked

### C19
Width responds through container queries and height responds through `min-height` media queries. The two axes are kept separate.
Source: log:E8
Check: Do width changes use container queries and height changes use `min-height` media queries?
Status: checked

### C21
Wide-but-short viewports are a first-class breakpoint: `(min-width: 1024px) and (max-height: ~900px)`.
Source: log:E9
Check: Is there a rule for `(min-width: 1024px) and (max-height: ~900px)`?
Status: checked

### C22
Responsive behavior is keyed on a measured layout size, with a `ResizeObserver` crossing a threshold, not on device class and not on live text-versus-graphic collision.
Source: log:E9
Check: Is each responsive switch triggered by a `ResizeObserver` crossing a threshold?
Status: checked

### C23
Responsive thresholds are named constants at the top of the file.
Source: log:E9
Check: Is every threshold a named top-of-file constant?
Status: checked

### C24
For SSR, a responsive flag is initialized to match the server render and resolved in an isomorphic layout effect before paint.
Source: log:E9
Check: Is the flag initialized to the server value and resolved in an isomorphic layout effect?
Status: checked

### C25
Styles are scoped with descendant selectors when the state is already encoded in the DOM.
Source: log:E13
Check: Are state styles written as descendant selectors off the state class?
Status: checked

### C26
User-visible accents take the brand token, not a mechanical or internal one.
Source: log:E13
Check: Does every visible accent reference the brand token?
Status: checked

### C27
A color rebrand takes two passes. Flip the token, then sweep the whole hue family (hardcoded hex, `rgba`, hover variants, glows, gradient stops, tints).
Source: log:E13
Check: After the rebrand, was the whole hue family swept, with every CTA pressed?
Status: checked

### C29
A monochrome SVG is recolored with a CSS mask and a solid fill, with the URL in an inline custom property, rather than by editing the asset.
Source: log:E13
Check: Is each recolored monochrome SVG done with a CSS mask and solid fill?
Status: checked

### C30
In the stacked mobile layout, fixed heights that existed to align neighbors on wide screens are released to `auto`.
Source: log:C2
Check: Are fixed heights released to `auto` in the stacked mobile layout?
Status: checked

### C32
Every long-press or swipe action is also available as a tap, and tappable controls sit alongside the swipe.
Source: log:C8
Check: Is every long-press or swipe action also reachable by a tap?
Status: checked

### C34
Local state updates immediately, and persistence happens in the background.
Source: log:C9
Check: Does the UI update before persistence returns?
Status: checked

### C35
Every state-changing action has an undo.
Source: log:C9
Check: Is undo available after each state-changing action?
Status: checked

### C36
Batches use a single submit-all instead of individual action buttons.
Source: log:C11
Check: Is there one submit for the batch?
Status: checked

### C37
Both the suggested value and the final value are recorded.
Source: log:C11
Check: Are suggested and final values both stored?
Status: checked

### C38
In rule builders, downstream options are filtered by the upstream selections.
Source: log:C12
Check: Do downstream options depend on the upstream selection?
Status: checked

### C39
When a trigger change invalidates downstream fields, they clear silently, because orphaned selections are worse than empty fields.
Source: log:C12
Check: Do invalidated downstream fields clear without a blocking message?
Status: checked

### C41
A diagram that needs a legend is split into more than one diagram.
Source: log:C19
Check: Is every diagram free of a legend?
Status: checked

### C44
UI transitions run 300 to 500ms.
Source: log:C22
Check: Does every UI transition last between 300 and 500ms?
Status: checked

### C49
A child's animation is delayed until its parent's fade-in completes, or it plays behind opacity 0.
Source: log:C23
Check: Does each child animation start after its parent's fade-in ends?
Status: checked

### C52
Before recreating anything from a reference, every element is inventoried and each is verified in the rebuild. Omissions and simplifications are flagged explicitly, never made quietly.
Source: log:C32
Check: Was every reference element inventoried, with each omission or simplification flagged?
Status: checked

### C53
When Figma is the source of truth, specific properties are patched in place. A node the user has touched is never removed and recreated.
Source: log:C35
Check: Were changes patched in place, with no touched node deleted and rebuilt?
Status: checked

### C55
Design annotations are stripped before usability testing.
Source: log:C36
Check: Are annotations removed from the build used for testing?
Status: checked

### C57
Design deliverables use no italics.
Source: spec-convention, log:S1
Check: Is there any italic (copy, `em`, `font-style`, italic font variant) in the deliverable?
Status: checked

### C58
Emphasis is bold, `font-weight` 600 or 700. For a single-weight serif with no bold axis, emphasis uses a brand accent color instead, after checking the loaded font's weight axis.
Source: spec-convention, log:S1
Check: Is every emphasis weight 600 or 700, or an accent color where the font has no bold axis?
Status: checked

### C63
On dark canvases, muted text is `#959590` or lighter (about 6.7:1).
Source: spec-convention, log:S5, log:C17
Check: Is muted text on dark at least `#959590`?
Status: checked

### C64
On dark canvases, decorative borders are at least `rgba(255,255,255,0.15)`.
Source: spec-convention, log:S5, log:C17
Check: Are decorative borders on dark at least `rgba(255,255,255,0.15)`?
Status: checked

### C65
On dark canvases, structural borders are at least `rgba(255,255,255,0.28)` (WCAG 3:1 for non-text UI).
Source: spec-convention, log:S5, log:C17
Check: Are structural borders on dark at least `rgba(255,255,255,0.28)`?
Status: checked

### C66
Metrics are distributed across their container: first left-aligned, middle centered, last right-aligned.
Source: spec-convention, log:S9
Check: Is the first metric left-aligned, the middle centered and the last right-aligned?
Status: checked

### C67
Description text fills the width of its container, since short lines in a wide container read as a layout error.
Source: spec-convention, log:S9
Check: Does description text span the full container width?
Status: checked

### C71
A build may add a prop to an existing shared UI component (a `components/ui` file, or the host's equivalent) when all four of these hold. The prop is opt-in, and a test proves the default render is unchanged. The prop has its own story and its own test. The change is written in the assumptions log as a system change. The prop changes how the component presents, not what it does. Anything else is a wrapper or a question to the user: a changed default, new behavior, or a prop only one screen could want. Where the host's own rules forbid editing shared components, the host's rules win.
Source: wrap:2026-11-20
Check: Does every prop added to a shared UI component meet all four conditions (opt-in with the default proven unchanged, own story and test, logged as a system change, presentation only)?
Status: approved

### C72
A note that explains the consequence of a valid choice uses the system's warning color, or a neutral or informational color where the system has none, never the error color kept for failures.
Source: wrap:2026-11-21
Check: Is every consequence note in the warning color (or a neutral or informational one where the system has none), with the error color used only for failures?
Status: checked

### C73
At the wrap review, assumptions are listed in two groups, "needs my decision" first and "for the record" second.
Source: wrap:2026-11-23
Check: Are the assumptions split into those two groups, with the needs-decision group first?
Status: checked

### C74
Every id an `aria-describedby` or `aria-labelledby` names resolves to an element on the page, and a test checks it, above all when the id comes from a library component's internals.
Source: wrap:2026-12-05 finding 4
Check: Does a test assert that every id in each aria-describedby and aria-labelledby resolves to an element?
Status: checked

### C75
A focus test checks the focus ring itself, its colour against the focus token in each theme, never only that some outline exists.
Source: wrap:2026-12-05
Check: Does each focus test compare the focused element's outline colour with the focus token?
Status: checked

### C76
A SPEC that takes a reduced-motion exception on G11 lists a hand check with Reduce motion on, saying what the owner should see.
Source: wrap:2026-12-09 finding 1
Check: Does every SPEC with a G11 reduced-motion exception have a hand check that names Reduce motion?
Status: checked

### C77
Draggable surfaces show grab at rest and grabbing while held, and grabbing holds until release even when the pointer leaves the surface (pointer capture).
Source: wrap:2026-12-09 finding 1
Check: Does every draggable surface show grab at rest and grabbing while held, until release, also when the pointer leaves it?
Status: checked

### C78
A transition the SPEC marks not filmable gets an Owed line in the status file naming where it will first be filmed.
Source: wrap:2026-12-10
Check: Does every not filmable transition in the SPEC have an Owed line in the status file that names a page or ticket?
Status: checked

### C79
On a surface that already trades the foreground and ground colors, selected text trades them back, so a selection is never the same color as the surface under it.
Source: wrap:2026-12-10 finding 7
Check: Does every filled surface that holds selectable text have a selection style that differs from the surface?
Status: checked

### C80
Anything that floats over the page carries a 1px line in the opposite token around it, so it reads on both grounds.
Source: wrap:2026-12-11 (my generalisation)
Check: Does every floating element (a bar, a frame, a handle) have a 1px line in the opposite token around it?
Status: checked

### C81
A scrolling strip of controls shows each control whole or not at all: no control is cut at the strip's edge or beside a pinned control.
Source: wrap:2026-12-11 finding 3
Check: At rest, is every control in a scrolling strip either fully visible or fully out of view?
Status: checked

### C82
A hover or focus line around an element is drawn with outline, never a border, so the element's box cannot shift.
Source: wrap:2026-12-12 (my generalisation)
Check: Is every hover or focus line around an element drawn with outline and not a border?
Status: checked

### C83
When an element is hovered and focused at once, it shows its focus ring alone.
Source: wrap:2026-12-12 (my generalisation)
Check: Does an element that is hovered and focused at once show only its focus ring?
Status: checked

### C84
A criterion names a color by its token, never by the color's literal name, so it trades in dark.
Source: wrap:2026-12-12 (my generalisation)
Check: Does every criterion that names a color name its token and not the color's literal name?
Status: checked

### C85
A state that looks the same as default is proven by a play and is not listed under States to cover, unless the spec gate asks for it by name.
Source: wrap:2026-12-12 (my generalisation)
Check: Apart from the names the spec gate asks for, is every state under States to cover one that looks different from default?
Status: checked

### C86
Any anchored layer's SPEC lists a "least room" state, its anchor at the page floor in a short viewport with its tallest content, and one gate test opens it there.
Source: wrap:2026-12-12 (my generalisation)
Check: Does every SPEC with an anchored layer list a least-room state, and does a gate test open the layer there?
Status: checked

### C87
A style that must win over a third-party stylesheet is proven inside the real host, or the proof is listed as owed.
Source: wrap:2026-12-16
Check: Is every style that has to beat a third-party stylesheet proven in the real host, or on an Owed line?
Status: checked

### C88
A look that two things share means only one of them at a time: while one is on the screen, the other is not drawn.
Source: wrap:2026-12-16
Check: For every look that two things share, is only one of them ever drawn at a time?
Status: checked

### C89
A kit story shows an element at fixed values and never re-implements the rules of the lane that will place it.
Source: wrap:2026-12-16
Check: Is every kit story free of placing rules that belong to the lane that mounts the element?
Status: checked

### C90
An edit state of a public component wraps the public component and never edits it.
Source: wrap:2026-12-16
Check: Is every public component unchanged by the edit state built around it?
Status: checked

### C91
A sketch that shows UI which already exists is built from the real components (Storybook or the real build), state by state, and is never redrawn by hand. Hand drawing is only for the parts that are new.
Source: wrap:2026-12-16
Check: Is every existing component in the sketch rendered from the shipped code, with only the new parts drawn by hand?
Status: checked

### C92
A status signal (its shape, color, words and behavior) means the same thing on every page that shows it, and changes only when the owner approves that change by name.
Source: wrap:2026-12-16 (my generalisation)
Check: For every state, does each page show the same signal as the reference page, with any changed signal approved by name?
Status: checked

### C93
Two surfaces that draw the same thing, such as an editor canvas and the public page, have a standing test in the suite that compares them. A script run once does not count.
Source: wrap:2026-12-18 (my generalisation)
Check: For every pair of surfaces that draw the same thing, does a test in the suite compare them on every run?
Status: checked

### C94
A test that reads live content asks that it has at least certain things, never exactly these things. A test that needs fixed content has content files of its own, so a real publish or a test running beside it cannot fail it.
Source: wrap:2026-12-18 (my generalisation)
Check: Does every test still pass after one more item is published, and does every test that needs fixed content read files only it uses?
Status: checked

### C95
Every "Not checked" line in a PR body is also written, in the same turn, on the host's one running list of things for the owner to try. A line moves to Done there when the owner says they tried it.
Source: wrap:2026-12-18 (my generalisation)
Check: Is every "Not checked" line of the PR body on the running list, and is nothing under Done that the owner has not said they tried?
Status: checked

### C96
An approval is answered where the work lives. When the owner approves a merge outside the thread that owns the PR, the owning thread brings them a one-tap question. An approval passed along by another agent never merges anything.
Source: wrap:2026-12-18 (my generalisation)
Check: Was every merge approved by the owner's own answer in the thread that owns the PR?
Status: checked

### C97
Anything a person can reach on a phone has one automated test of its main path at phone width, with real taps and no hover. Getting into a mode and back out of it counts as a main path. This is the automated half: the owner's check on a real phone after the merge still stands.
Source: wrap:2026-12-18 (my generalisation)
Check: For everything reachable on a phone, does one test finish its main path at phone width with taps only, the way out of each mode included?
Status: checked

### C98
Every control that is drawn does something where it is drawn. Every action stays reachable by pointer and by tap when another toolset takes over the same space. Anything a person can add, they can remove. Every field an editor saves is read by some public page, or it is dead too. A build is checked for dead and unreachable controls and fields before it is called ready.
Source: wrap:2026-12-18 (my generalisation)
Check: Does every drawn control do something where it is drawn, is every action reachable by pointer and by tap in every toolset, can everything a person can add be removed, and is every saved editor field read by a public page?
Status: checked

### C99
Edit mode is the real page. The editor renders the page's own shell and parts, never a copy of them. A new public part lands in the editor in the same PR. Over anything that navigates, the edit pointer becomes a normal link pointer, and a test checks it.
Source: wrap:2026-12-18 (my generalisation)
Check: Does the editor render the page's own shell and every public part, and does a test show a normal link pointer over each thing that navigates in edit mode?
Status: checked

### C100
On a phone bar, first cut what cannot work in that context: device previews, for one, stay on computers. Whatever is left and does not fit is reached by swipe. It is never dropped, wrapped or shrunk. A swipe test reaches the last tool.
Source: wrap:2026-12-18 (my generalisation)
Check: Is every tool on the phone bar one that can work on a phone, and does a test swipe the bar and reach its last tool?
Status: checked

### C101
Every ask that waits on the owner's approval ends with the exact words that will count as a yes. A gate that refuses says what it would accept.
Source: wrap:2026-12-18 (my generalisation)
Check: Does every ask for approval end with the words that count, and does every refusal from a gate name an input it would accept?
Status: checked

### C102
A no sticks. When the owner corrects a decision, the corrected version is restated once, and the old line is never offered again. The owner quoting an agent's words is not a yes to them.
Source: wrap:2026-12-18 (my generalisation)
Check: After each correction, was the corrected version restated once, and did the old line or a quote of an agent's words never come back as approved?
Status: checked

### C103
The list of things owed to the owner's eyes is sorted into "before launch" and "when you pass by". Only the first kind is owed. A small fix that is easy to revert may ship first and be checked live.
Source: wrap:2026-12-18 (my generalisation)
Check: Is every line on the list under one of the two headings, and is nothing held back for a look that sits under "when you pass by"?
Status: checked

### C105
When a design is replaced, its editor fields go with it. The build that replaces it lists every field the old design saved and either wires each one to the new page or removes it.
Source: wrap:2026-12-19 (my generalisation)
Check: Does the build that replaced a design list each field the old design saved, and is each one now read by the new page or removed?
Status: checked

### C106
Off center is a choice for wide screens. On an upright tablet and anything narrower, content has equal room on both sides or lines up with an edge, and a control that stands alone is centered, unless the owner picks otherwise.
Source: wrap:2026-12-22 (my generalisation)
Check: In the `tablet` shots, does every main part have equal room on both sides or line up with an edge, and is every `offCenter` warning fixed or marked as the owner's choice?
Status: approved

### C107
A shared UI component is a contract (a `components/ui` file, or the folder the host file's `- Wrappers:` line names). Taking away or renaming a prop, a slot or a variant needs the owner's yes before the change, and the PR body names it on one line: `Contract change: <Component> drops <prop> | "<the owner's words>" | <yyyy-mm-dd hh:mm>`. One shared component's contract change per PR. Adding a prop stays under C71. A vendor's package is never yours to change, so this covers the host's own wrappers around it, and a host with no design system has nothing to protect.
Source: plan
Check: The PR gate runs `guardrails/contract-check.sh`, so a drop it can see is its to catch. Did the owner say yes before the change, and not after it was built? Where the script says `not checked`, and for what it can't see (a narrower type, a prop that became required, a changed default), does the diff take anything away from a shared component?
Status: approved

### C108
A test about time never waits for it. A unit test uses a fake clock and moves it by hand, and a browser test waits for the thing itself: the text, the state, the request it needs. For something late, it winds the page's clock forward. No sleep, no longer timeout, no quiet network (F148). A real wait is slow on every run and wrong on a busy machine.
Source: plan
Check: `guardrails/wait-check.py` warns about a real wait it can see. Does any new or changed test wait a set time, or race one, inside a helper it can't see?
Status: approved

### C109
A sign-in form always has a name field that a password manager can file the password under, shown or not (`autocomplete="username"`). A move to a new domain tells the owner that the saved password doesn't come along.
Source: wrap:2026-12-28 (my generalisation)
Check: Does every form with a password field also have a filled `username` field? If the address changed, does the PR say to save the password again?
Status: approved

### C110
A preview shows the live site's published content and never writes to it. When it can't, the message with the link says what will be missing. A store of its own is safe and can still be empty, so the owner looks at a page with nothing on it.
Source: wrap:2026-12-28 (my generalisation)
Check: Was the preview opened before the link was sent, and does it show the content the live site shows? If not, does the message say what is missing? Can nothing done there change the live site?
Status: approved

### C111
Before an AI-enlarged photo goes live, it is compared with its original at full size: faces, lettering, hands and edges. One with invented detail is repaired or left out, and the owner sees the pairs. 5 of 34 had details that were never there.
Source: wrap:2026-12-28 (my generalisation)
Check: Does the PR list each enlarged photo with what the comparison found, and did the owner see the pairs?
Status: approved

### C112
One idea gets one list. Before a build adds a list, a field or a set of tags, it looks for one that already answers the same question and uses it, or the SPEC says why there are two. With two, the owner fills in one and the page reads the other: labels above a title were set, and "More like this" read the private tags (portfolio PR 327).
Source: wrap:2026-12-29 (my generalisation)
Check: For each list, field or set of tags the diff adds, does nothing in the host already answer the same question, or does the SPEC say why there are two?
Status: approved

### C113
A field takes what the person meant when there is only one way to read it: a web address typed without `https://` gets it. A path, a `#` link, an email or an address with its own scheme isn't a short web address, and `javascript:` is refused. What is refused says why, beside the control and in view, with a phone's keyboard open. A reason nobody can see is a dead button: "Set link" gave its reason behind the keyboard, and it looked like nothing happened (portfolio PR 340).
Source: wrap:2026-12-30 (my generalisation)
Check: Does each field the diff adds or changes take the usual short forms of its value? Is every refusal beside its control, inside the part of a phone's screen the keyboard leaves free?
Status: approved

### C114
When a request names a kind of thing, such as "any rule" or "every button", list every one on the rendered pages first, filled boxes as well as borders. Give the kind one token named for its job, check it in each theme, and add a test that fails when a new one has its own color. Name any left out before the merge. A pull request changed three rules and left the rest, and a second one gave all of them one token (portfolio PRs 359 and 367).
Source: wrap:2026-12-31 (my generalisation)
Check: Does a request about a kind of thing come with a list of every one on the rendered pages, one token they all read in each theme, a test that fails on a new one with its own color, and the names of any left out?
Status: approved

### C115
Before a change to a domain, its DNS, its security record (DNSSEC) or its hosting, tell the owner what could stop working, for whom and for how long, and how to undo it. Ask if they are about to share the site. Wait for a yes, then change one thing at a time. A domain's settings were changed just after the owner had shared the site, and 90 minutes later it wouldn't open on one phone network. Why is not confirmed. The owner: "I wish you would have warned me about this btw" (Dec 31, 2026).
Source: wrap:2027-01-01 (my generalisation)
Check: Before each such change, was the owner told what could break, for whom, for how long and how to undo it, and asked whether the site is about to be shared? Is their yes there, and was one thing changed at a time?
Status: approved

### C116
The first time the owner is shown a change to content they published, that same question names every file by its path: "May I publish this alt text to `content/site.json` and `content/case-studies/`?" A folder, with its last slash, will do when every change in it is shown. Their yes is the one the published content check wants (U112). Write the `Published files:` line from it, with the same names, and don't ask again. An owner read 124 alt texts and said "you're good to publish the alt text". The question hadn't named the files, so the check refused it and a card asked again (portfolio PR 391).
Source: wrap:2027-01-02 (my generalisation)
Check: Is the question on the `Published files:` line the one that first showed the owner the change, and was the owner asked only once?
Status: approved
