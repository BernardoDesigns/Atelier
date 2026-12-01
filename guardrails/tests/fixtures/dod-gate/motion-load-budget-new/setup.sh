. "$(dirname "$0")/../motion-base.sh"
write_manifest "$(manifest_of "$(entry entrance "$(ok)" "$(ok)" "$(ok)" "$(bad '#cta was first usable at 900ms, budget 600ms')")")"
