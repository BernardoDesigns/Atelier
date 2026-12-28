"""The reference reducer for a SPEC: the rule disciplines/spec-writing.md states in prose.

check.sh and homework/check_transcript.py both load this one file, so there is a single
copy of the gate. Standard library only, no side effects on import.

Run on a file, it is the gate the spec interview runs after writing a SPEC:
    python3 -I -B spec_gate.py <SPEC.md>
It prints one line per problem and exits 1, or prints the one Exceptions line and exits 0.

Stated exceptions (Canon rehearsal findings 9, 11, 17 and 21). Each one carries a real reason,
at least three words, so a gate is never passed by a shrug:
    - overridden | not applicable until <ticket>: <reason>    an AI state, with a ticket ID
    - selected | does not apply: <reason>                      one of the visible states (U30), never default
    Nothing visible: <reason>                                  under States to cover, no visible states asked for
    - Counts: 0 covered by <state>: <reason>; ...              count 0 shown by another state
    Core task: none, visual-only  +  Proof: <reason>           nothing to walk; the proof names
                                                               a .png path, a `command` or a check
    - <name> | state: <s> | starts: <t> | not filmable: <reason>   the harness can't film it
    Check: read, not checked                                 a promise no command can test (U21)
    - G4 Tests | exception: <reason>                           a gate under Definition of done,
                                                               G1 to G11 (motion-lab finding 6)

A criterion that rests on a design standard carries the library line that backs it, indented under it:
    Library: <entry id> | <value> | <source id>, verified <yyyy-mm-dd>
The gate checks it against the entry through patterns-library/cite.py. It is not an exception.

One more line is said out loud with them, under the title and above ## Goal:
    Approved as shown: <heading> | "<the user's words>" | <yyyy-mm-dd hh:mm>
The user handed the pick of that list to the interviewer right after the full list was shown.
Only the words "your picks" do that, so they have to be between the quotes.
The gate checks the form. Whether the list was shown is in the transcript, not in the SPEC.

The gap test (U65) leaves one block in the same place, under the title and above ## Goal:
    Gaps: 2, 2 answered                                      or Gaps: 0
    - Gap 1: <question> | answer: <answer> | <who answered>, <yyyy-mm-dd hh:mm>
A gap with no answer yet stops after its question. --gaps reads the block for session-open.sh. The
gate itself doesn't ask for it, because the test runs after the SPEC is written.

The words a person reads close Acceptance criteria (U94), each tied to a state, or say there are none:
    Words on the screen:
    - error | message: "Couldn't save. Your changes are still here."
    - loading | no words: a spinner, nothing to read
    Words on the screen: none, <why, three words or more>
--words prints them as JSON, for a test that holds the page to them.

An AI that acts (files, sends, changes, deletes) carries an AI actions block under Goal (U15):
    AI actions:
    - <action> | narrow, reversible | runs, then reports
    - <action> | broad, reversible | shows the plan, then waits
    - <action> | irreversible | the person starts it
    Never: <what the model never does>
    Unsure: asks with options
A stricter step than the one its reach and undo call for is allowed, a looser one is not. States to cover
then lists "action log", and "undo window" too when any action can be undone.

An AI SPEC says under Goal whether a stranger can set off a call the owner pays for (U108):
    Public and paid: no, <why, three words or more>
    Public and paid: yes
    - Cap a day: <...>      and the same for: Cap a visitor, At the limit, Logged, Off switch
"""

import hashlib
import json
import os
import re
import sys

HEADINGS = ["Goal", "User and core tension", "Acceptance criteria", "States to cover",
            "Data to cover", "Motion to cover", "Visual baseline", "Out of scope and protected paths",
            "Definition of done", "Open questions"]
NINE_HEADINGS = [h for h in HEADINGS if h != "Motion to cover"]
LEGACY_HEADINGS = [h for h in NINE_HEADINGS if h != "Data to cover"]
NONE_LITERAL = "none, not data-driven"
NONE_MOTION = "none, no motion"
AI_STATES = ["pending", "failed", "low confidence", "overridden", "out of scope", "answers with actions"]
# U30: what every visible piece has to show. One that doesn't fit stays in the list with a reason.
VISIBLE_STATES = ["default", "empty", "least room", "selected", "shortest content"]
NOTHING_VISIBLE = "Nothing visible:"
# U94: states that usually tell the person something. Each one listed has its words, or says it has none.
MESSAGE_STATES = ["empty", "loading", "error", "pending", "failed", "low confidence", "out of scope"]
WORDS = "Words on the screen:"
WORDS_RE = re.compile(r"- (?P<state>[^|]*[^|\s]) \| (?:no words: ?(?P<why>.*)|(?P<part>[^:|\"“]*[^:|\"“\s]): [\"“](?P<words>.*[^\s].*)[\"”])")
BUTTON_RE = re.compile(r"Button version: (?P<button>.+?)\. Model needed for: (?P<model>.+)")
NO_MODEL = "nothing, build the button"
# label on a Data to cover line -> the states the skill must add for it
CASE_STATES = {
    "Longest realistic string": ["longest string"],
    "Missing optional fields": ["missing optional fields"],
    "Counts": ["empty", "one item", "many items"],
}
PROTECTED = ["auth/", "api/", "payments/", "lib/shared/"]
VISUAL_ONLY = "Core task: none, visual-only"
DONE_WHEN = "Core task done when:"
NOT_WALKED = "not walked: the walk plan does not match the SPEC's Core task line"
NA_RE = re.compile(r"not applicable until (?P<ticket>[^:]*): ?(?P<reason>.*)")
DNA_RE = re.compile(r"does not apply: ?(?P<reason>.*)")
# U65: the gap test's count line, and one gap. More than MAX_GAPS and the SPEC goes back to /spec.
MAX_GAPS = 10
GAPS_RE = re.compile(r"Gaps: (?:0|(?P<n>[1-9]\d*), (?P<m>\d+) answered)")
GAP_RE = re.compile(r"- Gap (?P<i>\d+): (?P<q>[^|]*[^|\s])(?: \| answer:(?P<answer>[^|]*?)(?: \| (?P<who>[^|,]*[^|,\s]), \d{4}-\d\d-\d\d \d\d:\d\d)?)?")
COVERED_RE = re.compile(r"\b0 covered by (?P<state>[^:;]+?): ?(?P<reason>[^;]*)")
NOT_FILMABLE = "not filmable:"
# F42: a done-when that names who reads the screen, or what they conclude, is an answer, not
# text the page shows. Quoted strings are screen text and are never read for this.
ANSWER_RE = re.compile(r"\b(walker|user|person|people|customer|reviewer|they|someone|names|finds|knows|identifies"
                       r"|concludes|realises|realizes|understands|picks|chooses|decides|answers|notices|learns)\b", re.I)
