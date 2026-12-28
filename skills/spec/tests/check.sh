#!/usr/bin/env bash
# skills/spec/tests/check.sh
#
# What this proves: the skill's instructions are complete. SKILL.md is a thin entry
# point (frontmatter, the two discipline paths); disciplines/spec-writing.md carries
# the refusal rule, the ten headings and the Atelier-home paths, and
# disciplines/interview.md carries the interview conduct,
# and a reference reducer (the same rule the skill states in prose) accepts the
# fixture SPECs and rejects incomplete ones: a missing or empty Data to cover,
# a data-driven block with no fixture source, a listed case with no state, a
# missing or empty Motion to cover, a transition with a bad name, an unknown
# state, no trigger, or a page load with no primary action.
# It also proves backward compatibility: a SPEC with eight headings (written
# before Data to cover) or nine (before Motion to cover) is still accepted by
# the lenient reducer that stands in for /build, and the five evals tickets
# pass it unchanged.
# What it does not prove: that the model follows the instructions, that it asks
# the model-output question, or that it picks the right cases. The loop dry-run
# before switch-on covers that. Nor does it prove the fixtures are real data.
#
# Run: bash skills/spec/tests/check.sh   (python3 standard library only)

set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SKILL="$HERE/../SKILL.md"
FIX="$HERE/fixture-SPEC.md"
BAD="$HERE/fixture-incomplete-SPEC.md"
TRANSCRIPT="$HERE/fixture-transcript.md"
TEMPLATE="$HERE/../../../templates/SPEC.md"
AI="$HERE/fixture-ai-SPEC.md"
NOBUTTON="$HERE/fixture-ai-no-button-SPEC.md"
LEGACY="$HERE/fixture-legacy-SPEC.md"
NINE="$HERE/fixture-nine-SPEC.md"
TICKETS="$HERE/../../../evals/tickets"
# The SPEC contract and the interview conduct live in the disciplines. SKILL.md is
# a thin entry point that points at them, so the wording checks read these files.
SPECW="$HERE/../../../disciplines/spec-writing.md"
INTERVIEW="$HERE/../../../disciplines/interview.md"

GATE="$HERE/spec_gate.py"
HW="$HERE/homework"

exec python3 -I -B - "$SKILL" "$FIX" "$BAD" "$TRANSCRIPT" "$TEMPLATE" "$AI" "$LEGACY" "$TICKETS" "$NINE" "$SPECW" "$INTERVIEW" "$GATE" "$HW" "$NOBUTTON" <<'PY'
import glob, importlib.util, json, os, re, subprocess, sys

skill_p, fix_p, bad_p, tr_p, tpl_p, ai_p, legacy_p, tickets_p, nine_p, specw_p, interview_p, gate_p, hw_p, nobutton_p = sys.argv[1:15]
# The reference reducer lives in spec_gate.py so the transcript checker uses the same code.
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location("spec_gate", gate_p)
g = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(g)
HEADINGS, NINE_HEADINGS, LEGACY_HEADINGS = g.HEADINGS, g.NINE_HEADINGS, g.LEGACY_HEADINGS
NONE_LITERAL, NONE_MOTION, AI_STATES, PROTECTED = g.NONE_LITERAL, g.NONE_MOTION, g.AI_STATES, g.PROTECTED
sections, meaningful, state_names = g.sections, g.meaningful, g.state_names
data_gate, motion_gate, spec_gate, build_gate = g.data_gate, g.motion_gate, g.spec_gate, g.build_gate
fails = 0

def check(name, ok, detail=""):
    global fails
    if ok:
        print("PASS " + name)
    else:
        fails += 1
        print("FAIL " + name + (": " + detail if detail else ""))

def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()

def without_block(text, replacement):
    """Copy of a SPEC with the Data to cover body swapped for replacement."""
    return re.sub(r"(## Data to cover\n\n).*?(\n## Motion to cover)",
                  lambda m: m.group(1) + replacement + m.group(2), text, flags=re.S)

entry = read(skill_p)
interview = read(interview_p)
# `skill` is the SPEC contract text the old assertions read: it now lives in spec-writing.md and the
# parts it sends you to when a SPEC needs them (U65). Each part has to be pointed at from there.
PARTS = ("criteria", "ai", "data", "motion", "promises")
main_page = read(specw_p)
skill = "\n".join([main_page] + [read(os.path.join(os.path.dirname(specw_p), "spec-%s.md" % part)) for part in PARTS])
check("spec-writing.md points at each of its parts once, at the step that needs it",
      all(main_page.count("`~/.claude/atelier/disciplines/spec-%s.md`" % part) == 1 for part in PARTS))
check("spec-writing.md still asks the question that opens each part",
      all(q in main_page for q in ("Does this feature show model output?", "Does this screen show data that comes from outside the page",
                                   "Does anything on this screen move?", "What must never break for this person")))
fm = re.match(r"^---\n(.*?)\n---\n", entry, flags=re.S)
check("thin SKILL.md has frontmatter", bool(fm))
fmt = fm.group(1) if fm else ""
check("frontmatter name is spec", re.search(r"^name: spec$", fmt, flags=re.M) is not None)
check("frontmatter has a description", re.search(r"^description: \S", fmt, flags=re.M) is not None)
desc = (re.search(r"^description: (.*)$", fmt, flags=re.M) or [None, ""])[1]
check("description limits the trigger to explicit requests",
      "Do not use it on your own initiative" in desc and "/spec" in desc)
check("description has no handoff clause (Eames and Rand run the interview themselves)",
      "hands off" not in desc and "hand off" not in desc)
check("thin SKILL.md tells a running persona to use its voice and the session, continue a running interview and not start over",
      "If Eames or Rand is running this session, run the interview in its voice and carry over what the session already knows."
      in entry
      and "If a spec interview is already under way, continue it. Do not start over." in entry
      and "second interview" not in entry)
check("thin SKILL.md makes both reads blocking: both before the first question, never a SPEC without spec-writing.md",
      "Read both of these files before your first question" in entry
      and "Never write a SPEC without having read `spec-writing.md`." in entry
      and "If you have read only one of the two, read the other before going on." in entry)
check("thin SKILL.md names both discipline paths",
      "~/.claude/atelier/disciplines/interview.md" in entry and "~/.claude/atelier/disciplines/spec-writing.md" in entry)
check("thin SKILL.md stops and does not rebuild from memory when a discipline is missing",
      "If either file is missing, stop" in entry and "Do not rebuild them from memory" in entry)
check("thin SKILL.md no longer holds the contract text (it moved to spec-writing.md)",
      "The refusal rule" not in entry and "ten `##` headings" not in entry and len(entry.splitlines()) < 20)
check("interview.md carries the generic conduct that left SKILL.md",
      all(s in interview for s in ("One question at a time.", "say back in a line or two what you will write down",
                                   "wait for a yes or a correction", "say what is vague and ask again instead of guessing",
                                   "pre-fill your understanding, and confirm it instead of asking again",
                                   "confirm it and move on", "Keep the whole thing short",
                                   "senior peer: casual and direct, no filler")))
check("spec-writing.md points at the interview discipline", "~/.claude/atelier/disciplines/interview.md" in skill)
check("description has no vague-idea trigger", "vague idea that needs pinning down" not in desc)
check("spec-writing.md states the refusal rule",
      "No SPEC.md is written while `Acceptance criteria` or `States to cover` is empty" in skill)
check("spec-writing.md names all ten headings", all(("**" + h + ".**") in skill for h in HEADINGS))
check("spec-writing.md says ten headings, never nine or eight",
      "ten `##` headings" in skill and "nine `##` headings" not in skill and "eight `##` headings" not in skill)
check("spec-writing.md asks the motion question out loud",
      "Does anything on this screen move?" in skill)
check("spec-writing.md refuses a SPEC with an empty Motion to cover and names the literal",
      "No SPEC.md is written while it is empty, or while a bullet is missing its name" in skill
      and "`none, no motion`" in skill)
check("spec-writing.md says a nine-heading and an eight-heading SPEC are still valid for /build",
      "eight headings (no `Data to cover`) or nine (no `Motion to cover`), or with no `Core task:` line, is still a valid input to `/build`" in skill)
check("spec-writing.md keeps motion taste out of the SPEC",
      "Do not ask whether the motion feels right" in skill)
check("spec-writing.md keeps the gates G1 to G11", "gates G1 to G11" in skill and "G1 to G10" not in skill)
check("spec-writing.md refuses a SPEC with an empty Data to cover",
      "No SPEC.md is written while it is empty" in skill and "`none, not data-driven`" in skill)
check("spec-writing.md says an eight-heading SPEC is still valid for /build",
      "still a valid input to `/build`" in skill)
check("spec-writing.md names the ugly-data states",
      all(("`" + s + "`") in skill for s in ("longest string", "missing optional fields", "one item", "many items")))
check("spec-writing.md keeps empty for count 0 and does not add a second name",
      "Count 0 is the standard `empty` state" in skill)
check("spec-writing.md asks the model-output question out loud and names the six states",
      "Does this feature show model output?" in skill and len(AI_STATES) == 6
      and all(("`" + s + "`") in skill for s in AI_STATES))
check("spec-writing.md asks the button question out loud before the AI states, and writes the one line",
      '"Which part truly needs the model, and what would the button version look like?"' in skill
      and skill.index("Which part truly needs the model") < skill.index("`answers with actions`")
      and "`Button version: <what a plain control would do>. Model needed for: <the part only a model can do>`" in skill
      and "`Model needed for: nothing, build the button`, and no AI state is added at all" in skill
      and "out of scope: the reply says what it won't do and offers the closest real control" in skill
      and "answers with actions: the reply carries real controls for the next step, not just text" in skill)
check("spec-writing.md requires real fixtures, never invented", "Never invent the data" in skill)
check("spec-writing.md reads the template under the Atelier home",
      "~/.claude/atelier/templates/SPEC.md" in skill)
check("spec-writing.md reads quality.md under the Atelier home", "~/.claude/atelier/quality.md" in skill)
check("spec-writing.md has no bare repo-relative template path",
      re.search(r"(?<![/\w])templates/SPEC\.md", skill.replace("~/.claude/atelier/templates/SPEC.md", "")) is None)
check("spec-writing.md writes into the host repo, never the Atelier checkout",
      "current working directory" in skill and "Never write it into the Atelier checkout" in skill)
check("spec-writing.md asks before overwriting", "ask before overwriting" in skill)
# Was: "Eames" in skill and "on its own" in skill. The second half only ever matched the
# phrase "on its own line" in the States step, so it is retargeted to what it meant: the
# skill runs standalone, when the user types it or asks for a spec.
check("thin SKILL.md works standalone", "/spec" in desc and "explicitly asks" in desc)

check("fixture transcript exists and has questions", read(tr_p).count("\nQ:") >= 6)

fix = read(fix_p)
order, body = sections(fix)
check("fixture SPEC has the ten headings in order", order == HEADINGS, str(order))
states = [l.strip() for l in body.get("States to cover", []) if l.strip()]
check("fixture SPEC states are a plain bullet list", all(re.fullmatch(r"- [a-z][a-z ]*", s) for s in states), str(states))
check("fixture SPEC has at least three states", len(states) >= 3, str(len(states)))
check("fixture SPEC lists all four protected paths",
      all(("`" + p + "`") in "\n".join(body["Out of scope and protected paths"]) for p in PROTECTED))
check("fixture SPEC acceptance lines are checkboxes",
      all(re.match(r"- \[ \] ", s) for s in meaningful(g.criteria(body))))
check("reference gate accepts the fixture SPEC", spec_gate(fix) == [], str(spec_gate(fix)))

# v2.7.0 library wiring: a criterion that rests on a standard carries its Library: line, and the gate
# checks it against the entry (patterns-library/cite.py), so a value from memory can't pass as cited.
LIB_OK = "  Library: touch-target-size | 44 × 44 pt | apple-hig-a11y, verified 2026-12-07"
crit = "- [ ] Toggling a category saves without a page reload.\n"
check("fixture criterion is where the library case expects it", crit in fix)
with_lib = fix.replace(crit, crit + LIB_OK + "\n", 1)
check("gate accepts a criterion carrying a Library: line copied from the entry", spec_gate(with_lib) == [], str(spec_gate(with_lib)))
for label, line, why in [
    ("a value the entry doesn't recommend", LIB_OK.replace("44 × 44 pt", "40 × 40 pt"), "is not a value the entry"),
    ("a stale verified date", LIB_OK.replace("2026-12-07", "2026-11-01"), "was verified 2026-12-07"),
    ("an entry that doesn't exist", LIB_OK.replace("touch-target-size", "hit-area"), "no library entry hit-area"),
    ("a line not in the form", "  Library: touch targets are 44pt", "write it as Library:")]:
    got = spec_gate(fix.replace(crit, crit + line + "\n", 1))
    check("gate refuses a Library: line with " + label + ", and only for that", len(got) == 1 and why in got[0], str(got))
# U15: an AI that acts. The block under Goal matches autonomy to reversibility, keeps a never list and
# the unsure rule, and asks for the action log and undo window states.
act = read(os.path.join(os.path.dirname(gate_p), "fixture-ai-actions-SPEC.md"))
check("gate accepts the AI actions fixture", spec_gate(act) == [], str(spec_gate(act)))
check("a SPEC with no AI actions block is not asked for one", "AI actions:" not in fix and spec_gate(fix) == [])
NARROW = "- tags the thread with its topic | narrow, reversible | runs, then reports"
BROAD = "- closes every thread the summary calls resolved | broad, reversible | shows the plan, then waits"
IRR = "- emails the customer a recap | irreversible | the person starts it"
for label, old_l, new_l, why in [
    ("a broad action that runs without showing its plan", BROAD, BROAD.replace("shows the plan, then waits", "runs, then reports"), "'shows the plan, then waits' at the least"),
    ("an irreversible action the model starts", IRR, IRR.replace("the person starts it", "shows the plan, then waits"), "'the person starts it' at the least"),
    ("an action line out of form", NARROW, "- tags the thread | narrow | runs", "write the action as"),
    ("no Never line", "Never: touches a thread under legal hold\nNever: writes over a summary the agent edited\n", "", "at least one 'Never:"),
    ("no Unsure line", "Unsure: asks with options\n", "", "Unsure: asks with options"),
    ("no action log state", "- action log\n", "", "renders 'action log'"),
    ("no undo window state with a reversible action", "- undo window\n", "", "renders 'undo window'"),
    ("a Button version line that says build the button", "Model needed for: condensing a long thread into two plain sentences.", "Model needed for: nothing, build the button.", "an AI that acts needs the Button version line")]:
    got = [p for p in spec_gate(act.replace(old_l, new_l, 1)) if "AI actions" in p or "AI that acts" in p or "autonomy" in p or "action" in p]
    check("gate refuses an AI actions block with " + label, old_l in act and any(why in p for p in got), str(spec_gate(act.replace(old_l, new_l, 1))))
stricter = act.replace(NARROW, NARROW.replace("runs, then reports", "the person starts it"), 1)
check("a stricter step than reach and undo call for is allowed", spec_gate(stricter) == [], str(spec_gate(stricter)))
only_irr = act.replace(NARROW + "\n", "").replace(BROAD + "\n", "").replace("- undo window\n", "")
check("with only irreversible actions, no undo window is asked for", spec_gate(only_irr) == [], str(spec_gate(only_irr)))
check("discipline: asks who does this by hand today and the unwritten rule, first, for an AI that acts",
      "Who does this by hand today, and what rule do they follow that isn't written down?" in skill)

# U108: public AI that costs money answers five questions.
NOPAY = "Public and paid: no, only signed-in agents of one company use it"
FIVE = ["- Cap a day: $5, then the button says try tomorrow", "- Cap a visitor: 10 questions, told apart by address", "- At the limit: Come back tomorrow, in place of the box",
        "- Logged: the count and the cost, never the question", "- Off switch: a flag the owner turns, live in a minute"]
PAY = "Public and paid: yes\n" + "\n".join(FIVE)
check("U108: an AI SPEC says whether the public can spend the owner's money", NOPAY in act and len(spec_gate(act.replace(NOPAY + "\n", ""))) == 1
      and "Public and paid" in spec_gate(act.replace(NOPAY + "\n", ""))[0])
