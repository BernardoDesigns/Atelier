#!/usr/bin/env bash
# Checks for dev-aliases.sh: cc tears the stack down however claude ends, and
# devup recognises its own leftovers. Exits 0 only when every check passes.
#
# Hermetic on purpose. It never starts a real cloudflared, claude or npm and
# never touches the usual dev ports. Stubs sit first on PATH, the only real
# listener is the script's own loopback static server (or a tiny foreign one
# started here) on a free high port, and every process the test starts is
# killed by the PID it recorded. Temp directories are left in place.
set -u

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
script="${DEV_ALIASES_UNDER_TEST:-$repo/dev-aliases.sh}"
driver="$here/pty_drive.py"

failures=0
fail() { echo "FAIL $*"; failures=$((failures + 1)); }
ok() { echo "ok   $*"; }
check() { # description, then a command
  local what=$1
  shift
  if "$@"; then ok "$what"; else fail "$what"; fi
}

work="$(mktemp -d "${TMPDIR:-/tmp}/devalias-test.XXXXXX")"
work="$(cd "$work" && pwd -P)"
stubs="$work/bin"
mkdir -p "$stubs" "$work/zdot" "$work/site" "$work/site2" "$work/foreign" "$work/npmsite"
echo "temp dir: $work (left in place)"

# --- a free high port, never one of the usual dev ports ---
port="$(python3 -I - <<'PY'
import socket
while True:
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    if p in (3000, 5173, 6006, 8000) or p < 20000:
        continue
    try:
        t = socket.socket(socket.AF_INET6)
        t.bind(("::1", p))
        t.close()
    except OSError:
        pass
    print(p)
    break
PY
)"
echo "test port: $port"
state_files=("/tmp/devstack-$port.pids" "/tmp/devstack-$port.state" "/tmp/tunnel-url-$port" "/tmp/cftunnel-$port.log" "/tmp/devserver-$port.log" "/tmp/devstack-$port.watch")

# --- stubs ---
cat > "$stubs/cloudflared" <<'EOF'
#!/bin/sh
# fake quick tunnel: prints a URL, then sits there until killed
echo $$ >> "$STUB_DIR/cf.pids"
echo "$*" >> "$STUB_DIR/cf.args"
# STUB_CF_FAIL=N: the first N starts fail the way trycloudflare.com sometimes does
if [ -n "${STUB_CF_FAIL:-}" ]; then
  n=$(cat "$STUB_DIR/cf.tries" 2>/dev/null || echo 0)
  n=$((n + 1))
  echo "$n" > "$STUB_DIR/cf.tries"
  if [ "$n" -le "$STUB_CF_FAIL" ]; then
    echo "2026-01-01T00:00:00Z ERR failed to parse quick Tunnel ID: invalid UUID length: 0"
    exit 1
  fi
fi
# STUB_CF_HANG=1: never prints a URL and never quits, like an offline machine
if [ -n "${STUB_CF_HANG:-}" ]; then
  trap 'exit 0' TERM INT
  while :; do sleep 1; done
fi
echo "INF  https://stub-$$-tunnel.trycloudflare.com"
trap 'exit 0' TERM INT
while :; do sleep 1; done
EOF
cat > "$stubs/claude" <<'EOF'
#!/usr/bin/env python3
import os, signal, sys, time
d = os.environ["STUB_DIR"]
mode = os.environ.get("CLAUDE_MODE", "wait")
open(d + "/claude.pid", "w").write(str(os.getpid()))
try:
    fg = os.getpgrp() == os.tcgetpgrp(0)
except OSError:
    fg = False
open(d + "/claude.tty", "w").write("tty=%s fg=%s" % (os.isatty(0), fg))
open(d + "/claude.up", "w").close()
if mode == "normal":
    time.sleep(1)
    sys.exit(3)
if mode == "int130":
    signal.signal(signal.SIGINT, lambda *a: sys.exit(130))
elif mode == "intdie":
    signal.signal(signal.SIGINT, signal.SIG_DFL)
ppid = os.getppid()
while True:
    time.sleep(0.2)
    if os.getppid() != ppid:  # the terminal is gone, like the real thing
        sys.exit(1)
EOF
# fake `npm run dev`: like the real thing the server is a grandchild of the
# npm process (npm -> server), so killing npm alone leaves it listening.
# STUB_NPM_MODE=multi makes two processes hold the listening socket.
cat > "$work/srv.py" <<'EOF'
import http.server, os, sys
port, mode = int(sys.argv[1]), sys.argv[2]
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.end_headers()
    def log_message(self, *a):
        pass
import signal, socket, threading
# a real Node server resets SIGHUP to default at startup, so an ignored SIGHUP
# inherited from nohup must not be what keeps this stub alive
if os.environ.get("STUB_SRV_HUP") == "default":
    signal.signal(signal.SIGHUP, signal.SIG_DFL)
class V6(http.server.ThreadingHTTPServer):
    address_family = socket.AF_INET6
s = http.server.ThreadingHTTPServer(("127.0.0.1", port), H)
with open(os.environ["STUB_DIR"] + "/srv.pids", "a") as f:
    f.write("%d\n" % os.getpid())
    f.flush()
    if mode == "multi" and os.fork() == 0:
        f.write("%d\n" % os.getpid())
        f.flush()
        # a third process that holds only the IPv6 loopback line
        if os.fork() == 0:
            f.write("%d\n" % os.getpid())
            f.flush()
            s.socket.close()
            s = V6(("::1", port), H)
