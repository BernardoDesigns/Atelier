. "$(dirname "$0")/../motion-base.sh"
V1=$(viol 'div.card|rise|easing ease-in' div.card rise 'easing ease-in')
write_manifest "$(manifest_of "$(entry card "$(fail "$V1")" "$(ok)" "$(ok)" "$(ok)")")"
b=$(manifest_of "$(entry card "$(fail "$V1")" "$(ok)" "$(ok)" "$(ok)")")
write_baseline "${b/\"theme\":\"light\"/\"theme\":\"dark\"}"
