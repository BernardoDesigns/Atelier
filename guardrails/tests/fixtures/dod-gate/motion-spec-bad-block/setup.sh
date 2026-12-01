. "$(dirname "$0")/../motion-base.sh"
write_spec $'- entrance fades in over 300ms\n- open-menu | state: default | starts: click on the menu'
write_manifest "$(manifest_of "$(entry open-menu "$(ok)" "$(ok)" "$(ok)" "$(nc)")")"