s.serve_forever()
EOF
cat > "$stubs/npm" <<'EOF'
#!/bin/sh
echo $$ >> "$STUB_DIR/npm.pids"
python3 -I "$STUB_SRV" "$DEV_PORT" "${STUB_NPM_MODE:-single}" &
wait
EOF
printf '{"scripts":{"dev":"vite"}}\n' > "$work/npmsite/package.json"
printf '#!/bin/sh\necho "$*" >> "$STUB_DIR/opened"\n' > "$stubs/open"
printf '#!/bin/sh\necho "$*" >> "$STUB_DIR/notified"\n' > "$stubs/osascript"
printf '#!/bin/sh\ncat > /dev/null\n' > "$stubs/pbcopy"
# the Mac's own lookup: every use is logged, since asking too early is the bug
printf '#!/bin/sh\necho "$*" >> "$STUB_DIR/lookups"\n[ -e "$STUB_DIR/dns.live" ]\n' > "$stubs/nslookup"
# fake name servers: ns1 knows the tunnel once dns.half exists, both once dns.live
# does. dns.blocked: neither can be reached, like a network that blocks them.
cat > "$stubs/dig" <<'EOF'
#!/bin/sh
echo "$*" >> "$STUB_DIR/digs"
case "$*" in
  *" NS "*) printf 'ns1.stub.\nns2.stub.\n'; exit 0 ;;
esac
[ -e "$STUB_DIR/dns.blocked" ] && { echo ";; connection timed out"; exit 9; }
[ -e "$STUB_DIR/dns.live" ] && { echo 192.0.2.1; exit 0; }
case "$*" in *@ns1.stub.*) [ -e "$STUB_DIR/dns.half" ] && echo 192.0.2.1 ;; esac
exit 0
EOF
# localhost goes to the real curl; the tunnel answers 530 until edge.live exists
cat > "$stubs/curl" <<'EOF'
#!/bin/sh
case "$*" in
  *trycloudflare.com*)
    echo "$*" >> "$STUB_DIR/edge.asks"
    if [ -e "$STUB_DIR/edge.live" ]; then printf 200; else printf 530; fi
    exit 0 ;;
esac
exec /usr/bin/curl "$@"
EOF
chmod +x "$stubs"/*

# --- zsh side: a quiet prompt, plus a counter around devdown and a snapshot helper ---
printf "PROMPT='READY> '\nunset RPROMPT\nPS2=''\n" > "$work/zdot/.zshrc"
cat > "$work/setup.zsh" <<EOF
source "$script"
functions[_orig_devdown]=\$functions[devdown]
devdown() { echo x >> "\$COUNT"; _orig_devdown "\$@"; }
_snap() { trap > "\$1.traps" 2>&1; setopt > "\$1.setopt" 2>&1; }
EOF

# --- bookkeeping so cleanup only ever kills what this test started ---
cleanup() {
  local f p
  for f in "$work"/*/cf.pids "$work"/*/claude.pid "$work"/*/npm.pids "$work"/*/srv.pids "$work"/*/client.pid "$work"/foreign.pid; do
    [ -f "$f" ] || continue
    for p in $(cat "$f"); do
      if ps -p "$p" -o command= 2>/dev/null | grep -q "$work"; then kill -9 "$p" 2>/dev/null; fi
    done
  done
  [ -f "$work/foreign.pid" ] && kill -9 "$(cat "$work/foreign.pid")" 2>/dev/null
  # the test port is ours alone: anything on it is a server this test started
  local l
  for l in $(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null); do kill -9 "$l" 2>/dev/null; done
  rm -f "${state_files[@]}"
}
trap cleanup EXIT

alive() { kill -0 "$1" 2>/dev/null; }
wait_dead() { # pid, up to ~6s
  local i=0
  while alive "$1" && [ "$i" -lt 30 ]; do sleep 0.2; i=$((i + 1)); done
  ! alive "$1"
}
wait_port_free() {
  local i=0
  while [ -n "$(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null)" ] && [ "$i" -lt 30 ]; do sleep 0.2; i=$((i + 1)); done
  [ -z "$(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null)" ]
}
reset_state() { rm -f "${state_files[@]}"; }

# nothing of ours may be left: no listener, no tunnel, no claude, no state files
assert_clean() { # case dir
  local name=$1 dir=$2 p allgone=1
  check "$name: nothing listens on the test port" wait_port_free
  for p in $(cat "$dir/cf.pids" 2>/dev/null); do wait_dead "$p" || allgone=0; done
  check "$name: stub tunnel process is gone" test "$allgone" = 1
  p="$(cat "$dir/claude.pid" 2>/dev/null)"
  [ -z "$p" ] || check "$name: stub claude is gone" wait_dead "$p"
  check "$name: pidfile is gone" test ! -e "/tmp/devstack-$port.pids"
  check "$name: tunnel URL file is gone" test ! -e "/tmp/tunnel-url-$port"
  check "$name: state file is gone" test ! -e "/tmp/devstack-$port.state"
  check "$name: watcher token is gone" test ! -e "/tmp/devstack-$port.watch"
}