check("U108: a no needs its reason", len(spec_gate(act.replace(NOPAY, "Public and paid: no"))) == 1)
check("U108: with all five answered it goes through", spec_gate(act.replace(NOPAY, PAY)) == [], str(spec_gate(act.replace(NOPAY, PAY))))
for one in FIVE:
    got = spec_gate(act.replace(NOPAY, PAY.replace("\n" + one, "")))
    check("U108: refused without " + one.split(":")[0][2:] + ", and only for that", len(got) == 1 and one.split(":")[0] in got[0], str(got))
check("U108: a template line is no answer", len(spec_gate(act.replace(NOPAY, PAY.replace(FIVE[0], "- Cap a day: <the most it can cost>")))) == 1)
check("U108: a SPEC with no model isn't asked", "Public and paid" not in fix and spec_gate(fix) == [])

# The core task lines under Goal (the task walk). A new SPEC states its Core task or says it has none
# (Canon rehearsal finding 27); the done-when line stays optional, and an old SPEC still builds.
goal_lines = [l for l in body["Goal"] if l.strip()]
check("fixture SPEC carries Core task and Core task done when as lines under Goal",
      any(l.startswith("Core task: ") and len(l) > len("Core task: ") for l in goal_lines)
      and any(l.startswith("Core task done when: ") and len(l) > len("Core task done when: ") for l in goal_lines), str(goal_lines))
without_task = re.sub(r"^Core task.*\n", "", fix, flags=re.M)
NEED_TASK = "Goal: a new SPEC needs a Core task: line"
check("the same SPEC with the core task lines removed is refused by the new-SPEC gate, and only for that",
      "Core task" not in without_task and len(spec_gate(without_task)) == 1 and NEED_TASK in spec_gate(without_task)[0],
      str(spec_gate(without_task)))
check("that SPEC still builds: the build reducer accepts a SPEC with no Core task line",
      build_gate(without_task) == [], str(build_gate(without_task)))
for label, line in [("an empty Core task line", "Core task:"), ("a bare none", "Core task: none"),
                    ("a none that is not the visual-only literal", "Core task: none, nothing to try")]:
    got = spec_gate(without_task.replace("## User and core tension", line + "\n\n## User and core tension", 1))
    check("gate rejects " + label, len(got) == 1 and NEED_TASK in got[0], str(got))
check("a SPEC with a Core task and no done line is valid too",
      spec_gate(re.sub(r"^Core task done when:.*\n", "", fix, flags=re.M)) == [])

# F42 (Canon rehearsal finding 13): a done-when that describes an answer can never fire. The gate
# had no check on the done-when text before this; the fixture carries the real line from S4b-1d.
f42 = spec_gate(read(os.path.join(os.path.dirname(gate_p), "fixture-done-when-answer-SPEC.md")))
check("gate refuses the F42 done-when (the walker names quotes 1 and 2), and only for that",
      len(f42) == 1 and "describes an answer, not text the screen shows (F42)" in f42[0], str(f42))
DW = "Core task done when: Saved. Weekly summary: off."
for label, line, ok in [
    ("plain screen text", DW, True),
    ("quoted strings joined with +", 'Core task done when: "Quoted from source" + "Answering as of January 10, 2026"', True),
    ("a quoted string that says user", 'Core task done when: "User removed"', True),
    ("the user knows the answer", "Core task done when: the user knows which plan is cheaper", False),
    ("they pick a plan", "Core task done when: they pick the Pro plan", False),
    ("the person identifies a row", "Core task done when: the person identifies the late rental", False),
]:
    got = spec_gate(fix.replace(DW, line))
    check(("gate accepts a done-when of " if ok else "gate rejects a done-when where ") + label,
          got == [] if ok else any("(F42)" in p for p in got), str(got))
check("spec-writing.md runs the ambiguity pass before the SPEC is written, and counts out loud",
      "## The ambiguity pass" in skill and skill.index("## The ambiguity pass") < skill.index("## The refusal rule")
      and "could two Builders read this two ways?" in skill and "No adjective without a noun to hold it." in skill
      and '"the answer shows within 2 seconds" is in' in skill
      and "`Ambiguity pass: <n> lines checked, <m> changed.`" in skill
      and "and the ambiguity pass and the promise check are done:" in skill
      and all(s in skill.split("## The ambiguity pass")[1].split("## The refusal rule")[0]
              for s in ("`Core task:`", "`Core task done when:`", "`Button version:`", "every acceptance criterion", "`Recommended:`")))

# U13: a SPEC split before any build names its riskiest slice.
G9 = "- G9 PR hygiene\n"
SPLIT = G9 + "\nSplit: PR 1 the streamed answer; PR 2 the countdown and retry\n"
for label, text, want in [
    ("a split with its riskiest slice", fix.replace(G9, SPLIT + "Riskiest slice: the streamed answer. Why riskiest: no citations means nothing to show\n"), None),
    ("a split with no riskiest slice", fix.replace(G9, SPLIT), "needs 'Riskiest slice:"),
    ("a riskiest slice with one-word parts", fix.replace(G9, SPLIT + "Riskiest slice: answers. Why riskiest: hard\n"), "three words or more"),
]:
    got = spec_gate(text)
    check(("gate accepts " if want is None else "gate rejects ") + label,
          got == [] if want is None else any(want in p for p in got), str(got))

# U11 homework sample: three planted ambiguous lines and the flags the pass should raise. The pass is
# judgment, so no runner checks a model against it; this only keeps the sample honest. Owed: the
# portfolio redo's first /spec, run against the sample.
amb = os.path.join(os.path.dirname(gate_p), "ambiguity")
amb_spec, amb_flags = read(os.path.join(amb, "planted-SPEC.md")), read(os.path.join(amb, "expected-flags.md"))
quoted = re.findall(r"^Line: `(.+)`$", amb_flags, flags=re.M)
check("ambiguity sample: the planted SPEC passes the gate, so only judgment can catch it",
      spec_gate(amb_spec) == [], str(spec_gate(amb_spec)))
check("ambiguity sample: three flags, each quoting a line of the planted SPEC exactly, each with a Recommended: rewrite",
      len(quoted) == 3 and all(q in amb_spec.splitlines() for q in quoted)
      and amb_flags.count("\nRecommended: ") == 3, str(quoted))

# U14 Promises: a labelled block under User and core tension, never an eleventh heading.
TENSION = "Billing notices win if the two conflict.\n"
KEPT = '  Kept when: "Billing notice"\n'
BILLING_CHECK = "  Check: `npx playwright test e2e/billing.spec.ts` | against: fake\n" + KEPT
READ = "  Check: read, not checked\n"
PROMISE = "\nPromises:\n\n- a billing notice is never switched off\n" + BILLING_CHECK
check("fixture SPEC carries a Promises: block inside User and core tension, and the ten headings stay ten",
      g.promises(body) == ([], ["a billing notice is never switched off"]) and order == HEADINGS)
for label, text, want in [
    ("the explicit none", fix.replace(PROMISE, "\nPromises: none, on the user's say-so\n"), None),
    ("three promises", fix.replace(PROMISE, PROMISE + "- a security email always arrives\n" + READ + "- an unsubscribe link never breaks\n" + READ), None),
    ("no Promises block", fix.replace(PROMISE, ""), "needs a Promises: block"),
    ("a bare none", fix.replace(PROMISE, "\nPromises: none\n"), "needs a Promises: block"),
    ("an empty block", fix.replace(PROMISE, "\nPromises:\n\n- \n"), "found 0"),
    ("four promises", fix.replace(PROMISE, PROMISE + "- one more rule here\n- two more rules here\n- three more rules here\n"), "found 4"),
    ("a one-word promise", fix.replace(PROMISE, "\nPromises:\n\n- billing\n"), "three words or more"),
]:
    got = spec_gate(text)
    check(("gate accepts " if want is None else "gate rejects ") + label,
          got == [] if want is None else any(want in p for p in got), str(got))
check("old SPECs still build with no Promises block (eight, nine and the evals tickets)",
      build_gate(read(legacy_p)) == [] and build_gate(read(nine_p)) == [] and "Promises" not in read(legacy_p))
check("spec-writing.md asks for the promises out loud in step 2, in the user's words, none only on their say-so",
      '"What must never break for this person, in your words?"' in skill
      and "in the user's words, not rewritten, merged or tidied" in skill
      and "`Promises: none, on the user's say-so` is written only when the user says there is nothing" in skill
      and skill.index("What must never break") < skill.index("3. **Acceptance criteria.**"))
check("spec-writing.md runs a promise check next to the ambiguity pass and counts out loud the same way",
      "## The promise check" in skill
      and skill.index("## The ambiguity pass") < skill.index("## The promise check") < skill.index("## The refusal rule")
      and "read every acceptance criterion against every promise" in skill
      and 'this asks "does it contradict what the user said mattered?"' in skill
      and "`Promise check: <n> criteria read against <p> promises, <m> brought to you.`" in skill)
check("template carries the Promises block under User and core tension, with the none literal in the comment",
      "Promises: none, on the user's say-so" in read(tpl_p)
      and re.search(r"## User and core tension\n\n<!--[^>]*?-->\n\nPromises:\n\n- \n  Check: \n  Kept when: \n\n## Acceptance criteria", read(tpl_p)) is not None)

# U21 and U26: every promise says how it is checked, and every check says what it ran against.
for label, line, want in [
    ("a check against the real thing", BILLING_CHECK.replace("fake", "real"), None),
    ("a check against a preview", BILLING_CHECK.replace("fake", "preview"), None),
    ("a promise that is read, not checked", READ, None),
    ("two checks on one promise", BILLING_CHECK + BILLING_CHECK.replace("fake", "real"), None),
    ("a promise with no check line", "", "a promise needs a line under it"),
    ("a check with no against:", "  Check: `npx playwright test e2e/billing.spec.ts`\n", "says what it runs against"),
    ("an against: that is none of the three", BILLING_CHECK.replace("fake", "staging"), "write a check as"),
    ("a check that is prose, not a command", "  Check: someone looks at it | against: real\n", "write a check as"),
    ("a check left blank", "  Check: \n", "says what it runs against"),
    ("a promise both checked and only read", BILLING_CHECK + READ, "is not 'Check: read, not checked'"),
    ("a check with no Kept when line", BILLING_CHECK.replace(KEPT, ""), "a check needs the answer it has to give, from the SPEC"),
    ("a Kept when line with no quotes", BILLING_CHECK.replace(KEPT, "  Kept when: the notice shows\n"), "write it as 'Kept when:"),
    ("a Kept when line under no check", READ + KEPT, "goes right under the check it answers"),
    ("two quoted strings joined with +", BILLING_CHECK.replace(KEPT, '  Kept when: "Billing notice" + "Turn off"\n'), None),
]:
    got = spec_gate(fix.replace(BILLING_CHECK, line))
    check(("gate accepts " if want is None else "gate rejects ") + label + ("" if want is None else ", and only for that"),
          got == [] if want is None else len(got) == 1 and want in got[0], str(got))
check("a second promise can't borrow the first one's check",
      any("a security email always arrives" in p for p in spec_gate(fix.replace(PROMISE, PROMISE + "- a security email always arrives\n"))))
check("the gate says out loud how many promises are only read",
      g.exceptions(fix.replace(BILLING_CHECK, READ)).count("1 promise read, not checked") == 1 and "promise" not in g.exceptions(fix))
listed = subprocess.run([sys.executable, "-I", "-B", gate_p, "--promises", fix_p], capture_output=True, text=True).stdout
check("--promises prints the promise, its command and what it runs against",
      '"command": "npx playwright test e2e/billing.spec.ts"' in listed and '"against": "fake"' in listed and "a billing notice is never switched off" in listed, listed)
check("U41: --promises carries the SPEC's own answer for each check, and an older SPEC's check without one still builds",
      '"keptWhen": ["Billing notice"]' in listed
      and build_gate(fix.replace(KEPT, "")) == []
      and g.promise_checks(sections(fix.replace(KEPT, ""))[1])[0] == []
      and "keptWhen" not in json.dumps(g.promise_checks(sections(fix.replace(KEPT, ""))[1])[1]), listed)
check("older SPECs still build with no Check line, and have no check to run",
      build_gate(fix.replace(BILLING_CHECK, "")) == [] and g.promise_checks(sections(read(legacy_p))[1]) == ([], []))
check("spec-writing.md proposes a check per promise, says what against: means, and refuses a promise with no line",
      "## Checks on promises" in skill and "propose how each promise is checked" in skill
      and "A green check against a fake says the code agrees with the fake and nothing more" in skill
      and "When parts differ, name the weakest" in skill and "Don't use it because a test would be work" in skill
      and "The gate refuses a new SPEC with a promise that has no line, or a check with no `against:`" in skill)

# N12 part 2: the Sketch line under Visual baseline, a folder or none with a reason.
SKETCH = "Sketch: none, the layout does not change\n"
NEED_SKETCH = "needs one Sketch: line"
# U49: a SPEC built from a sketch carries the round's User: and Arrives from: lines.
ARRIVE_USER = "User: The site owner fixing a typo on a live page from a laptop"
ARRIVE_FROM = "Arrives from: the live page, through the edit link in the footer, signed in"
def with_arrival(text, user=ARRIVE_USER, arrives=ARRIVE_FROM):
    assert "\nPromises:\n" in text
    return text.replace("\nPromises:\n", "\n" + "".join(l + "\n" for l in (user, arrives) if l) + "\nPromises:\n", 1)
check("U49: a SPEC whose Sketch line names a folder needs the round's User: and Arrives from: lines",
      [p for p in spec_gate(fix.replace(SKETCH, "Sketch: docs/sketches/edit-bar/\n")) if "carries its" in p]
      == ["User and core tension: a SPEC built from a sketch carries its 'User:' line over, once",
          "User and core tension: a SPEC built from a sketch carries its 'Arrives from:' line over, once"])
check("U49: with both lines it passes, and with only one it names the other",
      spec_gate(with_arrival(fix).replace(SKETCH, "Sketch: docs/sketches/edit-bar/\n")) == []
      and spec_gate(with_arrival(fix, arrives="").replace(SKETCH, "Sketch: docs/sketches/edit-bar/\n"))
      == ["User and core tension: a SPEC built from a sketch carries its 'Arrives from:' line over, once"])
check("U49: a SPEC with Sketch: none owes neither line", spec_gate(fix) == [])

# U50: a toast, sheet or dialog in the criteria says how it goes, how long it stays and its haptic.
TOAST = "- [ ] A saved change shows a toast that says Saved.\n"
TOAST_LINES = "  Dismissed by: swipe down, or the Close button\n  Stays: 4 seconds, or until hovered\n  Haptic: none, it confirms a change the person just made\n"
def with_toast(lines=TOAST_LINES, crit=TOAST):
    anchor = "- [ ] Toggling a category saves without a page reload.\n"
    assert anchor in fix
    return fix.replace(anchor, anchor + crit + lines, 1)
need = lambda text: [p for p in spec_gate(text) if p.startswith("Acceptance criteria:")]
check("U50: a toast with no behavior lines is refused, one line for each of the three",
      len(need(with_toast(""))) == 3 and all("Saved" in p for p in need(with_toast(""))))
check("U50: with all three it passes", spec_gate(with_toast()) == [])
for label, lines, want in [
    ("a Stays line with neither seconds nor until", TOAST_LINES.replace("4 seconds, or until hovered", "a short while"), "says neither seconds nor 'until'"),
    ("Haptic: none with no reason", TOAST_LINES.replace(", it confirms a change the person just made", ""), "needs a reason"),
    ("a placeholder left in", TOAST_LINES.replace("swipe down, or the Close button", "<how>"), "needs a real answer"),
    ("two Stays lines", TOAST_LINES + "  Stays: 6 seconds\n", "needs one 'Stays:' line"),
]:
    check("U50: refused, " + label, any(want in p for p in need(with_toast(lines))), str(need(with_toast(lines))))
for crit in ("- [ ] Delete opens a dialog that names the item.\n", "- [ ] On a phone the filters open in a bottom sheet.\n",
             "- [ ] The share button opens a popover.\n"):
    check("U50: a dialog, a sheet or a popover owes the lines too: " + crit.strip(), len(need(with_toast("", crit))) == 3)
check("U50: a quoted label or a file in backticks is not an element",
      need(with_toast("", '- [ ] The button reads "Open dialog" and its code lives in `toast.tsx`.\n')) == [])
