. "$(dirname "$0")/../motion-base.sh"
V1=$(viol 'div.card|rise|easing ease-in' div.card rise 'easing ease-in')
V2=$(viol 'p.note|slide|duration 700ms' p.note slide 'duration 700ms')
write_manifest "$(manifest_of "$(entry card "$(fail "$V1" "$V2")" "$(ok)" "$(ok)" "$(ok)")")"
write_baseline "$(manifest_of "$(entry card "$(fail "$V1")" "$(ok)" "$(ok)" "$(ok)")")"