stub_env() { # exports shared by the pty cases
  export STUB_DIR="$1" CLAUDE_MODE="$2" DEV_PORT="$port" DEV_OPEN="${CASE_OPEN:-none}"
  export ZDOTDIR="$work/zdot" COUNT="$1/count" PATH="$stubs:$PATH" STUB_SRV="$work/srv.py"
  export DEV_CF_FAILLOG="$1/cf-failures.log" # never the real ~/Library/Logs one
}

# case NAME CLAUDE_MODE ACTION : runs cc in a real zsh on a pty, then checks.
run_case() {
  local name=$1 mode=$2 action=$3 dir="$work/$1"
  mkdir -p "$dir"
  reset_state
  (
    stub_env "$dir" "$mode"
    cd "$work/site" || exit 1
    python3 -I "$driver" "$dir/transcript" "$action" "$dir/claude.up" \
      "source $work/setup.zsh" "cd $work/site" "_snap $dir/before" \
      "@cc" 'echo "RC=$?"' "_snap $dir/after"
  )
  assert_clean "$name" "$dir"
  check "$name: teardown ran exactly once" test "$(wc -l < "$dir/count" 2>/dev/null | tr -d ' ')" = 1
}

same_shell_state() { # case: same traps and options before and after cc
  local dir="$work/$1"
  check "$1: trap output unchanged after cc" cmp -s "$dir/before.traps" "$dir/after.traps"
  check "$1: setopt output unchanged after cc" cmp -s "$dir/before.setopt" "$dir/after.setopt"
}

echo "== syntax"
check "bash -n dev-aliases.sh" bash -n "$script"
check "zsh -n dev-aliases.sh" zsh -n "$script"
check "bash 3.2 is the one on PATH for the bash case" test -x /bin/bash

echo "== cc in interactive zsh (pty)"
run_case normal normal none
same_shell_state normal
check "normal: claude's exit status comes back" grep -q "RC=3" "$work/normal/transcript"
check "normal: claude had the terminal in the foreground" grep -q "tty=True fg=True" "$work/normal/claude.tty"
check "normal: devdown reported once on screen" test "$(grep -c 'killed server + tunnel' "$work/normal/transcript")" = 1

for m in intdie int130; do
  run_case "ctrlc-$m" "$m" int
  same_shell_state "ctrlc-$m"
  check "ctrlc-$m: shell is back at a prompt" grep -q "RC=" "$work/ctrlc-$m/transcript"
  run_case "ctrlc2-$m" "$m" int2
  same_shell_state "ctrlc2-$m"
  check "ctrlc2-$m: shell is back at a prompt" grep -q "RC=" "$work/ctrlc2-$m/transcript"
done

run_case sigterm wait term
check "sigterm: nothing was torn down while claude was still running" grep -q "port-open-while-claude-runs=True" "$work/sigterm/transcript"
same_shell_state sigterm

run_case hup wait hup
check "hup: shell exited" grep -q "shell exited=True" "$work/hup/transcript"

# the link never goes live here: Claude must start anyway, and the watcher must
# neither print over it, open a tab, nor change how cc tears down
CASE_OPEN=tunnel run_case slowlink normal none
same_shell_state slowlink
check "slowlink: claude started and its exit status comes back" grep -q "RC=3" "$work/slowlink/transcript"
check "slowlink: claude had the terminal in the foreground" grep -q "tty=True fg=True" "$work/slowlink/claude.tty"
check "slowlink: the watcher was running" test -s "$work/slowlink/digs"
check "slowlink: no tab opened" test ! -e "$work/slowlink/opened"

echo "== cc in bash 3.2, non-interactive"
bdir="$work/bash"
mkdir -p "$bdir"
reset_state
(
  stub_env "$bdir" normal
  cd "$work/site" || exit 1
  /bin/bash -c '
    . "$1"
    trap "echo mine" USR1
    trap -p > "$2.before"
    cc
    echo "RC=$?" > "$2.rc"
    trap -p > "$2.after"
  ' _ "$script" "$bdir/traps" > "$bdir/out" 2>&1
)
assert_clean bash "$bdir"
check "bash: claude's exit status comes back" grep -q "RC=3" "$bdir/traps.rc"
check "bash: traps unchanged after cc" cmp -s "$bdir/traps.before" "$bdir/traps.after"
check "bash: devdown reported once" test "$(grep -c 'killed server + tunnel' "$bdir/out")" = 1

