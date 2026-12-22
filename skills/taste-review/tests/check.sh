#!/usr/bin/env bash
# skills/taste-review/tests/check.sh
#
# What this proves: the skill's instructions are complete. SKILL.md contains
# every step, option and rule the review needs, the contract files and
# state.json are well formed, and a reference reducer (the same rules the skill
# states in prose) replays a recorded five-answer session over a fixture and
# produces the expected state, summary and file changes.
# What it does not prove: that the model follows the instructions. Watching one
# real run covers that.
#
# Run: bash skills/taste-review/tests/check.sh   (python3 standard library only)

set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)

exec python3 -B -I - "$ROOT" "$HERE" <<'PY'
import importlib.util, json, os, re, sys

root, here = sys.argv[1], sys.argv[2]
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

spec = importlib.util.spec_from_file_location("gen_state", here + "/gen-state.py")
gen = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gen)

# ---------- 1. the contract files ----------
TAGS = {"principle", "spec-convention", "plan"}
def tag_ok(t):
    return (t in TAGS or re.fullmatch(r"log:[A-Z]+\d+", t) is not None
            or re.fullmatch(r"read:[\w.-]+/[\w.-]+@[0-9a-f]{7,40} [\w./-]+", t) is not None
            or re.fullmatch(r"wrap:\d{4}-\d{2}-\d{2}(?: (?:finding \d+|assumption A\d+|kill opt-\d+|kill all))?(?: \(my generalisation\))?", t) is not None)

check("source tag: wrap form with a finding or assumption reference is accepted",
      all(tag_ok(t) for t in ("wrap:2026-11-19", "wrap:2026-11-19 finding 7", "wrap:2026-11-19 assumption A3",
                              "wrap:2026-12-01 kill opt-3", "wrap:2026-12-01 kill all",
                              "wrap:2026-12-01 kill opt-3 (my generalisation)", "wrap:2026-12-01 kill all (my generalisation)",
                              "wrap:2026-12-11 (my generalisation)", "wrap:2026-11-19 finding 7 (my generalisation)", "wrap:2026-11-19 assumption A3 (my generalisation)")))
check("source tag: free text and malformed wrap tags are rejected",
      not any(tag_ok(t) for t in ("log:/wrap 2026-11-19 finding 1", "user-verdict, /wrap 2026-11-19 finding 10",
                                  "wrap:2026-11-19 finding", "wrap:2026-11-19 because the user said so",
                                  "wrap:2026-12-01 kill opt-", "wrap:2026-12-01 kill 3", "wrap:2026-12-01 kill opt-3 because it was ugly", "wrap:2026-12-01 kill everything",
                                  "wrap:2026-12-12 image link render (my generalisation)", "(my generalisation)", "plan (my generalisation)", "wrap:2026-12-01 kill opt-3 (generalised)",
                                  "wrap:19-11-2026", "wrap:", "user", "")))
check("source tag: a read tag names the repo, the commit and the file, and nothing looser passes",
      tag_ok("read:emilkowalski/skills@2f93ed7 skills/mobile-native/SKILL.md")
      and not any(tag_ok(t) for t in ("read:emilkowalski/skills", "read:emilkowalski/skills@main a.md", "read:emilkowalski/skills@2f93ed7",
                                      "read:emilkowalski/skills@2f93ed7 a.md because it is good", "read:a blog post")))

