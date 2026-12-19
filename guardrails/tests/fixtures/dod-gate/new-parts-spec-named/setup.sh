. "$(dirname "$0")/../warnings-base.sh"
warn_manifest '[]'
# New to the kit, and the SPEC asks for it by name (PR 208: SiteFrame and CaseShell). No stop, no allowance line.
printf '\n## Acceptance criteria\n\n- [ ] Every case page sits in a `SiteFrame`, and CaseShell holds its sections.\n' >> SPEC.md
log_line '## A1'
log_line '- Choice: SiteFrame, the page shell the SPEC asks for'
log_line '- Name: SiteFrame'
log_line '- Kind: invented-component'
log_line '## A2'
log_line '- Kind: invented-component'
log_line '- Name: CaseShell'