leftover_suite() {
  local T=$1 out srv1 tun1 srv2 tun2 dead1 dead2 dead_url site_real site2_real foreign i p
  echo "== devup leftovers and devdown in $T"
  ddir="$work/devup"
  mkdir -p "$ddir"
  reset_state
  runsh() { # run `-c SCRIPT ARGS...` in the shell under test ($T): bash 3.2 or zsh
    case "$T" in
      bash) /bin/bash -c "$@" ;;
      *) zsh -f -c "$@" ;;
    esac
  }
  dev() { # folder: run devup there in a non-interactive shell, output on stdout
    (
      stub_env "$ddir" wait
      runsh '. "$1"; cd "$2" && devup "$3"' _ "$script" "$1" "$port" 2>&1
    )
  }
  down() { (stub_env "$ddir" wait; runsh '. "$1"; devdown "$2"' _ "$script" "$port" >/dev/null 2>&1); }
  alive_count() { # how many of the PIDs listed in file $1 are alive
    local n=0 q
    for q in $(cat "$1" 2>/dev/null); do alive "$q" && n=$((n + 1)); done
    echo "$n"
  }
  # true when pid $1 is pid $2 or an ancestor of it
  is_anc() {
    local cur=$2 n=0
    while [ -n "$cur" ] && [ "$cur" -gt 1 ] && [ "$n" -lt 12 ]; do
      [ "$cur" = "$1" ] && return 0
      cur="$(ps -o ppid= -p "$cur" 2>/dev/null | tr -d ' ')"
      n=$((n + 1))
    done
    return 1
  }
  pidline() { sed -n "$1p" "/tmp/devstack-$port.pids" 2>/dev/null; }
  state_dir() { sed -n 's/^dir=//p' "/tmp/devstack-$port.state" 2>/dev/null; }
  has() { echo "$out" | grep -q -- "$1"; }
  url_in() { grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' | tail -1; }

  # dead PIDs and a dead URL in the state
  ( sleep 0 & echo $! > "$ddir/dead1"; wait ) ; ( sleep 0 & echo $! > "$ddir/dead2"; wait )
  dead1="$(cat "$ddir/dead1")"; dead2="$(cat "$ddir/dead2")"
  printf '%s\n%s\n' "$dead1" "$dead2" > "/tmp/devstack-$port.pids"
  printf '%s' "https://dead-dead.trycloudflare.com" > "/tmp/tunnel-url-$port"
  out="$(dev "$work/site")"
  site_real="$(cd "$work/site" && pwd -P)"
  check "$T: dead PIDs: pruned from the pidfile" test -z "$(grep -E "^($dead1|$dead2)\$" "/tmp/devstack-$port.pids")"
  check "$T: dead PIDs: pruned quietly" test -z "$(echo "$out" | grep -E "$dead1|$dead2|stale|leaving")"
  check "$T: dead URL: not handed out, a new tunnel started" test "$(echo "$out" | url_in)" != "" -a "$(echo "$out" | url_in)" != "https://dead-dead.trycloudflare.com"
  check "$T: dead URL: the URL file holds the new one" test "$(cat "/tmp/tunnel-url-$port")" = "$(echo "$out" | url_in)"
  check "$T: state file records the folder" test "$(state_dir)" = "$site_real"
  srv1="$(pidline 1)"; tun1="$(pidline 2)"
  check "$T: pidfile has a live server and a live tunnel" test -n "$srv1" -a -n "$tun1"
  alive "$srv1" && alive "$tun1" && ok "$T: server and tunnel alive" || fail "$T: server and tunnel alive"

  out="$(dev "$work/site")"
  check "$T: same folder: reused, said so in one line" test "$(echo "$out" | grep -c 'reusing')" = 1
  check "$T: same folder: same server, not restarted" test "$(pidline 1)" = "$srv1" && alive "$srv1"
  check "$T: same folder: same tunnel kept" test "$(pidline 2)" = "$tun1" && alive "$tun1"
  check "$T: same folder: exactly one tunnel process alive" test "$(alive_count "$ddir/cf.pids")" = 1
  check "$T: same folder: pidfile still holds both PIDs" test "$(grep -cE '^[0-9]+$' "/tmp/devstack-$port.pids")" = 2

  out="$(dev "$work/site2")"
  site2_real="$(cd "$work/site2" && pwd -P)"
  check "$T: other folder: called out as stale" has "stale server"
  check "$T: other folder: old server is gone" wait_dead "$srv1"
  check "$T: other folder: old tunnel is gone" wait_dead "$tun1"
  check "$T: other folder: exactly one tunnel process alive" test "$(alive_count "$ddir/cf.pids")" = 1
  check "$T: other folder: new server is up from the new folder" test -n "$(lsof -tiTCP:"$port" -sTCP:LISTEN)" -a "$(state_dir)" = "$site2_real"
  check "$T: other folder: new tunnel URL printed" test -n "$(echo "$out" | url_in)"
  srv2="$(pidline 1)"; tun2="$(pidline 2)"

  # tracked tunnel dead, URL file still there, server alive from the same folder
  kill -9 "$tun2" 2>/dev/null
  wait_dead "$tun2"
  dead_url="$(cat "/tmp/tunnel-url-$port")"
  out="$(dev "$work/site2")"
  check "$T: dead tunnel: server reused" has "reusing"
  check "$T: dead tunnel: a new tunnel started" test -n "$(pidline 2)" -a "$(pidline 2)" != "$tun2"
  check "$T: dead tunnel: the dead URL was not printed" test -z "$(echo "$out" | grep -F "$dead_url")"
  check "$T: dead tunnel: URL file holds the new URL" test "$(cat "/tmp/tunnel-url-$port")" = "$(echo "$out" | url_in)"
  down
  assert_clean "$T-devup-cleanup" "$ddir"

  # a listener we did not start
  reset_state
  ( cd "$work/foreign" && python3 -I -m http.server "$port" --bind 127.0.0.1 < /dev/null > "$work/foreign.log" 2>&1 & echo $! > "$work/foreign.pid" )
  i=0
  while [ -z "$(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null)" ] && [ "$i" -lt 50 ]; do sleep 0.2; i=$((i + 1)); done
  foreign="$(cat "$work/foreign.pid")"
  out="$(dev "$work/site")"
  check "$T: foreign listener: devup says it is leaving it be" has "leaving it be"
  check "$T: foreign listener: still alive afterwards" alive "$foreign"
  check "$T: foreign listener: not in our pidfile" test -z "$(grep -x "$foreign" "/tmp/devstack-$port.pids" 2>/dev/null)"
  check "$T: foreign listener: no state recorded for it" test ! -e "/tmp/devstack-$port.state"
  # only our stub tunnel goes; the foreign server is stopped by its recorded PID
  for p in $(cat "$ddir/cf.pids"); do alive "$p" && kill "$p" 2>/dev/null; done
  kill "$foreign" 2>/dev/null
  wait_dead "$foreign"
  # python3 on macOS can fork the real interpreter, so the recorded PID is only
  # the launcher. The port is ours alone, so stop whatever still holds it.
  for p in $(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null); do kill "$p" 2>/dev/null; done
  check "$T: foreign listener: port is free again" wait_port_free
}

