# SPEC gestures: every way a hand can move it

Read this at step 3 of the interview, when a person can zoom, pan or drag something, or scroll it inside the page.

A SPEC for an enlarged image named drag and pinch. Nobody asked about two fingers swiping on a trackpad, so the build made a swipe zoom, and the owner found it on the live site (U122, portfolio PR 342).

Under the criterion go eight indented lines: one for each way in, then how they are tested. Ask about them in one question, with your picks filled in from how the host's other parts move. Each way in says what it does, or `nothing`:

```
- [ ] An enlarged image can be zoomed and moved.
  Mouse press: drag moves it, a click does nothing
  Wheel: moves it
  Trackpad swipe: moves it
  Trackpad pinch: zooms, sent as Ctrl with the wheel or as Safari's gesture events
  One finger: drag moves it, a double tap zooms
  Two fingers: pinch zooms
  Keys: + and - zoom, the arrows move it
  Tested by: a browser test for each one it can make, and a real trackpad and iPhone, owed
```

- When the answer depends on a state, say both: `moves it when zoomed, nothing at rest`. When the answer is `nothing`, say whether the page behind scrolls.
- A wheel and a trackpad swipe send the page the same event, and no browser says which it was. Give them one answer.
- A trackpad pinch arrives as a wheel with Ctrl held in Chrome and Firefox, and as gesture events of its own in Safari. Keep both in the line, because the Builder reads the SPEC and not this file. Ctrl with a real wheel sends the same event, so it zooms too.
- A browser test makes each gesture it can and reads what moved. It can only send the events a trackpad or two fingers would send, so the trackpad and two finger lines are also owed on the real device, one line each under `## Owed`.
