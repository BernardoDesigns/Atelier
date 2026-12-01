. "$(dirname "$0")/../motion-base.sh"
# No atelier.motion.json at the repo root: a tokens check that is not-checked for want of a file is fine.
t='{"status":"not-checked","reason":"no motion tokens file given (pass --motion-tokens <file>)","details":{}}'
write_manifest "$(manifest_of "$(entry card "$t" "$(ok)" "$(ok)" "$(ok)")")"
