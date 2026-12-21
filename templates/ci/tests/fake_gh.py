"""A stand-in for `gh api` in the require.py tests. Answers from $FAKE_GH/state.json and logs
every call, with its body, to $FAKE_GH/calls.jsonl."""
import json
import os
import sys

d = os.environ["FAKE_GH"]
state = json.load(open(os.path.join(d, "state.json")))
args = sys.argv[2:]  # after "api"
method = "GET"
if "-X" in args:
    method = args[args.index("-X") + 1]
    args = [a for i, a in enumerate(args) if a != "-X" and (i == 0 or args[i - 1] != "-X")]
body = json.loads(sys.stdin.read()) if "--input" in args else None
path = [a for a in args if not a.startswith("-") and a != "-"][0].split("?")[0]
with open(os.path.join(d, "calls.jsonl"), "a") as f:
    f.write(json.dumps({"method": method, "path": path, "body": body}) + "\n")
if method != "GET":
    if state.get("refuse_writes"):
        sys.stderr.write("gh: Not Found (HTTP 404)\n")
        sys.exit(1)
    print(json.dumps(body))
    sys.exit(0)
if path not in state["answers"]:
    sys.stderr.write("gh: Not Found (HTTP 404)\n")
    sys.exit(1)
print(json.dumps(state["answers"][path]))
