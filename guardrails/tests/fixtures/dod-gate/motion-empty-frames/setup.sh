. "$(dirname "$0")/../motion-base.sh"
e=$(printf '{"name":"menu","trigger":"steps","windowMs":800,"frameTimes":[],"frames":[],"contactSheet":null,"deterministic":null,"framesNote":"could not write frames: disk full","checks":{"tokens":%s,"reduced-motion":%s,"layout-shift":%s,"load-budget":%s}}' "$(nc)" "$(nc)" "$(nc)" "$(nc)")
write_manifest "$(manifest_of "$e")"
