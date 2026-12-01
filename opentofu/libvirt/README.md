# KVM/libvirt VMs (OpenTofu + cloud-init + Ansible)

Fast, disposable VMs on a Linux host: **OpenTofu** creates the VM from an official cloud image, **cloud-init** injects your SSH key, and **Ansible** applies the customizations. Tested on Fedora 45 (GNOME/Wayland) with OpenTofu 1.12, libvirt 12.6 and Ansible core 2.22.

| Directory | What you get | Defaults |
|---|---|---|
| [`kali/`](kali) | Headless Kali (official cloud image) | 4 vCPU, 2 GiB RAM, 30 GiB disk |
| [`kali-gui/`](kali-gui) | Same as above, plus the Xfce desktop | 4 vCPU, 4 GiB RAM, 50 GiB disk |
| [`modules/vm/`](modules/vm) | Generic module behind both; works with any cloud-init image (Debian, Ubuntu, ...) | |

Both Kali VMs get the same customizations from [`ansible/kali.yml`](../../ansible/kali.yml):
- The common packages (`tcpdump`, `tmux`, `vim`, `git`, `dnsutils`, ...).
- `qemu-guest-agent`.
- The `lss`/`ip`/`grep` aliases and the vim config, for both `root` and `kali`.

```text
tofu apply
 ├─ fetch-image.sh   downloads the image once to ~/.cache/sysadmin-iac/images, checks it
 │                   against the published SHA256SUMS and converts it to qcow2
 ├─ libvirt volumes  base image + copy-on-write disk + cloud-init seed ISO
 ├─ libvirt domain   boots the VM on the "default" NAT network, waits for its DHCP lease
 └─ ansible-playbook waits for cloud-init, then applies ansible/kali.yml
```

The first run downloads about 250 MB for Kali. After that, a new headless VM is up and configured in about 75 seconds, mostly spent on `apt`. `kali-gui` takes about 12 minutes, mostly the Xfce download. It also swaps the cloud kernel for Kali's generic one, because the cloud kernel has no GPU drivers, and reboots once.

On top of your customizations, the base role makes three fixes to Kali's cloud image:
- It keeps the network up across reboots, which the image doesn't do on its own.
- It removes the image's automatic root login on the console.
- It disables Ctrl+Alt+Del inside the guest.

---

## 1. One-time host setup (Fedora)

```bash
# KVM, libvirt, virt-manager/virt-viewer, OpenTofu, Ansible
sudo dnf install @virtualization opentofu ansible-core

# Check that virtualization is enabled in the firmware (expects a number > 0)
grep -Ec '(vmx|svm)' /proc/cpuinfo

# Manage system VMs without a password prompt, then LOG OUT AND BACK IN
sudo usermod -aG libvirt "$USER"

# Fedora runs libvirt as socket-activated modular daemons. virtproxyd provides the
# classic libvirt-sock that the (pure Go) OpenTofu provider connects to.
sudo systemctl enable --now virtqemud.socket virtnetworkd.socket virtstoraged.socket virtproxyd.socket

# Optional: makes plain `virsh` talk to the system VMs instead of your user session
echo 'export LIBVIRT_DEFAULT_URI=qemu:///system' >> ~/.bashrc
```

**If you use ufw** (or any host firewall that drops incoming traffic by default), let the VMs reach libvirt's DHCP/DNS on the host and route out through NAT. Without this, VMs never get an IP and `tofu apply` hangs at `libvirt_domain.this: Still creating...`:

```bash
sudo ufw allow in on virbr0 to any port 67 proto udp comment 'libvirt DHCP'
sudo ufw allow in on virbr0 to any port 53 comment 'libvirt DNS'
sudo ufw route allow in on virbr0 comment 'libvirt NAT'
```

(firewalld users don't need this: libvirt puts `virbr0` into firewalld's `libvirt` zone automatically.)

Check that the NAT network and the storage pool exist and are active:

```bash
virsh net-list --all     # "default" should be active + autostart
virsh pool-list --all    # "default" should be active + autostart
```

If either one is missing:

```bash
sudo virsh net-start default && sudo virsh net-autostart default

sudo virsh pool-define-as default dir --target /var/lib/libvirt/images
sudo virsh pool-build default && sudo virsh pool-start default && sudo virsh pool-autostart default
```

You also need an SSH key. By default the setup uses `~/.ssh/id_ed25519(.pub)`; create one with `ssh-keygen -t ed25519` if you don't have one, or point `ssh_public_key_path` at another key.

## 2. Create a VM

```bash
cd opentofu/libvirt/kali        # or kali-gui
tofu init                       # first time only
tofu apply                      # review the plan, type "yes"
```

The Ansible output streams into the terminal. When it finishes:

```bash
tofu output ip
eval "$(tofu output -raw ssh)"  # SSH in as kali
```

### Desktop (`kali-gui`)

The desktop is served over SPICE on `127.0.0.1` (never exposed to the network). Open it with either viewer from Fedora's `@virtualization` group, and log in on the LightDM screen as `kali` / `kali`:

```bash
virt-viewer --connect qemu:///system kali-gui              # just the screen (add -f for fullscreen)
virt-manager --connect qemu:///system --show-domain-console kali-gui
```

Or from the GNOME app grid: **Virtual Machine Manager** → double-click `kali-gui`. GNOME Boxes doesn't work here, because it only shows `qemu:///session` VMs.