# a server with two processes on the port: devdown must take both down, and
# must leave a client that merely holds a connection to the port alone.
multi_suite() {
  local T=$1 out p n allgone=1 cpid
  echo "== devdown with several holders of the port, in $T"
  reset_state
  : > "$ddir/srv.pids"; : > "$ddir/npm.pids"; : > "$ddir/client.pid"
  out="$(STUB_NPM_MODE=multi dev "$work/npmsite")"
  check "$T: multi: server came up" test -n "$(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null)"
  n="$(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null | wc -l | tr -d ' ')"
  check "$T: multi: three processes hold the port" test "$n" -ge 3
  check "$T: multi: an IPv6 (::1) listener is among them" test "$(lsof -nP -iTCP:"$port" -sTCP:LISTEN 2>/dev/null | grep -c IPv6)" -ge 1
  python3 -I -c '
import os, socket, sys, time
socket.create_connection(("127.0.0.1", int(sys.argv[1])))
open(sys.argv[2], "w").write(str(os.getpid()))
time.sleep(120)
' "$port" "$ddir/client.pid" < /dev/null > /dev/null 2>&1 &
  disown
  i=0
  while [ ! -s "$ddir/client.pid" ] && [ "$i" -lt 25 ]; do sleep 0.2; i=$((i + 1)); done
  cpid="$(cat "$ddir/client.pid")"
  down
  for p in $(cat "$ddir/srv.pids"); do wait_dead "$p" || allgone=0; done
  check "$T: multi: every server process is gone" test "$allgone" = 1 -a -s "$ddir/srv.pids"
  check "$T: multi: nothing listens on the test port" wait_port_free
  check "$T: multi: the connected client was not killed" alive "$cpid"
  kill "$cpid" 2>/dev/null
  wait_dead "$cpid"
  assert_clean "$T-multi" "$ddir"
}

# the Host header flag, and _dev_cf_pattern against tunnels with and without it
host_suite() {
  local T=$1 out pat last
  echo "== tunnel Host header, in $T"
  reset_state
  : > "$ddir/cf.args"
  out="$(dev "$work/site")"
  last="$(tail -1 "$ddir/cf.args")"
  check "$T: host: default passes the localhost Host header" test "$(echo "$last" | grep -c -- "--http-host-header localhost:$port ")" = 1
  check "$T: host: default still passes --protocol http2" test "$(echo "$last" | grep -c -- '--protocol http2')" = 1
  check "$T: host: default still passes --url <origin>" test "$(echo "$last" | grep -c -- "--url http://[^ ]*:$port\$")" = 1
  out="$(dev "$work/site")"
  check "$T: host: second devup reuses the tunnel (no new process)" test "$(wc -l < "$ddir/cf.args" | tr -d ' ')" = 1
  check "$T: host: pidfile holds server and tunnel" test "$(grep -cE '^[0-9]+$' "/tmp/devstack-$port.pids")" = 2
  down
  assert_clean "$T-host-default" "$ddir"

  reset_state
  : > "$ddir/cf.args"
  out="$(DEV_TUNNEL_HOST=public dev "$work/site")"
  last="$(tail -1 "$ddir/cf.args")"
  check "$T: host: public mode omits the Host header flag" test "$(echo "$last" | grep -c -- 'http-host-header')" = 0
  check "$T: host: public mode keeps --protocol http2 and --url" test "$(echo "$last" | grep -c -- "--protocol http2 --url http://[^ ]*:$port\$")" = 1
  # a tunnel started the old way is still recognised and reused by a default devup
  out="$(dev "$work/site")"
  check "$T: host: an old-style tunnel is reused" test "$(wc -l < "$ddir/cf.args" | tr -d ' ')" = 1
  check "$T: host: old-style tunnel kept in the pidfile" test "$(grep -cE '^[0-9]+$' "/tmp/devstack-$port.pids")" = 2
  down
  assert_clean "$T-host-public" "$ddir"

  # which mode each kind of project gets: Next on its detected dev port keeps the
  # public hostname, everything else (and the forced modes) is explicit
  host_case "$T" next-on-its-port "next dev -p $port" "" noflag
  host_case "$T" next-other-port "next dev -p 3999" "" flag
  host_case "$T" vite "vite --port $port" "" flag
  host_case "$T" next-forced-local "next dev -p $port" local flag
  host_case "$T" vite-forced-public "vite --port $port" public noflag
  host_case "$T" next-unknown-value-is-auto "next dev -p $port" bogus noflag
}

