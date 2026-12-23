#!/usr/bin/env python3
"""Does this branch take a prop, a slot or a variant away from a shared component? (U65, C107)

    python3 -I -B contract-check.py                     compare HEAD with where the branch left main
    python3 -I -B contract-check.py --body <PR body>    the same, and accept what the body names
    ... --base <ref>      compare with another commit
    ... --folder <dir>    the shared folder, in place of the host file's Wrappers line
    ... --list            print every shared component and what it takes, and stop

Run from the host repo's root, on committed files. A shared component is one the host's own folder
exports (the `- Wrappers:` line of docs/atelier-host.md, else components/ui or src/components/ui)
that two or more other files import, or that the host file calls approved. In a folder named `ui`
every component is shared. Tests and stories never count. A vendor's package is never looked at.

How it reads a component: it asks the host's own `tsc`, whatever its version, never a regex. Both
commits are unpacked into a temp folder, and a small type file there makes tsc print each exported
component's props, the values of each prop that is a fixed list of words (its variants), and its
parts (Card.Header). A prop that comes in through another type counts too.

A drop needs the owner's yes, on one line of the PR body:
    Contract change: <Component> drops <prop>, <prop>=<value> | "<their words>" | <yyyy-mm-dd hh:mm>
One shared component per PR. Components that lose exactly the same thing, because they share a type,
are one change.

Not seen: a prop whose type got narrower, one that became required, a changed default, a component in
Vue, Svelte or untyped JavaScript, and anything a dependency bump took away. The Critic reads for those.

Exit 0: "contract: ok", or "contract: not checked: <why>". Exit 1: a drop nobody said yes to, with an
"Accepts:" line. Exit 2: bad usage. Writes only to a temp folder.
Tests: bash guardrails/tests/contract-check.sh.
"""

import concurrent.futures
import json
import os
import re
import subprocess
import sys
import tempfile

CODE = (".ts", ".tsx", ".js", ".jsx", ".mts", ".mjs")
NOT_SHIPPED = re.compile(r"\.(test|spec|stories|story)\.|(^|/)(__tests__|__mocks__|tests?|e2e|stories|\.storybook)/")
LINE = re.compile(r'(?:- )?Contract change: (\S+) drops (.+?) \| ["“](.*[^\s].*)["”] \| \d{4}-\d\d-\d\d \d\d:\d\d\s*')
SHAPE = 'Contract change: %s drops %s | "<the owner\'s words>" | <yyyy-mm-dd hh:mm>'
TIMEOUT = int(os.environ.get("ATELIER_CONTRACT_TIMEOUT", "45"))
PROBE = "atelier-contract-probe"

# Each fact is one string: "Button|" (it exists), "Button|size|" (a prop), "Button|size|sm" (a variant).
TYPES = """
type Any<T> = 0 extends 1 & T ? true : false;
type Keys<U> = U extends unknown ? keyof { [K in keyof U as K extends string ? ({} extends Record<K, 1> ? never : K) : never]: 1 } : never;
type Val<U, K> = U extends unknown ? (K extends keyof U ? U[K] : never) : never;
type Words<V> = Any<V> extends true ? never : V extends string | number ? ({} extends Record<V, 1> ? never : V) : never;
type Props<T> = T extends abstract new (p: infer P, ...a: never[]) => unknown ? P : T extends (p: infer P, ...a: never[]) => unknown ? P : never;
type IsComponent<T> = Any<T> extends true ? false : T extends (abstract new (...a: never[]) => unknown) | ((...a: never[]) => unknown) ? true : false;
type Facts<N extends string, P> = `${N}|` | (Any<P> extends true ? `${N}|*untyped*|` : { [K in Keys<P> & string]: `${N}|${K}|` | `${N}|${K}|${Words<Val<P, K>>}` }[Keys<P> & string]);
type Upper<K> = K extends `${infer F}${string}` ? (F extends Lowercase<F> ? never : K) : never;
type One<N extends string, T> = IsComponent<T> extends true ? Facts<N, Props<T>> : never;
type Parts<N extends string, T> = IsComponent<T> extends true ? { [K in Upper<keyof T>]: One<`${N}.${K}`, T[K]> }[Upper<keyof T>] : never;
type File<M> = { [K in (Upper<keyof M> | ("default" & keyof M))]: One<K, M[K]> | Parts<K, M[K]> }[Upper<keyof M> | ("default" & keyof M)];
"""


