. "$(dirname "$0")/../motion-base.sh"
# The heading is nearly right (other capitals). It must not read as "no such heading": the bullets
# under it name a transition nobody filmed.
printf '# SPEC: demo\n\n## Goal\n\nA demo.\n\n## Motion To Cover\n\n- open-menu | state: default | starts: click on the account menu\n\n## Visual baseline\n\nnone, first build\n' > SPEC.md
write_manifest "$(manifest_of "$(entry entrance "$(ok)" "$(ok)" "$(ok)" "$(ok)")")"
