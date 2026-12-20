# Atelier host: Ledger

## Design system

- Kind: package
- Package: @mantine/core@^7
- Wrappers: src/ui
- Look up parts: https://mantine.dev/core/button/

## Approved and legacy

- approved: src/ui | why: the wrappers every new screen uses
- approved: Button | why: Mantine's, through our wrapper
- approved: @mantine/core components | why: a scoped package name, not a path
- approved: Mantine icon/illustration packages | why: words with a slash, not a path
- legacy: src/old-forms | instead: src/ui

## Tokens

- Use: semantic
- Source: src/theme.ts
- Never: raw hex values

## Breakpoints

- sm = 375px | host: xs
- md = 768px | host: sm
- lg = 1280px | host: lg

## Spacing scale

- Unit: px
- Scale: 0, 4, 8, 12, 16, 24, 32
- Parts prefix: .cds--
- Source: src/theme.ts

## Protected paths

- billing/ | why: money moves here
- src/legacy/** | why: frozen until the rewrite

## Commands

- Lint: `npm run lint`
- Typecheck: npx tsc --noEmit
- Test: npm test
- E2E: none
- Build: npm run build

## Glossary

- Ledger | means: one customer's list of payments
- Settle | means: mark a payment as cleared

## Contradictions

- Card radius | found: 4px in src/ui/Card.tsx, 8px in src/old-forms/Box.tsx | ruling: 8px, the newer cards
- Border grey | found: #E5E5E5 and #E6E6E6 in src/theme.ts | ruling: pending

## Review

- major: a payment total that can be misread
- quiet: src/generated/** | why: written by the API client generator
- Minor cap: 5

## Team constraints

- Release branches are cut on Thursdays.
