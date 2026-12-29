output "vm_id" {
  description = "VM ID in Proxmox VE."
  value       = proxmox_virtual_environment_vm.this.vm_id
}

output "name" {
  description = "VM name and hostname."
  value       = proxmox_virtual_environment_vm.this.name
}

output "node_name" {
  description = "Node that runs the VM."
  value       = proxmox_virtual_environment_vm.this.node_name
}

output "ipv4_address" {
  description = "IPv4 address of the primary interface, without prefix. Null when it uses DHCP and the guest agent has not reported it."
  value       = local.ipv4_address
}

output "ipv4_addresses" {
  description = "IPv4 addresses reported by the guest agent, one list per guest interface, including loopback."
  value       = proxmox_virtual_environment_vm.this.ipv4_addresses
}

output "mac_addresses" {
  description = "MAC address of each entry in network_interfaces, in the same order."
  value       = proxmox_virtual_environment_vm.this.network_device[*].mac_address
}

output "data_disks" {
  description = "Slot, size, datastore and stable guest device path of each data disk, keyed by name."
  value = {
    for name, disk in var.data_disks : name => {
      slot         = disk.slot
      size         = disk.size
      datastore_id = coalesce(disk.datastore_id, var.datastore_id)
      device_path  = "/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_${name}"
    }
  }
}
