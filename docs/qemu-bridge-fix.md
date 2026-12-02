# QEMU bridge fix: the uplink drops frames for VMs

`scripts/qemu-bridge/fix-qemu-bridge.sh` restores LAN access for VMs on `br0` when the USB Ethernet dongle on the CachyOS laptop stops passing their frames. It was written on 2026-11-30 after `win11` lost its network.

## Usage

Run it while the VM is running:

```bash
pkexec /home/kartik/claude-agent-workspace/scripts/qemu-bridge/fix-qemu-bridge.sh           # check, repair if needed, check again
pkexec /home/kartik/claude-agent-workspace/scripts/qemu-bridge/fix-qemu-bridge.sh --check   # only check
```

The bridge defaults to `br0`; pass another name as the last argument. The exit code is 0 if frames reach the guest side (already, or after the repair), 1 if they don't or another problem was found, and 2 for wrong arguments.

An idle guest looks the same as a broken one, because neither receives frames. If the result is unclear, open a web page in the VM and run the script again.

## Root cause

A bridge uplink has to accept frames addressed to the guests' MACs as well as its own, so the kernel puts it in promiscuous mode. For `cdc_ether`, that means sending the dongle a USB `SET_ETHERNET_PACKET_FILTER` request with the promiscuous bit set. The driver ([`usbnet_cdc_update_filter`](https://github.com/torvalds/linux/blob/master/drivers/net/usb/cdc_ether.c)) ignores the result of that request. If the dongle loses the filter, Linux still reports promiscuous mode while the dongle drops the guests' unicast frames. Broadcasts still pass, so a guest can send ARP requests but never sees the replies.

Evidence from 2026-11-30, captured on the dongle (`enp100s0f3u3c3`, ASIX AX88179B, `0b95:1790`) and on `vnet0`:

- **Before (12 s):** 13 ARP requests for `192.168.0.1` left `win11` through the dongle. No frames addressed to its MAC came back. An earlier 40 s capture showed 35 requests and no replies. The interface flags (`0x1303`) included promiscuous mode.
- **Change:** only a temporary multicast address, added to the dongle and then removed. That makes the driver send the filter again.
- **After (20 s):** 5,319 frames addressed to `win11` arrived, with normal DNS and TCP traffic.

These were ruled out as the cause: the uplink and `vnet0` were both forwarding, STP was off, `br_netfilter` wasn't loaded (so Docker's `FORWARD` drop policy doesn't see bridged frames), and the ebtables chains were empty with an accept policy. Ping isn't a valid test here: `win11` answered ARP from the host but not ping, even over `br0`.

**Not proven:** what clears the filter. On this boot and several others, `cdc_ether` registered twice, which fits `/etc/udev/rules.d/70-ax88179b-cdc-ether.rules` setting the USB configuration again when udev replays device events. A link reset after the dongle joins `br0` is another possibility. Testing either would have cut off the running VM.

## What the script does

1. Stops without changing anything unless the bridge has exactly one physical uplink, which must have link, be forwarding and use `cdc_ether`. A VM must also be attached and have sent traffic recently.
2. Listens on the uplink for up to 15 s for an incoming frame addressed to a guest. `tcpdump -p` keeps the check from requesting promiscuous mode. One frame for any guest counts as a pass, so it doesn't test each VM separately.
3. If none arrives, adds and removes the multicast address `33:33:00:00:be:ef`, then listens again.

It doesn't change NetworkManager profiles, libvirt, firewall rules, routes or the USB mode, so there's nothing to roll back.

**The fix isn't persistent.** Run it again if the fault comes back, for example after a reboot, replug or resume.

## Other faults it reports

- **The driver isn't `cdc_ether`:** on 2026-11-21, configuration 2 (`cdc_ncm`) dropped frames for other MACs and configuration 1 (`ax88179_178a`) got no link. The udev rule above selects configuration 3 (`cdc_ether`). Check that the rule exists, then replug the dongle.
- **No uplink:** check that the dongle is plugged in, then run `pkexec nmcli connection up br0-port1`.
- **No VM attached although one is running:** NetworkManager can recreate `br0` without libvirt's tap. Get the tap's name from `virsh -c qemu:///system domiflist win11`. If it's `vnet0`, run `pkexec ip link set vnet0 master br0`.

## Testing

Tested on the laptop on 2026-11-30:

- **Real fault:** the same add-and-remove step fixed it. That was done by hand, before the script existed.
- **Script, network already working:** the normal run and `--check` both passed. For the repair path, a stub made the first check fail; the resend and second check were real.
- **Errors:** wrong arguments, not running as root, a missing bridge, a bridge with no uplink, a check with no frames and a `tcpdump` failure.

Not tested: the finished script against the real fault, or any of this after a reboot, replug or resume.
