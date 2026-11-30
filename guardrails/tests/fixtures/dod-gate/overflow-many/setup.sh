. "$(dirname "$0")/../overflow-base.sh"
shots=""
for i in $(seq 1 25); do
    shots="$shots{\"state\":\"s$i\",\"theme\":\"light\",\"bp\":\"sm\",\"path\":\"x.png\",\"status\":\"ok\",\"overflowX\":10},"
done
write_manifest "{\"slug\":\"demo\",\"shots\":[${shots%,}],\"overflow\":25}"
