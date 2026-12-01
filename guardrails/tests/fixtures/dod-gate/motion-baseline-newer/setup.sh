. "$(dirname "$0")/../motion-base.sh"
V1=$(viol 'div.card|rise|easing ease-in' div.card rise 'easing ease-in')
write_manifest "$(manifest_of "$(entry card "$(fail "$V1")" "$(ok)" "$(ok)" "$(ok)")")"
write_baseline "$(manifest_of "$(entry card "$(fail "$V1")" "$(ok)" "$(ok)" "$(ok)")")" 2026-12-01T11:00:00.000Z
