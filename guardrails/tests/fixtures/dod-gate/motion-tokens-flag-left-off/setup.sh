. "$(dirname "$0")/../motion-base.sh"
printf '%s\n' '{"durations":[150],"easings":["ease-out"]}' > atelier.motion.json
t='{"status":"not-checked","reason":"no motion tokens file given (pass --motion-tokens <file>)","details":{}}'
write_manifest "$(manifest_of "$(entry card "$t" "$(ok)" "$(ok)" "$(ok)")")"
