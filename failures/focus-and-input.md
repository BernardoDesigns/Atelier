# Failures: Focus and input

Traps about focus, keyboard, touch, pointer, live regions and disabled controls. One page of the trap ledger: the index and the rules for every item are in `failures.md`.

### F8
Name: Dismiss tap that reopens its surface
Trap: A global tap-to-open listener fires on the tap that was meant to dismiss the surface.
Shows up as: A sheet or panel that closes and reopens straight away on touch.
Instead: Dismiss controls stop propagation, and a global tap-to-open listener ignores events from inside the surface it opens.
Source: log:E2
Status: checked

### F10
Name: Vertical drag canceled on touch
Trap: On touch, a vertical drag can fire `pointercancel` before `pointerup`, so a drag gesture ends without its release handler running.
Shows up as: A swipe-to-dismiss or drag that works with a mouse and stalls on a phone.
Instead: Give dedicated gesture surfaces `touch-action: none`, and keep scrollable content on its normal panning.
Source: log:E2
Status: checked

### F26
Name: Pending state with nothing focusable
Trap: Disabling every control in a dialog while a request is pending drops focus to body and breaks the trap.
Shows up as: Tab leaves the dialog, or focus lands on the page, during a confirming state.
Instead: Keep one control focusable (aria-disabled with an early-return handler) and move focus to it when pending starts.
Source: wrap:2026-11-19 finding 4
Status: checked

### F29
Name: Live region on a display: contents box
Trap: A `role="status"` or `aria-live` region is styled `display: contents` to avoid adding a gap while empty.
Shows up as: Older WebKit drops the role, so the note may never announce on a phone, and current VoiceOver may too, while jsdom tests pass.
Instead: Keep the region a real, always-mounted box that collapses to zero height while empty, and fill it with text when the note appears.
Source: wrap:2026-11-21 finding 3
Status: draft
Verify: on an iPhone with VoiceOver, that a `display: contents` live region is silent on current iOS.

### F30
Name: axe passes, state still unreadable
Trap: Treating zero axe violations as proof that every state is readable.
Shows up as: An off Switch track far below 3:1 against the page passes axe, because axe does not test non-text contrast (WCAG 1.4.11), and it reads as disabled. A color that only appears in a state no shot renders, such as field error text, passes too.
Instead: Check by hand that a toggle's off track and thumb reach 3:1 against what touches them, in every theme the host ships, and render every state that brings in a new color.
Source: wrap:2026-11-21
Status: checked

### F40
Name: Focus moved to a container scrolls the page
Trap: Code moves focus to a container that can be taller than the screen with a plain `focus()`.
Shows up as: The page shifts when the container takes the focus, by how much depends on the browser and the layout.
Instead: Pass `preventScroll: true`, and check that the test fails without it, because some positions don't move at all.
Source: wrap:2026-11-24 finding 1
Status: checked

### F72
Name: The keyboard promise that skips the first step
Trap: A promise that the keyboard can do everything the pointer can is held by a list of criteria, and every one covers a control reached after the first step.
Shows up as: Nothing selects a block by keyboard. The walk selects only by a workaround, the Critic scores accessibility 2, and two criteria are added a pass late.
Instead: When writing the SPEC, walk the Core task by keyboard on paper, and give its first step its own criterion.
Source: wrap:2026-12-11 (my generalisation)
Status: checked

### F79
Name: A hit-area story with the neighbours left out
Trap: A story proves a press target with elementFromPoint, but renders the block alone, without the overlays the real page lays around it.
Shows up as: The play passes; on the edit page a press lands on a neighbour's invisible layer (an add line's gap or its unseen "+") and does nothing or the wrong thing.
Instead: Any story that proves a hit area renders the real neighbours (the block above and below, each with its add line) and probes the edges of the area as well as its middle.
Source: wrap:2026-12-12 (my generalisation)
Status: checked