# host_case SHELL LABEL DEV_SCRIPT DEV_TUNNEL_HOST flag|noflag
host_case() {
  local T=$1 label=$2 devscript=$3 mode=$4 want=$5 last n
  mkdir -p "$work/hostproj"
  printf '{"scripts":{"dev":"%s"}}\n' "$devscript" > "$work/hostproj/package.json"
  reset_state
  : > "$ddir/cf.args"
  if [ -n "$mode" ]; then
    out="$(DEV_TUNNEL_HOST=$mode dev "$work/hostproj")"
  else
    out="$(dev "$work/hostproj")"
  fi
  last="$(tail -1 "$ddir/cf.args")"
  n="$(echo "$last" | grep -c -- "--http-host-header localhost:$port ")"
  if [ "$want" = flag ]; then
    check "$T: host mode: $label gets the localhost Host header" test "$n" = 1
  else
    check "$T: host mode: $label forwards the public hostname (no flag)" test "$n" = 0 -a -n "$last"
  fi
  down
  assert_clean "$T-host-$label" "$ddir"
}

# trycloudflare.com hands back an empty tunnel ID twice, then works: devup
# retries, says why each miss happened, and ends up with one live tunnel
retry_suite() {
  local T=$1 out last tun flog="$ddir/cf-failures.log" sumout sumerr
  echo "== tunnel retry after \"invalid UUID length: 0\", in $T"
  reset_state
  : > "$ddir/cf.args"; rm -f "$ddir/cf.tries" "$flog"
  tun_cmd() { # runs `tunnel` in the shell under test; stdout and stderr kept apart
    (stub_env "$ddir" wait; runsh '. "$1"; tunnel "$2"' _ "$script" "$port" > "$ddir/tunnel.out" 2> "$ddir/tunnel.err")
    sumout="$(cat "$ddir/tunnel.out")"; sumerr="$(cat "$ddir/tunnel.err")"
  }
  tun_cmd
  check "$T: failures: no failure log, tunnel prints no summary" test -z "$sumerr"
  out="$(STUB_CF_FAIL=2 dev "$work/site")"
  check "$T: retry: cloudflared was started three times" test "$(wc -l < "$ddir/cf.args" | tr -d ' ')" = 3
  check "$T: retry: two failed attempts reported" test "$(echo "$out" | grep -c 'tunnel attempt [12]/4 failed')" = 2
  check "$T: retry: the failure line names the UUID error" test "$(echo "$out" | grep -c 'invalid UUID length: 0')" = 2
  check "$T: retry: no third failure reported" test -z "$(echo "$out" | grep 'attempt 3/4 failed')"
  check "$T: retry: did not give up" test -z "$(echo "$out" | grep "didn't produce a URL")"
  last="$(echo "$out" | url_in)"
  check "$T: retry: a URL was printed" test -n "$last"
  check "$T: retry: the URL file holds it" test "$(cat "/tmp/tunnel-url-$port" 2>/dev/null)" = "$last"
  check "$T: retry: exactly one tunnel process alive" test "$(alive_count "$ddir/cf.pids")" = 1
  tun="$(tail -1 "/tmp/devstack-$port.pids" 2>/dev/null)"
  check "$T: retry: the last tracked PID is the live tunnel" alive "$tun"
  check "$T: retry: failed attempts' PIDs are not left in the pidfile" test "$(grep -cE '^[0-9]+$' "/tmp/devstack-$port.pids")" = 2

  check "$T: failures: one line per failed attempt" test "$(wc -l < "$flog" 2>/dev/null | tr -d ' ')" = 2
  check "$T: failures: attempt 1 logged with time, port and ERR line" \
    awk -F '\t' -v p="$port" 'NR==1 && $1 ~ /^20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]T/ && $2==p && $3=="1/4" && $4 ~ / ERR .*invalid UUID length: 0$/ {ok=1} END {exit !ok}' "$flog"
  check "$T: failures: attempt 2 logged" awk -F '\t' 'NR==2 && $3=="2/4" {ok=1} END {exit !ok}' "$flog"

  tun_cmd
  check "$T: failures: tunnel stdout is still just the URL" test "$sumout" = "$last"
  check "$T: failures: summary is one line" test "$(printf '%s\n' "$sumerr" | wc -l | tr -d ' ')" = 1
  check "$T: failures: summary counts 2" test "$(echo "$sumerr" | grep -c 'tunnel failures: 2 logged.*last 2: .*try 1/4: failed to parse.*; .*try 2/4: ')" = 1
  # with more than three, only the last three are shown, oldest first
  printf '2026-01-0%sT00:00:00Z\t1\t1/4\tx ERR marker-%s\n' 1 a 2 b 3 c >> "$flog"
  tun_cmd
  check "$T: failures: summary counts 5" test "$(echo "$sumerr" | grep -c 'tunnel failures: 5 logged')" = 1
  check "$T: failures: shows the last three, in order" test "$(echo "$sumerr" | grep -c 'last 3: [^;]*marker-a; [^;]*marker-b; [^;]*marker-c$')" = 1
  check "$T: failures: older entries left out" test -z "$(echo "$sumerr" | grep 'try 1/4: failed to parse')"

  # the default path, under a fake HOME so the real log is never touched
  local fakehome="$work/home-$T"
  mkdir -p "$fakehome/Library/Logs"
  check "$T: failures: default log is \$HOME/Library/Logs/cftunnel-failures.log" \
    test "$( (unset DEV_CF_FAILLOG; export HOME="$fakehome"; runsh '. "$1"; _dev_cf_faillog' _ "$script") )" = "$fakehome/Library/Logs/cftunnel-failures.log"
  printf '2026-01-01T00:00:00Z\t1\t1/4\tx ERR marker-home\n' > "$fakehome/Library/Logs/cftunnel-failures.log"
  sumerr="$( (stub_env "$ddir" wait; unset DEV_CF_FAILLOG; export HOME="$fakehome"; runsh '. "$1"; tunnel "$2"' _ "$script" "$port") 2>&1 >/dev/null)"
  check "$T: failures: summary shows the default path with ~" test "$(echo "$sumerr" | grep -c 'tunnel failures: 1 logged in ~/Library/Logs/cftunnel-failures.log, last 1: .*marker-home$')" = 1
  down
  assert_clean "$T-retry" "$ddir"

  # a cloudflared that hangs is not the empty-ID case: one attempt, no retry
  reset_state
  : > "$ddir/cf.args"; rm -f "$flog"
  out="$(STUB_CF_HANG=1 dev "$work/site")"
  check "$T: hang: cloudflared was started once" test "$(wc -l < "$ddir/cf.args" | tr -d ' ')" = 1
  check "$T: hang: the failure says there was no output" test "$(echo "$out" | grep -c 'tunnel attempt 1/4 failed: no output$')" = 1
  check "$T: hang: gave up" has "didn't produce a URL"
  check "$T: hang: one failure logged" test "$(wc -l < "$flog" 2>/dev/null | tr -d ' ')" = 1
  check "$T: hang: no tunnel process alive" test "$(alive_count "$ddir/cf.pids")" = 0
  check "$T: hang: its PID is not left in the pidfile" test -z "$(grep -xF "$(tail -1 "$ddir/cf.pids")" "/tmp/devstack-$port.pids" 2>/dev/null)"
  down
  assert_clean "$T-hang" "$ddir"
}

