#!/bin/bash
# Tests for contract-check.sh (U65, C107): a dropped prop, slot or variant on a shared component
# needs the owner's yes. Runs a REAL TypeScript (guardrails/tests, npm ci), as fast-gate-real.sh does.
# Prints PASS/FAIL lines for run.sh. Works in a mktemp dir, no network.

T="$(cd "$(dirname "$0")" && pwd)"
G="$(cd "$T/.." && pwd)"
ROOT=$(mktemp -d); ROOT=$(cd "$ROOT" && pwd -P)
trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0
ok() { echo "PASS contract-check/$1"; pass=$((pass + 1)); }
no() { echo "FAIL contract-check/$1: $2"; fail=$((fail + 1)); }
[ -x "$T/node_modules/.bin/tsc" ] || { no setup "no TypeScript here. Run: cd guardrails/tests && npm ci"; exit 1; }

# The host: a rental desk with a chip, a button and a card with parts.
H="$ROOT/host"; mkdir -p "$H/components/ui" "$H/app" "$H/node_modules/cva" "$H/node_modules/vendor/ui"
ln -s "$T/node_modules/.bin" "$H/node_modules/.bin"
cat >"$H/node_modules/cva/index.d.ts" <<'TS'
export declare function cva<V extends Record<string, Record<string, string>>>(base: string, o: { variants: V }): (p: { [K in keyof V]?: keyof V[K] | null }) => string;
export type VariantProps<F extends (p: any) => string> = Parameters<F>[0];
TS
echo '{"name":"cva","types":"index.d.ts"}' >"$H/node_modules/cva/package.json"
echo '{"compilerOptions":{"strict":true,"target":"es2022","lib":["es2022"],"types":[],"jsx":"preserve","module":"esnext","moduleResolution":"bundler","skipLibCheck":true,"paths":{"@/*":["./*"]}}}' >"$H/tsconfig.json"
echo node_modules >"$H/.gitignore"
seed() {
    cat >"$H/components/ui/chip.tsx" <<'TS'
export type ChipProps = { label: string; tone?: "calm" | "loud"; onRemove?: () => void };
export function Chip({ label }: ChipProps) { return label; }
TS
    cat >"$H/components/ui/button.tsx" <<'TS'
import { cva, type VariantProps } from "cva";
const look = cva("b", { variants: { size: { sm: "s", lg: "l" }, variant: { plain: "p", danger: "d" } } });
type Native = { disabled?: boolean; title?: string };
export function Button(props: Native & VariantProps<typeof look>) { return look(props); }
TS
    cat >"$H/components/ui/card.tsx" <<'TS'
function Root(p: { children?: unknown }) { return p.children; }
function Header(p: { title: string }) { return p.title; }
function Footer(p: { note?: string }) { return p.note; }
export const Card = Object.assign(Root, { Header, Footer });
export const cardClass = "card";
TS
    echo 'import { Chip } from "@/components/ui/chip"; export const one = Chip;' >"$H/app/one.tsx"
    rm -rf "$H/docs" "$H/parts"
}
g() { git -C "$H" -c user.name=t -c user.email=t@t "$@"; }
seed; g init -q -b main; g add -A; g commit -qm base
BODY="$ROOT/body.md"
# try <name> <exit code> <text the output must hold> [<PR body>]: commits the change on a branch and checks it.
try() {
    local out code
    printf '%s\n' "${4:-}" >"$BODY"
    g checkout -qb try; g add -A; g commit -qm change --allow-empty
    out=$(cd "$H" && "$G/contract-check.sh" --body "$BODY" 2>&1); code=$?
    if [ "$code" -eq "$2" ] && grep -Fq -- "$3" <<<"$out"; then ok "$1"; else no "$1" "exit $code: $out"; fi
    [ -z "$(g status --porcelain)" ] || no "$1 leaves the repo clean" "$(g status --porcelain)"
    g checkout -q main; g branch -qD try
}
sub() { sed -i.bak "$2" "$H/$1" && rm "$H/$1.bak"; }  # <file> <sed script>
YES='| "yes, nobody uses it" | 2026-12-24 09:10'

