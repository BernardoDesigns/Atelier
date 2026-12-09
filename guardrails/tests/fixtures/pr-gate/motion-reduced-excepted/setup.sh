. "$(dirname "$0")/../../dod-gate/motion-base.sh"
# Motion-lab finding 22: the PR gate reads the same G11 exception the stop hook does.
write_spec_dod "$FOLLOW" "$G11_REDUCED"
R1=$(viol 'div.marker|movement|position+transform' div.marker movement 'position+transform')
write_manifest "$(manifest_of "$(entry follow "$(ok)" "$(fail "$R1")" "$(ok)" "$(nc)")")"
