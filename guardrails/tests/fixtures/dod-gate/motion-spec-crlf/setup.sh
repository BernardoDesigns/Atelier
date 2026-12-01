. "$(dirname "$0")/../motion-base.sh"
# A SPEC saved with CRLF line endings. The heading must still be found, or an unfilmed transition passes.
printf '# SPEC: demo\r\n\r\n## Goal\r\n\r\nA demo.\r\n\r\n## Motion to cover\r\n\r\n- entrance | state: default | starts: page load | primary: the Save button\r\n- open-menu | state: default | starts: click on the account menu\r\n\r\n## Visual baseline\r\n\r\nnone, first build\r\n' > SPEC.md
write_manifest "$(manifest_of "$(entry entrance "$(ok)" "$(ok)" "$(ok)" "$(ok)")")"
