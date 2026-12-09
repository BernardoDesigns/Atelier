. "$(dirname "$0")/../motion-base.sh"
# The excepted reduced-motion failure (two violations, one line) is listed, and the tokens failure
# beside it, which no exception names, is what blocks.
write_spec_dod "$FOLLOW" "$G11_REDUCED"
R1=$(viol 'div.marker|movement|position+transform' div.marker movement 'position+transform')
R2=$(viol 'div.readout|movement|position' div.readout movement 'position')
T1=$(viol 'div.marker|transition-duration|333ms' div.marker transition-duration '333ms')
write_manifest "$(manifest_of "$(entry follow "$(fail "$T1")" "$(fail "$R1" "$R2")" "$(ok)" "$(nc)")")"
