. "$(dirname "$0")/../../dod-gate/motion-base.sh"
# The SPEC has motion and none of it is marked not filmable: the body needs no Not checked section.
write_spec '- open-menu | state: default | starts: click on the account menu'
write_manifest "$(manifest_of "$(entry open-menu "$(ok)" "$(ok)" "$(ok)" "$(ok)")")"
printf '%s\n' "Critique: ship." "" "Merge danger: two-way door. A revert restores the old screen." "How to undo: revert the merge commit." "Lessons: none to offer, nothing new came up" > .atelier/pr-body.md
