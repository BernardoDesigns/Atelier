. "$(dirname "$0")/../../dod-gate/motion-base.sh"
# Two transitions marked not filmable; the section lists one of them: it blocks and names the other.
write_spec $'- entrance | state: default | starts: page load | primary: the Save button | not filmable: the harness cannot film Storybook targets\n- open-menu | state: default | starts: click on the account menu | not filmable: the harness cannot film Storybook targets'
write_manifest "$(manifest_of)"
printf '%s\n' "Critique: ship." "" "## Not checked" "" "- entrance: not filmable, the harness cannot film Storybook targets" "" \
    "Merge danger: two-way door. A revert restores the old screen." "How to undo: revert the merge commit." > .atelier/pr-body.md
