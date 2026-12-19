. "$(dirname "$0")/../warnings-base.sh"
warn_manifest '[]'
# The Builder wrote a lookalike and logged it. The SPEC never said new components were allowed.
log_line '## A1'
log_line '- Choice: a DateRangePicker built from two inputs'
log_line '- Kind: invented-component'
