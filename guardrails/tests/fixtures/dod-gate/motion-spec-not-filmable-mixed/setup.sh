. "$(dirname "$0")/../motion-base.sh"
# One transition marked not filmable, one not: only the unmarked one blocks as unfilmed.
write_spec $'- entrance | state: default | starts: page load | primary: the Save button | not filmable: the harness cannot film Storybook targets\n- open-menu | state: default | starts: click on the account menu'
write_manifest "$(manifest_of)"
