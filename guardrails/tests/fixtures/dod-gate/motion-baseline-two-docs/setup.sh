. "$(dirname "$0")/../motion-base.sh"
V1=$(viol 'div.card|rise|easing ease-in' div.card rise 'easing ease-in')
write_manifest "$(manifest_of "$(entry card "$(fail "$V1")" "$(ok)" "$(ok)" "$(ok)")")"
b=$(manifest_of "$(entry card "$(fail "$V1")" "$(ok)" "$(ok)" "$(ok)")")
mkdir -p .atelier/motion-baseline/demo
printf '%s\n%s\n' "${b/$RENDER_AT/$BASE_AT}" "${b/$RENDER_AT/$BASE_AT}" > .atelier/motion-baseline/demo/manifest.json
