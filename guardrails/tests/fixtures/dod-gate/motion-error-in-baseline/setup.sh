. "$(dirname "$0")/../motion-base.sh"
e=$(entry menu "$(nc)" "$(nc)" "$(nc)" "$(nc)")
e="${e%\}},\"error\":\"transition failed: Timeout 5000ms exceeded waiting for #menu\"}"
write_manifest "$(manifest_of "$e")"
write_baseline "$(manifest_of "$e")"