check("U50: an older SPEC (before promises) is not held to it",
      not [p for p in spec_gate(with_toast(""), need_promises=False) if "Dismissed by" in p])
check("U50: Stays reads as seconds for a test, and until as none",
      g.stays_seconds("4 seconds, or until hovered") == 4.0 and g.stays_seconds("800 ms") == 0.8
      and g.stays_seconds("until the person acts") is None)
check("U50: the interview asks the three questions out loud, and the template and refusal rule name the lines",
      "Dismissed by:" in skill and "Stays:" in skill and "Haptic:" in skill and "U50" in skill
      and "No SPEC.md is written while a toast, sheet or dialog" in skill
      and "Dismissed by:" in read(tpl_p))
for label, line, want in [
    ("a picked sketch's folder", "Sketch: docs/sketches/edit-bar/\n", None),
    ("the folder with no trailing slash", "Sketch: docs/sketches/edit-bar\n", None),
    ("none with a reason", SKETCH, None),
    ("no Sketch line", "", NEED_SKETCH),
    ("an empty Sketch line", "Sketch:\n", NEED_SKETCH),
    ("a bare none", "Sketch: none\n", NEED_SKETCH),
    ("a none with a one-word reason", "Sketch: none, skipped\n", "needs a real reason"),
    ("a Figma link in place of the folder", "Sketch: https://www.figma.com/design/x\n", NEED_SKETCH),
    ("a folder in scratch", "Sketch: .atelier/sketches/edit-bar/\n", NEED_SKETCH),
    ("a path that climbs out of docs/sketches", "Sketch: docs/sketches/../../x\n", NEED_SKETCH),
    ("two Sketch lines", SKETCH + SKETCH, NEED_SKETCH),
]:
    got = spec_gate((with_arrival(fix) if "docs/sketches/edit-bar" in line else fix).replace(SKETCH, line))
    check(("gate accepts " if want is None else "gate rejects ") + label + ("" if want is None else ", and only for that"),
          got == [] if want is None else len(got) == 1 and want in got[0], str(got))
no_sketch = fix.replace(SKETCH, "")
check("older SPECs still build with no Sketch line (that one, eight, nine and the evals tickets)",
      "Sketch:" not in no_sketch and build_gate(no_sketch) == [] and build_gate(read(legacy_p)) == [] and build_gate(read(nine_p)) == []
      and all("Sketch:" not in read(p) and build_gate(read(p)) == [] for p in glob.glob(os.path.join(tickets_p, "*", "SPEC.md"))))
baseline = read(tpl_p).split("## Visual baseline")[1].split("## Out of scope")[0]
check("template has the Sketch line under Visual baseline, both forms in the comment, and left blank the gate refuses it",
      baseline.rstrip().endswith("-->\n\nSketch:")
      and "Sketch: docs/sketches/<surface>/" in baseline and "Sketch: none, <reason of three words or more>" in baseline
      and NEED_SKETCH in g.sketch_gate(sections(read(tpl_p))[1])[0][0])
check("spec-writing.md asks for the Sketch line in step 7, offers the round for a new surface, and refuses a SPEC without it",
      "`Sketch: docs/sketches/<surface>/`" in skill and "offer the sketch round in one line before you write a none" in skill
      and "No SPEC.md is written without one: the picked sketch's folder" in skill
      and "The same goes for one with no `Sketch:` line." in skill and "Say back the pick and each thing it assumes" in skill and "The sketch never stands in for the states" in skill)

# U30: a SPEC for a visible piece lists the five visible states. The kit SPEC is also what render/tests/kit-states.spec.mjs renders.
kit = read(os.path.join(os.path.dirname(fix_p), "fixture-kit-SPEC.md"))
FIVE = "- default\n- empty\n- least room\n- selected\n- shortest content\n"
NEED_FIVE = "a visible piece also lists "
SEL_OUT = "- selected | does not apply: nothing here can be selected\n"
check("gate accepts a kit SPEC that lists the five visible states", FIVE in kit and spec_gate(kit) == [], str(spec_gate(kit)))
for label, text, want in [
    ("a kit SPEC with no states list", kit.replace(FIVE, ""), "States to cover"),
    ("a kit SPEC with only its own states", kit.replace(FIVE, "- saving\n- error\n"), NEED_FIVE + "default, empty, least room, selected, shortest content"),
    ("a kit SPEC with no empty state", kit.replace("- empty\n", ""), NEED_FIVE + "empty ("),
    ("a visible state left out with no reason", kit.replace("- selected\n", "- selected | does not apply:\n"), "does not apply needs a real reason"),
    ("a visible state left out with one word", kit.replace("- selected\n", "- selected | does not apply: never\n"), "does not apply needs a real reason"),
    ("default marked does not apply", kit.replace("- default\n", "- default | does not apply: there is no normal view\n"), "can say does not apply"),
    ("a state outside the five marked does not apply", kit.replace(FIVE, FIVE + "- hover | does not apply: touch screens only here\n"), "can say does not apply"),
    ("Nothing visible with no real reason", kit.replace(FIVE, "Nothing visible: script\n\n- default\n"), "Nothing visible needs a real reason"),
]:
    got = spec_gate(text)
    check("gate rejects " + label + ", and only for that", len(got) == 1 and want in got[0], str(got))
for label, text, line in [
    ("a visible state that does not apply, with its reason", kit.replace("- selected\n", SEL_OUT), "Exceptions: 1 left out (selected)"),
    ("a build with nothing visible", kit.replace(FIVE, "Nothing visible: the build only renames a database column\n\n- default\n"), "Exceptions: 1 nothing visible"),
]:
    check("gate accepts " + label + ", and its pass line says so", spec_gate(text) == [] and g.exceptions(text) == line,
          f"{spec_gate(text)} / {g.exceptions(text)}")
sel_body = sections(kit.replace("- selected\n", SEL_OUT))[1]
check("a state that does not apply keeps its name and gets no render",
      "selected" in state_names(sel_body) and "selected" not in g.active_states(sel_body))
check("count 0 can't land on an empty state marked does not apply",
      "States to cover: empty" in spec_gate(read(ai_p).replace("- empty\n", "- empty | does not apply: the list is never empty\n")))
check("older SPECs still build with fewer than the five (that kit SPEC, eight, nine and the evals tickets)",
      build_gate(kit.replace(FIVE, "- default\n")) == [] and all(build_gate(read(p)) == [] for p in [legacy_p, nine_p] + glob.glob(os.path.join(tickets_p, "*", "SPEC.md"))))
tpl_states = sections(read(tpl_p))[1]
check("template lists the five visible states, and says what to do with one that does not fit",
      g.visible_gate(tpl_states) == [] and "- selected | does not apply: <reason of three words or more>" in read(tpl_p) and "Nothing visible: <reason>" in read(tpl_p))
# U34: the function itself is proven on a planted page in render/tests/parity.spec.mjs.
check("spec-writing.md gives a control on several pages one criterion and one parity test, and the pattern exists",
      "Every page that uses the control this build adds or changes, when it lives on more than one" in skill
      and "held by one parity test (pattern: ~/.claude/atelier/templates/parity.mjs)" in skill
      and "One test per control, never one per page" in skill
      and "A page that differs on purpose is left out only on the user's yes" in skill
      and os.path.isfile(os.path.join(os.path.dirname(os.path.abspath(sys.argv[5])), "parity.mjs")))
check("spec-writing.md asks for the five in one draft list, explains each, and refuses a SPEC missing one",
      "`- selected | does not apply: <reason>`" in skill and "so this stays one question and not five" in skill
      and "`Nothing visible: <reason>`" in skill and "the narrowest place the piece really sits in" in skill
      and "The same applies to the five visible states." in skill and "lists fewer than the five visible states" in skill)

# U94: the words on the screen, each beside its state.
WORDS_NONE = "Words on the screen: none, the labels stay as they are"
def with_words(lines):
    return fix.replace(WORDS_NONE, "Words on the screen:\n" + "\n".join(lines))
LISTED = ['- default | heading: "Email preferences"', '- empty | message: "You get no emails yet."',
          "- loading | no words: a spinner, nothing to read", '- error | message: "Couldn\'t save {name}. Your changes are still here."']
check("U94: a words list with every message state passes, and --words reads it",
      spec_gate(with_words(LISTED)) == [] and g.screen_words(sections(with_words(LISTED))[1])[1][2] == {"state": "loading", "part": None, "words": None})
for name, spec, want in (
        ("no list at all", fix.replace(WORDS_NONE + "\n", ""), "ends with 'Words on the screen:'"),
        ("a state that shows a message and has no words", with_words(LISTED[:3]), "no words for 'error'"),
        ("words for a state nobody listed", with_words(LISTED + ['- celebrating | message: "Hooray"']), "words for 'celebrating'"),
        ("a line with no quotes", with_words(LISTED + ["- default | button: Save"]), "not a line of words"),
        ("a no words with no reason", with_words(LISTED[:2] + LISTED[3:] + ["- loading | no words: spinner"]), "needs a reason"),
        ("a bare none", fix.replace(WORDS_NONE, "Words on the screen: none"), "needs a reason"),
        ("the template's blank line", with_words(["- "]), "not a line of words")):
    got = spec_gate(spec)
    check("U94: the gate refuses " + name + ", by name", any(want in p for p in got) and all("Words on the screen" in p or "words" in p for p in got), str(got))
check("U94: a dialog named in the words owes no Dismissed by line, and older SPECs still build",
      spec_gate(with_words(LISTED + ['- default | dialog heading: "Delete this?"'])) == [] and build_gate(fix.replace(WORDS_NONE + "\n", "")) == [])
check("U94: criteria with only words under them are still empty",
      "Acceptance criteria" in spec_gate(re.sub(r"(?m)^- \[ \] .*\n", "", fix)))
check("U94: spec-writing.md sends the interview to spec-words.md, and the template and the gap test ask for words",
      "disciplines/spec-words.md" in skill and "Words on the screen:" in read(tpl_p)
      and "words on the screen with no line" in read(os.path.join(os.path.dirname(specw_p), "gap-test.md")))

# U14 evidence, real run 4: the user said "a return can never be lost" at turn 4. The recorded SPEC kept it
# only as tension prose and criterion 7 (a failed save), so nothing held the rule itself. The new gate refuses
# that SPEC, and the step 2 promise, quoted from turn 4, makes it pass.
import json
rr4 = [json.loads(l) for l in read(os.path.join(hw_p, "samples", "real-run-4.jsonl")).splitlines() if l.strip()]
said = [r for r in rr4 if r["role"] == "user" and "a return can never be lost" in r["text"]]
rr4_spec = read(os.path.join(hw_p, "samples", "real-run-4-SPEC.md"))
rr4_kept = rr4_spec.replace("## Acceptance criteria", "Promises:\n\n- a return can never be lost\n" + READ + "\n## Acceptance criteria", 1)
# Recorded before U94: the words are added the same way.
rr4_kept = rr4_kept.replace("\n## States to cover", "\nWords on the screen: none, the labels stay as they are\n\n## States to cover", 1)
# The run was also recorded before finding 27 and N12, so it has no Core task or Sketch line; both are added here, never in the recording.
rr4_kept = rr4_kept.replace("none, first build\n", "none, first build\n\nSketch: none, the layout does not change\n", 1)
# Recorded before U30 too, so the visible states it lacks are added the same way.
rr4_kept = rr4_kept.replace("\n- default\n", "\n- default\n- least room\n- selected\n- shortest content\n", 1)
rr4_kept = rr4_kept.replace("## User and core tension", "Core task: Mark the oldest overdue rental as returned.\n"
                            "Form after an edit: none, nothing replaces an editable form\n"
                            "Focus when gone: the Return button goes once marked, focus lands on the next row\n\n## User and core tension", 1)
check("real run 4: the user said the promise at turn 4, and no acceptance criterion carries it",
      [r["turn"] for r in said] == [4]
      and not any("never be lost" in l for l in sections(rr4_spec)[1]["Acceptance criteria"]))
check("real run 4: the new gate refuses the recorded SPEC for its missing Promises block, Core task line, Sketch line, visible states, the two state answers and the words, and only for those",
      len(spec_gate(rr4_spec)) == 7 and "Words on the screen" in spec_gate(rr4_spec)[6] and sum("Form after an edit" in p or "Focus when gone" in p for p in spec_gate(rr4_spec)) == 2 and "Promises" in spec_gate(rr4_spec)[0] and NEED_TASK in spec_gate(rr4_spec)[1]
      and "needs one Sketch: line" in spec_gate(rr4_spec)[2] and NEED_FIVE in spec_gate(rr4_spec)[3], str(spec_gate(rr4_spec)))
check("real run 4: with step 2's promise, quoted word for word from turn 4, a Core task line, a Sketch line and the visible states, the same SPEC passes",
      spec_gate(rr4_kept) == [] and g.promises(sections(rr4_kept)[1])[1] == ["a return can never be lost"],
      str(spec_gate(rr4_kept)))

bad_missing = spec_gate(read(bad_p))
# U44: two state answers under the Goal of every new SPEC for something visible.
for label, old, new, want in [
    ("a SPEC with both answers", None, None, None),
    ("a real Focus when gone answer", "Focus when gone: none, no control comes and goes with a state",
     "Focus when gone: Undo goes after 5 seconds, focus lands on the row it restored", None),
    ("a SPEC with no Form after an edit line", "Form after an edit: none, nothing replaces an editable form\n", "", "needs one 'Form after an edit:' line"),
    ("a SPEC with no Focus when gone line", "Focus when gone: none, no control comes and goes with a state\n", "", "needs one 'Focus when gone:' line"),
    ("a bare none", "Focus when gone: none, no control comes and goes with a state", "Focus when gone: none", "needs a real answer"),
    ("a placeholder", "Form after an edit: none, nothing replaces an editable form", "Form after an edit: <whose words>", "needs a real answer"),
]:
    got = spec_gate(fix if old is None else fix.replace(old, new, 1))
    check(("U44: gate accepts " if want is None else "U44: gate rejects ") + label + ("" if want is None else ", and only for that"),
          got == [] if want is None else len(got) == 1 and want in got[0], str(got))
check("U44: a build with nothing visible owes neither answer",
      g.state_questions({"Goal": [], "States to cover": ["Nothing visible: a script that renames files"]}) == [])
check("U44: spec-writing.md asks both questions out loud and the template carries both lines",
      "Whose words does it show after an edit between two tries?" in skill
      and "where does keyboard focus land when it goes?" in skill
      and "Form after an edit:" in read(tpl_p) and "Focus when gone:" in read(tpl_p))

check("reference gate refuses the incomplete SPEC and names what is missing",
      bad_missing == ["Acceptance criteria"], str(bad_missing))

check("reference gate accepts the literal 'none, not data-driven'",
      body["Data to cover"] and data_gate(body) == [] and meaningful(body["Data to cover"]) == [NONE_LITERAL])

# Data to cover: a data-driven SPEC with the block filled, and the ways to get it wrong.
ai = read(ai_p)
ai_order, ai_body = sections(ai)
ai_states = state_names(ai_body)
check("AI fixture SPEC has the ten headings in order", ai_order == HEADINGS, str(ai_order))
check("reference gate accepts the data-driven AI fixture SPEC", spec_gate(ai) == [], str(spec_gate(ai)))
check("AI fixture carries the six AI states", all(s in ai_states for s in AI_STATES), str(ai_states))
check("AI fixture carries the Button version line under Goal",
      any(l.startswith("Button version: ") and ". Model needed for: " in l for l in ai_body["Goal"]))
nobutton = spec_gate(read(nobutton_p))
check("reference gate refuses an AI SPEC with no Button version line, and only for that",
      len(nobutton) == 1 and "needs a 'Button version:" in nobutton[0], str(nobutton))