try "nothing changed is ok" 0 "contract: ok (no code changed)"
sub components/ui/chip.tsx 's/; onRemove?: () => void//'
try "a dropped prop fails" 1 "Chip (components/ui/chip.tsx) drops onRemove, and nobody said yes to it"
sub components/ui/chip.tsx 's/; onRemove?: () => void//'
try "the refusal says what it accepts" 1 "Accepts: "
sub components/ui/chip.tsx 's/; onRemove?: () => void//'
try "the owner's yes passes it" 0 "Chip drops onRemove, on the owner's yes" "Contract change: Chip drops onRemove $YES"
sub components/ui/chip.tsx 's/; onRemove?: () => void//'
try "a yes for another prop doesn't count" 1 "drops onRemove, and nobody" "Contract change: Chip drops tone $YES"
sub components/ui/chip.tsx 's/; onRemove?: () => void//'
try "a line with no words of the owner's doesn't count" 1 "drops onRemove, and nobody" "Contract change: Chip drops onRemove | \"<the owner's words>\" | 2026-12-24 09:10"
sub components/ui/chip.tsx 's/onRemove/onClear/'
try "a rename is a drop" 1 "drops onRemove"
sub components/ui/chip.tsx 's/label: string;/label: string; icon?: string;/'
try "an added prop is ok" 0 "nothing dropped"
sub components/ui/chip.tsx 's/ | "loud"//'
try "a dropped union value fails" 1 "drops tone=loud"
sub components/ui/button.tsx 's/, danger: "d"//'
try "a dropped cva variant fails" 1 "Button (components/ui/button.tsx) drops variant=danger"
sub components/ui/button.tsx 's/size: { sm: "s", lg: "l" }, //'
try "a whole variant is named once" 1 "Button (components/ui/button.tsx) drops size, and"
sub components/ui/button.tsx 's/ title?: string//'
try "a prop that came through another type counts" 1 "drops title"
sub components/ui/card.tsx 's/{ Header, Footer }/{ Header }/'
try "a dropped slot fails" 1 "Card.Footer (components/ui/card.tsx) drops everything"
sub components/ui/card.tsx 's/cardClass/cardLook/'
try "a constant that is no component is not one" 0 "nothing dropped"
g mv components/ui/chip.tsx components/ui/tag.tsx; sub app/one.tsx 's#ui/chip#ui/tag#'
try "a component that only moved is ok" 0 "nothing dropped"
rm "$H/components/ui/chip.tsx"; echo 'export const one = 1;' >"$H/app/one.tsx"
try "a removed component fails" 1 "Chip (components/ui/chip.tsx) drops everything"
sub components/ui/chip.tsx 's/; onRemove?: () => void//'; sub components/ui/button.tsx 's/, danger: "d"//'
try "two components in one PR fail, also with a yes for each" 1 "One per PR, so split it" "Contract change: Chip drops onRemove $YES
Contract change: Button drops variant=danger $YES"
echo 'export const Broken = (p: { a: string' >"$H/components/ui/chip.tsx"
try "code tsc can't parse is never called ok" 0 "contract: not checked: tsc said nothing about"

# A vendor's package: only the host's own wrappers count, and only when two files share them.
mkdir -p "$H/docs" "$H/parts"
printf '## Design system\n- Kind: package\n- Package: @carbon/react@^1\n- Wrappers: parts\n' >"$H/docs/atelier-host.md"
echo 'export function Notice(p: { title: string; rest?: string }) { return p.title; }' >"$H/parts/Notice.tsx"
echo 'export function Lone(p: { a: string; b?: string }) { return p.a; }' >"$H/parts/Lone.tsx"
echo 'import { Notice } from "@/parts/Notice"; import { Lone } from "@/parts/Lone"; export const two = [Notice, Lone];' >"$H/app/two.tsx"
echo 'import { Notice } from "../parts/Notice"; export const three = Notice;' >"$H/app/three.tsx"
echo 'import { Lone } from "../parts/Lone"; export const t = Lone;' >"$H/app/lone.test.tsx"
g add -A; g commit -qm vendor
sub parts/Notice.tsx 's/; rest?: string//'
try "a wrapper two files share is a contract" 1 "Notice (parts/Notice.tsx) drops rest"
sub parts/Lone.tsx 's/; b?: string//'
try "a part one screen uses is not, and a test doesn't count" 0 "nothing dropped"
echo "- approved: parts/Lone.tsx | why: the one lone part" >>"$H/docs/atelier-host.md"; g add -A; g commit -qm approved
sub parts/Lone.tsx 's/; b?: string//'
try "a part the host file approves is a contract" 1 "Lone (parts/Lone.tsx) drops b"
sub components/ui/chip.tsx 's/; onRemove?: () => void//'
try "outside the host's folder is not checked" 0 "nothing dropped"
sub docs/atelier-host.md 's#Wrappers: parts#Wrappers: node_modules/vendor/ui#'; sub parts/Notice.tsx 's/; rest?: string//'
try "a vendor's package is never flagged" 0 "a vendor's package, not this repo's to change"
sub docs/atelier-host.md 's/Kind: package/Kind: none/'; sub parts/Notice.tsx 's/; rest?: string//'
try "a host with no system has nothing to protect" 0 "names no shared components"
sub docs/atelier-host.md 's/Wrappers: parts/Wrappers: .\/parts\//'; sub parts/Notice.tsx 's/; rest?: string//'
try "the folder can be written with ./ and a slash" 1 "drops rest"

rm "$H/node_modules/.bin"; sub parts/Notice.tsx 's/; rest?: string//'
try "no TypeScript says so, and leaves it to the Critic" 0 "contract: not checked: the host's TypeScript is not installed here"
mkdir "$H/node_modules/.bin"; printf '#!/bin/sh\nexit 0\n' >"$H/node_modules/.bin/tsc"; chmod +x "$H/node_modules/.bin/tsc"
sub parts/Notice.tsx 's/; rest?: string//'
try "a tsc that says nothing is never an ok" 0 "contract: not checked: tsc said nothing about"

# The PR gate runs it and puts the drop in its list.
rm -r "$H/node_modules/.bin"; ln -s "$T/node_modules/.bin" "$H/node_modules/.bin"
g checkout -qb gate; sub parts/Notice.tsx 's/; rest?: string//'; g commit -qam change
gate() { # shellcheck source=/dev/null
    (. "$G/dod-check.sh"; PR_BODY_MISSING=""; _dod_contract "$H" "$1"; printf '%s' "$PR_BODY_MISSING"); }
out=$(gate "")
if grep -Fq -- "- contract: Notice (parts/Notice.tsx) drops rest" <<<"$out"; then ok "the PR gate lists the drop"; else no "the PR gate lists the drop" "$out"; fi
out=$(gate "Contract change: Notice drops rest $YES")
if [ -z "$out" ]; then ok "the PR gate takes the owner's yes"; else no "the PR gate takes the owner's yes" "$out"; fi

echo "contract-check: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
