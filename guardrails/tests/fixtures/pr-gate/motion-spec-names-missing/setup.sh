. "$(dirname "$0")/../../dod-gate/motion-base.sh"
write_spec '- open-menu | state: default | starts: click on the account menu'
write_manifest "$(manifest_of "$(entry other "$(ok)" "$(ok)" "$(ok)" "$(nc)")")"