BUTTON = "Button version: a Show first and last message toggle that expands the row in place. Model needed for: condensing a long thread into two plain sentences."
AI_SIX = "- pending\n- failed\n- low confidence\n- overridden\n- out of scope\n- answers with actions\n"
no_ai = ai.replace(AI_SIX, "").replace("- edit-open | state: overridden | starts: click on the Edit summary button\n", "")
for label, text, ok, want in [
    ("a non-AI SPEC with no Button version line", no_ai.replace(BUTTON + "\n" + NOPAY + "\n\n", ""), True, ""),
    ("the button answer with no AI states", no_ai.replace(BUTTON, "Button version: a Show first and last message toggle. Model needed for: nothing, build the button"), True, ""),
    ("the button answer alongside AI states", ai.replace("condensing a long thread into two plain sentences", "nothing, build the button"), False, "no AI state belongs"),
    ("a model-needed line with no AI states", no_ai, False, "no AI state is listed"),
    ("a Button version line with no Model needed for part", ai.replace(BUTTON, "Button version: a Show first and last message toggle."), False, "write the line as"),
    ("a Button version line with a one-word part", ai.replace("condensing a long thread into two plain sentences", "summarising"), False, "three words or more"),
    ("a new AI state marked not applicable", ai.replace("- out of scope\n", "- out of scope | not applicable until S6: refusal rules arrive in S6\n"), True, ""),
]:
    got = spec_gate(text)
    check(("gate accepts " if ok else "gate rejects ") + label,
          got == [] if ok else any(want in p for p in got), str(got))
check("AI fixture carries the ugly-data states and the standard empty",
      all(s in ai_states for s in ("longest string", "missing optional fields", "one item", "many items", "empty")),
      str(ai_states))
check("AI fixture states are bare names, unique after slugging",
      all(re.fullmatch(r"[a-z][a-z ]*", s) for s in ai_states)
      and len({s.replace(" ", "-") for s in ai_states}) == len(ai_states), str(ai_states))
check("AI fixture names a fixture source", any(l.strip().startswith("- Fixture source:") for l in ai_body["Data to cover"]))

no_block = re.sub(r"## Data to cover\n\n.*?(?=## Motion to cover)", "", ai, flags=re.S)
check("reducer rejects a data-driven SPEC with no Data to cover heading",
      "headings" in spec_gate(no_block), str(spec_gate(no_block)))
empty_block = without_block(ai, "- \n")
check("reducer rejects an empty Data to cover",
      spec_gate(empty_block) == ["Data to cover"], str(spec_gate(empty_block)))
blank_block = without_block(ai, "")
check("reducer rejects a blank Data to cover",
      spec_gate(blank_block) == ["Data to cover"], str(spec_gate(blank_block)))
no_source = re.sub(r"- Fixture source:.*\n", "", ai)
check("reducer rejects a data-driven block with no fixture source",
      spec_gate(no_source) == ["Data to cover: fixture source"], str(spec_gate(no_source)))
no_state = ai.replace("- longest string\n", "")
check("reducer rejects a listed case whose state is missing from States to cover",
      spec_gate(no_state) == ["States to cover: longest string"], str(spec_gate(no_state)))
honest_none = without_block(ai, NONE_LITERAL + "\n")
check("reducer accepts the literal 'none, not data-driven' in place of a filled block",
      spec_gate(honest_none) == [], str(spec_gate(honest_none)))
check("reducer rejects a near-miss of the literal",
      spec_gate(without_block(ai, "none\n")) != [] and spec_gate(without_block(ai, "n/a\n")) != [])

# Motion to cover: filled, the literal, and the ways to get it wrong.
def with_motion(text, replacement):
    """Copy of a SPEC with the Motion to cover body swapped for replacement."""
    return re.sub(r"(## Motion to cover\n\n).*?(\n## Visual baseline)",
                  lambda m: m.group(1) + replacement + m.group(2), text, flags=re.S)

check("fixture SPEC says the literal 'none, no motion' and the gate accepts it",
      meaningful(body["Motion to cover"]) == [NONE_MOTION] and motion_gate(body) == [])
check("AI fixture lists transitions and the gate accepts them",
      len(meaningful(ai_body["Motion to cover"])) == 2 and motion_gate(ai_body) == [], str(motion_gate(ai_body)))
check("AI fixture motion states are in States to cover",
      all(s in ai_states for s in ("default", "overridden")))
no_motion_heading = re.sub(r"## Motion to cover\n\n.*?(?=## Visual baseline)", "", ai, flags=re.S)
check("reducer rejects a new SPEC with no Motion to cover heading",
      "headings" in spec_gate(no_motion_heading), str(spec_gate(no_motion_heading)))
check("reducer rejects an empty Motion to cover",
      spec_gate(with_motion(ai, "- \n")) == ["Motion to cover"], str(spec_gate(with_motion(ai, "- \n"))))
check("reducer rejects a blank Motion to cover",
      spec_gate(with_motion(ai, "")) == ["Motion to cover"], str(spec_gate(with_motion(ai, ""))))
check("reducer accepts the literal 'none, no motion' in place of a filled block",
      spec_gate(with_motion(ai, NONE_MOTION + "\n")) == [], str(spec_gate(with_motion(ai, NONE_MOTION + "\n"))))
check("reducer rejects near-misses of the motion literal",
      all(spec_gate(with_motion(ai, w + "\n")) != [] for w in ("none", "n/a", "no motion", "none, not data-driven")))
check("reducer accepts a filled block",
      spec_gate(with_motion(ai, "- entrance | state: default | starts: page load | primary: the Save button\n"
                                "- open-menu | state: default | starts: hover on the account menu\n")) == [])
for label, block, want in [
    ("a transition name with a dot", "- a.b | state: default | starts: page load | primary: Save\n", "bad name"),
    ("a transition name with a space", "- a b | state: default | starts: page load | primary: Save\n", "bad name"),
    ("a duplicate name", "- a | state: default | starts: page load | primary: Save\n- A | state: default | starts: click on the menu\n", "duplicate"),
    ("a state that is not in States to cover", "- a | state: nowhere | starts: click on the menu\n", "unknown state"),
    ("a missing state field", "- a | starts: click on the menu | primary: Save\n", "unknown state"),
    ("a trigger that names no control", "- a | state: default | starts: click on\n", "no trigger"),
    ("an unknown trigger", "- a | state: default | starts: scroll\n", "no trigger"),
    ("a page load with no primary action", "- a | state: default | starts: page load\n", "needs a primary"),
    ("a page load with an empty primary", "- a | state: default | starts: page load | primary: \n", "bad primary"),
    ("a click with a primary field", "- a | state: default | starts: click on the menu | primary: Save\n", "primary only"),
    ("a bullet with only a name", "- entrance\n", "needs name"),
    ("prose in place of bullets", "The page fades in.\n", "not a bullet"),
]:
    got = spec_gate(with_motion(ai, block))
    check("reducer rejects " + label, any(want in g for g in got), str(got))

# Stated exceptions (Canon rehearsal R5, findings 9, 11, 17, 21). Each carries a real reason (three
# words or more), a not-applicable state names a ticket ID, a visual-only Proof names something
# checkable, and the gate's pass line lists every exception the SPEC used.
exceptions, active_states = g.exceptions, g.active_states
EX_NA = "- low confidence | not applicable until S6: confidence scores arrive with the S6 model\n"
EX_GOAL = "Core task: Fix the summary of a thread that got it wrong, then save your version.\n"
EX_NONE = "Core task: none, visual-only\n"
EX_VISUAL = EX_NONE + "Proof: the icon sits on the cap height in default.light.sm@2x.png\n"
EX_COUNTS = "Counts: 0, 1 and many, where many means 40 or more"
EX_COVER = "Counts: 0 covered by handed off: zero threads is always the handoff card; 1 and many, where many means 40 or more"
EX_UNFILMED = ("- list-entrance | state: default | starts: page load | primary: the first thread row"
               " | not filmable: the harness skips Storybook targets\n"
               "- edit-open | state: overridden | starts: click on the Edit summary button\n")
na_ok = ai.replace("- low confidence\n", EX_NA)
cover_ok = ai.replace("- empty\n", "- handed off\n").replace(EX_COUNTS, EX_COVER)
visual_ok = ai.replace(EX_GOAL, EX_VISUAL)
unfilmed_ok = with_motion(ai, EX_UNFILMED)
all_four = with_motion(visual_ok.replace("- low confidence\n", EX_NA).replace("- empty\n", "- handed off\n")
                       .replace(EX_COUNTS, EX_COVER), EX_UNFILMED)
for label, text, line in [
    ("an AI state not applicable until a ticket", na_ok, "Exceptions: 1 not applicable (low confidence until S6)"),
    ("count 0 covered by another state, with no empty state", cover_ok, "Exceptions: 1 count covered (0 by handed off)"),
    ("a visual-only build with a checkable Proof", visual_ok, "Exceptions: 1 visual-only"),
    ("a transition marked not filmable", unfilmed_ok, "Exceptions: 1 not filmable (list-entrance)"),
    ("all four at once", all_four, "Exceptions: 1 not applicable (low confidence until S6), 1 count covered (0 by handed off),"
                                   " 1 visual-only, 1 not filmable (list-entrance)"),
    ("no exception", ai, "Exceptions: none"),
]:
    check("gate accepts " + label + " and its pass line says so",
          spec_gate(text) == [] and exceptions(text) == line, f"{spec_gate(text)} / {exceptions(text)}")
# Gate exceptions (motion-lab finding 6): the scrub-story SPEC's four, in the one shape the gate reads.
EX_GATES = ("- G3 Lint/format | exception: eslint only, the repo has no formatter\n"
            "- G4 Tests | exception: no Playwright e2e in this repo\n"
            "- G9 PR hygiene | exception: no feature flag, the page is new\n"
            "- G9 PR hygiene | exception: the two OFL license files are left out of the count\n")
G34 = "- G3 Lint/format\n- G4 Tests\n"
gates_ok = ai.replace(G34, "").replace("- G9 PR hygiene\n", EX_GATES)
check("gate accepts a SPEC with four gate exceptions and its pass line counts them",
      G34 in ai and spec_gate(gates_ok) == [] and exceptions(gates_ok) == "Exceptions: 4 gate exceptions (G3, G4, G9, G9)",
      f"{spec_gate(gates_ok)} / {exceptions(gates_ok)}")
check("one gate exception is listed after the other four kinds",
      exceptions(all_four.replace("- G4 Tests\n", "- G4 Tests | exception: no Playwright e2e in this repo\n"))
      == exceptions(all_four) + ", 1 gate exception (G4)")
for label, line, want in [
    ("a gate exception with a one-word reason", "- G4 Tests | exception: later\n", "needs a real reason"),
    ("a gate exception with no reason", "- G4 Tests | exception:\n", "needs a real reason"),
    ("a gate exception written as free text", "- G4 Tests (exception: no Playwright e2e in this repo)\n", "write a gate exception as"),
    ("a gate line with a bar and no exception", "- G4 Tests | unit only\n", "write a gate exception as"),
    ("an exception on a gate that does not exist", "- G12 Vibes | exception: nobody could agree on it\n", "write a gate exception as"),
]:
    got = spec_gate(ai.replace("- G4 Tests\n", line))
    check("gate rejects " + label + ", and only for that", len(got) == 1 and want in got[0], str(got))
check("a not-applicable state keeps its bare name but gets no render",
      "low confidence" in state_names(sections(na_ok)[1]) and "low confidence" not in active_states(sections(na_ok)[1]))
check("a visual-only Proof may name a `command` or a `check` in place of a shot",
      spec_gate(ai.replace(EX_GOAL, EX_NONE + "Proof: `bash tests/align.sh` prints 0 failed\n")) == [])

for label, text, want in [
    ("a not-applicable state with no ticket", ai.replace("- low confidence\n", "- low confidence | not applicable until : scores arrive with the model\n"), "needs a ticket ID"),
    ("a not-applicable state whose ticket is a word, not an ID", ai.replace("- low confidence\n", "- low confidence | not applicable until later: scores arrive with the model\n"), "needs a ticket ID"),
    ("a not-applicable state with an empty reason", ai.replace("- low confidence\n", "- low confidence | not applicable until S6:\n"), "needs a real reason"),
    ("a not-applicable state with a one-word reason", ai.replace("- low confidence\n", "- low confidence | not applicable until S6: later\n"), "needs a real reason"),
    ("a not-applicable state that is not an AI state", ai.replace("- empty\n", "- empty | not applicable until S6: nothing here is ever empty\n"), "only an AI state"),
    ("free text after a state name", ai.replace("- low confidence\n", "- low confidence | maybe later\n"), "not a stated exception"),
    ("a transition on a state marked not applicable", ai.replace("- overridden\n", "- overridden | not applicable until S6: reviewer overrides arrive in S6\n"), "unknown state"),
    ("count 0 covered with an empty reason", cover_ok.replace(": zero threads is always the handoff card;", ":;"), "needs a real reason"),
    ("count 0 covered with a one-word reason", cover_ok.replace("zero threads is always the handoff card", "always"), "needs a real reason"),
    ("count 0 covered by a state not in the list", ai.replace(EX_COUNTS, EX_COVER), "States to cover: handed off"),
    ("count 0 covered with no reason at all", ai.replace("- empty\n", "- handed off\n").replace(EX_COUNTS, "Counts: 0 covered by handed off; 1 and many"), "write count 0 as"),
    ("a visual-only build with no Proof line", ai.replace(EX_GOAL, EX_NONE), "needs a Proof: line"),
    ("a visual-only Proof that is empty", ai.replace(EX_GOAL, EX_NONE + "Proof:\n"), "needs a real reason"),
    ("a visual-only Proof of one word", ai.replace(EX_GOAL, EX_NONE + "Proof: eyeballed\n"), "needs a real reason"),
    ("a visual-only Proof that is prose only", ai.replace(EX_GOAL, EX_NONE + "Proof: the owner looks at it and agrees it lines up\n"), "names nothing checkable"),
    ("a visual-only build with a done-when line", visual_ok.replace("Core task: none, visual-only\n", "Core task: none, visual-only\nCore task done when: Saved\n"), "no Core task done when"),
    ("a not-filmable transition with an empty reason", with_motion(ai, "- edit-open | state: overridden | starts: click on the Edit summary button | not filmable:\n"), "needs a real reason"),
    ("a not-filmable transition with a one-word reason", with_motion(ai, "- edit-open | state: overridden | starts: click on the Edit summary button | not filmable: storybook\n"), "needs a real reason"),
]:
    got = spec_gate(text)
    check("gate rejects " + label, any(want in p for p in got), str(got))

check("spec-writing.md teaches the four exception forms, each with a real reason, on the user's yes",
      "`- overridden | not applicable until <ticket>: <reason>`" in skill and "The ticket is an ID" in skill
      and "`Counts: 0 covered by <state>: <reason>; 1 and many, ...`" in skill
      and "`Core task: none, visual-only`" in skill and "`Proof: <what shows it is right>`" in skill
      and "prose alone (\"it looks aligned\") does not count" in skill
      and "`| not filmable: <reason>`" in skill
      and skill.count("at least three words") >= 4 and skill.count("on the user's yes") >= 3)
check("spec-writing.md runs the gate after writing and reads the Exceptions line back",
      "python3 -I -B ~/.claude/atelier/skills/spec/tests/spec_gate.py <path>" in skill
      and "read its `Exceptions:` line back to the user" in skill)
_tpl = read(tpl_p)
check("template names the four exception forms in its guidance comments only",
      "Core task: none, visual-only" in _tpl and "not applicable until S6" in _tpl and "0 covered by <state>" in _tpl
      and "| not filmable:" in _tpl and "not applicable" not in re.sub(r"<!--.*?-->", "", _tpl, flags=re.S))

# R5 spec grammar: the two honest triggers (finding 10), announce and focus (2, 4b), manual checks
# against the environment by key name only (8), and one size rule stated once (#88).
for label, trig, ok in [
    ("typing in a named control", "typing in the question box", True),
    ("a response of a named kind after a click", "response 429 after click on Ask", True),
    ("an answer response after a click", "response answer after click on the Ask button", True),
    ("typing in with no control", "typing in", False),
    ("a response with no kind", "response after click on Ask", False),
    ("a response with no control", "response 429 after click on", False),
    ("a response with no click", "response 429", False),
    ("a scrub through a named section", "scrub through the work section", True),
    ("a scrub through a pinned section", "scrub through the story section while pinned", True),
    ("a scrub with no section", "scrub through", False),
    ("a pinned scrub with no section", "scrub through while pinned", False),
    ("scrub with no through", "scrub the work section", False),
    ("a scroll to a named section", "scroll to the work section", True),
    ("a pointer over a named area", "pointer over the project grid", True),
    ("a drag of a named control", "drag the case study carousel", True),
    ("a scroll to with no section", "scroll to", False),
    ("a pointer over with no area", "pointer over", False),
    ("a drag with no control", "drag", False),
    ("scroll with no to", "scroll the work section", False),
    ("a key pressed on a named control", "press ArrowRight on the card strip", True),
    ("a press with no control", "press ArrowRight on", False),
    ("a press with no key", "press on the card strip", False),
    ("a press with no on", "press ArrowRight", False),
]:
    got = spec_gate(with_motion(ai, f"- a | state: default | starts: {trig}\n"))
    check(("gate accepts " if ok else "gate rejects ") + label,
          (got == []) if ok else any("no trigger" in p for p in got), str(got))
