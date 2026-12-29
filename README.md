# Proxmox VM module for Terraform and OpenTofu

Creates one Linux VM on Proxmox VE by cloning a cloud-init template, using the [bpg/proxmox](https://github.com/bpg/terraform-provider-proxmox) provider.

It is built so that routine changes do not destroy data: moving to a new template or datastore never replaces an existing VM, and data disks do not depend on the order they are declared in.

## Usage

```hcl
module "vm" {
  source = "github.com/raffmon/terraform-proxmox-vm?ref=v0.1.0"

  name            = "web-01"
  node_name       = "pve01"
  template_id     = 9000
  datastore_id    = "local-lvm"
  username        = "admin"
  ssh_public_keys = [file("~/.ssh/id_ed25519.pub")]

  network_interfaces = [
    { bridge = "vmbr0" },
  ]
}
```

One module call creates one VM. For several, use `for_each` on the `module` block.

Complete configurations: [basic](examples/basic) and [complete](examples/complete), with static addresses, two interfaces and data disks.

## Template requirements

- It is a Linux image with cloud-init, on the same node as the VM.
- Its system disk is on `scsi0`, and `scsi1` onwards are free.
- The QEMU guest agent is installed. Otherwise set `agent_enabled = false`, or every plan and apply waits up to five minutes for it.

## Behavior to know about

**Changing `template_id` does nothing to an existing VM.** The template is used only at creation. To rebuild a VM from a new template, destroying its disks, run `terraform apply -replace=module.vm.proxmox_virtual_environment_vm.this`. See [ADR 0001](docs/adr/0001-template-applies-only-at-creation.md).

**Data disks are identified by name and slot.** Mount them by the `device_path` in the `data_disks` output, never by `/dev/sdX`, which can change between boots. See [ADR 0002](docs/adr/0002-data-disks-keyed-by-name-with-explicit-slot.md).

**`protection` protects data, not availability.** With it on, a destroy fails, but only after shutting the VM down. To destroy the VM, first apply `protection = false`.

**Disks only grow.** Proxmox VE cannot shrink them, so a smaller size fails on apply.

**With DHCP, `ipv4_address` can be null after the first apply.** That happens when another interface inside the guest reports an address first. Running `terraform apply -refresh-only` fills it in.

## Versioning

Releases follow [semantic versioning](https://semver.org). While the major version is 0, a minor release can contain breaking changes, so pin an exact version.

## Reference

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11.0 |
| <a name="requirement_proxmox"></a> [proxmox](#requirement\_proxmox) | >= 0.127.0, < 1.0.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_datastore_id"></a> [datastore\_id](#input\_datastore\_id) | Datastore for the system disk, the cloud-init drive and any data disk that does not set its own. Changing it moves the disks. | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | VM name, also used as its hostname. | `string` | n/a | yes |
| <a name="input_network_interfaces"></a> [network\_interfaces](#input\_network\_interfaces) | Network interfaces, in order. The first one is the primary interface, reported by the `ipv4_address` output.<br/><br/>- `bridge`: existing bridge on the node.<br/>- `vlan_id`: VLAN tag, from 1 to 4094.<br/>- `mac_address`: fixed MAC address. Generated when omitted.<br/>- `firewall`: apply Proxmox VE firewall rules to the interface.<br/>- `ipv4_address`: address in CIDR notation, or `dhcp`.<br/>- `ipv4_gateway`: default gateway. At most one interface can set it. | <pre>list(object({<br/>    bridge       = string<br/>    vlan_id      = optional(number)<br/>    mac_address  = optional(string)<br/>    firewall     = optional(bool, false)<br/>    ipv4_address = optional(string, "dhcp")<br/>    ipv4_gateway = optional(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_node_name"></a> [node\_name](#input\_node\_name) | Proxmox VE node that runs the VM. The template must be on this same node. | `string` | n/a | yes |
| <a name="input_ssh_public_keys"></a> [ssh\_public\_keys](#input\_ssh\_public\_keys) | OpenSSH public keys authorized for username. At least one is required, because no password is set. | `list(string)` | n/a | yes |
| <a name="input_template_id"></a> [template\_id](#input\_template\_id) | VM ID of the cloud-init-ready template to clone. Used only at creation: later changes are ignored, because applying them would replace the VM and destroy its disks. | `number` | n/a | yes |
| <a name="input_username"></a> [username](#input\_username) | Administrative user created by cloud-init. root is not accepted. | `string` | n/a | yes |
| <a name="input_agent_enabled"></a> [agent\_enabled](#input\_agent\_enabled) | Use the QEMU guest agent, which must be installed in the template. When false, the module does not wait for an address, and DHCP addresses are not reported. | `bool` | `true` | no |
| <a name="input_cpu_cores"></a> [cpu\_cores](#input\_cpu\_cores) | Number of CPU cores. | `number` | `2` | no |
| <a name="input_cpu_type"></a> [cpu\_type](#input\_cpu\_type) | Emulated CPU type. The default can migrate between different hosts; "host" exposes every feature of the node, including nested virtualization. | `string` | `"x86-64-v2-AES"` | no |
| <a name="input_cpu_units"></a> [cpu\_units](#input\_cpu\_units) | CPU weight relative to other VMs, applied only when they compete for CPU. When null, Proxmox VE uses its default. | `number` | `null` | no |
| <a name="input_data_disks"></a> [data\_disks](#input\_data\_disks) | Data disks, keyed by name. The name becomes the disk serial, so the guest finds it at `/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_<name>`.<br/><br/>- `slot`: SCSI position, from 1 to 30. Keep it for the life of the disk: changing it is not a safe way to move data.<br/>- `size`: size in GiB. It can only grow.<br/>- `datastore_id`: datastore for this disk. Defaults to the VM datastore.<br/>- `cache`: `none`, `directsync` or `writethrough`. Modes that can lose confirmed writes are rejected.<br/>- `ssd`: present the disk to the guest as an SSD.<br/>- `backup`: include the disk in Proxmox VE backups. | <pre>map(object({<br/>    slot         = number<br/>    size         = number<br/>    datastore_id = optional(string)<br/>    cache        = optional(string, "none")<br/>    ssd          = optional(bool, false)<br/>    backup       = optional(bool, true)<br/>  }))</pre> | `{}` | no |
| <a name="input_description"></a> [description](#input\_description) | Description shown in Proxmox VE. | `string` | `"Managed by Terraform"` | no |
| <a name="input_dns_servers"></a> [dns\_servers](#input\_dns\_servers) | DNS servers set through cloud-init. When empty, Proxmox VE uses the settings of the node. | `list(string)` | `[]` | no |
| <a name="input_memory"></a> [memory](#input\_memory) | Memory in MiB. | `number` | `2048` | no |
| <a name="input_pool_id"></a> [pool\_id](#input\_pool\_id) | Existing resource pool that receives the VM. | `string` | `null` | no |
| <a name="input_protection"></a> [protection](#input\_protection) | Make Proxmox VE refuse to remove the VM or its disks. A destroy still shuts the VM down before failing. | `bool` | `false` | no |
| <a name="input_start_on_boot"></a> [start\_on\_boot](#input\_start\_on\_boot) | Start the VM when the node boots. | `bool` | `true` | no |
| <a name="input_system_disk_size"></a> [system\_disk\_size](#input\_system\_disk\_size) | System disk size in GiB. It must be at least the size of the template disk, and it can only grow. | `number` | `20` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for the VM. Order and duplicates do not matter. | `list(string)` | `[]` | no |
| <a name="input_vm_id"></a> [vm\_id](#input\_vm\_id) | VM ID. When null, the provider picks a free one. | `number` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_data_disks"></a> [data\_disks](#output\_data\_disks) | Slot, size, datastore and stable guest device path of each data disk, keyed by name. |
| <a name="output_ipv4_address"></a> [ipv4\_address](#output\_ipv4\_address) | IPv4 address of the primary interface, without prefix. Null when it uses DHCP and the guest agent has not reported it. |
| <a name="output_ipv4_addresses"></a> [ipv4\_addresses](#output\_ipv4\_addresses) | IPv4 addresses reported by the guest agent, one list per guest interface, including loopback. |
| <a name="output_mac_addresses"></a> [mac\_addresses](#output\_mac\_addresses) | MAC address of each entry in network\_interfaces, in the same order. |
| <a name="output_name"></a> [name](#output\_name) | VM name and hostname. |
| <a name="output_node_name"></a> [node\_name](#output\_node\_name) | Node that runs the VM. |
| <a name="output_vm_id"></a> [vm\_id](#output\_vm\_id) | VM ID in Proxmox VE. |
<!-- END_TF_DOCS -->

## Development

```sh
tofu init && tofu test   # or: terraform init && terraform test
tofu fmt -recursive
tflint --recursive
terraform-docs .         # updates the reference above
```

Tests use a mocked provider, so they need no Proxmox VE server.

Commits follow [Conventional Commits](https://www.conventionalcommits.org) with a scope. Once CI passes on `main`, `fix` releases a patch and `feat` a minor version; `!`, as in `feat(disks)!: ...`, marks a breaking change.

## License

[Apache-2.0](LICENSE)