for name, prefix in (("taste.md", "T"), ("conventions.md", "C"), ("failures.md", "F")):
    items = gen.parse_failures(root) if name == "failures.md" else gen.parse_blocks(name, read(root + "/" + name))
    nums = [int(i["id"][1:]) for i in items]
    check(name + " item numbers are unique and increasing", nums == sorted(set(nums)) and len(nums) > 0)
    bad = [i["id"] for i in items
           if not i["fields"].get("Source")
           or not all(tag_ok(t.strip()) for t in i["fields"]["Source"].split(","))]
    check(name + " every item has a valid source tag", not bad, str(bad))
    # retired is only for failures.md: a trap a script now catches
    allowed = ("draft", "checked", "approved", "retired") if name == "failures.md" else ("draft", "checked", "approved")
    bad = [i["id"] for i in items if i["fields"].get("Status") not in allowed]
    check(name + " every item has Status " + ", ".join(allowed[:-1]) + " or " + allowed[-1], not bad, str(bad))
    need = {"taste.md": ["Applied as"], "conventions.md": ["Check"],
            "failures.md": ["Name", "Trap", "Shows up as", "Instead"]}[name]
    live = [i for i in items if i["fields"].get("Status") != "retired"]
    bad = [i["id"] for i in live if any(not i["fields"].get(f) for f in need)]
    check(name + " every item has " + ", ".join(need), not bad, str(bad))
    if name == "failures.md":
        for i in items:
            if i["fields"].get("Status") != "retired":
                continue
            fl = i["fields"]
            paths = re.findall(r"`([^`\s]+/[^`\s]*)`", fl.get("Check", ""))
            check(i["id"] + " retired: keeps Name and Source, drops the prose fields, and its Check names files that exist",
                  bool(fl.get("Name")) and bool(fl.get("Source")) and bool(paths)
                  and not any(f in fl for f in ("Trap", "Shows up as", "Instead", "Verify"))
                  and all(os.path.exists(root + "/" + p) for p in paths),
                  str(sorted(fl)) + " " + str(paths))

# failures.md is an index of pages (U48): every trap sits on exactly one page and has
# exactly one index line, with the same name, page and status.
def ledger_problems(r):
    text = read(r + "/failures.md")
    pages = gen.failure_pages(text)
    idx = gen.failure_index(text)
    out = []
    if not pages:
        return ["failures.md lists no pages"]
    for p in pages:
        if not os.path.exists(r + "/" + p):
            out.append("listed page missing: " + p)
    on_disk = sorted("failures/" + f for f in os.listdir(r + "/failures")) if os.path.isdir(r + "/failures") else []
    out += ["page not listed in failures.md: " + p for p in on_disk if p not in pages]
    if any(gen.HEAD["failures.md"].match(l) for l in text.split("\n")):
        out.append("failures.md holds a ### F block itself; traps go on their page")
    where = {}
    for p in pages:
        if not os.path.exists(r + "/" + p):
            continue
        for it in gen.parse_blocks("failures.md", read(r + "/" + p)):
            where.setdefault(it["id"], []).append((p, it))
    out += [i + " sits on more than one page: " + ", ".join(p for p, _ in v) for i, v in where.items() if len(v) > 1]
    ids = [x[0] for x in idx]
    out += [i + " has more than one index line" for i in sorted(set(ids)) if ids.count(i) > 1]
    if [int(i[1:]) for i in ids] != sorted(int(i[1:]) for i in set(ids)):
        out.append("index lines are not in number order")
    for i in where:
        if i not in ids:
            out.append(i + " is on " + where[i][0][0] + " but missing from the index")
    for i, name, page, status in idx:
        if i not in where:
            out.append(i + " is in the index but sits on no page")
            continue
        p, it = where[i][0]
        if "failures/" + page + ".md" != p:
            out.append(i + " index says " + page + " but it sits on " + p)
        if it["fields"].get("Name") != name:
            out.append(i + " index name differs from its page: " + name)
        if it["fields"].get("Status") != status:
            out.append(i + " index says " + status + " but its page says " + str(it["fields"].get("Status")))
    return out

bad = ledger_problems(root)
check("failures.md: every trap is on exactly one listed page and has one matching index line", not bad, "; ".join(bad[:5]))

import shutil, tempfile as _tf
def ledger_case(label, mutate, expect):
    d = _tf.mkdtemp(prefix="ledger-")
    shutil.copy(root + "/failures.md", d + "/failures.md")
    shutil.copytree(root + "/failures", d + "/failures")
    mutate(d)
    got = ledger_problems(d)
    check("failures.md ledger check catches " + label, any(expect in g for g in got), "; ".join(got[:3]))
    shutil.rmtree(d)

def edit(d, rel, old, new):
    t = read(d + "/" + rel)
    assert old in t, rel + ": " + old
    with open(d + "/" + rel, "w", encoding="utf-8") as f:
        f.write(t.replace(old, new, 1))