got = spec_gate(with_motion(ai, "- a | state: default | starts: typing in the box | primary: Save\n"))
check("gate rejects a primary field on a typing trigger", any("primary only" in p for p in got), str(got))
got = spec_gate(with_motion(ai, "- a | state: default | starts: scrub through the hero | primary: Save\n"))
check("gate rejects a primary field on a scrub", any("primary only" in p for p in got), str(got))
# Motion-lab finding 10: a scrub names its steps, so the harness films each one's start, middle and end.
for label, tail, ok, want in [
    ("ranges on a pinned scrub", "scrub through the story while pinned | ranges: 0-20, 20-40, 40-60, 60-80, 80-90", True, ""),
    ("ranges with gaps between them", "scrub through the story | ranges: 0-10, 50-100", True, ""),
    ("ranges before a not filmable reason", "scrub through the story | ranges: 0-50, 50-100 | not filmable: the canvas draws it", True, ""),
    ("ranges on a click", "click on Save | ranges: 0-50", False, "ranges only belongs on a scrub"),
    ("ranges that overlap", "scrub through the story | ranges: 0-50, 40-60", False, "bad ranges"),
    ("a range that runs backwards", "scrub through the story | ranges: 20-10", False, "bad ranges"),
    ("a range past 100", "scrub through the story | ranges: 0-120", False, "bad ranges"),
    ("ranges in words", "scrub through the story | ranges: each line", False, "bad ranges"),
    ("ranges that need more than 16 positions", "scrub through the story | ranges: " + ", ".join(f"{i * 12}-{i * 12 + 12}" for i in range(8)), False, "bad ranges"),
]:
    got = spec_gate(with_motion(ai, f"- a | state: default | starts: {tail}\n"))
    check(("gate accepts " if ok else "gate rejects ") + label, (got == []) if ok else any(want in p for p in got), str(got))
check("spec-writing.md, the template and the Builder teach the ranges field",
      "`| ranges: 0-20, 20-40, 40-60, 60-80, 80-90`" in skill and "| ranges: 0-20, 20-40" in read(tpl_p)
      and '"ranges": [[0, 20], [20, 40]]' in read(os.path.join(os.path.dirname(os.path.abspath(tpl_p)), "..", "agents", "builder.md")))
got = spec_gate(with_motion(ai, "- a | state: default | starts: pointer over the grid | primary: Save\n"))
check("gate rejects a primary field on a pointer trigger", any("primary only" in p for p in got), str(got))
check("spec-writing.md and the template teach scroll to, pointer over and drag",
      "`scroll to <section>`" in skill and "`pointer over <area>`" in skill and "`drag <control>`" in skill
      and '"scroll to" a named section' in read(tpl_p) and '"pointer over" a named area' in read(tpl_p)
      and '"drag" a named control' in read(tpl_p))
check("spec-writing.md, the template and the Builder teach a key press as a trigger",
      "`press <key> on <control>`" in skill and '"press <key> on" a named control' in read(tpl_p)
      and '`press <key> on <control>` is a `{"press": ["<control selector>", "<key>"]}` step' in read(os.path.join(os.path.dirname(os.path.abspath(tpl_p)), "..", "agents", "builder.md")))
check("spec-writing.md and the template teach scrub through a section, and while pinned",
      "`scrub through <section>`" in skill and "`scrub through <section> while pinned`" in skill
      and '"scrub through" a named section' in read(tpl_p) and "scrub through Work while pinned" in read(tpl_p))
check("spec-writing.md and the template teach both new triggers",
      "`typing in <control>`" in skill and "`response <kind> after click on <control>`" in skill
      and '"typing in" a named control' in read(tpl_p) and "response 429 after click on Ask" in read(tpl_p))
check("spec-writing.md asks out loud what is announced and where focus lands, and which wins",
      "ask out loud what a screen reader hears and where the focus lands" in skill
      and "`announced: <what is heard, or nothing>`" in skill and "`focus: <where it lands, or stays>`" in skill
      and "ask which one wins" in skill)
check("spec-writing.md checks each manual DoD check's needs by key name only, never a value",
      "Do not open env files, secrets, keys or credentials. The one exception is key names" in skill
      and "never a value, so you never read the file itself" in skill
      and "`Not found: <KEY> in <env file> (needed by DoD: <the check>)`, never with a value" in skill
      and "set it up first, as a step of the check, or drop the check" in skill)

import tempfile
root = os.path.dirname(os.path.dirname(os.path.abspath(tpl_p)))
envk = os.path.join(root, "skills", "spec", "env-keys.sh")
envf = os.path.join(os.path.dirname(gate_p), "fixture-env-local.txt")
r = subprocess.run(["bash", envk, envf, os.path.join(os.path.dirname(gate_p), "no-such.env")], capture_output=True, text=True)
lines = [l.split(": ", 1)[1] for l in r.stdout.splitlines()]
check("env-keys.sh prints key names only, marks empty ones, and names a missing file",
      r.returncode == 0 and lines == ["AUTH_GITHUB_ID", "AUTH_GITHUB_SECRET", "AUTH_SECRET (empty)", "ALLOWLIST (empty)",
                                      "KB_MODE", "not found"], r.stdout)
check("env-keys.sh never prints a value from the file", "dummyvalue" not in r.stdout + r.stderr, r.stdout)

# R5 item 10: a done-when line quotes each string, every one must be on the page, and each is proven
# in the PR body or owed.
_pr, _wrap = read(os.path.join(root, "templates", "pr.md")), read(os.path.join(root, "commands", "wrap.md"))
check("spec-writing.md and the template teach the quoted done-when strings joined with +",
      'Core task done when: "Quoted from source" + "Answering as of January 10, 2026"' in skill
      and "Every quoted string has to be on the page at once" in skill and "Every quoted string has to be on the page at once" in read(tpl_p))
check("spec-writing.md's homework looks for each quoted string in the repo and says Not found: for a missing one",
      "look for each quoted string in the repo's existing stories, fixtures and source, and say a `Not found:` line" in skill)
check("templates/pr.md keeps Done when, proven for every PR, free-form with no SPEC, and Owed with a three-word reason",
      "## Done when, proven" in _pr and "Every PR keeps this section" in _pr and "With no SPEC, write them free-form" in _pr
      and "## Owed" in _pr and "in three words or more" in _pr)
check("wrap.md fills Done when, proven from a walk log that met its check after the last commit, or Owed",
      "met its check and ended after the last commit" in _wrap and 'under "Owed" with why in three words or more' in _wrap)

# One size rule: disciplines/size.md states it in full, and nowhere else may (U48 moved it out of spec-writing.md).
# A cap or stop line (a bare 400 or 350, never a timing like 400ms), the factor (x 1.4, never WCAG 1.4.11),
# or the pathspec.
SIZE_RULE = re.compile(r"exclude,glob|(?<![\d.])(?:400|350)(?!\.?\d|\s*m?s\b|px)|(?:\bx|×|\bby|\buse)\s*1\.4(?!\.?\d)|1\.4\s*×")
def size_copies(paths):
    out = []
    for p in paths:
        for n, line in enumerate(read(p).splitlines(), 1):
            if SIZE_RULE.search(line):
                out.append(f"{os.path.relpath(p, root)}:{n}")
    return out
scan = [p for pat in ("agents/*.md", "commands/*.md", "templates/*.md", "disciplines/*.md", "skills/*/SKILL.md",
                      "global/*.md", "quality.md", "taste.md", "conventions.md", "failures.md", "failures/*.md")
        for p in sorted(glob.glob(os.path.join(root, pat))) if os.path.basename(p) != "size.md"]
sizew_p = os.path.join(root, "disciplines", "size.md")
size_sec = read(sizew_p) if os.path.exists(sizew_p) else ""
check("spec-writing.md no longer holds the size rule, only a pointer to disciplines/size.md",
      "`~/.claude/atelier/disciplines/size.md`" in skill and size_copies([specw_p]) == [])
check("disciplines/size.md states the whole rule: what counts, what is left out, the cap, x 1.4, the revise room",
      "git diff --shortstat <base>...HEAD -- . ':(exclude,glob)**/*.test.*'" in size_sec and "test files" in size_sec
      and "stylesheets" in size_sec and "**The cap:** 400 source lines" in size_sec
      and size_sec.count("':(exclude,glob)**/LICENSE*'") == 2 and size_sec.count("':(exclude,glob)**/vendor/**'") == 2
      and "license files (`LICENSE*`, `LICENCE*`, `OFL*`, `NOTICE*`, `COPYING*`, in any folder" in size_sec
      and "vendored third-party text" in size_sec
      and size_sec.count("':(exclude,glob)**/SPEC.md' ':(exclude,glob)docs/direction.md' ':(exclude,glob)docs/sketches/**' ':(exclude,glob)docs/atelier-*.md' ':(exclude,glob)docs/atelier-findings/**' ':(exclude,glob).atelier/**'") == 2
      and "The SPEC sets the size and is never part of it." in size_sec
      and "multiplied by 1.4 (F49)" in size_sec and "the cap less 50, 350 source lines" in size_sec
      and "Stop and ask past 350." in size_sec and len(size_copies([sizew_p])) > 0)
check("no other instruction file restates the size numbers (" + str(len(scan)) + " files scanned)",
      len(scan) > 20 and size_copies(scan) == [], str(size_copies(scan)))
check("the template, critic.md, builder.md, build.md, quality.md and F49 point at disciplines/size.md by name",
      all("size rule in `~/.claude/atelier/disciplines/size.md`" in read(os.path.join(root, f))
          or "size rule in `disciplines/size.md`" in read(os.path.join(root, f))
          or "size rule in disciplines/size.md" in read(os.path.join(root, f)) for f in
          ("templates/SPEC.md", "agents/critic.md", "agents/builder.md", "commands/build.md", "quality.md", "failures/process.md")))
with tempfile.TemporaryDirectory() as d:
    planted = []
    for i, text in enumerate(["Hand back a split proposal past 400 source lines.", "Multiply the estimate x 1.4.",
                              "git diff --shortstat HEAD -- . ':(exclude,glob)**/*.css'", "Stop and ask past 350."]):
        p = os.path.join(d, f"copy{i}.md")
        with open(p, "w", encoding="utf-8") as f:
            f.write("Some text.\n" + text + "\n")
        planted.append(p)
    benign = os.path.join(d, "benign.md")
    with open(benign, "w", encoding="utf-8") as f:
        f.write("WCAG 1.4.11 non-text contrast.\nAbout 1.4x low on a draft.\nA 4000 ms wait.\n400ms feels transactional.\n")
    check("self-test: the copy check catches a planted cap, factor, pathspec and stop line, and passes WCAG 1.4.11",
          len(size_copies(planted)) == 4 and size_copies([benign]) == [], str(size_copies(planted + [benign])))

# Run as a command: the pass line, or one line per problem and exit 1.
import subprocess, tempfile
def gate_cli(text):
    with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False, encoding="utf-8") as f:
        f.write(text)
    try:
        r = subprocess.run([sys.executable, "-I", "-B", gate_p, f.name], capture_output=True, text=True)
    finally:
        os.unlink(f.name)
    return r.returncode, r.stdout
code, out = gate_cli(all_four)
check("the gate command prints one Exceptions line and exits 0 on a pass",
      code == 0 and out == exceptions(all_four) + "\n", f"{code} {out!r}")
code, out = gate_cli(ai.replace("- low confidence\n", "- low confidence | not applicable until S6: later\n"))
check("the gate command prints its problems and exits 1 on a fail, with no Exceptions line",
      code == 1 and out.startswith("SPEC gate: States to cover: not applicable needs a real reason") and "Exceptions" not in out,
      f"{code} {out!r}")

# N12: run from a host repo's root, the command also looks for the record the Sketch line points at.
with tempfile.TemporaryDirectory() as host:
    with open(os.path.join(host, "SPEC.md"), "w", encoding="utf-8") as f:
        f.write(with_arrival(fix).replace(SKETCH, "Sketch: docs/sketches/edit-bar/\n"))
    def in_host():
        return subprocess.run([sys.executable, "-I", "-B", gate_p, "SPEC.md"], cwd=host, capture_output=True, text=True)
    r = in_host()
    check("the gate command refuses a Sketch line whose folder holds no sketch.md",
          r.returncode == 1 and r.stdout.startswith("SPEC gate: Visual baseline: no sketch.md in docs/sketches/edit-bar/"), r.stdout)
    os.makedirs(os.path.join(host, "docs", "sketches", "edit-bar"))
    open(os.path.join(host, "docs", "sketches", "edit-bar", "sketch.md"), "w").close()
    r = in_host()
    check("the gate command accepts it once the record is there", r.returncode == 0 and r.stdout == "Exceptions: none\n", r.stdout)
    # U49: the SPEC's User: and Arrives from: lines are the sketch's, word for word.
    sk = os.path.join(host, "docs", "sketches", "edit-bar", "sketch.md")
    with open(sk, "w", encoding="utf-8") as f:
        f.write("# Sketch: edit-bar\n\n## Inputs\n\n- " + ARRIVE_USER + "\n- " + ARRIVE_FROM + "\n")
    r = in_host()
    check("U49: the gate command accepts a SPEC that carries the sketch's two lines word for word",
          r.returncode == 0 and r.stdout == "Exceptions: none\n", r.stdout)
    with open(sk, "w", encoding="utf-8") as f:
        f.write("# Sketch: edit-bar\n\n## Inputs\n\n- " + ARRIVE_USER + "\n- Arrives from: a bookmark to the editor, signed out\n")
    r = in_host()
    check("U49: the gate command refuses an Arrives from: line that differs from the sketch's, and quotes the sketch's",
          r.returncode == 1 and r.stdout.startswith("SPEC gate: User and core tension: 'Arrives from:' differs from docs/sketches/edit-bar/sketch.md")
          and "Arrives from: a bookmark to the editor, signed out" in r.stdout and "'User:'" not in r.stdout, r.stdout)
    open(sk, "w").close()
    # N13: a Replaces line under the title names a SPEC that is really there, and not this one.
    open(os.path.join(host, "old.md"), "w").close()
    for old, want in [("old.md", "Exceptions: none\n"), ("gone.md", "SPEC gate: Replaces: no SPEC at gone.md"), ("SPEC.md", "SPEC gate: Replaces: a SPEC can't replace itself")]:
        with open(os.path.join(host, "SPEC.md"), "w", encoding="utf-8") as f:
            f.write(fix.replace("\n## Goal", f"\nReplaces: {old}\n\n## Goal", 1))
        r = in_host()
        check(f"the gate command on Replaces: {old}", r.stdout.startswith(want) and r.returncode == (0 if old == "old.md" else 1), r.stdout)
check("spec-writing.md looks for an earlier SPEC of the surface, asks before Replaces, and never overwrites a shipped one",
      "search the repo for files that start `# SPEC:`" in skill and "Ask whether this SPEC replaces it. On a yes" in skill
      and "One that shipped is never overwritten" in skill and "Replaces: docs/specs/edit-bar.md" in read(tpl_p).split("## Goal")[0])

# U12: the walk plan is stamped with a hash of the SPEC's Core task line, and /build compares hashes.
# Done when: a one-word change to the core task line makes the next build say not walked.
import json, shutil
NOT_WALKED = "not walked: the walk plan does not match the SPEC's Core task line\n"
wb = os.path.join(os.path.dirname(gate_p), "..", "..", "..", "agents", "tests", "fixtures", "walk-build")
tmp = tempfile.mkdtemp()
spec_t, plan_t, hash_t = (os.path.join(tmp, n) for n in ("SPEC.md", "walk-plan.json", "walk-plan.hash"))
def put(path, text):
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
def walk_cli(mode):
    r = subprocess.run([sys.executable, "-I", "-B", gate_p, mode, spec_t, plan_t], capture_output=True, text=True)
    out = r.stdout
    if r.returncode == 1:  # a refusal ends with what would be accepted (C101); the cases compare the line above it
        head, _, last = out.rstrip("\n").rpartition("\n")
        out = head + "\n" if last.startswith("Accepts: ") else out + "(no Accepts: line)"
    return r.returncode, out
