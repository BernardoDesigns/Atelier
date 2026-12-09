. "$(dirname "$0")/../motion-base.sh"
# An exception covers only the check its reason names: this one names layout-shift, so the
# reduced-motion failure still blocks. So does one that names no check at all.
write_spec_dod "$FOLLOW" '- G11 Motion | exception: the layout-shift check fails while the drawer opens
- G11 Motion | exception: the marker follows the pointer by design'
R1=$(viol 'div.marker|movement|position+transform' div.marker movement 'position+transform')
write_manifest "$(manifest_of "$(entry follow "$(ok)" "$(fail "$R1")" "$(ok)" "$(nc)")")"