ledger_case("a trap missing from the index", lambda d: edit(d, "failures.md", "- F3 Key dismissal during a locked beat | motion | checked\n", ""), "F3 is on failures/motion.md but missing from the index")
ledger_case("an index line with no page item", lambda d: edit(d, "failures.md", "## Index\n\n", "## Index\n\n- F0 Ghost | motion | draft\n"), "F0 is in the index but sits on no page")
ledger_case("a trap on two pages", lambda d: edit(d, "failures/testing.md", "\n### F22", "\n### F3\nName: Key dismissal during a locked beat\nTrap: x\nShows up as: x\nInstead: x\nSource: plan\nStatus: draft\n\n### F22"), "F3 sits on more than one page")
ledger_case("an index line naming the wrong page", lambda d: edit(d, "failures.md", "- F3 Key dismissal during a locked beat | motion |", "- F3 Key dismissal during a locked beat | testing |"), "F3 index says testing")
ledger_case("a status that differs from the page", lambda d: edit(d, "failures.md", "- F3 Key dismissal during a locked beat | motion | checked", "- F3 Key dismissal during a locked beat | motion | approved"), "F3 index says approved")
ledger_case("a page nobody lists", lambda d: open(d + "/failures/stray.md", "w").write("# Failures: Stray\n"), "page not listed in failures.md: failures/stray.md")
ledger_case("a trap written into the index itself", lambda d: edit(d, "failures.md", "## Pages", "### F104\nName: x\n\n## Pages"), "holds a ### F block itself")

# The point of the split (U48): a build reads the index plus the pages its SPEC touches, not the
# whole ledger, and still has every trap it needs in front of it. Seeded case: a motion piece with
# a keyboard-dismissed surface, whose known traps are all motion or focus ones.
SEED_AREAS = ["motion", "focus-and-input"]
SEED_TRAPS = ["F3", "F6", "F8", "F24", "F40", "F93"]
whole = len(read(root + "/failures.md").encode()) + sum(
    len(read(root + "/" + p).encode()) for p in gen.failure_pages(read(root + "/failures.md")))
loaded = ["failures/" + a + ".md" for a in SEED_AREAS]
split = len(read(root + "/failures.md").encode()) + sum(len(read(root + "/" + p).encode()) for p in loaded)
on_loaded = {it["id"] for p in loaded for it in gen.parse_blocks("failures.md", read(root + "/" + p))}
print("     ledger read for the seeded motion + focus build: %d bytes split, %d bytes whole" % (split, whole))
check("seeded build: the index plus its two area pages is under half the whole ledger", split * 2 < whole, "%d of %d" % (split, whole))
check("seeded build: every trap it needs is on a page it loads", set(SEED_TRAPS) <= on_loaded, str(sorted(set(SEED_TRAPS) - on_loaded)))

q = gen.parse_quality(read(root + "/quality.md"))
ids = [i["id"] for i in q]
check("quality.md has G1 to G11 and P1 to P6",
      ids == ["G%d" % n for n in range(1, 12)] + ["P%d" % n for n in range(1, 7)], str(ids))

# ---------- 2. state.json ----------
state = json.loads(read(root + "/taste-review/state.json"))
STATUS = {"pending", "approved", "edited", "rewritten", "checked", "cut", "skipped", "retired"}
check("state.json version is 1", state.get("version") == 1)
check("state.json files list is the four contract files", state.get("files") == gen.FILES)
items = state.get("items", {})
def entry_ok(k, e):
    return (re.fullmatch(r"[a-z]+\.md#[A-Z]\d+", k) is not None
            and set(e) - {"fields"} == {"status", "text", "updated"}
            and e["status"] in STATUS
            and (e["text"] is None or isinstance(e["text"], str))
            and (e["updated"] is None or re.fullmatch(r"\d{4}-\d{2}-\d{2}.*", e["updated"]) is not None)
            and (("fields" not in e) or isinstance(e["fields"], dict)))
bad = [k for k, e in items.items() if not entry_ok(k, e)]
check("state.json entries match the schema", not bad, str(bad[:5]))

# Claude's own check never passes for the owner's yes, and every line of the state agrees with
# the status its file shows (U61).
SAYS = {"approved": "approved", "edited": "approved", "rewritten": "approved", "checked": "checked",
        "retired": "retired", "pending": "draft", "skipped": "draft"}
bad = [i["key"] for i in gen.parse_all(root)
       if i["key"] in items and SAYS.get(items[i["key"]]["status"]) != i["fields"].get("Status")]