### F80
Name: pointer-events gated on :hover
Trap: Making a control take no pointer events until its parent is hovered, to stop it catching presses while it is invisible.
Shows up as: Testing-library clicks (and voice control, switch access) refuse the control, since they press it without a real hover first.
Instead: Keep the control pressable and order it with z-index instead: under the thing it must not steal from while unseen, over it once shown.
Source: wrap:2026-12-12
Status: checked

### F93
Name: A focus ring nobody asked for
Trap: Code moves focus when a layer opens or a page loads, and trusts `:focus-visible` to hide the ring from a person who never touched the keyboard.
Shows up as: A ring or underline on the first button after a mouse click, or on page load, because the browser can report a control focused by script as `:focus-visible`.
Instead: Show the focus look only after keyboard use. When a pointer opened the layer, put focus on the layer itself (`tabindex="-1"`, no ring) and not on its first control. When the keyboard opened it, focus the first control and show the ring. Don't move focus on page load. Test both ways in, and the page as it loads.
Source: wrap:2026-12-17 (my generalisation)
Status: checked

### F98
Name: A desktop toolbar made to fit a phone
Trap: Every control of a wide toolbar is carried down to the narrowest width, with nobody asking which of them can work there.
Shows up as: A control the screen cannot use, such as a device preview on a phone, pushes one the person needs past the edge, behind a hint that is not tappable. Checks that scroll by script all pass.
Instead: In the SPEC, list the controls for each breakpoint and say why each one stays. Cut the ones that cannot work there, make anything that looks tappable a real control, then finish each task by tap at the smallest width.
Source: wrap:2026-12-18 (my generalisation)
Status: checked

### F100
Name: Clicking an aria-disabled control
Trap: A test clicks a control that is `aria-disabled` to prove nothing happens.
Shows up as: Playwright waits its full 30 seconds for the control to become actionable, then times out, and the test reads as slow or flaky.
Instead: Press it with the keyboard, then assert that nothing changed. If it has to be a click, send it straight to the control (`dispatchEvent("click")`). `force: true` doesn't wait for it to stand still, so on a control that is still moving the click lands on whatever is there (portfolio PR 380).
Source: wrap:2026-12-19 (my generalisation)
Status: checked

