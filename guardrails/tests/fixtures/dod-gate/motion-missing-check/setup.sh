. "$(dirname "$0")/../motion-base.sh"
e=$(printf '{"name":"card","trigger":"load","windowMs":800,"frameTimes":[0,800],"frames":["a.f0.png","a.f1.png"],"contactSheet":"a.sheet.png","deterministic":true,"checks":{"tokens":%s,"reduced-motion":%s,"layout-shift":%s}}' "$(ok)" "$(ok)" "$(ok)")
write_manifest "$(manifest_of "$e")"
