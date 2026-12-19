. "$(dirname "$0")/../warnings-base.sh"
warn_manifest '[]'
# The same build as new-parts-no-line, and the SPEC allows it: it builds and logs as before.
log_line '## A1'
log_line '- Choice: a DateRangePicker built from two inputs'
log_line '- Kind: invented-component'
log_line '- Kind: invented-token'
printf '\nNew components: allowed, a date range picker\n' >> SPEC.md
