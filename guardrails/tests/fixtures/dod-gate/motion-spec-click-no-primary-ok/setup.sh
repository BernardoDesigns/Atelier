. "$(dirname "$0")/../motion-base.sh"
# A click transition has no primary and a not-checked load budget: that is fine.
write_spec '- open-menu | state: default | starts: click on the account menu'
write_manifest "$(manifest_of "$(entry open-menu "$(ok)" "$(ok)" "$(ok)" "$(nc)")")"