# _dev_cf_pattern must match a tunnel started with or without the flag, either
# flag order, and nothing for another port
# the tab opens only once the link works, and devup doesn't wait for that
live_suite() {
  local T=$1 out url i
  echo "== the tab waits for the link, in $T"
  ldir="$work/live-$T"
  mkdir -p "$ldir"
  reset_state
  ldev() { # devup with the browser on, output on stdout
    (
      stub_env "$ldir" wait
      export DEV_OPEN=tunnel DEV_LIVE_WAIT="${1:-300}"
      runsh '. "$1"; cd "$2" && devup "$3"' _ "$script" "$work/site" "$port" 2>&1
    )
  }
  ldown() { (stub_env "$ldir" wait; runsh '. "$1"; devdown "$2"' _ "$script" "$port" >/dev/null 2>&1); }
  opened() { cat "$ldir/opened" 2>/dev/null | wc -l | tr -d ' '; }
  fresh() { rm -f "$ldir"/dns.* "$ldir"/edge.* "$ldir/opened" "$ldir/notified" "$ldir/lookups" "$ldir/digs"; }
  wait_file() { i=0; while [ ! -s "$1" ] && [ "$i" -lt 60 ]; do sleep 0.2; i=$((i + 1)); done; [ -s "$1" ]; }

  out="$(ldev)"
  url="$(echo "$out" | grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' | tail -1)"
  check "$T: live: devup hands back the URL before it is published" test -n "$url"
  check "$T: live: the watcher asked the name servers" wait_file "$ldir/digs"
  : > "$ldir/dns.half"
  sleep 5
  check "$T: live: no tab while one name server lacks the name" test "$(opened)" = 0
  check "$T: live: the Mac's own lookup was never used" test ! -e "$ldir/lookups" -a ! -e "$ldir/edge.asks"
  : > "$ldir/dns.live"
  check "$T: live: then the public link is tried" wait_file "$ldir/edge.asks"
  sleep 3
  check "$T: live: no tab while Cloudflare answers 530" test "$(opened)" = 0
  ldev > /dev/null # a second devup replaces the first watcher
  : > "$ldir/edge.live"
  check "$T: live: the tab opens once the link works" wait_file "$ldir/opened"
  sleep 4
  check "$T: live: one tab, on the public URL" test "$(cat "$ldir/opened")" = "$url"
  check "$T: live: the watcher cleaned up after itself" test ! -e "/tmp/devstack-$port.watch"
  ldown

  fresh
  ldev > /dev/null
  wait_file "$ldir/digs"
  ldown
  : > "$ldir/dns.live"; : > "$ldir/edge.live"
  sleep 5
  check "$T: live: no tab after devdown" test "$(opened)" = 0
  check "$T: live: no notification after devdown" test ! -e "$ldir/notified"

  fresh
  : > "$ldir/dns.blocked"; : > "$ldir/dns.live"; : > "$ldir/edge.live"
  ldev > /dev/null
  check "$T: live: blocked name servers fall back to the normal lookup" wait_file "$ldir/opened"
  check "$T: live: and that lookup was used" test -s "$ldir/lookups"
  ldown

  fresh
  rm -f "$ldir/cf-failures.log"
  ldev 1 > /dev/null
  check "$T: live: giving up sends a notification" wait_file "$ldir/notified"
  check "$T: live: giving up is logged" grep -q "address not live after 1s" "$ldir/cf-failures.log"
  check "$T: live: giving up opens nothing" test "$(opened)" = 0
  ldown
  assert_clean "$T-live" "$ldir"
}

