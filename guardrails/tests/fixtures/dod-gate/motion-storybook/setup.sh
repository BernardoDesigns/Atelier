. "$(dirname "$0")/../motion-base.sh"
sb='{"status":"not-checked","reason":"motion mode does not support Storybook targets yet","details":{}}'
e=$(printf '{"name":"menu","trigger":"steps","windowMs":800,"frameTimes":[],"frames":[],"contactSheet":null,"deterministic":null,"checks":{"tokens":%s,"reduced-motion":%s,"layout-shift":%s,"load-budget":%s}}' "$sb" "$sb" "$sb" "$sb")
write_manifest "$(manifest_of "$e")"
