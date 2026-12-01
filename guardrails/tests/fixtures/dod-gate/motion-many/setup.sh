. "$(dirname "$0")/../motion-base.sh"
big=$(printf '{"status":"fail","reason":"25 off-token value(s)","details":{"violations":[%s]}}' "$(many_viols 25)")
write_manifest "$(manifest_of "$(entry card "$big" "$(ok)" "$(ok)" "$(ok)")")"
