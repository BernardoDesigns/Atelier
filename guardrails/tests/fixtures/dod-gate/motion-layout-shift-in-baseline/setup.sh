. "$(dirname "$0")/../motion-base.sh"
write_manifest "$(manifest_of "$(entry feed "$(ok)" "$(ok)" "$(bad 'layout shift 0.2 is above the ceiling 0.05')" "$(ok)")")"
write_baseline "$(manifest_of "$(entry feed "$(ok)" "$(ok)" "$(bad 'layout shift 0.3 is above the ceiling 0.05')" "$(ok)")")"
