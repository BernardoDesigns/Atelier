. "$(dirname "$0")/../motion-base.sh"
R1=$(viol 'div.hero|transform|600ms' div.hero transform '600ms')
write_manifest "$(manifest_of "$(entry hero "$(ok)" "$(fail "$R1")" "$(ok)" "$(ok)")")"
write_baseline "$(manifest_of "$(entry hero "$(ok)" "$(fail "$R1")" "$(ok)" "$(ok)")")"