check("state.json and the files agree on every item's status", not bad, str(bad[:5]))
# What still waits says what it waits for: a draft with no Verify line is a queue nobody works.
bad = [i["key"] for i in gen.parse_all(root)
       if i["fields"].get("Status") == "draft" and not i["fields"].get("Verify")]
check("every draft says in its Verify line what is still unproven", not bad, str(bad[:5]))
found = [i["key"] for i in gen.parse_all(root)]
extra = [k for k in items if k not in found]
missing = [k for k in found if k not in items]
check("state.json has every ID the generator finds", not missing, str(missing[:5]))
check("state.json extras are cut items only", all(items[k]["status"] == "cut" for k in extra), str(extra[:5]))
retired_found = {i["key"] for i in gen.parse_all(root) if i["fields"].get("Status") == "retired"}
check("state.json marks exactly the retired items retired, and nothing else retired",
      {k for k, e in items.items() if e["status"] == "retired"} == retired_found, str(sorted(retired_found)))
check("a retired item is never pending review",
      all(items[k]["status"] != "pending" for k in retired_found if k in items))
untouched = all(e["status"] in ("pending", "retired") and e["text"] is None and e["updated"] is None for e in items.values())
if untouched:
    check("state.json has exactly the generator's IDs, all pending or retired", sorted(items) == sorted(found))
    check("state.json matches generator output byte for byte",
          read(root + "/taste-review/state.json").rstrip("\n") == json.dumps(gen.initial_state(root), indent=2))
else:
    print("PASS state.json already in use (review started), exact-match checks skipped")

# ---------- 3. reference reducers over the fixture ----------
FIX = here + "/fixture"
ACTION = {"approve": "approved", "edit": "edited", "rewrite": "rewritten", "cut": "cut", "skip": "skipped"}

import datetime, os, subprocess, tempfile
REC = here + "/../record.py"
VER = here + "/../verify-apply.py"

def run(script, *args):
    p = subprocess.run([sys.executable, "-I", "-B", script] + list(args), capture_output=True, text=True)
    return p.returncode, p.stdout.strip(), p.stderr.strip()

def make_wt(state):
    """A temporary worktree holding only taste-review/state.json."""
    d = tempfile.mkdtemp(prefix="taste-review-test-")
    os.makedirs(d + "/taste-review")
    with open(d + "/taste-review/state.json", "w", encoding="utf-8") as f:
        f.write(json.dumps(state, indent=2) + "\n")
    return d

def load_state(d):
    return json.loads(read(d + "/taste-review/state.json"))

def replay(wt, session_text):
    """SKILL.md steps 6 to 8: ask record.py --next, then record the answer through record.py."""
    for line in session_text.splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        head, _, text = line.partition("|")
        key, action = head.split()
        _, first, _ = run(REC, wt, "--next")
        assert first == key, "answer for %s but --next says %s" % (key, first)
        args = [wt, key, ACTION[action]] + (["--text", text.strip()] if text.strip() else [])
        rc, out, err = run(REC, *args)
        assert rc == 0, "record.py failed: " + err
    return load_state(wt)

def set_row(line, text, status):
    cells = [c.strip() for c in line.strip().strip("|").split("|")]
    if text is not None:
        cells[2] = text
    cells[-1] = status
    return "| " + " | ".join(cells) + " |"

def apply_decisions(name, text, state):
    """SKILL.md step 11: flip status, replace wording, remove cuts and keep the numbering gaps."""
    lines = text.split("\n")
    its = gen.parse_quality(text) if name == "quality.md" else gen.parse_blocks(name, text)
    for it in reversed(its):
        e = state["items"].get(it["key"])
        if not e:
            continue
        if e["status"] == "cut":
            del lines[it["start"]:it["end"]]
        elif e["status"] in ("approved", "edited", "rewritten"):
            if name == "quality.md":
                lines[it["start"]] = set_row(lines[it["start"]], e["text"], "approved")
                continue
            done_main = False
            for n in range(it["start"] + 1, it["end"]):
                l = lines[n]
                if l == "Status: draft":
                    lines[n] = "Status: approved"
                    continue
                m = gen.FIELD.match(l)
                if m and m.group(1) in e.get("fields", {}):
                    lines[n] = m.group(1) + ": " + e["fields"][m.group(1)]
                    continue
                is_main = (m and m.group(1) == "Trap") if name == "failures.md" else (not m and l.strip())
                if is_main and not done_main:
                    done_main = True
                    if e["text"] is not None:
                        lines[n] = ("Trap: " + e["text"]) if name == "failures.md" else e["text"]
    return "\n".join(lines)

