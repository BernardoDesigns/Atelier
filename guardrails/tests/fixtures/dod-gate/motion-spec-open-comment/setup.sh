. "$(dirname "$0")/../motion-base.sh"
# An HTML comment that never closes swallows the Motion to cover heading below it.
printf '# SPEC: demo\n\n## Goal\n\n<!-- a note someone forgot to close\n\nA demo.\n\n## Motion to cover\n\n- open-menu | state: default | starts: click on the account menu\n\n## Visual baseline\n\nnone, first build\n' > SPEC.md
write_manifest "$(manifest_of "$(entry entrance "$(ok)" "$(ok)" "$(ok)" "$(ok)")")"
