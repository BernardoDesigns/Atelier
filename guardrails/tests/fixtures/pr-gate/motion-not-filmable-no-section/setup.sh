. "$(dirname "$0")/../../dod-gate/motion-base.sh"
# The SPEC marks a transition not filmable and the body has no Not checked section: it blocks.
write_spec '- open-menu | state: default | starts: click on the account menu | not filmable: the harness cannot film Storybook targets'
write_manifest "$(manifest_of)"
printf '%s\n' "Critique: ship." "" "- open-menu: not filmable, the harness cannot film Storybook targets" "" \
    "Merge danger: two-way door. A revert restores the old screen." "How to undo: revert the merge commit." > .atelier/pr-body.md