fixstate = gen.initial_state(FIX)
check("fixture state lists six items, all pending",
      len(fixstate["items"]) == 6 and all(e["status"] == "pending" for e in fixstate["items"].values()),
      str(list(fixstate["items"])))

session = read(FIX + "/session")
answers = [l for l in session.splitlines() if l.strip() and not l.startswith("#")]
check("recorded session has five answers, one of each option",
      len(answers) == 5 and {ACTION[l.partition("|")[0].split()[1]] for l in answers}
      == {"approved", "edited", "rewritten", "cut", "skipped"})

fixwt = make_wt(fixstate)
try:
    done = replay(fixwt, session)
    check("replay through record.py serves items in file order", True)
except AssertionError as ex:
    done = None
    check("replay through record.py serves items in file order", False, str(ex))

if done:
    it = done["items"]
    check("approve is recorded", it["quality.md#G1"]["status"] == "approved")
    check("edit keeps the final wording",
          it["quality.md#P1"]["status"] == "edited"
          and it["quality.md#P1"]["text"] == "Every element earns its place, and cutting is the default.")
    check("cut is recorded", it["taste.md#T1"]["status"] == "cut")
    check("rewrite keeps the final wording",
          it["taste.md#T2"]["status"] == "rewritten"
          and it["taste.md#T2"]["text"] == "Name every state in the words a user would say.")
    check("skip is recorded", it["conventions.md#C1"]["status"] == "skipped")
    today = datetime.date.today().isoformat()
    check("every answer is dated today", all(it[k]["updated"] == today for k in list(it)[:5]))
    _, nxt, _ = run(REC, fixwt, "--next")
    check("--next picks the first pending item", nxt == "failures.md#F1", nxt)
    _, summ, _ = run(REC, fixwt, "--summary")
    print("     summary: " + summ.replace("\n", " | "))
    check("--summary counts are 1, 1, 1, 1, 1 and one pending",
          summ.splitlines()[0] == "approved 1, edited 1, rewritten 1, checked 0, cut 1, skipped 1, pending 1")
    check("--summary lists the IDs under each status",
          "cut: taste.md#T1" in summ and "skipped: conventions.md#C1" in summ and "pending: failures.md#F1" in summ)

    out = {n: apply_decisions(n, read(FIX + "/" + n), done) for n in gen.FILES}
    check("apply: approved gate flips to approved", re.search(r"^\| G1 .*\| approved \|$", out["quality.md"], re.M) is not None)
    check("apply: edited principle gets the final wording and approved",
          re.search(r"^\| P1 \| Restraint \| Every element earns its place, and cutting is the default\. \| approved \|$",
                    out["quality.md"], re.M) is not None)
    check("apply: cut item is removed and its number is not reused",
          "### T1" not in out["taste.md"] and "### T2" in out["taste.md"])
    check("apply: rewritten item has the final wording and approved",
          "Name every state in the words a user would say." in out["taste.md"]
          and "Name states in plain words." not in out["taste.md"]
          and out["taste.md"].count("Status: approved") == 1)
    check("apply: skipped item stays draft", "Status: draft" in out["conventions.md"] and "approved" not in out["conventions.md"])
    check("apply: pending item stays draft", "Status: draft" in out["failures.md"] and "approved" not in out["failures.md"])
    check("apply: other fields are untouched",
          "Check: Does every icon button have an accessible name?" in out["conventions.md"]
          and "Verify: that the label pattern" in out["conventions.md"])

    # verify-apply.py on the applied fixture, and on the unapplied one
    def put_files(d, texts):
        for n, t in texts.items():
            with open(d + "/" + n, "w", encoding="utf-8") as f:
                f.write(t)
    put_files(fixwt, out)
    rc, vout, _ = run(VER, fixwt)
    check("verify-apply accepts the correctly applied fixture", rc == 0 and vout == "OK", vout)
    badwt = make_wt(done)
    put_files(badwt, {n: read(FIX + "/" + n) for n in gen.FILES})
    rc, vout, _ = run(VER, badwt)
    check("verify-apply rejects the unapplied fixture and lists mismatches",
          rc == 1 and "quality.md#G1" in vout and "taste.md#T1" in vout and "taste.md#T2" in vout, vout)
    half = dict(out)
    half["taste.md"] = half["taste.md"].replace("Status: approved", "Status: draft")
    put_files(badwt, half)
    rc, vout, _ = run(VER, badwt)
    check("verify-apply catches a single missed status flip", rc == 1 and vout.strip() == "taste.md#T2: rewritten but Status is draft", vout)
    rc, vout, _ = run(VER, root)
    check("verify-apply passes on the real repo while every item is pending", rc == 0 and vout == "OK", vout)

