. "$(dirname "$0")/../motion-base.sh"
big=$(printf '{"status":"fail","reason":"25 off-token value(s)","details":{"violations":[%s]}}' "$(many_viols 25)")
write_manifest "$(manifest_of "$(entry card "$big" "$(ok)" "$(ok)" "$(ok)")")"
# A second slug, past the cap, with a baseline that cannot be read.
V1=$(viol 'div.card|rise|easing ease-in' div.card rise 'easing ease-in')
m=$(manifest_of "$(entry hero "$(fail "$V1")" "$(ok)" "$(ok)" "$(ok)")")
mkdir -p .atelier/renders/other .atelier/motion-baseline/other
printf '%s\n' "${m/\"slug\":\"demo\"/\"slug\":\"other\"}" > .atelier/renders/other/manifest.json
printf 'PNG\n' > .atelier/renders/other/default.light.sm.png
printf '{' > .atelier/motion-baseline/other/manifest.json