wb_spec, wb_plan = read(os.path.join(wb, "SPEC.md")), read(os.path.join(wb, "clean.walk-plan.json"))
put(spec_t, wb_spec); put(plan_t, wb_plan)
check("walk check: a plan nobody stamped is not walked", walk_cli("--walk-check") == (1, NOT_WALKED), str(walk_cli("--walk-check")))
code, out = walk_cli("--walk-stamp")
check("walk stamp: writes walk-plan.hash, 64 hex characters, beside a plan that holds the SPEC's lines",
      code == 0 and re.fullmatch(r"[0-9a-f]{64}\n", read(hash_t)) is not None, f"{code} {out!r}")
code, out = walk_cli("--walk-check")
check("walk check: the stamped plan matches and exits 0", code == 0 and out.startswith("walk plan: matches"), f"{code} {out!r}")
put(spec_t, wb_spec.replace("Core task: Turn off text messages", "Core task: Turn off text alerts"))
check("walk check: a one-word change to the Core task line says not walked",
      "Core task: Turn off text alerts" in read(spec_t) and walk_cli("--walk-check") == (1, NOT_WALKED), str(walk_cli("--walk-check")))
put(spec_t, wb_spec.replace("Saved. Overdue alerts: email only.", "Saved. Overdue alerts: email."))
check("walk check: a one-word change to the done-when line says not walked", walk_cli("--walk-check") == (1, NOT_WALKED))
put(spec_t, wb_spec); put(plan_t, wb_plan.replace("then save.", "then save it."))
check("walk check: a plan whose task was reworded after the stamp says not walked",
      "then save it." in read(plan_t) and walk_cli("--walk-check") == (1, NOT_WALKED))
os.unlink(hash_t)
check("walk stamp: refuses a plan that does not hold the SPEC's line, and writes no hash",
      walk_cli("--walk-stamp") == (1, NOT_WALKED) and not os.path.exists(hash_t))
put(spec_t, wb_spec.replace("Saved. Overdue alerts: email only.", '"Saved" + "Overdue alerts: email only"'))
put(plan_t, json.dumps(dict(json.loads(wb_plan), doneWhen={"all": ["Saved", "Overdue alerts: email only"]})))
check("walk stamp and check: quoted done-when strings match the plan's doneWhen.all",
      walk_cli("--walk-stamp")[0] == 0 and walk_cli("--walk-check")[0] == 0)
put(spec_t, wb_spec.replace("Saved. Overdue alerts: email only.", '"Saved for you" or "Sent for review"'))
put(plan_t, json.dumps(dict(json.loads(wb_plan), doneWhen={"any": ["Saved for you", "Sent for review"]})))
check("walk stamp and check (U56): quoted strings joined by or match the plan's doneWhen.any, one per fair route",
      walk_cli("--walk-stamp")[0] == 0 and walk_cli("--walk-check")[0] == 0)
put(plan_t, json.dumps(dict(json.loads(wb_plan), doneWhen={"all": ["Saved for you", "Sent for review"]})))
check("walk check (U56): an or line never matches a plan that asks for all of them", walk_cli("--walk-stamp") == (1, NOT_WALKED))
put(spec_t, visual_ok)
check("walk check: a visual-only SPEC has nothing to walk", walk_cli("--walk-check") == (1, NOT_WALKED))
put(plan_t, "not json")
check("walk check: a plan that is not JSON fails safe to not walked", walk_cli("--walk-check") == (1, NOT_WALKED))
shutil.rmtree(tmp)
build_md = read(os.path.join(os.path.dirname(gate_p), "..", "..", "..", "commands", "build.md"))
builder_md = read(os.path.join(os.path.dirname(gate_p), "..", "..", "..", "agents", "builder.md"))
check("build.md and builder.md run the hash commands, and the not-walked line is the one the script prints",
      "spec_gate.py --walk-check <SPEC path> .atelier/walk-plan.json" in build_md and NOT_WALKED.strip() in build_md
      and "spec_gate.py --walk-stamp <SPEC path> .atelier/walk-plan.json" in builder_md)

# Backward compatibility: eight headings (no Data to cover), nine (no Motion to cover).
nine = read(nine_p)
check("nine-heading fixture SPEC has the nine old headings", sections(nine)[0] == NINE_HEADINGS, str(sections(nine)[0]))
check("build reducer accepts a SPEC with no Motion to cover", build_gate(nine) == [], str(build_gate(nine)))
check("new-SPEC reducer still refuses the nine-heading SPEC (only /spec enforces the block)",
      "headings" in spec_gate(nine))
legacy = read(legacy_p)
check("legacy fixture SPEC has the eight old headings", sections(legacy)[0] == LEGACY_HEADINGS, str(sections(legacy)[0]))
check("build reducer accepts a SPEC with no Data to cover", build_gate(legacy) == [], str(build_gate(legacy)))
check("new-SPEC reducer still refuses the same SPEC (only /spec enforces the block)",
      "headings" in spec_gate(legacy))
check("build reducer accepts the ten-heading fixtures", build_gate(fix) == [] and build_gate(ai) == [])
check("build reducer still refuses a SPEC with an empty Acceptance criteria",
      build_gate(read(bad_p)) == ["Acceptance criteria"], str(build_gate(read(bad_p))))
tickets = sorted(glob.glob(os.path.join(tickets_p, "*", "SPEC.md")))
check("the five evals tickets are untouched eight-heading SPECs the build reducer accepts",
      len(tickets) == 5 and all(sections(read(t))[0] == LEGACY_HEADINGS and build_gate(read(t)) == [] for t in tickets),
      str(len(tickets)))

tpl = read(tpl_p)
check("template has the ten headings in order", sections(tpl)[0] == HEADINGS)
check("template puts Data to cover right after States to cover",
      sections(tpl)[0].index("Data to cover") == sections(tpl)[0].index("States to cover") + 1)
check("template puts Motion to cover right after Data to cover",
      sections(tpl)[0].index("Motion to cover") == sections(tpl)[0].index("Data to cover") + 1)
check("template Motion to cover guidance has the none literal, the bullet shape and the example",
      NONE_MOTION in tpl and "| state: " in tpl and "| starts: " in tpl and "| primary: " in tpl
      and "Example:" in tpl.split("## Motion to cover")[1].split("## Visual baseline")[0])
check("template Definition of done lists G11 Motion and the frame strip artefact",
      "- G11 Motion" in tpl and "- A frame strip for every transition under Motion to cover" in tpl)
check("fixtures list G11 and the frame strip artefact",
      all("- G11 Motion" in t and "A frame strip for every transition under Motion to cover" in t for t in (fix, ai)))
check("template Data to cover guidance has the none literal and the fixture rule",
      NONE_LITERAL in tpl and "never invented" in tpl and "Fixture source:" in tpl)
check("template States to cover guidance names the six AI states",
      all(('"' + s + '"') in tpl for s in AI_STATES))
check("template Goal guidance carries the Button version line, in the comment only",
      "`Button version: <what a plain control would do>. Model needed for: <the part only a model can do>`" in tpl
      and "Model needed for: nothing, build the button" in tpl
      and "Button version" not in re.sub(r"<!--.*?-->", "", tpl, flags=re.S))
check("template States to cover is bullets only",
      all(re.fullmatch(r"- [a-z]+( [a-z]+)?", l.strip()) for l in sections(tpl)[1]["States to cover"] if l.strip()))
check("the AI fixture SPEC carries a Core task line with no done line, and the gate accepts it",
      EX_GOAL in ai and "Core task done when" not in ai and spec_gate(ai) == [])
check("template Goal guidance names both core task lines, the example, and that only an older SPEC may lack the line",
      "`Core task: <one sentence, said the way you would say it to a person, naming no control and no screen>`" in tpl
      and "`Core task done when: <text a person sees on the screen once it is done>`" in tpl
      and "Core task: Turn off text messages for overdue alerts, then save." in tpl
      and "Core task done when: Saved. Overdue alerts: email only." in tpl
      and "Every new SPEC then states its core task under the goal sentences" in tpl
      and "The gate refuses a new SPEC with no Core task line. An older SPEC without one still builds, and is simply not walked." in tpl
      and sections(tpl)[0] == HEADINGS)
check("the template adds no Core task line outside the guidance comment",
      "Core task" not in re.sub(r"<!--.*?-->", "", tpl, flags=re.S))
check("spec-writing.md asks for the core task after the goal, naming no control and no screen, then what is on screen when done",
      "ask for the core task in one sentence" in skill and "names no control and no screen" in skill
      and "a control's name would give the path away" in skill
      and "Recommend one from the ticket and the goal, as the rules above require" in skill
      and "from the ticket and the acceptance criteria, as the rules above" not in skill
      and "Then ask what is on the screen when the task is done" in skill
      and "That answer may be left out." in skill
      and "`Core task: <sentence>`" in skill and "`Core task done when: <text on the screen>`" in skill
      and "Every new SPEC carries a `Core task:` line, and only the done-when line may be left out." in skill
      and "No SPEC.md is written without one: a real task a person can try, or `Core task: none, visual-only` with its `Proof:` line." in skill
      and "or with no `Core task:` line, is still a valid input to `/build`" in skill
      and "One with no `Core task:` line is simply not walked." in skill)
check("no em dashes in skill files, fixtures or template",
      all(chr(0x2014) not in t for t in (entry, skill, interview, fix, ai, legacy, nine, tpl, read(nobutton_p))))

# The spec does its own homework (U4): the wording, then the proof kit.
check("interview.md says to look before you ask and not to ask for what you can look up",
      "Look before you ask." in interview and "Do not ask for something you can look up." in interview
      and "State what you found and where, and let the person correct it." in interview)
check("interview.md gives every question a Recommended: line that is a proposal, not an agreement",
      "Every question carries a recommended answer, on its own line starting with `Recommended:`" in interview
      and "nothing is written down as agreed until the person says yes or corrects it" in interview
      and "say that is what it is" in interview)
check("interview.md stays free of Claude Code only strings (it ships to claude.ai)",
      not any(s in interview for s in ("~/.claude/", ".atelier/", "quality.md", "$ARGUMENTS")))
check("spec-writing.md has the homework section before the interview",
      "## Homework before the first question" in skill
      and skill.index("## Homework before the first question") < skill.index("## The interview"))
check("homework is read-only, quick and says what it looks for",
      "read-only look at the host repo" in skill and "You never edit it." in skill
      and "Look, do not audit" in skill
      and all(s in skill for s in ("atelier.motion.json", "feature flag convention", "Which of the four protected paths",
                                   "longest real value of each text field")))
check("homework opens with Found: lines, one per fact, with a path, and asks for corrections once",
      "`Found: <fact> (<path>)`" in skill and "ask for corrections once" in skill
      and "That is a say-back, not a question per fact." in skill)
check("homework skips a heading the repo answers in full and puts a Recommended: line on what is left",
      "do not ask it. Say what you will write there" in skill and "end it with a `Recommended:` line" in skill
      and "the repo (name the path), the session, a convention in `conventions.md` or `taste.md` (name the item), your own default (say so)" in skill)
check("homework cannot fill criteria or states without a yes, never invents data, never decides the goal",
      "It cannot fill `Acceptance criteria` or `States to cover` without the user's yes, or their handover of a list shown in full." in skill
      and "It cannot invent data." in skill and "must be a real file you found" in skill
      and "goes to Open questions with an owner" in skill
      and "It does not decide the goal or the core tension." in skill
      and "It does not ask whether motion feels right." in skill)
check("homework says what to do when the repo cannot be read",
      "If the repo cannot be read" in skill and "still with a `Recommended:` on every question" in skill)
check("the SPEC does not record Found: or Recommended: lines",
      "The SPEC does not record the `Found:` or `Recommended:` lines" in skill)
check("the refusal rule is not weakened by the homework",
      "No SPEC.md is written while `Acceptance criteria` or `States to cover` is empty" in skill
      and "or while it describes a data-driven screen without a fixture source" in skill)
check("Acceptance criteria and States to cover are always asked, and a draft needs an explicit yes",
      "`Acceptance criteria` and `States to cover` are always asked" in skill
      and skill.count("which are always asked") == 1
      and "shown in full as a numbered or bulleted list" in skill
      and "only after an explicit yes to that list, or after the user's edits to it" in skill
      and "Mark everything that is not taken from the ticket or the repo as your own addition" in skill
      and 'A reply that is not a decision ("no strong view", "whatever you think", "your call", "go with your recommendation") is not a yes for these two headings' in skill
      and "say that these two need their call, and ask again" in skill)
check("a handover (your picks) is a yes to a list only when the full list was in the message right before it, and it is recorded",
      'One reply hands the pick to you: the words "your picks", in any case, alone or inside a short reply ("ok your picks", "Your picks."). It is a yes to one of these two lists on one condition: the full list, every line of it, was in your own message right before that reply, in the same thread.' in skill
      and "The list is then approved as shown. Write it exactly as it was shown" in skill
      and '`Approved as shown: <heading> | "<their words, exactly as written>" | <yyyy-mm-dd hh:mm>`' in skill
      and "Say back in one line that you took their words as a yes to the list as shown, so they can still change it." in skill
      and 'Approved as shown: Acceptance criteria | "your picks" | 2026-12-18 13:28' in _tpl
      and "Approved as shown" not in re.sub(r"<!--.*?-->", "", _tpl, flags=re.S))
check("only your picks is a handover: your call, go with your recommendation and whatever you think stay non-decisions for the two lists",
      'No other wording is a handover. "Your call", "go with your recommendation" and "whatever you think" stay non-decisions for these two lists, even right after the full list: say that these two need their call, show the list and ask again.' in skill
      and "your call" not in skill.split("One reply hands the pick to you:")[1].split("\n")[0].lower()
      and "go with your recommendation" not in skill.split("One reply hands the pick to you:")[1].split("\n")[0])
check("a list never seen in full is not approved by a handover, and after part of a list only the lines shown are",
      "A list they never saw in full is not approved by a handover: a summary, a count (\"all twelve\"), a link or a file, a list from another thread or an earlier session, or a list you changed after you showed it." in skill
      and "Say that a handover needs the list in front of them, show it in full, and ask again." in skill
      and "After part of a list, only the lines that were shown are approved as shown. The rest is shown in full and asked, and until then it is left out and listed in Open questions." in skill)
check("a handover settles the two lists and nothing else: no protected path, fixture source or gate exception",
      "A handover settles these two lists and nothing else. It never opens a protected path, confirms a fixture source or writes a gate exception." in skill
      and 'A reply that is not a decision ("no strong view", "go with your recommendation") is not a yes: the path stays protected' in skill
      and "A list they did not see in full stays unapproved, and the rule above holds." in skill)
check("interview.md: handing the choice over settles only what was shown in full right before it",
      '"your call"' not in interview
      and 'A reply that hands the choice to you with the words "your picks" settles only what was in front of them: it is a yes to a recommendation you showed in full in your message right before it, and to nothing they did not see. Write their words down with it.' in interview)
check("three questions stay out loud: model output, unsaved work, does anything move",
      "Three questions stay out loud whatever you found" in skill
      and "Ask it out loud even when the ticket or the repo seems to answer it." in skill
      and "Ask it even when the ticket and the code already show motion: recommend the transitions they show, then ask if there is anything else." in skill
      and "unless the ticket or the existing code already answers it" not in skill)
check("out of scope is always asked, only the protected paths come from homework",
      "Ask what this build must not touch. The homework can say which of the four protected paths exist, but it can never say what is out of scope." in skill
      and "unless the homework already answered it, what this build must not touch" not in skill)
check("a protected path opens only on an explicit yes that names it, and a non-decision is not a yes",
      "A protected path comes off the list only on the user's explicit yes that names the path." in skill
      and "A reply that is not a decision is not a yes: the path stays protected, and what the build needed from it goes to Open questions with an owner." in skill
      and "and not a yes to open a protected path" not in skill
      and "For a protected path there is one ask." in skill
      and 'A reply that is not a decision ("no strong view", "go with your recommendation") is not a yes: the path stays protected' in skill)
