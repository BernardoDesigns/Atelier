. "$(dirname "$0")/../learning-base.sh"
# A learning PR that files a trap on its ledger page (U48): the index, the page and the review
# state, nothing else. A page under failures/ is a contract file, so this is still a learning PR.
STATE_JSON='{"version":1,"files":[],"items":{"failures.md#F1":{"status":"pending","text":null,"updated":null}}}'
branch learn/demo failures.md failures/testing.md taste-review/state.json
lbody "Source build: demo, branch build/demo"