### F106
Name: A render prop the library treats as a component
Trap: A library prop called `render` (Carbon's `HeaderContainer` is one) gets an inline function.
Shows up as: The library treats the prop as a component, so each render makes a new one: the page under it re-mounts and keyboard focus drops to the body.
Instead: Define the function once, outside the component, or check the library's docs for how it uses the prop. Test that focus stays put after a state change.
Source: wrap:2026-12-21 (my generalisation)
Status: approved

### F119
Name: A late answer removes the thing you are on
Trap: An answer that comes late (a sign-in check, a refresh) takes away a panel or a control the person can be on.
Shows up as: The focus falls to the page body, and only when the answer lands at the wrong moment.
Instead: Move the focus to what replaces it, and test with the focus on the thing that goes when the answer lands.
Source: wrap:2026-12-22 (my generalisation)
Status: approved

### F120
Name: A focus fix for one reason out of two
Trap: A control can go away for more than one reason, and the focus is moved for only one of them.
Shows up as: The fix holds in its own test, and the focus is lost when the control goes for the other reason.
Instead: Tie the focus rule to the control going, whatever made it go, and test each reason.
Source: wrap:2026-12-22 (my generalisation)
Status: approved

### F127
Name: A jump link that reads as Back
Trap: A page gives the browser's Back button a meaning, and also has a link that jumps within the page, such as "Skip to main content" or a menu's placeholder `#`.
Shows up as: The jump adds a history step, so the page takes it for Back and throws the person out of what they were reading.
Instead: Have the link move the focus itself and add nothing to the history. Ignoring the extra step isn't enough: going back to it, the browser still puts the focus on the content, not where the person was (Canon PR 143). Give no control a bare `#` address, and test the skip link, then an answer, then Back.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F129
Name: A phone menu that stays open over the page
Trap: A menu sits beside the page on a computer and over it on a phone, and picking a page is only tried on the computer.
Shows up as: On a phone the page changes behind the menu, and the person sees nothing happen.
Instead: Close the menu on a pick at the widths where it covers the page, move the focus to the new page, and test it by tap and by Enter.
Source: wrap:2026-12-23 (my generalisation)
Status: approved

### F142
Name: A form picked from a press that never came
Trap: A menu decides between its phone form and its desktop form from the press that opened it.
Shows up as: A finger lands a few pixels beside a small button, the browser still sends the click, no press is seen, and the phone gets the desktop menu.
Instead: Read the form from the device (`(hover: none), (pointer: coarse)`), and use the press only on a device that has both. Test a click with no press before it.
Source: wrap:2026-12-25 (my generalisation)
Status: approved

### F143
Name: A hover look that stays on after a tap
Trap: A button's filled look is written as `:hover` with no condition.
Shows up as: On a phone the button stays filled after its menu closes, as if still pressed. Desktop emulation lets go of hover by itself and shows nothing wrong.
Instead: Write hover looks inside `@media (hover: hover)`, and look at each button at rest after its tap.
Source: wrap:2026-12-25 (my generalisation)
Status: approved

### F147
Name: A field that zooms the phone in
Trap: A text field is set smaller than 16px.
Shows up as: iPhone zooms the page in when the field is tapped and stays zoomed after the keyboard closes, so anything pinned to the corner is off the screen. No emulator shows it.
Instead: Set fields at 16px or more on touch screens. Where the size has to stay, cap the zoom on that page only, and never on public pages.
Source: wrap:2026-12-25 (my generalisation)
Status: approved

### F161
Name: A helper that outlives its field
Trap: A dot, handle or menu is placed from an element's box on every frame, and keeps its reference after a re-render swaps that element out.
Shows up as: The old element measures as an empty box at 0,0, so the helper sits in the page's top left corner (portfolio PR 314).
Instead: Before drawing, check that the element is still in the page (`isConnected`, a box with a size). End the browser test by asserting nothing of the helper is left once its owner goes.
Source: wrap:2026-12-28 (my generalisation)
Status: approved

### F163
Name: Tools placed by the window's height
Trap: Editor tools, a menu or a fixed bar are placed from the window's height or its bottom edge.
Shows up as: The keyboard opens and the window's height stays the same, on an iPhone and by default in Chrome on Android, so the tools sit behind the keyboard or cover the line being typed (portfolio PR 340).
Instead: Place them by the `height` and `offsetTop` of `window.visualViewport`, and follow its `resize` and `scroll`. No test browser has a phone's keyboard, and a short window is not the same, so a real phone goes under `## Owed`.
Source: wrap:2026-12-30 (my generalisation)
Status: approved

### F165
Name: A handle that moves without being pressed
Trap: A drag handle acts on any pointer move with the button down, without asking whether the press began on it.
Shows up as: Selecting words down to the end of a text block crosses its corner point, and the block grows 344px. An older test moved a point nobody had pressed and expected a resize, so it held the bug in place (portfolio PR 378).
Instead: Mark the handle as pressed on pointer down, clear the mark on up, cancel and lost capture, and ignore every other move. Test a drag that starts somewhere else and crosses the handle.
Source: wrap:2027-01-01 (my generalisation)
Status: approved

### F166
Name: A control where the phone draws its own bar
Trap: A control sits beside selected text, or at the foot of a phone's screen, where the phone draws bars of its own.
Shows up as: The iPhone's Cut, Copy, Paste bar covers the text tools, and its bottom bar covers the publish dot, even after the keyboard is gone (portfolio PR 394).
Instead: Before choosing the spot, list what the phone draws there with a word selected, with the keyboard up and just after it closes. Keep clear of those places without waiting for a signal, because the page gets none for these bars. The keyboard itself has one (F163). A real phone goes under `## Owed`.
Source: wrap:2027-01-02 (my generalisation)
Status: approved
