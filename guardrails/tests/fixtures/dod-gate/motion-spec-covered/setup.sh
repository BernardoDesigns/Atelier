. "$(dirname "$0")/../motion-base.sh"
write_spec $'<!-- a comment with an - example | state: x | starts: y bullet -->\n- entrance | state: default | starts: page load | primary: the Save button\n- open-menu | state: default | starts: click on the account menu'
write_manifest "$(manifest_of "$(entry entrance "$(ok)" "$(ok)" "$(ok)" "$(ok)")" "$(entry open-menu "$(ok)" "$(ok)" "$(ok)" "$(nc)")")"
