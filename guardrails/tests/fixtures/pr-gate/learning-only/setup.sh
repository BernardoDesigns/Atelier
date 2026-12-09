. "$(dirname "$0")/../learning-base.sh"
# The PR's branch changes a contract file and the review state, nothing else: it is not the build,
# so the SPEC's done-when is not asked for. It names its source build and passes.
branch learn/demo conventions.md taste-review/state.json
lbody "Source build: demo, branch build/demo"
