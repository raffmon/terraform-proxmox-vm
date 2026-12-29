locals {
  # The provider plans disks by position. Ordering them by slot keeps existing
  # disks out of the plan when one is added in a later slot.
  data_disks_by_slot = {
    for name, disk in var.data_disks : format("%02d", disk.slot) => merge(disk, { name = name })
  }

  # The primary interface is the first one declared.
  primary_interface = var.network_interfaces[0]

  # Addresses are matched by MAC because the agent also reports loopback and
  # interfaces created inside the guest, such as docker0.
  primary_agent_ipv4_addresses = flatten([
    for index, mac in proxmox_virtual_environment_vm.this.mac_addresses : [
      for address in try(proxmox_virtual_environment_vm.this.ipv4_addresses[index], []) : address
      if !startswith(address, "169.254.")
    ]
    if lower(mac) == try(lower(proxmox_virtual_environment_vm.this.network_device[0].mac_address), null)
  ])

  ipv4_address = (
    local.primary_interface.ipv4_address == "dhcp"
    ? try(local.primary_agent_ipv4_addresses[0], null)
    : split("/", local.primary_interface.ipv4_address)[0]
  )
}

resource "proxmox_virtual_environment_vm" "this" {
  name        = var.name
  description = var.description
  node_name   = var.node_name
  vm_id       = var.vm_id
  pool_id     = var.pool_id
  # Proxmox stores tags sorted; any other order shows up as drift.
  tags       = sort(distinct(var.tags))
  on_boot    = var.start_on_boot
  protection = var.protection

  # iothread is silently ineffective with any other controller.
  scsi_hardware = "virtio-scsi-single"

  clone {
    vm_id        = var.template_id
    datastore_id = var.datastore_id
    full         = true
  }

  operating_system {
    type = "l26"
  }

  cpu {
    cores = var.cpu_cores
    type  = var.cpu_type
    units = var.cpu_units
  }

  memory {
    dedicated = var.memory
  }

  agent {
    enabled = var.agent_enabled
    timeout = "5m"

    dynamic "wait_for_ip" {
      for_each = var.agent_enabled ? [true] : []
      content {
        ipv4 = true
      }
    }
  }

  disk {
    interface    = "scsi0"
    datastore_id = var.datastore_id
    size         = var.system_disk_size
    iothread     = true
    discard      = "on"
  }

  dynamic "disk" {
    for_each = local.data_disks_by_slot
    content {
      interface    = "scsi${disk.value.slot}"
      datastore_id = coalesce(disk.value.datastore_id, var.datastore_id)
      size         = disk.value.size
      serial       = disk.value.name
      cache        = disk.value.cache
      ssd          = disk.value.ssd
      backup       = disk.value.backup
      iothread     = true
      discard      = "on"
    }
  }

  dynamic "network_device" {
    for_each = var.network_interfaces
    content {
      bridge      = network_device.value.bridge
      vlan_id     = network_device.value.vlan_id
      mac_address = network_device.value.mac_address
      firewall    = network_device.value.firewall
    }
  }

  initialization {
    datastore_id = var.datastore_id

    dynamic "ip_config" {
      for_each = var.network_interfaces
      content {
        ipv4 {
          address = ip_config.value.ipv4_address
          gateway = ip_config.value.ipv4_gateway
        }
      }
    }

    dynamic "dns" {
      for_each = length(var.dns_servers) > 0 ? [true] : []
      content {
        servers = var.dns_servers
      }
    }

    user_account {
      username = var.username
      keys     = [for key in var.ssh_public_keys : trimspace(key)]
    }
  }

  lifecycle {
    # Any change to clone replaces the VM and destroys its data disks.
    # See docs/adr/0001-template-applies-only-at-creation.md.
    ignore_changes = [clone]
  }
}
