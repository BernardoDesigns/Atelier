. "$(dirname "$0")/../motion-base.sh"
write_spec '- entrance | state: default | starts: page load | primary: the Save button'
write_manifest "$(manifest_of "$(entry entrance "$(ok)" "$(ok)" "$(ok)" "$(nc)")")"
