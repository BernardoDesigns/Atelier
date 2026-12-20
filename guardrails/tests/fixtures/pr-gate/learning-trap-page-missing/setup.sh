. "$(dirname "$0")/../learning-base.sh"
# The trap on the page never entered the review state. The gate reads the pages the index lists,
# not just failures.md, so it names the item.
STATE_JSON='{"version":1,"files":[],"items":{}}'
branch learn/demo failures.md failures/testing.md taste-review/state.json
lbody "Source build: demo, branch build/demo"