# record.py: refusals and byte-stable output
wt2 = make_wt(gen.initial_state(FIX))
statepath = wt2 + "/taste-review/state.json"
before = read(statepath)
check("initial state is already in the shared serialisation",
      before == json.dumps(json.loads(before), indent=2) + "\n")
for label, args in [("unknown key", [wt2, "taste.md#T99", "approved"]),
                    ("unknown status", [wt2, "taste.md#T1", "maybe"]),
                    ("missing status", [wt2, "taste.md#T1"]),
                    ("malformed option", [wt2, "taste.md#T1", "approved", "--field", "nofieldvalue"]),
                    ("dangling --text", [wt2, "taste.md#T1", "approved", "--text"])]:
    rc, _, err = run(REC, *args)
    check("record.py refuses " + label + " and changes nothing", rc != 0 and read(statepath) == before, err)
rc, _, _ = run(REC, wt2, "quality.md#G1", "approved")
after = read(statepath)
b, a = before.split("\n"), after.split("\n")
start = b.index('    "quality.md#G1": {')
changed = [i for i in range(len(b)) if i >= len(a) or b[i] != a[i]]
check("recording one answer changes only that entry's lines",
      rc == 0 and len(a) == len(b) and changed and all(start < i < start + 4 for i in changed), str(changed))
rc, out_, _ = run(REC, wt2, "taste.md#T1", "edited", "--text", "New line.", "--field", "Applied as=Do the new thing.")
st2 = load_state(wt2)["items"]["taste.md#T1"]
check("record.py stores --text and --field",
      rc == 0 and st2["text"] == "New line." and st2["fields"] == {"Applied as": "Do the new thing."}, str(st2))
check("record.py prints a one-line tally", out_.count("\n") == 0 and out_.startswith("taste.md#T1 edited | approved 1, edited 1"), out_)
check("record.py output is stable on re-serialisation",
      read(statepath) == json.dumps(json.loads(read(statepath)), indent=2) + "\n")

# gen-state.py --sync: create, add missing, never delete
syncwt = tempfile.mkdtemp(prefix="taste-review-sync-")
put_files = lambda d, texts: [open(d + "/" + n, "w", encoding="utf-8").write(t) for n, t in texts.items()]
put_files(syncwt, {n: read(FIX + "/" + n) for n in gen.FILES})
os.makedirs(syncwt + "/taste-review")
rc, _, _ = run(here + "/gen-state.py", "--sync", syncwt)
s1 = load_state(syncwt)
check("gen-state --sync creates the state with every fixture item", rc == 0 and len(s1["items"]) == 6)
del s1["items"]["taste.md#T2"]
s1["items"]["taste.md#T9"] = {"status": "cut", "text": None, "updated": "2026-01-01"}
with open(syncwt + "/taste-review/state.json", "w", encoding="utf-8") as f:
    f.write(json.dumps(s1, indent=2) + "\n")
rc, _, _ = run(here + "/gen-state.py", "--sync", syncwt)
s2 = load_state(syncwt)["items"]
check("gen-state --sync adds a missing item as pending and keeps cut keys",
      rc == 0 and s2["taste.md#T2"]["status"] == "pending" and "taste.md#T9" in s2 and len(s2) == 7)

# retired items: held as retired, never pending, never served, kept in the numbering
retwt = tempfile.mkdtemp(prefix="taste-review-retired-")
put_files(retwt, {n: read(FIX + "/" + n) for n in gen.FILES})
os.makedirs(retwt + "/taste-review")
rc, _, _ = run(here + "/gen-state.py", "--sync", retwt)
check("retired: a fixture with no retired item has none in the state",
      rc == 0 and all(e["status"] == "pending" for e in load_state(retwt)["items"].values()))
