. "$(dirname "$0")/../motion-base.sh"
f='{"status":"fail","reason":"1 off-token value(s)","details":{"violations":[]}}'
write_manifest "$(manifest_of "$(entry card "$f" "$(ok)" "$(ok)" "$(ok)")")"
write_baseline "$(manifest_of "$(entry card "$f" "$(ok)" "$(ok)" "$(ok)")")"
