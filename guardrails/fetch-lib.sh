# Sourced by live-check.sh and kit-check.sh. Not run directly.
#
# atelier_fetch_main <checkout> [<refspec>]: fetch origin main, or that refspec, quietly, giving up
# after ATELIER_FETCH_TIMEOUT seconds (default 5). Exit 0 only when the fetch finished and worked.

atelier_fetch_main() {
    local pid i
    GIT_TERMINAL_PROMPT=0 git -C "$1" -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=5 \
        fetch --quiet origin "${2:-main}" >/dev/null 2>&1 &
    pid=$!
    for ((i = 0; i < ${ATELIER_FETCH_TIMEOUT:-5} * 10; i++)); do
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.1
    done
    if kill -0 "$pid" 2>/dev/null; then
        kill "$pid" 2>/dev/null
        return 1
    fi
    wait "$pid"
}