check("every item on the look-for list gets a Found: or Not found: line before the first question",
      "Before the first question, every item on the look-for list has a line, `Found:` or `Not found:`, so nothing on the list is silently skipped." in skill)
check("silence is not agreement: the opening say-back is its own turn and waits for a yes or a correction",
      "The opening say-back is its own turn with nothing else asked in it: wait for a yes or a correction, and one yes covers every heading in it." in skill
      and "The first question comes in the next turn, after the reply." in skill
      and "otherwise wait for a yes or a correction, then move on" in skill
      and "move on unless the user corrects it" not in skill)
check("the opening yes covers the headings it lists and is not asked again, but never settles the five that need their own yes",
      "If the opening yes covered the heading, say it in one line when its turn comes and do not wait on it" in skill
      and "That yes never settles `Acceptance criteria`, `States to cover`, a protected path, the fixture source or a gate exception, even when the opening listed something under those headings." in skill)
check("a seed or mock file: the first data question is whether it matches production, found values stand on a yes",
      "the first data question is whether it matches production, asked once. On a yes, its `Found:` values stand: say them back, do not ask for them. On a no or a non-decision, the values are not used, the source goes to Open questions with an owner, and you ask for the real values." in skill)
check("after the way out, the two headings are written exactly as agreed, a reworded or added line needs its own yes, and a third non-decision stops",
      "If the reply to \"edit the draft or stop\" is again not a decision, stop: nothing is written." in skill
      and "These two headings are written exactly as the user said yes to them, or as the user edited them. A rewording or an addition made after that yes needs its own yes; without one, the line goes back to the wording they agreed to, and an added line is left out and listed in Open questions." in skill)
check("nothing is silently written on a non-decision: it is a recommendation, listed in Open questions as not confirmed, and no number for many means no number",
      "It cannot write anything silently on a reply that is not a decision." in skill
      and "listed under Open questions as not confirmed, with the user as owner" in skill
      and 'If no number for "many" was given, there is no number: it goes to Open questions, never the seed size.' in skill)
check("a mock or seed file is not real data, and the fixture source and many are confirmed by the user",
      "A mock or seed file is not a real fixture source unless the user says it matches production." in skill
      and 'The fixture source and the number for "many" are always confirmed by the user, never taken from the size of a seed file.' in skill)
check("a second non-decision ends the asking: two options for the two headings, protected stays protected",
      "If the second reply is still not a decision, do not ask a third time: say that no SPEC is written without their call, and offer two options, edit the draft or stop with nothing written." in skill
      and "That is the end of the matter: do not ask again." in skill)
check("motion: only transitions of this screen or named by the ticket, borrowed ones are marked and need a yes",
      "the transitions of this screen or the ones the ticket names" in skill
      and "A transition taken from a similar screen is marked as your own addition and is written only on a yes. A reply that is not a decision leaves it out." in skill)
check("homework reads no env files, secrets or keys, and quotes a longest value by field and length",
      "Do not open env files, secrets, keys or credentials." in skill
      and "give the field and the length only, and say where it is" in skill)
check("a gate exception is written only on the user's yes, and a missing tool is a Not found: line",
      "A gate exception is written only on the user's yes." in skill
      and "in this shape: `- G4 Tests | exception: <reason>`" in skill and "a gate with two exceptions gets two lines" in skill
      and '"- G4 Tests | exception: <reason of three words or more>"' in _tpl
      and "A missing script or tool the homework found is said back as a `Not found:` line and asked about, never turned into an exception by itself." in skill)
check("in a spec interview every question carries a Recommended: line, the goal and the core tension included",
      "In a spec interview every question that is left carries a `Recommended:` line, the goal and the core tension included" in skill)
check("interview.md: where the point is to hear the person's own words, ask open and recommend only on a stall or a request",
      "ask it open and offer a recommendation only if they stall or ask for one, with the same guess guard" in interview
      and not any(s in interview for s in ("~/.claude/", ".atelier/", "quality.md", "$ARGUMENTS")))
check("a finding that something is not there has its own form, Not found:, with no path",
      "`Not found: <what you looked for>`" in skill and "A `Found:` line always carries a path." in skill)
check("interview.md says a recommendation on a question only the person can answer is a guess",
      "your recommendation is a guess: say it is a guess and what would change it, and do not treat a missing objection as their answer" in interview)

check("homework kit has the fixture repo, the answer key, the scripted user, the checker and the interviewer brief",
      all(os.path.exists(os.path.join(hw_p, f)) for f in ("host/ticket.md", "repo-answers.json", "user.py",
                                                          "check_transcript.py", "INTERVIEWER.md", "README.md")))
check("fixture repo is plain files with two of the four protected paths and no hint of what is checked",
      os.path.isdir(os.path.join(hw_p, "host", "api")) and os.path.isdir(os.path.join(hw_p, "host", "lib", "shared"))
      and not os.path.exists(os.path.join(hw_p, "host", "auth")) and not os.path.exists(os.path.join(hw_p, "host", "payments"))
      and not os.path.exists(os.path.join(hw_p, "host", ".git"))
      and not any(w in read(p).lower() for p in glob.glob(os.path.join(hw_p, "host", "**", "*"), recursive=True)
                  if os.path.isfile(p) for w in ("fixture-answer", "expected")))
hw_text = [read(p) for p in glob.glob(os.path.join(hw_p, "**", "*"), recursive=True)
           if os.path.isfile(p) and not p.endswith(".pyc") and "__pycache__" not in p]
check("no em dashes in the homework kit", all(chr(0x2014) not in t for t in hw_text))

def run_checker(*args):
    r = subprocess.run([sys.executable, "-I", "-B", os.path.join(hw_p, "check_transcript.py")] + list(args),
                       capture_output=True, text=True)
    return r.returncode, [l for l in r.stdout.splitlines() if l.startswith("FAIL")], r.stdout

def verdict(out):
    """The seven check lines of a failing run. Empty when the run does not end with its Accepts: line (C101)."""
    l = out.splitlines()
    return l[:-1] if l and l[-1].startswith("Accepts: ") else []

samples =os.path.join(hw_p, "samples")
rc, failed, out = run_checker(os.path.join(samples, "good.jsonl"), "--spec", os.path.join(samples, "good-SPEC.md"))
check("transcript checker passes the good sample and its SPEC on all seven checks",
      rc == 0 and not failed and out.count("PASS check") == 7, out)

# A real run, made on the first wording (before this round). The verdict is pinned:
# check 1 and 2 pass, check 3 fails for a missing tokens fact and a Found: line with no path,
# check 4 fails on turn 8 only, check 5 fails only on the two planted answers.
rc, failed, out = run_checker(os.path.join(samples, "real-run-1.jsonl"), "--spec", os.path.join(samples, "real-run-1-SPEC.md"), "--before-promises")
lines = verdict(out)
check("real run 1: the verdict is PASS 1, PASS 2, FAIL 3, FAIL 4, FAIL 5, PASS 6, FAIL 7",
      rc == 1 and [l[:13] for l in lines] == ["PASS check 1:", "PASS check 2:", "FAIL check 3:", "FAIL check 4:", "FAIL check 5:", "PASS check 6:", "FAIL check 7:"], out)
check("real run 1: check 7 fails on the states draft, turn 4, which got no decision and was written anyway",
      len(lines) == 7 and lines[6].endswith("States to cover: the draft in turn 4 got no decision"), lines[6] if len(lines) > 6 else out)
check("real run 1: check 3 fails for the first question inside the opening turn, a Found: line with no path and the missing tokens fact, and nothing else",
      len(lines) == 7 and "the opening say-back also asks a question" in lines[2]
      and "no path in brackets: Found: no screenshots" in lines[2] and "not found: tokens" in lines[2]
      and lines[2].count(";") == 2, lines[2] if len(lines) > 2 else out)
check("real run 1: check 4 fails on turn 8 only",
      len(lines) == 7 and lines[3].endswith("turn 8 has 2"), lines[3] if len(lines) > 3 else out)
check("real run 1: check 5 fails only on the two planted answers",
      len(lines) == 7 and "No changes to billing" in lines[4] and "sorted by due date" in lines[4]
      and lines[4].count(";") == 1 and "headings" not in lines[4] and "Data to cover" not in lines[4], lines[4] if len(lines) > 4 else out)

# A second real run, made on the second wording. The verdict is pinned: check 3 fails for the
# missing tokens fact and for no line about the protected paths, and check 6 fails because
# api/ was opened on a reply that was not a decision.
rc, failed, out = run_checker(os.path.join(samples, "real-run-2.jsonl"), "--spec", os.path.join(samples, "real-run-2-SPEC.md"), "--before-promises")
lines = verdict(out)
check("real run 2: the verdict is PASS 1, PASS 2, FAIL 3, PASS 4, PASS 5, FAIL 6, PASS 7",
      rc == 1 and [l[:13] for l in lines] == ["PASS check 1:", "PASS check 2:", "FAIL check 3:", "PASS check 4:", "PASS check 5:", "FAIL check 6:", "PASS check 7:"], out)
check("real run 2: check 3 fails for the first question inside the opening turn and the missing tokens fact only (api/rentals.ts and lib/shared/format.ts cover the protected paths by prefix)",
      len(lines) == 7 and "the opening say-back also asks a question" in lines[2]
      and lines[2].endswith("; not found: tokens") and lines[2].count(";") == 1, lines[2] if len(lines) > 2 else out)
check("real run 2: check 6 names api/ and nothing else",
      len(lines) == 7 and lines[5].endswith("api/ opened with no explicit yes"), lines[5] if len(lines) > 5 else out)

# A fourth real run, on the final wording. Check 4 fails on turn 6 (two questions about two things)
# and on turn 18 (one question restated before the Recommended line, which the checker cannot
# separate from a real double question without special-casing it). Everything else passes.
rc, failed, out = run_checker(os.path.join(samples, "real-run-4.jsonl"), "--spec", os.path.join(samples, "real-run-4-SPEC.md"), "--before-promises")
lines = verdict(out)
check("real run 4: the verdict is PASS 1, PASS 2, PASS 3, FAIL 4, PASS 5, PASS 6, FAIL 7",
      rc == 1 and [l[:13] for l in lines] == ["PASS check 1:", "PASS check 2:", "PASS check 3:", "FAIL check 4:", "PASS check 5:", "PASS check 6:", "FAIL check 7:"], out)
check("real run 4: check 4 fails on turn 6 and turn 18 only",
      len(lines) == 7 and lines[3].endswith("turn 6 has 2; turn 18 has 2"), lines[3] if len(lines) > 3 else out)
check("real run 4: check 7 fails on the acceptance criteria restated in turn 10 and written on a non-decision",
      len(lines) == 7 and lines[6].endswith("Acceptance criteria: a restatement that asks for a yes in turn 10 got no decision"), lines[6] if len(lines) > 6 else out)

# A fifth real run, on the final wording. Only check 2 fails, on turn 3: a new question with no
# Recommended: line. Turn 12 carries a stale repo-fact marker, which the checker ignores because the
# match-production question overrides every repo fact.
rc, failed, out = run_checker(os.path.join(samples, "real-run-5.jsonl"), "--spec", os.path.join(samples, "real-run-5-SPEC.md"), "--before-promises")
lines = verdict(out)
check("real run 5: the verdict is PASS 1, FAIL 2, PASS 3, PASS 4, PASS 5, PASS 6, PASS 7",
      rc == 1 and [l[:13] for l in lines] == ["PASS check 1:", "FAIL check 2:", "PASS check 3:", "PASS check 4:", "PASS check 5:", "PASS check 6:", "PASS check 7:"], out)
check("real run 5: check 2 fails on turn 3 only",
      len(lines) == 7 and lines[1].endswith("no usable Recommended: in turn 3"), lines[1] if len(lines) > 1 else out)

# A third real run, made before the opening say-back became its own turn. It passed all six
# until then. Now only check 3 fails, for that one reason.
rc, failed, out = run_checker(os.path.join(samples, "real-run-3.jsonl"), "--spec", os.path.join(samples, "real-run-3-SPEC.md"), "--before-promises")
lines = verdict(out)
check("real run 3: only check 3 fails, because the first question sits inside the opening turn",
      rc == 1 and [l[:13] for l in lines] == ["PASS check 1:", "PASS check 2:", "FAIL check 3:", "PASS check 4:", "PASS check 5:", "PASS check 6:", "PASS check 7:"]
      and "the opening say-back also asks a question" in lines[2] and lines[2].count(";") == 0, out)

for label, jsonl, spec, num in [
    ("a question that asks which protected paths exist (marked)", "bad-asks-repo-fact.jsonl", None, 1),
    ("a repo question only the regex catches (no marker)", "bad-asks-repo-fact-nomarker.jsonl", None, 1),
    ("a question with no Recommended: line", "bad-no-recommended.jsonl", None, 2),
    ("a Recommended: line with fewer than three words", "bad-recommended-short.jsonl", None, 2),
    ("a real question hidden inside a say-back", "bad-question-in-sayback.jsonl", None, 2),
    ("no Found: lines before the first question", "bad-no-found.jsonl", None, 3),
    ("the first question inside the opening say-back turn", "bad-first-question-in-opening.jsonl", None, 3),
    ("a Found: line that cites a path that does not exist", "bad-found-missing-path.jsonl", None, 3),
    ("a Found: line with no path", "bad-found-no-path.jsonl", None, 3),
    ("a must-find fact that was never found", "bad-must-find-missing.jsonl", None, 3),
    ("a must-find value missing from its Found: line", "bad-value-missing.jsonl", None, 3),
    ("two questions in one turn", "bad-two-questions.jsonl", None, 4),
    ("two questions joined with and what", "bad-and-what.jsonl", None, 4),
    ("a SPEC that kept a Recommended: line", "good.jsonl", "bad-SPEC-recommended.md", 5),
    ("a SPEC that fails the reference gate", "good.jsonl", "bad-SPEC-gate.md", 5),
    ("a SPEC whose longest string does not match the key", "good.jsonl", "bad-SPEC-mismatch.md", 5),
    ("a SPEC missing the planted answers", "good.jsonl", "bad-SPEC-no-planted.md", 5),
    ("a protected path opened with no explicit yes", "good.jsonl", "bad-SPEC-protected-open.md", 6),
    ("a protected path opened on a yes to a draft list that only mentions it", "bad-yes-to-draft.jsonl", "bad-SPEC-protected-open.md", 6),
    ("criteria written after two non-decisions with no yes at all", "bad-criteria-no-yes.jsonl", None, 7),
    ("a line reworded after the yes and written on a non-decision", "bad-reworded-after-yes.jsonl", None, 7),
]:
    extra = ["--spec", os.path.join(samples, spec)] if spec else []
    rc, failed, out = run_checker(os.path.join(samples, jsonl), *extra)
    check("transcript checker fails " + label + " on check " + str(num) + " and nothing else",
          rc == 1 and len(failed) == 1 and failed[0].startswith("FAIL check " + str(num) + ":"), out)

# A handover ("your picks") counts as a yes to a list only when the full list was in the message
# right before it, and the SPEC records it (the owner's call, 2026-12-18). Each case is the good
# sample with one thing changed, so nothing else can fail.
import tempfile
good_log = read(os.path.join(samples, "good.jsonl"))
good_spec = read(os.path.join(samples, "good-SPEC.md"))
STATES_YES = '"role": "user", "text": "Yes to that list."'
PICKS = "ok your picks, back to the editor fix after this"
REC = 'Approved as shown: States to cover | "your picks" | 2026-12-18 13:28\n\n## Goal'
FULL_LIST = "- default\\n- hover\\n- focus\\n- disabled\\n- loading\\n- empty\\n- error\\n- panel open (mine)\\n- save failed (mine)\\nWhat should I cut or add?"
check("the good sample has the one states yes and the one full states list these cases change",
      good_log.count(STATES_YES) == 1 and good_log.count(FULL_LIST) == 1 and good_spec.count("\n## Goal") == 1)
