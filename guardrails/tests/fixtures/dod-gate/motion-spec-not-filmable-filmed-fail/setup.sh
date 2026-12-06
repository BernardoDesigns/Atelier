. "$(dirname "$0")/../motion-base.sh"
# Marked not filmable, but it was filmed anyway and fails layout-shift: the failure still blocks.
write_spec '- entrance | state: default | starts: page load | primary: the Save button | not filmable: the harness cannot film Storybook targets'
write_manifest "$(manifest_of "$(entry entrance "$(ok)" "$(ok)" "$(bad "CLS 0.31 over 0.1")" "$(ok)")")"
