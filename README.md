# Sysadmin IaC Workspace

[![lint](https://github.com/MeheheCedy22/sysadmin/actions/workflows/lint.yml/badge.svg)](https://github.com/MeheheCedy22/sysadmin/actions/workflows/lint.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

An opinionated, modular Infrastructure as Code (IaC) workspace for local virtualization, built on **OpenTofu**, **Ansible** and **Vagrant**.

It spins up local VMs for development, system administration and penetration testing on KVM/libvirt (Linux) and Hyper-V (Windows).

| Machine | Host OS | Tooling | Hypervisor | Status |
|---|---|---|---|---|
| [Kali Linux (headless)](opentofu/libvirt/README.md) | Linux | OpenTofu + cloud-init + Ansible | KVM/libvirt | ✅ tested |
| [Kali Linux (Xfce desktop)](opentofu/libvirt/README.md) | Linux | OpenTofu + cloud-init + Ansible | KVM/libvirt | ✅ tested |
| [Kali Linux](vagrant/hyper-v/kali/Vagrantfile) | Windows | Vagrant | Hyper-V | ✅ |

---

## Repository Structure

```text
sysadmin/
├── ansible/                  # guest configuration, shared by all OpenTofu VMs
│   ├── kali.yml              #   playbook for the Kali VMs
│   └── roles/
│       ├── base/             #   packages, shell aliases, vim config
│       └── desktop/          #   Xfce desktop
├── docs/
│   └── libvirt-cli.md        # virsh/virt-* reference (the "qm" of libvirt)
├── opentofu/
│   └── libvirt/
│       ├── README.md         # step-by-step guide
│       ├── modules/vm/       # generic cloud-init VM module
│       ├── kali/             # headless Kali
│       └── kali-gui/         # Kali with Xfce
└── vagrant/
    └── hyper-v/
        ├── kali/             # Kali on Hyper-V (Windows)
        └── template/         # starting point for new Vagrant VMs
```

---

## Prerequisites

### Linux host (KVM/libvirt)

See the step-by-step guide in [`opentofu/libvirt/README.md`](opentofu/libvirt/README.md). In short, on Fedora:

```bash
sudo dnf install @virtualization opentofu ansible-core
sudo usermod -aG libvirt "$USER"   # then log out and back in
cd opentofu/libvirt/kali && tofu init && tofu apply
eval "$(tofu output -raw ssh)"
```

To manage the VMs afterwards (`virsh`, the libvirt counterpart of Proxmox's `qm`), see [docs/libvirt-cli.md](docs/libvirt-cli.md).

### Windows host (Hyper-V)

To run the Hyper-V configurations, make sure the following are installed and enabled on your Windows host:

* **Hyper-V** (Enabled via Windows Features)
   ```ps1
   Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -All
   ```
* **Vagrant** (v2.x+) - Tested with v2.4.9
* **PowerShell**

---

## Getting Started

### Vagrant Environments (Windows)

For Vagrant environments, with Hyper-V as the provider, you need to run it as an **Administrator**.

1. Navigate to your target machine directory:
   ```ps1
   cd vagrant/hyper-v/kali
   ```
2. Provision and boot the machine:
   ```ps1
   # use --color for better output readability
   vagrant up
   ```
3. SSH into the box:
   ```ps1
   vagrant ssh
   ```

### OpenTofu Environments (Linux)

Follow the [step-by-step guide](opentofu/libvirt/README.md).

---

## Contributing

Feel free to fork the repository and submit pull requests for improvements, additional machine configurations, or new provider support. Please ensure that any contributions adhere to the existing code style and include appropriate documentation.

Before opening a pull request, run the same checks as CI:

```bash
tofu fmt -check -recursive
shellcheck $(git ls-files '*.sh')
ansible-playbook --syntax-check -i localhost, ansible/*.yml
```

## Resources

- [OpenTofu provider for Hyper-V](https://search.opentofu.org/provider/taliesins/hyperv/latest)
- [OpenTofu provider for libvirt](https://search.opentofu.org/provider/dmacvicar/libvirt/latest)
- [libvirt](https://libvirt.org/) / [Fedora virtualization guide](https://docs.fedoraproject.org/en-US/quick-docs/virtualization-getting-started/)
- [Vagrant](https://developer.hashicorp.com/vagrant/docs)
- [OpenTofu](https://opentofu.org/)

## License

Licensed under the [MIT](LICENSE) License.
