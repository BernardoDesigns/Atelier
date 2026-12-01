. "$(dirname "$0")/../motion-base.sh"
write_manifest "$(manifest_of "$(entry card '{"status":"fail","reason":"broken, no details"}' "$(ok)" "$(ok)" "$(ok)")")"