class NotChecked(Exception):
    pass


def git(*args):
    return subprocess.run(["git", "-c", "core.quotepath=off", *args], capture_output=True, text=True)


def base_commit(ref):
    for b in ([ref] if ref else ["origin/HEAD", "origin/main", "main", "origin/master", "master"]):
        got = git("merge-base", b, "HEAD")
        if got.returncode == 0:
            return got.stdout.strip()
    raise NotChecked("no commit to compare with (no main here)" if not ref else "no commit at " + ref)


def host_file():
    """(folder, the parts it calls approved) from docs/atelier-host.md. No folder: None. A host with no system: ""."""
    try:
        with open("docs/atelier-host.md", encoding="utf-8") as f:
            text = f.read()
    except OSError:
        return None, []
    if re.search(r"^- Kind: none\s*$", text, flags=re.M):
        return "", []
    m = re.search(r"^- Wrappers: (.+?)\s*$", text, flags=re.M)
    folder = m.group(1).strip("`/ ") if m else None
    return (None if folder in (None, "none") else folder), re.findall(r"^- approved: `?([^\s`|]+/[^\s`|]+)", text, flags=re.M)


def unpack(commit, into):
    """The commit's code in <into>, beside a link to the host's own node_modules. Pictures and films stay behind."""
    os.makedirs(into)
    names = [n for n in subprocess.run(["git", "ls-tree", "-r", "-z", "--name-only", commit], capture_output=True, text=True).stdout.split("\0")
             if n.endswith(CODE + (".json",)) and "\n" not in n]
    got = subprocess.run(["git", "cat-file", "--batch"], input="".join("%s:%s\n" % (commit, n) for n in names).encode(), capture_output=True).stdout
    at = 0
    for n in names:
        end = got.index(b"\n", at)
        kind, size = got[at:end].split()[-2:]
        if kind != b"blob":
            raise NotChecked("could not read %s at %s" % (n, commit[:7]))
        path = os.path.join(into, n)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(got[end + 1:end + 1 + int(size)])
        at = end + 2 + int(size)
    link = os.path.join(into, "node_modules")
    if not os.path.lexists(link):
        os.symlink(os.path.abspath("node_modules"), link)


def shipped(tree):
    for at, dirs, files in os.walk(tree):
        dirs[:] = [d for d in dirs if d not in ("node_modules", ".git", ".next", "dist", "build")]
        for f in files:
            rel = os.path.relpath(os.path.join(at, f), tree)
            if f.endswith(CODE) and not f.endswith(".d.ts") and not f.startswith(PROBE) and not NOT_SHIPPED.search(rel):
                yield rel


