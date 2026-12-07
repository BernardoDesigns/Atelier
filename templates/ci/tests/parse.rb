# Parse one workflow as YAML and print its shape, so the Python tests can check
# the file is real YAML. Ruby ships on ubuntu-latest and macOS; Python's
# stdlib has no YAML parser.
require "yaml"
require "json"
doc = YAML.load_file(ARGV[0])
jobs = doc["jobs"]
puts JSON.generate(
  "jobs" => jobs.keys,
  "matrix" => jobs["check"]["strategy"]["matrix"]["include"],
  "needs" => jobs["checks-ok"]["needs"],
  "runs_on" => jobs.values.map { |j| j["runs-on"] },
  # YAML 1.1 reads the key `on` as true.
  "push" => (doc["on"] || doc[true])["push"]["branches"]
)
