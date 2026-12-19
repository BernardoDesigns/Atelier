. "$(dirname "$0")/../warnings-base.sh"
warn_manifest '[]'
log_line '- Kind: invented-token'
# The template's own words inside a comment are not the owner's line, and "allowed" alone says no what for.
printf '\n<!-- one line says so:\nNew components: allowed, a date range picker\n-->\nNew components: allowed, yes\n' >> SPEC.md
