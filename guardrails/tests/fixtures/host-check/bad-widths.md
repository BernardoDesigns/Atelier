# Atelier host: Ledger

## Design system

- Kind: package
- Package: @mantine/core@^7
- Wrappers: src/ui
- Look up parts: https://mantine.dev/core/button/

## Breakpoints

- sm = 375px | host: xs
- md = 300px | host: sm
- lg = 1280px | host: lg

## Spacing scale

- Unit: px
- Scale: 0, 4, 8, 12, 16, 24, 32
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

## Team constraints

- Release branches are cut on Thursdays.
