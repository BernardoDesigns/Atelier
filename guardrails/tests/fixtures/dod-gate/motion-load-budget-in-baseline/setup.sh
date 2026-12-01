. "$(dirname "$0")/../motion-base.sh"
write_manifest "$(manifest_of "$(entry entrance "$(ok)" "$(ok)" "$(ok)" "$(bad '#cta was first usable at 900ms, budget 600ms')")")"
write_baseline "$(manifest_of "$(entry entrance "$(ok)" "$(ok)" "$(ok)" "$(bad '#cta was first usable at 1200ms, budget 600ms')")")"