retired_f2 = ("\n### F2\nName: Wide story\nSource: plan\n"
              "Check: `guardrails/dod-check.sh` and its test.\nStatus: retired\n")
put_files(retwt, {"failures.md": read(FIX + "/failures.md") + retired_f2})
b = [i for i in gen.parse_blocks("failures.md", read(retwt + "/failures.md")) if i["id"] == "F2"][0]
check("retired: the parser reads a stub with no Trap (main line is empty, Status is retired)",
      b["main"] == "" and b["fields"]["Status"] == "retired" and "Check" in b["fields"])
check("retired: the generator makes a retired item retired, not pending",
      gen.initial_state(retwt)["items"]["failures.md#F2"]["status"] == "retired"
      and gen.initial_state(retwt)["items"]["failures.md#F1"]["status"] == "pending")
rc, _, _ = run(here + "/gen-state.py", "--sync", retwt)
st = load_state(retwt)["items"]
check("retired: --sync adds a new retired item as retired", rc == 0 and st["failures.md#F2"]["status"] == "retired")
# an item that was pending and is then retired: --sync turns the entry retired and touches nothing else
s3 = load_state(retwt)
s3["items"]["failures.md#F2"] = {"status": "pending", "text": None, "updated": None}
s3["items"]["taste.md#T1"] = {"status": "approved", "text": None, "updated": "2026-01-01"}
with open(retwt + "/taste-review/state.json", "w", encoding="utf-8") as f:
    f.write(json.dumps(s3, indent=2) + "\n")
rc, _, _ = run(here + "/gen-state.py", "--sync", retwt)
st = load_state(retwt)["items"]
check("retired: --sync turns a pending entry retired and keeps every other answer",
      rc == 0 and st["failures.md#F2"]["status"] == "retired" and st["taste.md#T1"]["status"] == "approved")
rc, nxt, _ = run(REC, retwt, "--next")
check("retired: --next never serves a retired item", rc == 0 and nxt != "failures.md#F2", nxt)
for k in list(st):
    if k != "failures.md#F2":
        run(REC, retwt, k, "skipped")
rc, nxt, _ = run(REC, retwt, "--next")
check("retired: with everything else answered, --next is none", nxt == "none", nxt)
_, summ, _ = run(REC, retwt, "--summary")
check("retired: the tally does not count it, and the summary lists it apart",
      "pending 0" in summ.splitlines()[0] and "retired (not review work): failures.md#F2" in summ, summ)
rc, vout, _ = run(VER, retwt)
check("retired: verify-apply accepts a retired state on a retired file", rc == 0 and vout == "OK", vout)
bad_st = load_state(retwt)
bad_st["items"]["failures.md#F2"] = {"status": "pending", "text": None, "updated": None}
with open(retwt + "/taste-review/state.json", "w", encoding="utf-8") as f:
    f.write(json.dumps(bad_st, indent=2) + "\n")
rc, vout, _ = run(VER, retwt)
check("retired: verify-apply rejects a pending state on a retired file",
      rc == 1 and "failures.md#F2: pending in the state but Status is retired" in vout, vout)
rc, _, err = run(REC, retwt, "failures.md#F2", "retired")
check("retired: record.py refuses to record retired as an answer", rc != 0, err)
ans = {"status": "approved", "text": "Kept wording.", "updated": "2026-11-20", "fields": {"Instead": "Do X."}}
s4 = load_state(retwt)
s4["items"]["failures.md#F2"] = dict(ans)
with open(retwt + "/taste-review/state.json", "w", encoding="utf-8") as f:
    f.write(json.dumps(s4, indent=2) + "\n")
rc, _, _ = run(here + "/gen-state.py", "--sync", retwt)
e = load_state(retwt)["items"]["failures.md#F2"]
check("retired: --sync on an approved item changes only its status",
      rc == 0 and e == dict(ans, status="retired"), str(e))
before_ret = read(retwt + "/taste-review/state.json")
rc, _, err = run(REC, retwt, "failures.md#F2", "approved", "--text", "New.")
check("retired: record.py refuses any answer onto a retired item and changes nothing",
      rc == 2 and read(retwt + "/taste-review/state.json") == before_ret, err)