RISKIEST_RE = re.compile(r"Riskiest slice: (?P<slice>.+?)\. Why riskiest: (?P<why>.+)")
GATE_EX_RE = re.compile(r"- G(?P<n>\d+)\b[^|]* \| exception: ?(?P<reason>.*)")


def real_reason(text):
    """A reason is at least three words with letters in them: never empty, one word or "TBD"."""
    return len([w for w in text.split() if re.search(r"[A-Za-z]", w)]) >= 3


def ticket_id(text):
    """A ticket ID is one token with a digit in it: S6, S4b-2b, #45, ALIGN-2. Never "later"."""
    t = text.strip()
    return bool(re.fullmatch(r"#?[A-Za-z0-9][A-Za-z0-9.#-]*", t)) and bool(re.search(r"\d", t))


def checkable(text):
    """A proof names something a reviewer can check: a .png path, a `command` or a `check name`."""
    return bool(re.search(r"\S+\.png\b", text) or re.search(r"`[^`\s][^`]*`", text))


def sections(text):
    """Reference reducer: map each ## heading to its body, comments removed."""
    text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
    out, order, cur = {}, [], None
    for line in text.splitlines():
        m = re.match(r"^## (.+?)\s*$", line)
        if m:
            cur = m.group(1)
            order.append(cur)
            out[cur] = []
        elif cur is not None:
            out[cur].append(line)
    return order, out


def meaningful(lines):
    keep = []
    for l in lines:
        s = l.strip()
        if not s or re.fullmatch(r"-( \[ \])?", s):
            continue
        keep.append(s)
    return keep


def state_lines(body):
    lines = [re.sub(r"^- ", "", l.strip()) for l in body.get("States to cover", []) if l.strip()]
    return [l for l in lines if not l.startswith(NOTHING_VISIBLE)]


def state_names(body):
    """Bare state names, an exception's annotation left off."""
    return [l.split(" | ")[0].strip() for l in state_lines(body)]


def state_exceptions(body):
    """(problems, [(state, ticket)]) for the states marked not applicable until a ticket, and the
    visible states marked does not apply, whose ticket is None."""
    problems, na = [], []
    for line in state_lines(body):
        name, sep, rest = line.partition(" | ")
        if not sep:
            continue
        m = DNA_RE.fullmatch(rest.strip())
        if m:
            if name.strip() not in VISIBLE_STATES[1:]:
                problems.append("States to cover: only " + ", ".join(VISIBLE_STATES[1:]) + " can say does not apply: " + line)
            elif not real_reason(m.group("reason")):
                problems.append("States to cover: does not apply needs a real reason: " + line)
            else:
                na.append((name.strip(), None))
            continue
        m = NA_RE.fullmatch(rest.strip())
        if not m:
            problems.append("States to cover: not a stated exception: " + line)
        elif name.strip() not in AI_STATES:
            problems.append("States to cover: only an AI state can be not applicable: " + line)
        elif not ticket_id(m.group("ticket")):
            problems.append("States to cover: not applicable needs a ticket ID: " + line)
        elif not real_reason(m.group("reason")):
            problems.append("States to cover: not applicable needs a real reason: " + line)
        else:
            na.append((name.strip(), m.group("ticket").strip()))
    return problems, na


def active_states(body):
    """States that get a render: every state but the ones marked not applicable or does not apply."""
    na = {s for s, _ in state_exceptions(body)[1]}
    return [s for s in state_names(body) if s not in na]


def nothing_visible(body):
    """The reason on a Nothing visible: line under States to cover, or None when there is no such line."""
    lines = [re.sub(r"^- ", "", l.strip()) for l in body.get("States to cover", [])]
    return next((l[len(NOTHING_VISIBLE):].strip() for l in lines if l.startswith(NOTHING_VISIBLE)), None)


def visible_gate(body):
    """U30: a SPEC for a visible piece lists every one of VISIBLE_STATES, the ones that don't fit
    with a reason. Count 0 covered by another state stands in for empty."""
    reason = nothing_visible(body)
    if reason is not None:
        return [] if real_reason(reason) else ["States to cover: Nothing visible needs a real reason, three words or more"]
    names = state_names(body) + (["empty"] if count_cover(body) else [])
    gone = [s for s in VISIBLE_STATES if s not in names]
    if not gone or not state_names(body):
        return []
    return ["States to cover: a visible piece also lists " + ", ".join(gone)
            + " (one that does not fit stays, as '- <state> | does not apply: <reason>')"]


def core_task(body):
    """(task, done) from the Goal: the Core task sentence and the done-when text, None where absent."""
    lines = [l.strip() for l in body.get("Goal", [])]
    task = next((l[len("Core task:"):].strip() for l in lines if l.startswith("Core task:")), None)
    done = next((l[len(DONE_WHEN):].strip() for l in lines if l.startswith(DONE_WHEN)), None)
    return task, done


def goal_gate(body, need_task=True):
    """(problems, visual_only) for the Goal's Core task line. A new SPEC states its Core task or says
    it has none (Canon rehearsal finding 27). Visual-only needs a checkable Proof."""
    lines = [l.strip() for l in body.get("Goal", [])]
    if VISUAL_ONLY not in lines:
        task = core_task(body)[0]
        if need_task and (not task or task.lower().startswith("none")):
            return ["Goal: a new SPEC needs a Core task: line, a real task or '" + VISUAL_ONLY + "' with a Proof: line"], False
        return [], False
    problems = []
    proofs = [l[len("Proof:"):].strip() for l in lines if l.startswith("Proof:")]
    if not proofs:
        problems.append("Goal: visual-only needs a Proof: line")
    elif not real_reason(proofs[0]):
        problems.append("Goal: visual-only Proof needs a real reason: " + proofs[0])
    elif not checkable(proofs[0]):
        problems.append("Goal: visual-only Proof names nothing checkable (a .png path, a `command` or a `check`): " + proofs[0])
    if any(l.startswith("Core task done when:") for l in lines):
        problems.append("Goal: visual-only has no Core task done when line")
    return problems, True


FORM_LINE = "Form after an edit:"
FOCUS_LINE = "Focus when gone:"


def state_questions(body):
    """U44 (Canon PRs 50 and 51): two answers every new SPEC for something visible writes under its Goal.
    Form after an edit: whose words show when the person edits between two tries, for anything that
    replaces an editable form, or 'none, <reason>'. Focus when gone: where keyboard focus lands when a
    control that comes and goes with a state goes, per control, or 'none, <reason>'."""
    if nothing_visible(body) is not None:
        return []
    lines = [l.strip() for l in body.get("Goal", [])]
    problems = []
    for head, ask in ((FORM_LINE, "whose words the form shows after an edit between two tries"),
                      (FOCUS_LINE, "where keyboard focus lands when each control that comes and goes with a state goes")):
        got = [l[len(head):].strip() for l in lines if l.startswith(head)]
        if len(got) != 1:
            problems.append(f"Goal: a new SPEC for something visible needs one '{head}' line: {ask}, or 'none, <why, three words or more>'")
        elif "<" in got[0] or not real_reason(got[0][5:] if got[0].lower().startswith("none,") else got[0]):
            problems.append(f"Goal: the '{head}' line needs a real answer, three words or more: {got[0]}")
    return problems


