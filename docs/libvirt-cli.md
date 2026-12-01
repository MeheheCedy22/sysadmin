# Managing libvirt VMs from the CLI (the `qm` of KVM)

On Proxmox, `qm` manages VMs. On a plain Linux host the equivalent is **`virsh`**, libvirt's CLI. It talks to the same daemon that OpenTofu, virt-manager and Cockpit use, so all four see the same VMs and you can mix them freely.

## Connecting

libvirt has two separate "hypervisors" per host. The VMs in this repo live in the **system** one:

| URI | Meaning |
|---|---|
| `qemu:///system` | System VMs, run by the `qemu` user. Supports NAT networks and storage pools. **Used here.** |
| `qemu:///session` | Per-user VMs (GNOME Boxes uses these). They don't appear in the system list. |
| `qemu+ssh://user@host/system` | The system VMs of a remote host, over SSH. |

```bash
virsh -c qemu:///system list --all             # explicit
export LIBVIRT_DEFAULT_URI=qemu:///system      # or set it once (e.g. in ~/.bashrc)
virsh list --all
```

Without the `libvirt` group, every system call asks for your password through polkit; `sudo usermod -aG libvirt $USER`, then log out and back in.

`virsh` without arguments opens an interactive shell with tab completion. `virsh help <command>` documents each command, and `virsh help domain` lists the commands of a group.

## `qm` → `virsh` cheat sheet

VMs are addressed by **name** (`kali`, `kali-gui`), not by numeric ID.

| Proxmox | libvirt | Notes |
|---|---|---|
| `qm list` | `virsh list --all` | `--all` also shows stopped VMs |
| `qm status 100` | `virsh domstate kali` | `virsh dominfo kali` for details |
| `qm start 100` | `virsh start kali` | |
| `qm shutdown 100` | `virsh shutdown kali` | ACPI / guest agent shutdown |
| `qm stop 100` | `virsh destroy kali` | Hard power-off. Doesn't delete anything, despite the name |
| `qm reboot 100` / `qm reset 100` | `virsh reboot kali` / `virsh reset kali` | |
| `qm suspend` / `qm resume` | `virsh suspend kali` / `virsh resume kali` | Pauses in RAM |
| `qm config 100` | `virsh dumpxml kali` | The whole VM definition (XML) |
| `qm set 100 --memory ...` | `virsh edit kali`, `virsh setmem`, `virsh setvcpus` | For tofu-managed VMs, change the variables and `tofu apply` instead |
| `qm terminal 100` | `virsh console kali` | Needs a serial device; the tofu VMs use SPICE + SSH instead |
| `qm guest cmd 100 network-get-interfaces` | `virsh domifaddr kali --source agent` | Or `--source lease` without an agent |
| `qm agent 100 ping` | `virsh qemu-agent-command kali '{"execute":"guest-ping"}'` | |
| `qm monitor 100` | `virsh qemu-monitor-command kali --hmp 'info status'` | |
| `qm snapshot 100 clean` | `virsh snapshot-create-as kali clean` | Internal qcow2 snapshot, incl. RAM if running |
| `qm listsnapshot 100` | `virsh snapshot-list kali` | |
| `qm rollback 100 clean` | `virsh snapshot-revert kali clean` | |
| `qm delsnapshot 100 clean` | `virsh snapshot-delete kali clean` | |
| `qm clone 100 101` | `virt-clone --original kali --auto-clone` | VM must be shut down |
| `qm disk resize 100 virtio0 +10G` | `virsh blockresize kali vda 60G` | |
| `qm destroy 100` | `virsh undefine kali --remove-all-storage` | For tofu-managed VMs use `tofu destroy` |
| `qm create` / `qm importdisk` | `virt-install --import --disk ...` | Or OpenTofu, like this repo |
| `pvesm status` / `pvesm list local` | `virsh pool-list --all` / `virsh vol-list default` | |
| network settings / `ip a` on vmbr0 | `virsh net-list --all`, `virsh net-dhcp-leases default` | |

## Other tools (all in Fedora's `@virtualization` group)

| Tool | Use it for |
|---|---|
| `virt-manager` | Desktop GUI, the "Hyper-V Manager" of Linux. Covers consoles, hardware editing and snapshots. |
| `virt-viewer` | Just the console (SPICE/VNC) of one VM: `virt-viewer -c qemu:///system kali-gui` |
| `virt-install` | Creates VMs from the CLI (ISO install or `--import` of an existing disk) |
| `virt-clone` | Clones a VM, including its disks |
| `virt-top` | `top` for VMs (`sudo dnf install virt-top`) |
| `virt-customize`, `virt-sysprep`, `guestfish` | Edit a disk image offline: install packages, inject files, reset machine IDs (package `guestfs-tools`) |
| `qemu-img` | Disk images: `qemu-img info`, `convert`, `resize`, `snapshot -l` |
| **Cockpit** + `cockpit-machines` | **Web UI closest to Proxmox.** `sudo dnf install cockpit cockpit-machines && sudo systemctl enable --now cockpit.socket`, then open https://localhost:9090 |

## Useful one-liners

```bash
virsh domifaddr kali                              # IP address
virsh net-dhcp-leases default                     # all VM IPs on the NAT network
virsh domblklist kali                             # which disk files a VM uses
virsh vol-list default --details                  # volumes in the storage pool
virsh dominfo kali && virsh domstats kali         # resources and live stats
virsh autostart kali                              # start with the host (--disable to undo)
sudo journalctl -u virtqemud -f                   # libvirt daemon logs
sudo tail -f /var/log/libvirt/qemu/kali.log       # QEMU log of one VM
```

## Where things live

| What | Path |
|---|---|
| VM definitions | `/etc/libvirt/qemu/*.xml` (edit with `virsh edit`, not by hand) |
| Disks and seed ISOs (pool `default`) | `/var/lib/libvirt/images/` |
| NAT network | `virbr0`, `192.168.122.0/24` (`virsh net-dumpxml default`) |
| Cloud image cache (this repo) | `~/.cache/sysadmin-iac/images/` |
