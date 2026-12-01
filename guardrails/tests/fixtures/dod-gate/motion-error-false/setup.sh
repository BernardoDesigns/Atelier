. "$(dirname "$0")/../motion-base.sh"
e=$(entry card "$(ok)" "$(ok)" "$(ok)" "$(ok)")
e="${e%\}},\"error\":false}"
write_manifest "$(manifest_of "$e")"