def done_when_gate(body):
    """F42 (Canon rehearsal finding 13): the done-when line is text the screen shows, never the
    answer a person reaches. Leave the line out for a find or compare task."""
    for l in body.get("Goal", []):
        l = l.strip()
        if l.startswith("Core task done when:") and ANSWER_RE.search(re.sub(r'"[^"]*"', "", l[20:])):
            return ["Goal: Core task done when describes an answer, not text the screen shows (F42);"
                    " quote what the screen says, or leave the line out: " + l]
    return []


# U50: what a design file won't say about an element that comes and goes. A criterion that names one
# carries three lines indented under it: how it is dismissed, how long it stays, and its haptic.
TRANSIENT_RE = re.compile(r"\b(toasts?|snackbars?|(?:bottom |side )?sheets?|dialogs?|modals?|popovers?)\b", re.I)
BEHAVIOR_LINES = ("Dismissed by:", "Stays:", "Haptic:")
STAYS_RE = re.compile(r"(?P<n>\d+(?:\.\d+)?) ?(?P<unit>ms|s|seconds?)\b|until\b", re.I)


def criteria(body):
    """The Acceptance criteria lines, without the words block that closes them."""
    lines = body.get("Acceptance criteria", [])
    at = next((i for i, l in enumerate(lines) if l.strip().startswith(WORDS)), len(lines))
    return lines[:at]


def screen_words(body):
    """U94: (problems, [{state, part, words}]) from the words block. words is None for a state with none."""
    lines = body.get("Acceptance criteria", [])[len(criteria(body)):]
    where = "Acceptance criteria: "
    if not lines:
        return [where + "a new SPEC for something visible ends with 'Words on the screen:', each heading, button and message "
                "in quotes beside its state, or 'Words on the screen: none, <why, three words or more>'"], []
    first, rest = lines[0].strip()[len(WORDS):].strip(), [l.strip() for l in lines[1:] if l.strip()]
    if first:
        ok = first.startswith("none,") and real_reason(first[5:]) and not rest
        return [] if ok else [where + "'Words on the screen: none' needs a reason, three words or more, and no lines under it"], []
    problems, got, states = [], [], state_names(body)
    for l in rest:
        m = WORDS_RE.fullmatch(l)
        if not m or re.search(r"<[^>]+>", m.group("words") or ""):
            problems.append(where + "not a line of words: " + l + ' (write - <state> | <part>: "<the words>")')
        elif m.group("state") not in states:
            problems.append(where + f"words for '{m.group('state')}', which is not under States to cover")
        elif m.group("why") is not None and not real_reason(m.group("why")):
            problems.append(where + "no words needs a reason, three words or more: " + l)
        else:
            got.append({"state": m.group("state"), "part": m.group("part"), "words": m.group("words")})
    named = [w["state"] for w in got]
    for s in active_states(body):
        if s in MESSAGE_STATES and s not in named:
            problems.append(where + f"no words for '{s}'. Write what the person reads there, or - {s} | no words: <why, three words or more>")
    return problems, got


def behavior(body):
    """[(criterion, {line: answer})] for each Acceptance criteria line that names a toast, sheet or dialog,
    with the indented lines under it. Words in backticks or quotes (a label, a file name) don't count."""
    out, cur = [], None
    for l in criteria(body):
        if re.match(r"- ", l):
            words = re.sub(r"`[^`]*`|\"[^\"]*\"", "", l)
            cur = (l.strip(), {}) if TRANSIENT_RE.search(words) else None
            if cur:
                out.append(cur)
        elif cur and l.startswith((" ", "\t")):
            s = l.strip()
            for head in BEHAVIOR_LINES:
                if s.startswith(head):
                    cur[1].setdefault(head, []).append(s[len(head):].strip())
    return out


def stays_seconds(answer):
    """A Stays: answer in seconds, or None when it stays until acted on."""
    m = STAYS_RE.search(answer or "")
    if not m or not m.group("n"):
        return None
    return float(m.group("n")) / (1000 if m.group("unit").lower() == "ms" else 1)


def behavior_gate(body):
    """U50: every toast, sheet or dialog in the criteria says how it is dismissed, how long it stays
    (seconds, or until acted on) and its haptic on touch devices (an action, or none with a reason)."""
    problems = []
    for crit, got in behavior(body):
        short = crit[:70]
        for head, ask in (("Dismissed by:", "how it goes (tap outside, swipe, Escape, a button)"),
                          ("Stays:", "how long it stays, in seconds, or 'until <acted on>'"),
                          ("Haptic:", "which actions buzz on a touch device, or 'none, <why>'")):
            answers = got.get(head, [])
            if len(answers) != 1:
                problems.append(f"Acceptance criteria: '{short}' needs one '{head}' line indented under it: {ask}")
            elif not answers[0] or "<" in answers[0]:
                problems.append(f"Acceptance criteria: the '{head}' line under '{short}' needs a real answer")
            elif head == "Stays:" and not STAYS_RE.search(answers[0]):
                problems.append(f"Acceptance criteria: 'Stays: {answers[0]}' under '{short}' says neither seconds nor 'until'")
            elif head == "Haptic:" and answers[0].lower().startswith("none") and not real_reason(answers[0][5:]):
                problems.append(f"Acceptance criteria: 'Haptic: none' under '{short}' needs a reason, three words or more")
    return problems


PROMISES_NONE = "Promises: none, on the user's say-so"


def promises(body):
    """(problems, [promise]) for the Promises: block under User and core tension (U14)."""
    lines = [l.strip() for l in body.get("User and core tension", [])]
    if PROMISES_NONE in lines:
        return [], []
    if "Promises:" not in lines:
        return ["User and core tension: a new SPEC needs a Promises: block, one to three lines in the user's words,"
                " or '" + PROMISES_NONE + "'"], []
    after = [l for l in lines[lines.index("Promises:") + 1:] if l]
    got = []
    for l in after:
        if l.startswith("- "):
            got.append(l[2:].strip())
        elif not l.startswith(("Check:", "Kept when:")):
            break
    if not 1 <= len(got) <= 3:
        return [f"User and core tension: Promises: needs one to three lines, found {len(got)}"], got
    short = [p for p in got if not real_reason(p)]
    if short:
        return ["User and core tension: a promise needs three words or more: " + short[0]], got
    return [], got