# ---------- 4. SKILL.md text ----------
skill = read(here + "/../SKILL.md")
fm = re.match(r"^---\n(.*?)\n---\n", skill, flags=re.S)
desc = (re.search(r"^description: (.*)$", fm.group(1), re.M) or [None, ""])[1] if fm else ""
check("description limits the trigger to explicit requests",
      "Do not use it on your own initiative" in desc and "/taste-review" in desc
      and "wants to approve" not in desc)
check("SKILL.md has name and description frontmatter",
      bool(fm) and re.search(r"^name: taste-review$", fm.group(1), re.M) is not None
      and re.search(r"^description: \S", fm.group(1), re.M) is not None)
opts = re.search(r"## The five options\n(.*?)\n## ", skill, re.S).group(1)
names = re.findall(r"^\d\. \*\*(.+?)\.?\*\*", opts, re.M)
check("SKILL.md lists exactly the five options", names == ["Approve", "Edit", "Rewrite", "Cut", "Skip for now"], str(names))
steps = skill.split("## Steps", 1)[1]
nums = [int(n) for n in re.findall(r"^(\d+)\. ", steps, re.M)]
check("SKILL.md steps are numbered 1 to N without gaps", nums == list(range(1, len(nums) + 1)), str(nums))
for label, needle in [
    ("fetches origin", "git -C ATELIER fetch origin"),
    ("reuses an existing taste-review worktree", "refs/heads/taste-review"),
    ("checks the remote for the branch", "ls-remote --exit-code --heads origin taste-review"),
    ("resumes from the remote branch on a second machine", "worktree add -b taste-review ATELIER/.claude/worktrees/taste-review origin/taste-review"),
    ("puts the worktree inside the checkout", "`WT` = `ATELIER/.claude/worktrees/taste-review`"),
    ("must be run from inside the checkout", "Run `/taste-review` from a session started in the Atelier checkout"),
    ("stops when not inside the checkout", "If the current directory is not inside `ATELIER`, say so"),
    ("never edits state.json by hand", "Never edit `state.json` by hand"),
    ("records answers with record.py", "record.py WT <key> <status>"),
    ("uses record.py --next", "record.py WT --next"),
    ("uses record.py --summary", "record.py WT --summary"),
    ("syncs state with gen-state.py --sync", "gen-state.py --sync WT"),
    ("verifies the apply step", "verify-apply.py WT"),
    ("does not commit until verify prints OK", "Do not commit until it prints `OK`"),
    ("creates the branch from current main", "origin/main"),
    ("pulls the remote branch", "pull --ff-only origin taste-review"),
    ("writes state after every answer", "After EVERY answer"),
    ("commits state.json by file name", "git -C WT add taste-review/state.json"),
    ("pushes after every answer", "push -u origin taste-review"),
    ("never edits the live checkout", "Never edit, stage or commit anything in its working tree"),
    ("works only under the worktree", "happens under `WT`"),
    ("opens one pull request", "ONE pull request"),
    ("uses gh pr create against main", "gh pr create --base main --head taste-review"),
    ("never merges", "Never merge it"),
    ("leaves numbering gaps on Cut", "Leave the numbering gap"),
    ("does not renumber", "Do not renumber"),
    ("Skip leaves drafts", "Skip and pending: leave the item as it is, `draft`"),
    ("summary before apply", "Do not touch any contract file before the summary is confirmed"),
    ("serves Verify lines", "Verify before approving"),
    ("serves Check lines for conventions", "`Check:`"),
    ("covers G and P IDs", "G1 to G11"),
    ("state key format", "`<file>#<id>`"),
    ("schema documented", "\"status\": \"pending | approved | edited | rewritten | checked | cut | skipped\""),
    ("generator referenced", "gen-state.py"),
]:
    check("SKILL.md " + label, needle in skill, needle)
check("SKILL.md has no old outside-the-repo worktree path", "atelier-worktrees" not in skill)
check("SKILL.md runs python as -I -B everywhere",
      all("python3 -I -B" in l for l in skill.splitlines() if "python3 " in l))
check("SKILL.md never stages everything", "git add -A" not in skill and "git add ." not in skill)
check("SKILL.md never uses rm", re.search(r"\brm\b", skill) is None)
check("no em dashes in SKILL.md", chr(0x2014) not in skill)

sys.exit(1 if fails else 0)
PY