echo "== _dev_cf_pattern"
pat="$(bash -c '. "$1"; _dev_cf_pattern 5555' _ "$script")"
check "pattern: old command line (no flag)" bash -c 'echo "cloudflared tunnel --protocol http2 --url http://[::1]:5555" | grep -qE "$1"' _ "$pat"
check "pattern: flag before --url" bash -c 'echo "cloudflared tunnel --protocol http2 --http-host-header localhost:5555 --url http://127.0.0.1:5555" | grep -qE "$1"' _ "$pat"
check "pattern: flag after --url" bash -c 'echo "cloudflared tunnel --protocol http2 --url http://127.0.0.1:5555 --http-host-header localhost:5555" | grep -qE "$1"' _ "$pat"
for spell in localhost 127.0.0.1 "[::1]"; do
  check "pattern: --url http://$spell:5555 with the flag" bash -c 'echo "cloudflared tunnel --protocol http2 --http-host-header localhost:5555 --url http://$2:5555" | grep -qE "$1"' _ "$pat" "$spell"
  check "pattern: --url http://$spell:5555 without the flag" bash -c 'echo "cloudflared tunnel --protocol http2 --url http://$2:5555" | grep -qE "$1"' _ "$pat" "$spell"
done
check "pattern: header says this port but --url says another: no match" bash -c '! echo "cloudflared tunnel --protocol http2 --http-host-header localhost:5555 --url http://127.0.0.1:5556" | grep -qE "$1"' _ "$pat"
pat6="$(bash -c '. "$1"; _dev_cf_pattern 5556' _ "$script")"
check "pattern: the same line does match the --url port" bash -c 'echo "cloudflared tunnel --protocol http2 --http-host-header localhost:5555 --url http://127.0.0.1:5556" | grep -qE "$1"' _ "$pat6"
check "pattern: another port does not match" bash -c '! echo "cloudflared tunnel --protocol http2 --http-host-header localhost:5556 --url http://127.0.0.1:5556" | grep -qE "$1"' _ "$pat"
check "pattern: a longer port does not match" bash -c '! echo "cloudflared tunnel --protocol http2 --url http://127.0.0.1:55550" | grep -qE "$1"' _ "$pat"

T=bash
leftover_suite bash
multi_suite bash
host_suite bash
retry_suite bash
live_suite bash
T=zsh
leftover_suite zsh
multi_suite zsh
host_suite zsh
retry_suite zsh
live_suite zsh

echo "== the server outlives the shell that ran devup (pty)"
# case NAME FOLDER ACTION: devup in an interactive zsh, then close the window
# (hup) or type exit (none). The stack must keep running; devdown from a fresh
# shell is the only off switch.
survive_case() {
  local name=$1 folder=$2 action=$3 dir="$work/$1" srv p
  mkdir -p "$dir"
  reset_state
  (
    stub_env "$dir" wait
    cd "$work/$folder" || exit 1
    python3 -I "$driver" "$dir/transcript" "$action" "$dir/none.up" \
      "source $work/setup.zsh" "cd $work/$folder" "devup $port"
  )
  sleep 1
  check "$name: the server is still listening after the shell is gone" test -n "$(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null)"
  srv="$(sed -n 1p "/tmp/devstack-$port.pids" 2>/dev/null)"
  check "$name: the recorded server PID is alive" test -n "$srv" && alive "$srv"
  # the first PID must still identify the server: the listener or its parent
  check "$name: the recorded PID is the server (or its parent)" is_anc "$srv" "$(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null | head -1)"
  [ "$folder" = npmsite ] && check "$name: the recorded PID is the npm process" test "$srv" = "$(sed -n 1p "$dir/npm.pids" 2>/dev/null)"
  allalive=1
  for p in $(cat "$dir/cf.pids" 2>/dev/null); do alive "$p" || allalive=0; done
  check "$name: the tunnel is still up too" test "$allalive" = 1 -a -s "$dir/cf.pids"
  (stub_env "$dir" wait; zsh -f -c '. "$1"; devdown "$2"' _ "$script" "$port" >/dev/null 2>&1)
  assert_clean "$name-devdown" "$dir"
  if [ "$folder" = npmsite ]; then
    p="$(cat "$dir/srv.pids" 2>/dev/null)"
    allgone=1
    for p in $p; do wait_dead "$p" || allgone=0; done
    check "$name-devdown: the npm server grandchild is gone" test "$allgone" = 1
  fi
}
survive_case survive-static-hup site hup
survive_case survive-static-exit site none
survive_case survive-npm-hup npmsite hup
survive_case survive-npm-exit npmsite none
# a server that resets SIGHUP to default, like real Node does
STUB_SRV_HUP=default survive_case survive-npm-hupdfl-hup npmsite hup
STUB_SRV_HUP=default survive_case survive-npm-hupdfl-exit npmsite none

echo
if [ "$failures" -eq 0 ]; then
  echo "PASS tests/dev-aliases/check.sh"
else
  echo "FAIL tests/dev-aliases/check.sh ($failures failing)"
  exit 1
fi