NOT_CHECKED = "Check: read, not checked"
AGAINST = ("real", "preview", "fake")
CHECK_RE = re.compile(r"Check: `(?P<command>[^`]+)` \| against: (?P<against>\w+)")
KEPT_RE = re.compile(r'Kept when: "[^"]+"(?: \+ "[^"]+")*')


def promise_checks(body, need_kept=False):
    """(problems, [{promise, command, against[, keptWhen]}]) for the Check: lines under each promise (U21, U26).
    A check is a command that fails when the promise breaks, and says what it runs against. A promise
    nothing can test says so, and has no entry. U41: the line under a check, `Kept when: "<text>"`, is the
    answer the check has to give, from the SPEC and not the Builder: the test the command names has to hold
    each quoted string. need_kept=True, for a new SPEC, refuses a check without one."""
    problems, checks, seen, promise = [], [], {}, None
    lines = [l.strip() for l in body.get("User and core tension", []) if l.strip()]
    for l in lines[lines.index("Promises:") + 1:] if "Promises:" in lines else []:
        if l.startswith("- "):
            promise = l[2:].strip()
            seen[promise] = []
        elif not l.startswith(("Check:", "Kept when:")) or promise is None:
            break
        else:
            seen[promise].append(l)
    for promise, found in seen.items():
        kept, under = {}, set()
        for i, l in enumerate(found):
            if l.startswith("Kept when:"):
                under.add(i - 1)
                if i == 0 or not CHECK_RE.fullmatch(found[i - 1]):
                    problems.append("a 'Kept when:' line goes right under the check it answers: " + l)
                elif not KEPT_RE.fullmatch(l):
                    problems.append("write it as 'Kept when: \"<text the test checks for>\"', more joined with ' + ': " + l)
                else:
                    kept[i - 1] = re.findall(r'"([^"]+)"', l)
        if not [l for l in found if not l.startswith("Kept when:")]:
            problems.append("a promise needs a line under it, 'Check: `<command>` | against: <real, preview or fake>'"
                            " or '" + NOT_CHECKED + "': " + promise)
        elif NOT_CHECKED in found:
            if len([l for l in found if not l.startswith("Kept when:")]) > 1:
                problems.append("a promise with a check is not '" + NOT_CHECKED + "': " + promise)
        else:
            for i, l in enumerate(found):
                if l.startswith("Kept when:"):
                    continue
                m = CHECK_RE.fullmatch(l)
                if m and m.group("against") in AGAINST:
                    entry = {"promise": promise, "command": m.group("command"), "against": m.group("against")}
                    if i in kept:
                        entry["keptWhen"] = kept[i]
                    elif need_kept and i not in under:
                        problems.append("a check needs the answer it has to give, from the SPEC, on the line under it,"
                                        " 'Kept when: \"<text the test checks for>\"': " + l)
                    checks.append(entry)
                elif "against:" not in l:
                    problems.append("a check says what it runs against, '| against: <real, preview or fake>': " + l)
                else:
                    problems.append("write a check as 'Check: `<command>` | against: <real, preview or fake>': " + l)
    return ["User and core tension: " + p for p in problems], checks


SKETCH_RE = re.compile(r"Sketch: (?:(?P<path>docs/sketches/[a-z0-9][a-z0-9-]*)/?|none, (?P<reason>.+))")


def sketch_gate(body):
    """(problems, folder) for the Sketch: line under Visual baseline (N12): the picked sketch's folder
    in the host repo, or none with a reason. An older SPEC has no such line and still builds."""
    lines = [l.strip() for l in body.get("Visual baseline", []) if l.strip().startswith("Sketch:")]
    m = SKETCH_RE.fullmatch(lines[0]) if len(lines) == 1 else None
    if not m:
        return ["Visual baseline: a new SPEC needs one Sketch: line, 'Sketch: docs/sketches/<surface>/'"
                " or 'Sketch: none, <reason>'" + "".join(": " + l for l in lines)], None
    if m.group("reason") and not real_reason(m.group("reason")):
        return ["Visual baseline: Sketch: none needs a real reason, three words or more: " + lines[0]], None
    return [], m.group("path")


ARRIVAL_KEYS = ("User", "Arrives from")


def arrival_lines(lines):
    """{"User": [..], "Arrives from": [..]} from "User: <..>" and "Arrives from: <..>" lines (a list
    marker in front is allowed, as a sketch.md's Inputs write them)."""
    got = {k: [] for k in ARRIVAL_KEYS}
    for l in lines:
        m = re.fullmatch(r"(?:- )?(User|Arrives from): (\S.*)", l.strip())
        if m:
            got[m.group(1)].append(m.group(2).strip())
    return got


def arrival_gate(body):
    """U49: a SPEC built from a sketch round carries the round's User: and Arrives from: lines
    under User and core tension. That they match the sketch word for word is checked in main(),
    which can read the sketch folder."""
    got = arrival_lines(body.get("User and core tension", []))
    return ["User and core tension: a SPEC built from a sketch carries its '%s:' line over, once" % k
            for k in ARRIVAL_KEYS if len(got[k]) != 1]


