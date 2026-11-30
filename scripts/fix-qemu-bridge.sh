#!/usr/bin/env bash
# Restore LAN access for bridged VMs when a cdc_ether uplink drops their frames.
# Usage: pkexec /path/to/fix-qemu-bridge.sh [--check] [BRIDGE]   (default: br0)
# Docs: docs/qemu-bridge-fix.md
set -euo pipefail

PROG="${0##*/}"
CHECK_SECONDS=15
# Unused multicast address. Adding and removing it makes the driver resend its filter.
NUDGE_MAC=33:33:00:00:be:ef

die() {
	printf '%s: %s\n' "$PROG" "$1" >&2
	exit "${2:-1}"
}

usage() {
	printf 'Usage: pkexec %s [--check] [BRIDGE]\n' "$(realpath -- "$0")"
	printf 'Default bridge: br0. --check only tests, and changes nothing.\n'
}

# Succeeds when a frame addressed to a guest arrives from the LAN. -p keeps
# tcpdump from requesting promiscuous mode, which could hide the fault.
guest_frames_arrive() {
	local status=0
	timeout "$CHECK_SECONDS" tcpdump -p -n -i "$uplink" -Q in -c 1 "$filter" >/dev/null 2>&1 || status=$?
	case $status in
	0) return 0 ;;
	124) return 1 ;;
	*) die "tcpdump failed on $uplink (exit $status)" ;;
	esac
}

check_only=0
bridge=br0
case "${1:-}" in
-h | --help)
	usage
	exit 0
	;;
--check)
	check_only=1
	shift
	;;
esac
if [ $# -gt 1 ] || [[ ${1:-} == -* ]]; then
	usage >&2
	exit 2
fi
bridge="${1:-$bridge}"

[ "$EUID" -eq 0 ] || die "needs root; run: pkexec $(realpath -- "$0")"
for cmd in ip bridge tcpdump timeout; do
	command -v "$cmd" >/dev/null || die "missing command: $cmd"
done
[[ $bridge != */* && -d /sys/class/net/$bridge/brif ]] || die "$bridge is not an active bridge"

# Ports backed by hardware are uplinks. The rest (vnet*, tap*) belong to guests.
uplinks=()
taps=()
for path in "/sys/class/net/$bridge/brif/"*; do
	[ -e "$path" ] || continue
	port="${path##*/}"
	if [ -e "/sys/class/net/$port/device" ]; then
		uplinks+=("$port")
	else
		taps+=("$port")
	fi
done

[ "${#uplinks[@]}" -eq 1 ] ||
	die "$bridge has ${#uplinks[@]} physical uplinks, expected 1; check the adapter and its NetworkManager port profile"
uplink="${uplinks[0]}"
[ "$(cat "/sys/class/net/$uplink/carrier" 2>/dev/null)" = 1 ] || die "$uplink has no link; check the cable"
[ "$(cat "/sys/class/net/$bridge/brif/$uplink/state")" = 3 ] || die "$uplink is not forwarding on $bridge"

driver="$(basename -- "$(readlink -f -- "/sys/class/net/$uplink/device/driver")")"
[ "$driver" = cdc_ether ] ||
	die "$uplink uses $driver, not cdc_ether, so this fix doesn't apply; see docs/qemu-bridge-fix.md"
[ "${#taps[@]}" -gt 0 ] ||
	die "no VM is attached to $bridge; start one, or if one is running, see docs/qemu-bridge-fix.md"

# The bridge learns a guest's MAC when the guest sends a frame.
filter=""
for tap in "${taps[@]}"; do
	macs="$(bridge fdb show dev "$tap" | awk '!/permanent|self/ { print $1 }' | sort -u)"
	for mac in $macs; do
		filter+="${filter:+ or }ether dst $mac"
	done
done
[ -n "$filter" ] || die "no guest on $bridge has sent anything recently; use the network in the VM, then retry"

printf 'Checking %s (%s) on %s for frames to guests, up to %ss...\n' "$uplink" "$driver" "$bridge" "$CHECK_SECONDS"
if guest_frames_arrive; then
	printf 'OK: frames from the LAN reach the guest side. Nothing to fix.\n'
	exit 0
fi
printf 'No frames for guests arrived: the filter is lost, or the guests are idle.\n'
[ "$check_only" -eq 0 ] || exit 1

printf 'Resending the packet filter on %s...\n' "$uplink"
trap 'ip maddr del "$NUDGE_MAC" dev "$uplink" 2>/dev/null || true' EXIT
ip maddr add "$NUDGE_MAC" dev "$uplink"
sleep 1
ip maddr del "$NUDGE_MAC" dev "$uplink"
trap - EXIT
sleep 1

if guest_frames_arrive; then
	printf 'FIXED: frames from the LAN now reach the guest side.\n'
	exit 0
fi
die "still no frames for guests; use the network in the VM and retry, then see docs/qemu-bridge-fix.md"
