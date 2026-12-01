. "$(dirname "$0")/../motion-base.sh"
e=$(entry card "$(nc)" "$(nc)" "$(nc)" "$(nc)")
e=${e/\"deterministic\":true/\"deterministic\":false}
write_manifest "$(manifest_of "$e")"
