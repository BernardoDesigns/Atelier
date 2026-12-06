. "$(dirname "$0")/../motion-base.sh"
# Both transitions are marked not filmable and nothing filmed them: no strip, no primary, and a pass.
write_spec $'- entrance | state: default | starts: page load | primary: the Save button | not filmable: the harness cannot film Storybook targets\n- open-menu | state: default | starts: click on the account menu | not filmable: the harness cannot film Storybook targets'
write_manifest "$(manifest_of)"