def read_components(tree, folder):
    """{(file, component): set of "prop" and "prop=value"} for every component the folder exports."""
    files = sorted(f for f in shipped(tree) if f.startswith(folder + "/") and f.endswith((".tsx", ".jsx")))
    if not files:
        return {}
    probe = [TYPES]
    for i, f in enumerate(files):
        # The "x:" makes a new list of words in place, so tsc prints the words and not the name of a type.
        probe.append("import type * as M%d from %s;\nexport const f%d: `x:${File<typeof M%d>}` = %d;"
                     % (i, json.dumps("./" + f), i, i, i))
    with open(os.path.join(tree, PROBE + ".ts"), "w", encoding="utf-8") as f:
        f.write("\n".join(probe))
    config = {"compilerOptions": {"noEmit": True, "incremental": False, "composite": False, "skipLibCheck": True,
                                  "noErrorTruncation": True, "allowImportingTsExtensions": True, "strict": True,
                                  "jsx": "preserve", "emitDeclarationOnly": False},
              "files": [PROBE + ".ts"], "include": ["**/*.d.ts"], "exclude": ["node_modules"]}
    if os.path.isfile(os.path.join(tree, "tsconfig.json")):
        config["extends"] = "./tsconfig.json"
    with open(os.path.join(tree, PROBE + ".json"), "w", encoding="utf-8") as f:
        json.dump(config, f)
    try:
        run = subprocess.run([os.path.abspath("node_modules/.bin/tsc"), "-p", PROBE + ".json", "--pretty", "false"],
                             cwd=tree, capture_output=True, text=True, timeout=TIMEOUT, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        raise NotChecked("tsc took longer than %d seconds" % TIMEOUT)
    found, answered = {}, set()
    for line in run.stdout.splitlines():
        m = re.match(re.escape(PROBE) + r"\.ts\(\d+,\d+\): error (TS\d+): (.*)", line)
        if not m:
            continue
        # Only a list of words, or never for a file with no component. Anything else is not understood.
        got = re.fullmatch(r"""Type '\d+' is not assignable to type '(never|"x:(?:[^"\\]|\\.)*"(?: \| "x:(?:[^"\\]|\\.)*")*)'\.""", m.group(2))
        if not got:
            raise NotChecked("tsc could not read the shared components: " + m.group(1) + " " + m.group(2)[:160])
        at = re.match(r".*\((\d+),", line)
        i = (int(at.group(1)) - TYPES.count("\n") - 2) // 2
        answered.add(i)
        for fact in re.findall(r'"x:((?:[^"\\]|\\.)*)"', got.group(1)):
            name, _, rest = fact.partition("|")
            prop, _, value = rest.partition("|")
            if name.split(".")[0] == "default":
                stem = os.path.splitext(os.path.basename(files[i]))[0]
                name = (os.path.basename(os.path.dirname(files[i])) if stem == "index" else stem) + name[len("default"):]
            has = found.setdefault((files[i], name), set())
            if prop:
                has.add(prop + ("=" + value if value else ""))
    if len(answered) != len(files):
        raise NotChecked("tsc said nothing about %s%s" % (files[min(set(range(len(files))) - answered)],
                                                          ": " + run.stdout.strip()[:160] if not answered else ""))
    return found


IMPORT = re.compile(r"""(?:^|[;\n])\s*(?:import|export)\s+(?:type\s+)?([^;'"()]*?)\s*from\s*['"]([^'"]+)['"]|\bimport\(\s*['"]([^'"]+)['"]\s*\)""")


def importers(tree, components):
    """{(file, component): how many other shipped files import it}. Counts files, not uses."""
    count = {c: set() for c in components}
    for rel in shipped(tree):
        with open(os.path.join(tree, rel), encoding="utf-8", errors="replace") as f:
            text = f.read()
        for names, path, lazy in IMPORT.findall(text):
            path = path or lazy
            first = "/".join(path.split("/")[:2]) if path.startswith("@") else path.split("/")[0]
            if not path.startswith(".") and os.path.isdir(os.path.join("node_modules", first)):
                continue
            words = set(re.findall(r"[A-Za-z_$][\w$]*", re.sub(r"\bas\s+[\w$]+", "", names)))
            last = os.path.splitext(path.rstrip("/").split("/")[-1])[0]
            for c in components:
                stem = os.path.splitext(os.path.basename(c[0]))[0]
                here = last in (stem, os.path.basename(os.path.dirname(c[0])) if stem == "index" else stem)
                name = c[1].split(".")[0]
                if rel != c[0] and (name in words or (here and (lazy or name == stem and not names.startswith("{")))):
                    count[c].add(rel)
    return {c: len(v) for c, v in count.items()}


def words_of(named):
    return {w.strip("`. ") for w in re.split(r",| and ", named)}


def main(argv):
    opt = {"--base": None, "--folder": None, "--body": None}
    show, rest = False, argv[1:]
    while rest:
        if rest[0] == "--list":
            show, rest = True, rest[1:]
        elif rest[0] in opt and len(rest) > 1:
            opt[rest[0]], rest = rest[1], rest[2:]
        else:
            print("usage: contract-check.py [--base <ref>] [--folder <dir>] [--body <file>] [--list]", file=sys.stderr)
            print("Accepts: those options, each with its value, from the host repo's root.", file=sys.stderr)
            return 2
    body = ""
    if opt["--body"]:
        try:
            with open(opt["--body"], encoding="utf-8") as f:
                body = f.read().replace("\r", "")
        except OSError:
            print("contract-check: no PR body at " + opt["--body"], file=sys.stderr)
            print("Accepts: --body with a file that is there.", file=sys.stderr)
            return 2
    try:
        folder, approved = host_file()
        if opt["--folder"] or folder is None:
            folder = opt["--folder"] or next((d for d in ("components/ui", "src/components/ui") if os.path.isdir(d)), "")
        folder = re.sub(r"^\./", "", folder).strip("/")
        if not folder:
            print("contract: ok (this repo names no shared components of its own)")
            return 0
        if "node_modules" in folder.split("/"):
            print("contract: ok (%s is a vendor's package, not this repo's to change)" % folder)
            return 0
        base = base_commit(opt["--base"])
        if not show and not git("diff", "--name-only", base, "HEAD", "--", "*.ts", "*.tsx", "*.js", "*.jsx", "*.mts").stdout.strip():
            print("contract: ok (no code changed)")
            return 0
        if not os.path.exists("node_modules/.bin/tsc"):
            raise NotChecked("the host's TypeScript is not installed here")
        with tempfile.TemporaryDirectory(prefix="atelier-contract-") as tmp:
            trees = [os.path.join(tmp, "before"), os.path.join(tmp, "after")]
            unpack(base, trees[0])
            unpack("HEAD", trees[1])
            with concurrent.futures.ThreadPoolExecutor(2) as pool:
                before, after = pool.map(lambda t: read_components(t, folder), trees)
            used = importers(trees[0], before)
    except NotChecked as why:
        print("contract: not checked: %s. C107 still holds, so read the diff for a prop, slot or variant that went." % why)
        return 0
    every = os.path.basename(folder) == "ui"
    shared = {c for c in before if every or used[c] >= 2 or c[0] in approved}
    if show:
        for c in sorted(before):
            print("%s %s (%s): %s" % ("shared" if c in shared else "one use", c[1], c[0], ", ".join(sorted(before[c])) or "no props"))
        return 0

    drops = {}
    for c in sorted(shared):
        now = after.get(c)
        if now is None:  # moved to another file, same name
            now = next((after[a] for a in sorted(after) if a[1] == c[1]), None)
        if now is None:
            if "." not in c[1] or c[1].split(".")[0] in {a[1] for a in after}:
                drops[c] = ["everything"]
            continue
        if "*untyped*" in now and "*untyped*" not in before[c]:
            drops[c] = ["its types"]
            continue
        gone = before[c] - now - {"*untyped*"}
        gone = sorted(g for g in gone if "=" not in g or g.split("=")[0] in now)
        if gone:
            drops[c] = gone
    if not drops:
        print("contract: ok (%d shared component%s read, nothing dropped)" % (len(shared), "" if len(shared) == 1 else "s"))
        return 0

    said = {}
    for line in body.splitlines():
        m = LINE.fullmatch(line)
        if m and "<" not in m.group(3):
            said.setdefault(m.group(1).strip("`"), set()).update(words_of(m.group(2)))
    problems = []
    for c, gone in drops.items():
        left = [g for g in gone if g not in said.get(c[1], set())]
        if left:
            problems.append("- %s (%s) drops %s, and nobody said yes to it. Once the owner has, the PR body says: %s"
                            % (c[1], c[0], ", ".join(left), SHAPE % (c[1], ", ".join(gone))))
    if len({tuple(g) for g in drops.values()}) > 1:
        problems.append("- %d shared components lose something in this PR (%s). One per PR, so split it."
                        % (len(drops), ", ".join(c[1] for c in drops)))
    if problems:
        print("contract: a shared component lost something:")
        print("\n".join(problems))
        print("Accepts: the prop, slot or variant back in place, or one shared component's change per PR with its "
              "'Contract change:' line in the PR body, quoting the owner's yes.")
        return 1
    print("contract: ok (%s, on the owner's yes)" % "; ".join("%s drops %s" % (c[1], ", ".join(g)) for c, g in drops.items()))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
