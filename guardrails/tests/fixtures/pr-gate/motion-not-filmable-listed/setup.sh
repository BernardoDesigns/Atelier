. "$(dirname "$0")/../../dod-gate/motion-base.sh"
# The SPEC marks one transition not filmable and the body lists it under Not checked: it passes.
write_spec '- open-menu | state: default | starts: click on the account menu | not filmable: the harness cannot film Storybook targets'
write_manifest "$(manifest_of)"
printf '%s\n' "Critique: ship." "" "## Not checked" "" "- open-menu: not filmable, the harness cannot film Storybook targets" "" \
    "Merge danger: two-way door. A revert restores the old screen." "How to undo: revert the merge commit." "Lessons: none to offer, nothing new came up" > .atelier/pr-body.md