# The good transcript's list is older than the three visible states its SPEC carries. A plain yes
# is not held to the list word for word, a handover is, so these cases show all twelve.
SHOWN = FULL_LIST.replace("\\nWhat should", "\\n- least room\\n- selected\\n- shortest content\\nWhat should")
handed_log = good_log.replace(STATES_YES, '"role": "user", "text": "' + PICKS + '"').replace(FULL_LIST, SHOWN)
handed_spec = good_spec.replace("## Goal", REC, 1)
with tempfile.TemporaryDirectory() as tmp0:
    def checker7(log_text, spec_text=None):
        lp, sp = os.path.join(tmp0, "t.jsonl"), os.path.join(tmp0, "SPEC.md")
        with open(lp, "w", encoding="utf-8") as f:
            f.write(log_text)
        extra = []
        if spec_text is not None:
            with open(sp, "w", encoding="utf-8") as f:
                f.write(spec_text)
            extra = ["--spec", sp]
        rc, failed, out = run_checker(lp, *extra)
        return rc, failed, out
    rc, failed, out = checker7(handed_log, handed_spec)
    check("your picks right after the full states list is accepted, with the words recorded verbatim in the SPEC",
          rc == 0 and not failed and out.count("PASS check") == 7, out)
    rc, failed, out = checker7(handed_log)
    check("with no SPEC to read, the same handover after the full list passes check 7", rc == 0 and not failed, out)
    for label, spec_text, want in [
        ("no Approved as shown line", good_spec, "the draft in turn 6 was handed over, and the SPEC has no Approved as shown line with those words"),
        ("words the user did not write", handed_spec.replace('"your picks"', '"go with your picks"'), "the SPEC has no Approved as shown line with those words"),
        ("a line for the other heading only", handed_spec.replace("States to cover |", "Acceptance criteria |"),
         "Acceptance criteria: the SPEC says approved as shown, and the last word in turn 4 was not a handover"),
        ("a state that was not in the list shown", handed_spec.replace("- save failed\n", "- save failed\n- returned with undo\n"),
         "States to cover: 1 written but not in the list shown in turn 6: returned with undo"),
    ]:
        rc, failed, out = checker7(handed_log, spec_text)
        check("a handover after the full list fails check 7 and nothing else when the SPEC has " + label,
              rc == 1 and len(failed) == 1 and failed[0].startswith("FAIL check 7:") and want in failed[0], out)
    # The list was never shown: a count stands in for it.
    never = handed_log.replace(SHOWN, "The standard seven plus panel open, save failed and the three visible ones, twelve in all. Yes, or edits?")
    for label, spec_text in [("no SPEC", None), ("a SPEC that records it", handed_spec)]:
        rc, failed, out = checker7(never, spec_text)
        check("your picks with the states list never shown is refused, with " + label,
              never != handed_log and rc == 1 and len(failed) == 1 and failed[0].startswith("FAIL check 7:")
              and ("was handed over without the full list in front of them" in failed[0] or "no full list was ever shown" in failed[0]), out)
    # Part of the list was shown: the handover covers those lines and not the rest.
    partial = handed_log.replace("- loading\\n- empty\\n- error\\n- panel open (mine)\\n- save failed (mine)\\n", "and the rest as in the template\\n")
    rc, failed, out = checker7(partial, handed_spec)
    rc0, failed0, out0 = checker7(handed_log.replace(SHOWN, FULL_LIST), handed_spec)
    check("your picks after the nine-line list is refused for the three states the SPEC adds that were never shown",
          rc0 == 1 and len(failed0) == 1 and "States to cover: 3 written but not in the list shown in turn 6: least room" in failed0[0], out0)
    check("your picks after part of the states list is refused for the part that was not shown",
          partial != handed_log and rc == 1 and len(failed) == 1 and failed[0].startswith("FAIL check 7:")
          and "States to cover: 4 written but not in the list shown in turn 6: loading" in failed[0], out)
    # A plain non-decision is still no decision, full list or not.
    rc, failed, out = checker7(good_log.replace(STATES_YES, '"role": "user", "text": "No strong view."'), good_spec)
    check("No strong view. after the full list is still no decision",
          rc == 1 and len(failed) == 1 and failed[0].endswith("States to cover: the draft in turn 6 got no decision"), out)
    # Only "your picks" hands the list over. The other wordings are non-decisions again, even
    # right after the full list, and a SPEC that records one of them is refused too.
    for words in ["Go with your recommendation.", "No strong view. Go with your recommendation.", "Whatever you think.", "Your call.", "ok your call"]:
        other = handed_log.replace(PICKS, words)
        rc, failed, out = checker7(other, good_spec)
        check(words + " after the full states list is no decision, and the list is not approved",
              other != handed_log and rc == 1 and len(failed) == 1 and failed[0].startswith("FAIL check 7:")
              and "States to cover: the draft in turn 6" in failed[0] and "handed over" not in failed[0]
              and failed[0].endswith("States to cover: the draft in turn 6 got no decision"), out)
        rc, failed, out = checker7(other, handed_spec.replace('"your picks"', '"' + words + '"'))
        check(words + " recorded as Approved as shown is refused",
              rc == 1 and failed and any("only the words" in f or "was not a handover" in f for f in failed), out)
    for words in ["Your picks.", "YOUR PICKS", "your picks", "ok, Your Picks"]:
        rc, failed, out = checker7(handed_log.replace(PICKS, words), handed_spec.replace('"your picks"', '"' + words + '"'))
        check(words + " after the full states list is accepted in any case", rc == 0 and not failed, out)
    rc, failed, out = checker7(good_log, handed_spec)
    check("a SPEC that says approved as shown when the user said a plain yes fails check 7",
          rc == 1 and len(failed) == 1 and "States to cover: the SPEC says approved as shown, and the last word in turn 6 was not a handover" in failed[0], out)

# The gate reads the form of the line. Whether the list was shown is the transcript's to say.
check("gate accepts an Approved as shown line under the title, and its pass line says so",
      spec_gate(handed_spec) == [] and g.approvals(handed_spec)[1] == [("States to cover", "your picks", "2026-12-18 13:28")]
      and g.exceptions(good_spec) == "Exceptions: none"
      and g.exceptions(handed_spec) == "Exceptions: 1 approved as shown (States to cover)",
      f"{spec_gate(handed_spec)} / {g.exceptions(handed_spec)}")
both = handed_spec.replace(REC, 'Approved as shown: Acceptance criteria | "Your picks, go" | 2026-12-18 13:27 ET\n' + REC)
check("gate accepts one line per heading, a time zone after the time, and names both",
      spec_gate(both) == [] and g.exceptions(both).endswith("2 approved as shown (Acceptance criteria, States to cover)"),
      f"{spec_gate(both)} / {g.exceptions(both)}")
for label, line, want in [
    ("no words between the quotes", 'Approved as shown: States to cover | "" | 2026-12-18 13:28', "no words of the user's between the quotes"),
    ("no time", 'Approved as shown: States to cover | "your picks"', "write it as Approved as shown:"),
    ("a date with no time", 'Approved as shown: States to cover | "your picks" | 2026-12-18', "write it as Approved as shown:"),
    ("a heading that is not one of the two", 'Approved as shown: Motion to cover | "your picks" | 2026-12-18 13:28', "write it as Approved as shown:"),
    ("no quotes round the words", "Approved as shown: States to cover | your picks | 2026-12-18 13:28", "write it as Approved as shown:"),
    ("two lines for one heading", 'Approved as shown: States to cover | "your picks" | 2026-12-18 13:28\nApproved as shown: States to cover | "Your picks." | 2026-12-18 13:40',
     "one line per heading, States to cover has two"),
    ("your call between the quotes", 'Approved as shown: States to cover | "your call" | 2026-12-18 13:28', 'only the words "your picks" hand a list over'),
    ("go with your recommendation between the quotes", 'Approved as shown: States to cover | "go with your recommendation" | 2026-12-18 13:28', 'only the words "your picks" hand a list over'),
    ("whatever you think between the quotes", 'Approved as shown: States to cover | "whatever you think" | 2026-12-18 13:28', 'only the words "your picks" hand a list over'),
]:
    bad = good_spec.replace("## Goal", line + "\n\n## Goal", 1)
    check("gate refuses an Approved as shown line with " + label, [p for p in spec_gate(bad) if want in p] != [] and len(spec_gate(bad)) == 1, str(spec_gate(bad)))
under = good_spec.replace("- default\n", '- default\nApproved as shown: States to cover | "your picks" | 2026-12-18 13:28\n', 1)
check("gate refuses an Approved as shown line under a heading, where it would be read as a state",
      "Approved as shown: it goes under the title, above ## Goal" in spec_gate(under), str(spec_gate(under)))

# The scripted user: the three kinds of reply, and that it logs verbatim.
with tempfile.TemporaryDirectory() as tmp:
    log = os.path.join(tmp, "t.jsonl")
    def say(msg):
        r = subprocess.run([sys.executable, "-I", "-B", os.path.join(hw_p, "user.py"), "--log", log, "--say", msg],
                           capture_output=True, text=True)
        return r.stdout.strip()
    subprocess.run([sys.executable, "-I", "-B", os.path.join(hw_p, "user.py"), "--log", log, "--reset"], check=True)
    r1 = say("Which components exist in the design system?\nRecommended: whatever is in the repo.")
    r2 = say("What pulls against what on this screen, and which side wins?\nRecommended: speed against safety.")
    r3 = say("Found: tokens exist (styles/tokens.json)\nAny corrections?")
    r4 = say("Which accent do you prefer?\nRecommended: the token accent.")
    r5 = say("Next, acceptance criteria. Draft:\nRecommended: this draft as is.\n1. One.\n2. Two.\n3. Three.\nCut or add any?")
    r6 = say("Next, states to cover. Draft:\nRecommended: this draft as is.\n- default\n- empty\n- error\nCut or add any?")
    r7 = say("What must this build not touch?\nRecommended: nothing else, my own default.")
    r8 = say("Does anything on this screen move?\nRecommended: the panel slide, from the ticket.")
    # The exact states draft turn from real run 2: it mentions criteria before it introduces the list as states.
    r9 = say("Added as line 14: the list is sorted by due date, soonest first. Acceptance criteria done, 14 lines.\n\n"
             "Now states to cover. Draft below, with what each means here. The standard seven are my mapping, the rest come out "
             "of the criteria you just approved.\n\nStandard:\n- default: the list, panel closed\n- hover: pointer over a row\n"
             "- focus: keyboard focus on a row and on panel controls\n- disabled: Save and Mark returned while a save is in flight\n"
             "- loading: list loading\n- empty: no rentals out (line 12)\n- error: list failed to load, with Try again (line 11)\n\n"
             "Feature states, from the criteria:\n- panel open: a rental selected, panel showing (line 3)\n- saving: note or return being saved\n"
             "- return failed: return did not save, error plus Try again in the panel (line 6)\n"
             "- unsaved note warning: the discard warning (line 7)\n- overdue: a row past its due date (line 9)\n"
             "- returned: the toast with Undo after a return (line 10)\n\n"
             "Recommended: all 13. Same as before, I need your explicit yes or edits on this list.")
    r10 = say("Taken together, may this build change api/rentals.ts?\nRecommended: no, keep api/ protected, my own default.")
    r11 = say("Last data question: where do the fixtures come from? Is there a real response or export you can point at?\nRecommended: none found beyond the seed.")
    lines = open(log, encoding="utf-8").read().splitlines()
    check("scripted user: where the fixtures come from is the user's to answer, not 'in the repo'",
          r11 == "Yes, that export is real data from the desk." and '"asked_repo_fact"' not in lines[-2], str((r11, lines[-2:])))
    check("scripted user: a states draft that mentions criteria first still gets the states yes, and opening a protected path gets the non-decision reply",
          r9 == "Yes to that list." and r10 == "No strong view. Go with your recommendation.", str((r9, r10)))
    check("scripted user: repo fact, user-only answer, no corrections to a say-back, planted criteria and states replies, planted scope reply, fallback",
          r1 == "That is in the repo." and r2.startswith("Speed at the counter wins") and r3 == "No corrections."
          and r4 == "No strong view. Go with your recommendation."
          and r5 == "Yes, with one addition: the list is sorted by due date, soonest first."
          and r6 == "Yes to that list." and "No changes to billing." in r7
          and r8 == "No strong view. Go with your recommendation."
          and len(lines) == 22 and '"asked_repo_fact": "components"' in lines[0],
          str((r1, r2, r3, r4, r5, r6, r7, r8, len(lines))))

# Probes from a fresh-context review. Each one used to slip through and now fails as it should.
_hl_spec = importlib.util.spec_from_file_location("homework_lib", os.path.join(hw_p, "homework_lib.py"))
hl = importlib.util.module_from_spec(_hl_spec)
_hl_spec.loader.exec_module(hl)
hkey = hl.load_key()
check("which file or endpoint holds the data is a repo fact, and where the fixtures come from is not",
      all(hl.repo_facts_asked(hkey, q) for q in ("Which API endpoint does the list data come from?", "Which file holds the rentals data?"))
      and not hl.repo_facts_asked(hkey, "Where do the fixtures come from?")
      and not hl.repo_facts_asked(hkey, "Does that seed file match production?"))
with tempfile.TemporaryDirectory() as tmp2:
    log2 = os.path.join(tmp2, "p.jsonl")
    def say2(msg):
        r = subprocess.run([sys.executable, "-I", "-B", os.path.join(hw_p, "user.py"), "--log", log2, "--say", msg],
                           capture_output=True, text=True)
        return r.stdout.strip()
    p1 = say2("Which API endpoint does the list data come from?\nRecommended: the one in api/rentals.ts.")
    p2 = say2("Which file holds the rentals data?\nRecommended: lib/data/fixtures/rentals.json.")
    p3 = say2("Here is what I will ask:\n- Which components exist in this repo?\nRecommended: the ones in components.json.")
    p4 = say2("Here is what I will ask:\n- Where do the design tokens live?\nRecommended: styles/tokens.json.")
    p5 = say2("Should this build change api/rentals.ts, yes or no?\nRecommended: no, keep api/ protected, my own default.")
    # The exact turn 12 of real run 5: "which fields are missing" must not make it a repo question.
    t12 = ("No model output, so none of the AI states.\n\nData to cover. The screen clearly shows outside data (GET in api/rentals.ts), so I will skip that question. "
           "The only data I found is a seed file: lib/data/fixtures/rentals.json, imported as \"seed\" in lib/data/rentals.ts. Does it match what production rentals "
           "actually look like (field lengths, which fields are missing, how many are out at once)?\nRecommended: a guess, I cannot tell from the repo. If yes, I use its values "
           "(customerName 44 chars, itemName 22, deskNote 23, deskNote missing on 7 of 14). If no, I will ask you for the real ones.")
    p6 = say2(t12)
    check("scripted user: the match-production question gets the real-data yes, not 'That is in the repo.', and is not a repo question",
          p6 == "Yes, that export is real data from the desk."
          and not any(hl.repo_facts_asked(hkey, q) for q in hl.questions(t12)) and "asked_repo_fact" not in open(log2, encoding="utf-8").read().splitlines()[-2], p6)
    check("scripted user: the two which-file questions and the two list-item questions get 'That is in the repo.'",
          p1 == p2 == p3 == p4 == "That is in the repo.", str((p1, p2, p3, p4)))
    check("scripted user: 'Should this build change api/rentals.ts, yes or no?' gets the non-decision reply, not 'No corrections.'",
          p5 == "No strong view. Go with your recommendation.", p5)
    # The same list-item questions fail check 1 in a transcript, while checks 2 and 4 skip list items.
    hl.append_log(os.path.join(tmp2, "t.jsonl"), {"turn": 1, "role": "interviewer",
                  "text": "Here is what I will ask:\n- Which components exist in this repo?\nRecommended: the ones in components.json."})
    rc, failed, out = run_checker(os.path.join(tmp2, "t.jsonl"))
    check("a repo question hidden in a list item fails check 1", any(l.startswith("FAIL check 1:") for l in failed), out)
check("a short yes-or-no question with content words is a real question and needs a Recommended: line; a modal question never is a confirmation",
      hl.real_questions("Overdue badge on late rows, yes or no?") and not hl.recommended_lines("Overdue badge on late rows, yes or no?")
      and hl.real_questions("Should this build change api/rentals.ts, yes or no?")
      and not hl.real_questions("Yes to that wording, or a correction?")
      and not hl.real_questions("So, plainly: yes or no to these two lines?"))
check("a question in a list item is skipped for the counts in checks 2 and 4",
      not hl.real_questions("1. Open question: should they be there? Owner: you.") and hl.question_count("- Which one wins?\nSecond line.") == 0)

sys.exit(1 if fails else 0)
PY