def _cite():
    """The library's citation check, patterns-library/cite.py, loaded from this repo (one copy)."""
    import importlib.util
    sys.dont_write_bytecode = True  # no __pycache__ beside cite.py
    here = os.path.dirname(os.path.realpath(__file__))
    path = os.path.join(here, "..", "..", "..", "patterns-library", "cite.py")
    spec = importlib.util.spec_from_file_location("atelier_cite", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def library_gate(body):
    """Every Library: line in the SPEC names a real entry, a value it recommends, a source on that
    value's row and the entry's verified date (v2.7.0, the library wiring). A SPEC with none passes."""
    lines = [l.strip() for h in HEADINGS for l in body.get(h, []) if l.strip().startswith("Library:")]
    if not lines:
        return []
    cite = _cite()
    return [p for l in lines for p in cite.check_line(l)]


def split_gate(body):
    """U13: a SPEC split before any build names its riskiest slice, and that slice is PR 1."""
    lines = [l.strip() for l in body.get("Definition of done", [])]
    if not any(l.startswith("Split:") for l in lines):
        return []
    risky = [l for l in lines if l.startswith("Riskiest slice:")]
    m = RISKIEST_RE.fullmatch(risky[0]) if risky else None
    if not m:
        return ["Definition of done: a Split: line needs 'Riskiest slice: <slice>. Why riskiest: <why>' under it"]
    if not (real_reason(m.group("slice")) and real_reason(m.group("why"))):
        return ["Definition of done: both parts of the Riskiest slice line need three words or more: " + risky[0]]
    return []


def gate_exceptions(body):
    """(problems, [gate ID]) for the gate lines under Definition of done that state an exception
    (motion-lab finding 6). A gate may carry more than one, each on its own line."""
    problems, got = [], []
    for l in meaningful(body.get("Definition of done", [])):
        if not re.match(r"- G\d+\b", l) or not re.search(r"\||exception", l, re.I):
            continue
        m = GATE_EX_RE.fullmatch(l)
        if not m or not 1 <= int(m.group("n")) <= 11:
            problems.append("Definition of done: write a gate exception as '- G<1 to 11> <name> | exception: <reason>': " + l)
        elif not real_reason(m.group("reason")):
            problems.append("Definition of done: a gate exception needs a real reason: " + l)
        else:
            got.append("G" + m.group("n"))
    return problems, got


def button_gate(body):
    """U10: an AI SPEC says under Goal which part truly needs the model, and what the button
    version would be. "Model needed for: nothing, build the button" means no AI state at all."""
    lines = [l.strip() for l in body.get("Goal", []) if l.strip().startswith("Button version:")]
    has_ai = any(s in AI_STATES for s in state_names(body))
    if not lines:
        return ["Goal: an AI SPEC needs a 'Button version: <...>. Model needed for: <...>' line"] if has_ai else []
    m = BUTTON_RE.fullmatch(lines[0])
    if not m:
        return ["Goal: write the line as 'Button version: <...>. Model needed for: <...>': " + lines[0]]
    if not (real_reason(m.group("button")) and real_reason(m.group("model"))):
        return ["Goal: both parts of the Button version line need three words or more: " + lines[0]]
    no_model = m.group("model").strip().rstrip(".") == NO_MODEL
    if no_model and has_ai:
        return ["States to cover: the model is needed for nothing, so no AI state belongs here"]
    if not no_model and not has_ai:
        return ["States to cover: the Button version line says a model is needed, but no AI state is listed"]
    return []


# U15: an AI that acts. Each action says how far it reaches and whether it can be undone, and its
# autonomy matches: narrow and reversible runs then reports, broad and reversible shows its plan and
# waits, irreversible is started by the person every time. A stricter step is always allowed.
ACTIONS_HEAD = "AI actions:"
ACTION_RE = re.compile(r"- (?P<act>[^|]+?) \| (?:(?P<reach>narrow|broad), reversible|(?P<irr>irreversible)) \| "
                       r"(?P<then>runs, then reports|shows the plan, then waits|the person starts it)")
THEN_LEVEL = {"runs, then reports": 0, "shows the plan, then waits": 1, "the person starts it": 2}
UNSURE = "Unsure: asks with options"
ACTION_STATES = ["action log", "undo window"]


def actions_block(body):
    """The lines of the AI actions block under Goal: from its heading to the first blank line, or None."""
    goal = body.get("Goal", [])
    heads = [i for i, l in enumerate(goal) if l.strip() == ACTIONS_HEAD]
    if not heads:
        return None
    out = []
    for l in goal[heads[0] + 1:]:
        if not l.strip():
            break
        out.append(l.strip())
    return out


def actions_gate(body):
    """U15: the AI actions block, when the model does something (files, sends, changes, deletes)."""
    block = actions_block(body)
    if block is None:
        return []
    problems = []
    button = [l.strip() for l in body.get("Goal", []) if l.strip().startswith("Button version:")]
    m = BUTTON_RE.fullmatch(button[0]) if button else None
    if not m or m.group("model").strip().rstrip(".") == NO_MODEL:
        problems.append("Goal: an AI that acts needs the Button version line, with what the model is needed for")
    acts = [l for l in block if l.startswith("- ")]
    if not acts:
        problems.append("Goal: AI actions needs one line per action, '- <action> | narrow, reversible | runs, then reports'")
    reversible = False
    for line in acts:
        a = ACTION_RE.fullmatch(line)
        if not a:
            problems.append("Goal: write the action as '- <action> | <narrow or broad>, reversible | <then>' or"
                            " '- <action> | irreversible | the person starts it': " + line)
            continue
        if not real_reason(a.group("act")):
            problems.append("Goal: name the action in three words or more: " + line)
        need = 2 if a.group("irr") else (1 if a.group("reach") == "broad" else 0)
        reversible = reversible or not a.group("irr")
        if THEN_LEVEL[a.group("then")] < need:
            want = [k for k, v in THEN_LEVEL.items() if v == need][0]
            problems.append(f"Goal: autonomy has to match reversibility, this one is '{want}' at the least: " + line)
    nevers = [l for l in block if l.startswith("Never:")]
    if not nevers or not all(real_reason(l[len("Never:"):]) for l in nevers):
        problems.append("Goal: AI actions needs at least one 'Never: <what the model never does>' line, three words or more")
    if UNSURE not in block:
        problems.append("Goal: AI actions needs the line '" + UNSURE + "'")
    for l in block:
        if not (l.startswith("- ") or l.startswith("Never:") or l == UNSURE):
            problems.append("Goal: not an AI actions line (an action, a Never: line or the Unsure line): " + l)
    names = state_names(body)
    for st in ACTION_STATES[: 2 if reversible else 1]:
        if st not in names:
            problems.append(f"States to cover: an AI that acts renders '{st}'" +
                            (", since an action can be undone" if st == "undo window" else ""))
    return problems


def data_gate(body):
    """Data to cover rule from SKILL.md: returns what is wrong with the block."""
    lines = meaningful(body.get("Data to cover", []))
    if not lines:
        return ["Data to cover"]
    if lines == [NONE_LITERAL]:
        return []
    problems = []
    items = [re.sub(r"^- ", "", l) for l in lines]
    source = [i for i in items if i.startswith("Fixture source:") and i[len("Fixture source:"):].strip()]
    if not source:
        problems.append("Data to cover: fixture source")
    cases = {}
    for i in items:
        label, _, rest = i.partition(":")
        if label in CASE_STATES and rest.strip():
            cases[label] = rest
    if not cases:
        problems.append("Data to cover: no cases")
    states = active_states(body)
    for label in cases:
        needed = CASE_STATES[label]
        if label == "Counts" and "covered by" in cases[label]:
            m = COVERED_RE.search(cases[label])
            if not m:
                problems.append("Data to cover: write count 0 as '0 covered by <state>: <reason>': " + cases[label].strip())
            elif not real_reason(m.group("reason")):
                problems.append("Data to cover: 0 covered by needs a real reason: " + cases[label].strip())
            else:
                needed = [m.group("state").strip()] + [s for s in needed if s != "empty"]
        for st in needed:
            if st not in states:
                problems.append("States to cover: " + st)
    return problems


def count_cover(body):
    """The state that covers count 0, or None."""
    for l in meaningful(body.get("Data to cover", [])):
        label, _, rest = re.sub(r"^- ", "", l).partition(":")
        m = COVERED_RE.search(rest) if label == "Counts" else None
        if m and real_reason(m.group("reason")):
            return m.group("state").strip()
    return None


def good_ranges(text):
    """A scrub bullet's ranges field, "0-20, 20-40, ...": the steps of the scrub in percent. The render
    harness films each range's start, middle and end, 16 positions at most (render/src/plan.mjs)."""
    pairs = [re.fullmatch(r"(\d{1,3})-(\d{1,3})", p) for p in text.split(", ")]
    if not all(pairs):
        return False
    rs = [(int(m.group(1)), int(m.group(2))) for m in pairs]
    ordered = all(a < b <= 100 for a, b in rs) and all(rs[i][0] >= rs[i - 1][1] for i in range(1, len(rs)))
    return ordered and len({p for a, b in rs for p in (a, round((a + b) / 2), b)}) <= 16


def motion_gate(body):
    """Motion to cover rule from SKILL.md: returns what is wrong with the block.
    One bullet per transition: - <name> | state: <state> | starts: <trigger> [| primary: <action>]
    A scrub may add "| ranges: 0-20, 20-40, ..." after its trigger: the steps to film, in percent.
    A trigger is "page load", "click on <control>", "hover on <control>", "typing in <control>",
    "response <kind> after click on <control>", "scrub through <section>" (optionally ending
    "while pinned"), "scroll to <section>", "pointer over <area>", "drag <control>" or
    "press <key> on <control>". A page load names its primary action. No other trigger has a primary field."""
    lines = meaningful(body.get("Motion to cover", []))
    if not lines:
        return ["Motion to cover"]
    if lines == [NONE_MOTION]:
        return []
    problems, names, states = [], set(), active_states(body)
    for line in lines:
        if not line.startswith("- "):
            problems.append("Motion to cover: not a bullet: " + line)
            continue
        item = line[2:]
        parts = [p.strip() for p in item.split(" | ")]
        if parts and parts[-1].startswith(NOT_FILMABLE):
            if not real_reason(parts.pop()[len(NOT_FILMABLE):]):
                problems.append("Motion to cover: not filmable needs a real reason: " + item)
        ranges = parts.pop()[len("ranges: "):] if len(parts) > 3 and parts[-1].startswith("ranges: ") else None
        if len(parts) not in (3, 4):
            problems.append("Motion to cover: bullet needs name, state, starts: " + item)
            continue
        name, st, starts = parts[0], parts[1], parts[2]
        if not re.fullmatch(r"[A-Za-z0-9_-]+", name):
            problems.append("Motion to cover: bad name: " + name)
        elif name.lower() in names:
            problems.append("Motion to cover: duplicate name: " + name)
        names.add(name.lower())
        if not st.startswith("state: ") or st[len("state: "):].strip() not in states:
            problems.append("Motion to cover: unknown state in: " + item)
        trig = starts[len("starts: "):].strip() if starts.startswith("starts: ") else ""
        is_load = trig == "page load"
        named = [p for p in ("click on ", "hover on ", "typing in ", "scroll to ", "pointer over ", "drag ")
                 if trig.startswith(p) and trig[len(p):].strip()]
        if re.fullmatch(r"response \S+ after click on \S.*", trig):
            named = ["response"]
        if re.fullmatch(r"scrub through (?!while pinned$)\S.*", trig):
            named = ["scrub"]
        if re.fullmatch(r"press \S+ on \S.*", trig):
            named = ["press"]
        if not is_load and not named:
            problems.append("Motion to cover: no trigger in: " + item)
        if ranges is not None and named != ["scrub"]:
            problems.append("Motion to cover: ranges only belongs on a scrub: " + item)
        elif ranges is not None and not good_ranges(ranges):
            problems.append("Motion to cover: bad ranges (write 0-20, 20-40: whole percentages, in order, "
                            "not overlapping, at most 16 positions counting each start, middle and end) in: " + item)
        has_primary = len(parts) == 4
        if has_primary and not (parts[3].startswith("primary: ") and parts[3][len("primary: "):].strip()):
            problems.append("Motion to cover: bad primary in: " + item)
        elif is_load and not has_primary:
            problems.append("Motion to cover: page load needs a primary action: " + item)
        elif has_primary and not is_load:
            problems.append("Motion to cover: primary only belongs on a page load: " + item)
    return problems


APPROVED = "Approved as shown"
APPROVED_RE = re.compile(r'Approved as shown: (?P<heading>Acceptance criteria|States to cover) \| "(?P<words>[^"]*)"'
                         r" \| (?P<when>\d{4}-\d{2}-\d{2} \d{2}:\d{2}(?: [A-Za-z][\w/+:-]*)?)")


def approvals(text):
    """(problems, [(heading, words, when)]) for the Approved as shown lines under the title.
    A line records that the user handed the pick of a list to the interviewer right after the
    full list was shown. The gate checks its form only: whether the list was shown is not in the SPEC."""
    head = re.sub(r"<!--.*?-->", "", re.split(r"^## ", text, maxsplit=1, flags=re.M)[0], flags=re.S)
    problems, found = [], []
    for line in head.splitlines():
        s = line.strip()
        if not s.lower().startswith(APPROVED.lower()):
            continue
        m = APPROVED_RE.fullmatch(s)
        if not m:
            problems.append('Approved as shown: write it as Approved as shown: <Acceptance criteria or States to cover>'
                            ' | "<their words>" | <yyyy-mm-dd hh:mm>: ' + s)
        elif not re.search(r"[A-Za-z]", m.group("words")):
            problems.append("Approved as shown: no words of the user's between the quotes: " + s)
        elif not re.search(r"\byour picks\b", m.group("words"), flags=re.I):
            # Only "your picks" hands a list over. Any other wording is not an approval.
            problems.append('Approved as shown: only the words "your picks" hand a list over, and these do not have them: ' + s)
        elif m.group("heading") in [h for h, _, _ in found]:
            problems.append("Approved as shown: one line per heading, " + m.group("heading") + " has two")
        else:
            found.append((m.group("heading"), m.group("words"), m.group("when")))
    # Under a heading the line would be read as a criterion or a state, so it is refused there.
    if any(re.match(r"(- )?" + APPROVED, l.strip(), flags=re.I) for lines in sections(text)[1].values() for l in lines):
        problems.append("Approved as shown: it goes under the title, above ## Goal")
    return problems, found


def gaps(text):
    """(problems, how many gaps) for the Gaps block under the title (U65): what the build would have had to
    guess, and the owner's answers. The form is checked here. Whether an answer is a good one is not."""
    head = re.sub(r"<!--.*?-->", "", re.split(r"^## ", text, maxsplit=1, flags=re.M)[0], flags=re.S)
    lines = [l.strip() for l in head.splitlines()]
    counts = [l for l in lines if l.startswith("Gaps:")]
    if len(counts) != 1:
        return ["Gaps: " + ("two count lines, and there is one" if counts else "no Gaps: line under the title, so the gap test has not run on this SPEC")], 0
    m = GAPS_RE.fullmatch(counts[0])
    if not m:
        return ["Gaps: write the count as Gaps: 0, or Gaps: <n>, <m> answered: " + counts[0]], 0
    want, said = int(m.group("n") or 0), int(m.group("m") or 0)
    if want > MAX_GAPS:
        return [f"Gaps: {want} is more than {MAX_GAPS}, so the SPEC is not done. Take the list back to /spec"], want
    problems, answered = [], 0
    rows = [l for l in lines if re.match(r"(- )?Gap\b", l)]
    for i, row in enumerate(rows, 1):
        g = GAP_RE.fullmatch(row)
        if not g or int(g.group("i")) != i:
            problems.append(f"Gaps: write this one as - Gap {i}: <question> | answer: <answer> | <who answered>, <yyyy-mm-dd hh:mm>: " + row)
        elif not (g.group("answer") or "").strip():
            problems.append(f"Gaps: Gap {i} has no answer: " + g.group("q"))
        elif not g.group("who"):
            problems.append(f"Gaps: Gap {i} doesn't say who answered and when: " + row)
        elif re.fullmatch(r"(the )?(claude|builder|critic|eames|rand)", g.group("who").strip(), flags=re.I):
            problems.append(f"Gaps: Gap {i} was answered by {g.group('who').strip()}, and only the owner answers a gap: " + row)
        else:
            answered += 1
    if len(rows) != want:
        problems.append(f"Gaps: the count says {want} and the list has {len(rows)}")
    elif not problems and said != answered:
        problems.append(f"Gaps: the count says {said} answered and {answered} are")
    return problems, want


# U108: when strangers can set off a call the owner pays for, the SPEC answers five questions about it.
COST_HEAD = "Public and paid:"
COST_FIVE = ["Cap a day", "Cap a visitor", "At the limit", "Logged", "Off switch"]


def cost_gate(body):
    """An AI SPEC says whether the public can spend the owner's money, and on a yes answers the five."""
    goal = [l.strip() for l in body.get("Goal", [])]
    button = [BUTTON_RE.fullmatch(l) for l in goal if l.startswith("Button version:")]
    if not button or not button[0] or button[0].group("model").strip().rstrip(".") == NO_MODEL:
        return []
    heads = [i for i, l in enumerate(goal) if l.startswith(COST_HEAD)]
    said = goal[heads[0]][len(COST_HEAD):].strip() if heads else ""
    if said.startswith("no,") and real_reason(said[3:]):
        return []
    if said.rstrip(".") != "yes":
        return ["Goal: an AI SPEC needs '" + COST_HEAD + " no, <why, three words or more>', or '" + COST_HEAD + " yes' with a line for each of: "
                + ", ".join(COST_FIVE)]
    answers = {}
    for l in goal[heads[0] + 1:]:
        if not l.startswith("- "):
            break
        name, _, what = l[2:].partition(":")
        answers[name.strip()] = what
    return ["Goal: public AI that costs money needs '- %s: <three words or more>' (disciplines/spec-ai-cost.md)" % n
            for n in COST_FIVE if "<" in answers.get(n, "") or not real_reason(answers.get(n, ""))]


def spec_gate(text, need_promises=True):
    """The refusal rule from SKILL.md, for writing a new SPEC: returns what is missing.
    need_promises=False only for SPECs recorded before U14 (the homework real runs), which are
    not held to the Core task line, the Sketch line or the visible states either."""
    order, body = sections(text)
    missing = []
    if order != HEADINGS:
        missing.append("headings")
    for h in ("Acceptance criteria", "States to cover"):
        if not meaningful(criteria(body) if h == "Acceptance criteria" else body.get(h, [])):
            missing.append(h)
    if need_promises:
        missing.extend(promises(body)[0])
        missing.extend(promise_checks(body, need_kept=True)[0])
    missing.extend(goal_gate(body, need_task=need_promises)[0])
    missing.extend(done_when_gate(body))
    missing.extend(button_gate(body))
    missing.extend(actions_gate(body))
    missing.extend(split_gate(body))
    missing.extend(gate_exceptions(body)[0])
    missing.extend(state_exceptions(body)[0])
    missing.extend(data_gate(body))
    if "Motion to cover" in body:
        missing.extend(motion_gate(body))
    if need_promises:
        missing.extend(sketch_gate(body)[0])
        if sketch_gate(body)[1]:
            missing.extend(arrival_gate(body))
        missing.extend(visible_gate(body))
        missing.extend(cost_gate(body))
        missing.extend(state_questions(body))
        missing.extend(behavior_gate(body))
        if nothing_visible(body) is None:
            missing.extend(screen_words(body)[0])
    missing.extend(library_gate(body))
    missing.extend(approvals(text)[0])
    return missing


def build_gate(text):
    """What /build, the render plan and the PR gate need: an old SPEC passes too."""
    order, body = sections(text)
    missing = []
    if order not in (HEADINGS, NINE_HEADINGS, LEGACY_HEADINGS):
        missing.append("headings")
    for h in ("Acceptance criteria", "States to cover"):
        if not meaningful(criteria(body) if h == "Acceptance criteria" else body.get(h, [])):
            missing.append(h)
    return missing


def exceptions(text):
    """The one line the gate prints on a pass: every stated exception the SPEC used."""
    _, body = sections(text)
    parts = []
    na = [(s, t) for s, t in state_exceptions(body)[1] if t]
    if na:
        parts.append(f"{len(na)} not applicable (" + ", ".join(f"{s} until {t}" for s, t in na) + ")")
    dna = [s for s, t in state_exceptions(body)[1] if not t]
    if dna:
        parts.append(f"{len(dna)} left out (" + ", ".join(dna) + ")")
    if nothing_visible(body) is not None:
        parts.append("1 nothing visible")
    cover = count_cover(body)
    if cover:
        parts.append(f"1 count covered (0 by {cover})")
    if goal_gate(body)[1]:
        parts.append("1 visual-only")
    unfilmed = [l[2:].split(" | ")[0] for l in meaningful(body.get("Motion to cover", []))
                if l.startswith("- ") and l.split(" | ")[-1].strip().startswith(NOT_FILMABLE)]
    if unfilmed:
        parts.append(f"{len(unfilmed)} not filmable (" + ", ".join(unfilmed) + ")")
    read = [l for l in body.get("User and core tension", []) if l.strip() == NOT_CHECKED]
    if read:
        parts.append(f"{len(read)} promise{'s' if len(read) > 1 else ''} read, not checked")
    gates = gate_exceptions(body)[1]
    if gates:
        parts.append(f"{len(gates)} gate exception{'s' if len(gates) > 1 else ''} (" + ", ".join(gates) + ")")
    shown = [h for h, _, _ in approvals(text)[1]]
    if shown:
        parts.append(f"{len(shown)} approved as shown (" + ", ".join(shown) + ")")
    return "Exceptions: " + (", ".join(parts) if parts else "none")


def task_hash(task, done_when):
    """U12: one hash for a Core task sentence and its done check, in the shape the walk plan holds them."""
    canon = json.dumps([task.strip() if isinstance(task, str) else task, done_when], ensure_ascii=False, sort_keys=True)
    return hashlib.sha256(canon.encode("utf-8")).hexdigest()


def spec_task_hash(text):
    """The hash of the SPEC's Core task line and its done-when line, or None when it has no task to walk."""
    body = sections(text)[1]
    task, done = core_task(body)
    if not task or goal_gate(body, need_task=False)[1]:
        return None
    quoted = re.findall(r'"([^"]+)"', done or "")
    # U56: "A" or "B" is one done text per fair route (any one of them); "A" + "B" is all at once.
    joiners = re.sub(r'"[^"]+"', " ", done or "").split()
    if len(quoted) > 1 and joiners and all(w.lower() == "or" for w in joiners):
        return task_hash(task, {"any": quoted})
    return task_hash(task, None if done is None else {"all": quoted} if quoted else {"text": done})


def walk_plan(argv):
    """--walk-stamp <SPEC.md> <walk-plan.json> writes the SPEC's hash beside the plan (walk-plan.hash),
    and only when the plan holds the SPEC's lines. --walk-check <SPEC.md> <walk-plan.json> is what
    /build runs: exit 0 only when the SPEC as it reads now, the plan and the stamp all hash the same.
    Anything else, a missing file included, fails safe to not walked."""
    stamp_path = os.path.splitext(argv[3])[0] + ".hash"
    try:
        with open(argv[2], encoding="utf-8") as f:
            want = spec_task_hash(f.read())
        with open(argv[3], encoding="utf-8") as f:
            plan = json.load(f)
        got = task_hash(plan.get("task"), plan.get("doneWhen"))
        if argv[1] == "--walk-stamp" and want == got:
            with open(stamp_path, "w", encoding="utf-8") as f:
                f.write(want + "\n")
        with open(stamp_path, encoding="utf-8") as f:
            stamped = f.read().strip()
    except (OSError, ValueError, AttributeError):
        want = got = stamped = None
    if want is None or not want == got == stamped:
        print(NOT_WALKED)
        print("Accepts: a SPEC, a walk plan and a stamp that all hold the same Core task line and done check. "
              "After the SPEC or the plan changes, run --walk-stamp again.")
        return 1
    print("walk plan: matches the SPEC's Core task line (" + want[:12] + ")")
    return 0


def main(argv):
    if len(argv) == 4 and argv[1] in ("--walk-stamp", "--walk-check"):
        return walk_plan(argv)
    if len(argv) == 3 and argv[1] == "--promises" and os.path.isfile(argv[2]):
        # What guardrails/promise-check.sh runs. An older SPEC has no Check lines, so this prints [].
        with open(argv[2], encoding="utf-8") as f:
            print(json.dumps(promise_checks(sections(f.read())[1])[1]))
        return 0
    if len(argv) == 3 and argv[1] == "--behavior" and os.path.isfile(argv[2]):
        # U50: what a test of a toast, sheet or dialog reads (stays_seconds is null for "until").
        with open(argv[2], encoding="utf-8") as f:
            got = behavior(sections(f.read())[1])
        print(json.dumps([{"criterion": c, **{k[:-1].lower().replace(" ", "_"): v[0] for k, v in a.items() if v},
                           "seconds": stays_seconds((a.get("Stays:") or [""])[0])} for c, a in got]))
        return 0
    if len(argv) == 3 and argv[1] == "--words" and os.path.isfile(argv[2]):
        # U94: what a test holds the page to. An older SPEC has no block, so this prints [].
        with open(argv[2], encoding="utf-8") as f:
            print(json.dumps(screen_words(sections(f.read())[1])[1], ensure_ascii=False))
        return 0
    if len(argv) == 3 and argv[1] == "--gaps" and os.path.isfile(argv[2]):
        # U65: what session-open.sh asks before a build opens.
        with open(argv[2], encoding="utf-8") as f:
            problems, n = gaps(f.read())
        for p in problems:
            print(p)
        if problems:
            print("Accepts: under the SPEC's title, Gaps: 0, or Gaps: <n>, <n> answered and one line per gap: "
                  "- Gap 1: <question> | answer: <answer> | <who answered>, <yyyy-mm-dd hh:mm>")
            return 1
        print("Ready for Development: " + (f"{n} gap{'s' if n > 1 else ''}, all answered" if n else "no gaps"))
        return 0
    if len(argv) != 2 or not os.path.isfile(argv[1]):
        print("usage: spec_gate.py <SPEC.md> | --promises <SPEC.md> | --behavior <SPEC.md> | --words <SPEC.md> | --gaps <SPEC.md> | --walk-stamp <SPEC.md> <walk-plan.json> | --walk-check <SPEC.md> <walk-plan.json>")
        print("Accepts: one of those seven forms, with a SPEC file that is there.")
        return 2
    with open(argv[1], encoding="utf-8") as f:
        text = f.read()
    problems = spec_gate(text)
    folder = sketch_gate(sections(text)[1])[1]
    if folder and not os.path.isfile(os.path.join(folder, "sketch.md")):
        problems.append(f"Visual baseline: no sketch.md in {folder}/ (read from the host repo's root, where this runs)")
    elif folder:
        with open(os.path.join(folder, "sketch.md"), encoding="utf-8") as f:
            from_sketch = arrival_lines(f.read().splitlines())
        in_spec = arrival_lines(sections(text)[1].get("User and core tension", []))
        for k in ARRIVAL_KEYS:
            if len(from_sketch[k]) == 1 and len(in_spec[k]) == 1 and from_sketch[k] != in_spec[k]:
                problems.append(f"User and core tension: '{k}:' differs from {folder}/sketch.md; carry it over word"
                                f" for word: {k}: {from_sketch[k][0]}")
    head = re.sub(r"<!--.*?-->", "", re.split(r"^## ", text, maxsplit=1, flags=re.M)[0], flags=re.S)
    for old in re.findall(r"^Replaces: (.+?)\s*$", head, flags=re.M):
        if not os.path.isfile(old):
            problems.append(f"Replaces: no SPEC at {old} (read from the host repo's root, where this runs)")
        elif os.path.samefile(old, argv[1]):
            problems.append("Replaces: a SPEC can't replace itself")
    for p in problems:
        print("SPEC gate: " + p)
    if problems:
        print("Accepts: a SPEC in the shape of templates/SPEC.md with nothing on the list above. "
              "Each line names the section and what it still needs.")
        return 1
    print(exceptions(text))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
