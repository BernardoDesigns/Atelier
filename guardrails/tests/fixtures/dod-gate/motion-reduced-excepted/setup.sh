. "$(dirname "$0")/../motion-base.sh"
# Motion-lab finding 22: the SPEC's G11 line accepts the reduced-motion failure, so it blocks nothing.
write_spec_dod "$FOLLOW" "- G4 Tests
$G11_REDUCED"
R1=$(viol 'div.marker|movement|position+transform' div.marker movement 'position+transform')
write_manifest "$(manifest_of "$(entry follow "$(ok)" "$(fail "$R1")" "$(ok)" "$(nc)")")"