- **Display size:** set *View → Scale Display → Auto resize VM with window* in virt-manager. virt-viewer does it by default. The SPICE agent in the guest resizes the desktop to match the window.
- **Clipboard:** copy and paste between host and guest works out of the box (SPICE agent).
- **Keyboard and mouse:** virt-viewer grabs the keyboard while focused, so system shortcuts go to the VM. Press `Ctrl+Alt` to release it. Ctrl+Alt+Del is disabled in the guest, so it can't accidentally reboot the VM.
- **Headless `kali`** has no desktop. Use SSH; its console only shows a text login.

## 3. Customize

Every setting is a variable in `variables.tf`. Override it on the command line or in a `terraform.tfvars` file next to `main.tf`. That file is git-ignored, so local tweaks never get committed.

```hcl
# opentofu/libvirt/kali/terraform.tfvars
kali_version   = "2026.4"                  # any release under https://kali.download/cloud-images/
memory_mib     = 4096
disk_gib       = 60
extra_packages = ["kali-linux-headless"]   # the default Kali toolset
```

```bash
tofu apply -var kali_version=2026.4 -var name=kali-test
```

| Variable | Default | Notes |
|---|---|---|
| `kali_version` | `2026.3` | Changing it downloads the new image and recreates the VM. |
| `kali_mirror` | `https://kali.download/cloud-images` | Any mirror with the same layout (`kali-<version>/` + `SHA256SUMS`). |
| `name` | `kali` / `kali-gui` | VM name and hostname. Use different names to run several copies. |
| `cpus`, `memory_mib`, `disk_gib` | see the table above | `disk_gib` must be at least 25. |
| `password` | `kali` | Console and desktop login only. SSH always uses your key. |
| `ssh_public_key_path` | `~/.ssh/id_ed25519.pub` | The private key is the same path without `.pub`. |
| `extra_packages` | `[]` | Extra apt packages, e.g. `kali-linux-default` for the full desktop toolset. |
| `network`, `pool`, `libvirt_uri` | `default`, `default`, `qemu:///system` | |

Customizations live in Ansible:
- [`ansible/roles/base`](../../ansible/roles/base): packages, shell aliases and vim config.
- [`ansible/roles/desktop`](../../ansible/roles/desktop): the Xfce desktop.

`tofu apply` re-runs the playbook whenever any file under `ansible/` or the variables change. To run it by hand against a running VM:

```bash
cd opentofu/libvirt/kali
ANSIBLE_HOST_KEY_CHECKING=False ansible-playbook -i "$(tofu output -raw ip)," \
  -e ansible_user=kali --private-key ~/.ssh/id_ed25519 ../../../ansible/kali.yml
```

### Another distro

The module takes any cloud image that has a `SHA256SUMS` or `SHA512SUMS` file next to it:

```hcl
module "vm" {
  source    = "../modules/vm"
  name      = "debian"
  image_url = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2"
  user      = "debian"
  disk_gib  = 20
  # playbook = abspath("${path.module}/../../../ansible/<your-playbook>.yml")
}
```

## 4. Everyday commands

For the full CLI reference (`virsh` as the libvirt counterpart of Proxmox's `qm`, plus the GUIs), see [docs/libvirt-cli.md](../../docs/libvirt-cli.md).

| Task | Command |
|---|---|
| Create, or apply changes | `tofu apply` |
| SSH in | `eval "$(tofu output -raw ssh)"` |
| Desktop console | `virt-viewer -c qemu:///system kali-gui` |
| Status / list | `virsh -c qemu:///system list --all` |
| Shut down / start | `virsh -c qemu:///system shutdown kali` / `start kali` |
| Re-run Ansible | `tofu apply -replace='module.vm.terraform_data.ansible[0]'` |
| Snapshot / revert | `virsh -c qemu:///system snapshot-create-as kali clean` / `snapshot-revert kali clean` |
| Fresh VM from scratch | `tofu destroy && tofu apply` (the image stays cached) |
| Delete everything | `tofu destroy` (delete any snapshots first) |
| Free the image cache | `rm -r ~/.cache/sysadmin-iac/images` |

## Troubleshooting

| Symptom | Fix |
|---|---|
| `failed to dial libvirt` / polkit password prompt | You're not in the `libvirt` group yet, or `virtproxyd.socket` isn't running (step 1). Log out and back in, then check with `id`. |
| `network 'default' is not active` / `storage pool 'default' not found` | Run the commands at the end of step 1. |
| Apply hangs at `libvirt_domain.this: Still creating...` | The VM didn't get a DHCP lease. Most often a host firewall (ufw) drops DHCP on `virbr0`; add the ufw rules from step 1. Check with `virsh -c qemu:///system net-dhcp-leases default` and `journalctl -t dnsmasq-dhcp` (no `DHCPDISCOVER` lines means the host is dropping the requests). |
| Ansible: `Permission denied (publickey)` | `ssh_public_key_path` doesn't match the key Ansible uses: the private key is the same path without `.pub`. If the key has a passphrase, load it with `ssh-add`. |
| `tofu destroy` fails because of snapshots | `virsh -c qemu:///system snapshot-list kali`, then `snapshot-delete kali <name>` for each one. |
| Outputs show an old IP | `tofu apply -refresh-only` |
