. "$(dirname "$0")/../warnings-base.sh"
warn_manifest '[]'
# The SPEC names SiteFrame. "Frame" is part of that word and not a piece the SPEC names.
printf '\n## Acceptance criteria\n\n- [ ] Every case page sits in a SiteFrame.\n' >> SPEC.md
log_line '## A1'
log_line '- Name: Frame'
log_line '- Kind: invented-component'
