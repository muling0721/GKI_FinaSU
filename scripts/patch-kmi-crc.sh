#!/usr/bin/env bash
# Relax symbol CRC mismatch rejection in ACK android14-6.1.
# Usage: bash patch-kmi-crc.sh [kernel-root] [--kernel-kobj-only]
set -euo pipefail
root=.
mode=all
for arg in "$@"; do
    case "$arg" in
        --kernel-kobj-only) mode=single ;;
        --all) mode=all ;;
        -*) printf 'Unknown option: %s\n' "$arg" >&2; exit 2 ;;
        *) root=$arg ;;
    esac
done
file="$root/kernel/module/version.c"
if [[ ! -f "$file" ]]; then
    file="$root/common/kernel/module/version.c"
fi
[[ -f "$file" ]] || { echo 'Cannot locate kernel/module/version.c' >&2; exit 1; }
if grep -q 'KMI_CRC_RELAX:' "$file"; then
    if grep -Fq "KMI_CRC_RELAX: $mode */" "$file"; then
        echo "Already patched: $file ($mode)"
        exit 0
    fi
    echo 'Different CRC patch already present; restore original source before switching modes.' >&2
    exit 1
fi
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
# Match only the final return in check_version() after bad_version.
# Reject unexpected source layouts instead of silently editing another function.
awk -v mode="$mode" '
/^int check_version\(/ { in_fn=1; fn++ }
in_fn && /^bad_version:[[:space:]]*$/ { in_bad=1; labels++ }
in_bad && /^[[:space:]]*return 0;[[:space:]]*$/ {
    if (mode == "all") {
        print "\t/* KMI_CRC_RELAX: all */"
        print "\treturn 1;"
    } else {
        print "\t/* KMI_CRC_RELAX: single */"
        print "\tif (!strcmp(symname, \"kernel_kobj\"))"
        print "\t\treturn 1;"
        print $0
    }
    changed++; next
}
in_fn && /^}/ { in_fn=0; in_bad=0 }
{ print }
END { if (fn != 1 || labels != 1 || changed != 1) exit 42 }
' "$file" > "$tmp" || { echo 'Unexpected check_version() layout; no changes made.' >&2; exit 1; }
diff -u "$file" "$tmp" || { status=$?; [[ $status -eq 1 ]] || exit "$status"; }
cat "$tmp" > "$file"
printf 'Patched: %s (%s)\n' "$file" "$mode"
