. "$(dirname "$0")/../motion-base.sh"
# A two-word reason is not a reason: it blocks, the same as spec_gate.py.
write_spec '- open-menu | state: default | starts: click on the account menu | not filmable: storybook only'
write_manifest "$(manifest_of)"
