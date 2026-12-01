. "$(dirname "$0")/../motion-base.sh"
# The SPEC says "loading state"; the harness slugs a state to "loading-state" (slugify in render/src/plan.mjs).
write_spec '- spin | state: loading state | starts: click on the retry button'
m=$(manifest_of "$(entry spin "$(ok)" "$(ok)" "$(ok)" "$(nc)")")
write_manifest "${m/\"state\":\"default\"/\"state\":\"loading-state\"}"
