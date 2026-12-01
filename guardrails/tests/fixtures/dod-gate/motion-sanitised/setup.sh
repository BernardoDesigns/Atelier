. "$(dirname "$0")/../motion-base.sh"
V=$(viol 'k|1' 'x|y\nz' 'a|b' c)
write_manifest "$(manifest_of "$(entry card "$(fail "$V")" "$(ok)" "$(ok)" "$(ok)")")"
