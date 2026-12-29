mock_provider "proxmox" {
  mock_resource "proxmox_virtual_environment_vm" {
    # What the guest agent reports on a VM that also runs Docker: loopback and
    # docker0 come before the real interface.
    defaults = {
      mac_addresses  = ["00:00:00:00:00:00", "02:42:AC:11:00:01", "BC:24:11:00:00:01"]
      ipv4_addresses = [["127.0.0.1"], ["172.17.0.1"], ["169.254.10.1", "192.0.2.77"]]
    }
  }
}

variables {
  name            = "test-01"
  node_name       = "pve01"
  template_id     = 9000
  datastore_id    = "local-lvm"
  username        = "admin"
  ssh_public_keys = ["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA test"]
  network_interfaces = [
    { bridge = "vmbr0" },
  ]
}

run "minimal_vm_is_a_full_clone_of_the_template" {
  command = plan

  assert {
    condition = (
      proxmox_virtual_environment_vm.this.clone[0].vm_id == 9000 &&
      proxmox_virtual_environment_vm.this.clone[0].full &&
      proxmox_virtual_environment_vm.this.clone[0].datastore_id == "local-lvm"
    )
    error_message = "The VM must be a full clone of the template, stored in datastore_id."
  }
}

run "defaults" {
  command = plan

  assert {
    condition = (
      proxmox_virtual_environment_vm.this.cpu[0].cores == 2 &&
      proxmox_virtual_environment_vm.this.cpu[0].type == "x86-64-v2-AES" &&
      proxmox_virtual_environment_vm.this.memory[0].dedicated == 2048 &&
      proxmox_virtual_environment_vm.this.disk[0].size == 20
    )
    error_message = "Defaults must be 2 cores, x86-64-v2-AES, 2048 MiB and 20 GiB."
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.on_boot &&
      !proxmox_virtual_environment_vm.this.protection &&
      length(proxmox_virtual_environment_vm.this.disk) == 1
    )
    error_message = "By default the VM starts on boot, is unprotected and has only the system disk."
  }
  assert {
    condition     = proxmox_virtual_environment_vm.this.initialization[0].ip_config[0].ipv4[0].address == "dhcp"
    error_message = "Interfaces must default to DHCP."
  }
}

run "iothread_has_the_controller_it_needs" {
  command = plan

  assert {
    condition = (
      proxmox_virtual_environment_vm.this.scsi_hardware == "virtio-scsi-single" &&
      proxmox_virtual_environment_vm.this.disk[0].iothread
    )
    error_message = "iothread only works with virtio-scsi-single, so the module must not rely on the template for it."
  }
}

run "cpu_memory_and_metadata" {
  command = plan
  variables {
    vm_id         = 101
    description   = "Example"
    pool_id       = "managed"
    tags          = ["web", "example", "web"]
    cpu_cores     = 4
    cpu_type      = "host"
    cpu_units     = 50
    memory        = 8192
    protection    = true
    start_on_boot = false
    dns_servers   = ["192.0.2.53"]
  }

  assert {
    condition = (
      proxmox_virtual_environment_vm.this.vm_id == 101 &&
      proxmox_virtual_environment_vm.this.description == "Example" &&
      proxmox_virtual_environment_vm.this.pool_id == "managed" &&
      proxmox_virtual_environment_vm.this.protection &&
      !proxmox_virtual_environment_vm.this.on_boot
    )
    error_message = "Identity and lifecycle settings must reach the VM."
  }
  assert {
    condition     = proxmox_virtual_environment_vm.this.tags == tolist(["example", "web"])
    error_message = "Tags must be sorted and unique; Proxmox sorts them and would report drift."
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.cpu[0].cores == 4 &&
      proxmox_virtual_environment_vm.this.cpu[0].type == "host" &&
      proxmox_virtual_environment_vm.this.cpu[0].units == 50 &&
      proxmox_virtual_environment_vm.this.memory[0].dedicated == 8192
    )
    error_message = "CPU and memory settings must reach the VM."
  }
  assert {
    condition     = proxmox_virtual_environment_vm.this.initialization[0].dns[0].servers == tolist(["192.0.2.53"])
    error_message = "DNS servers must reach cloud-init."
  }
}

run "each_interface_gets_its_own_address" {
  command = plan
  variables {
    network_interfaces = [
      { bridge = "vmbr0", vlan_id = 30, firewall = true, ipv4_address = "192.0.2.10/24", ipv4_gateway = "192.0.2.1" },
      { bridge = "vmbr1", mac_address = "BC:24:11:00:00:02", ipv4_address = "198.51.100.10/24" },
    ]
  }

  assert {
    condition = (
      proxmox_virtual_environment_vm.this.network_device[0].bridge == "vmbr0" &&
      proxmox_virtual_environment_vm.this.network_device[0].vlan_id == 30 &&
      proxmox_virtual_environment_vm.this.network_device[0].firewall &&
      proxmox_virtual_environment_vm.this.network_device[1].bridge == "vmbr1" &&
      proxmox_virtual_environment_vm.this.network_device[1].mac_address == "BC:24:11:00:00:02"
    )
    error_message = "Network devices must follow the declared order."
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.initialization[0].ip_config[0].ipv4[0].address == "192.0.2.10/24" &&
      proxmox_virtual_environment_vm.this.initialization[0].ip_config[0].ipv4[0].gateway == "192.0.2.1" &&
      proxmox_virtual_environment_vm.this.initialization[0].ip_config[1].ipv4[0].address == "198.51.100.10/24"
    )
    error_message = "Each address must land on the interface it was declared on."
  }
}

run "data_disks_use_their_declared_slot" {
  command = plan
  variables {
    data_disks = {
      # Sorts before "pgdata" but sits in a later slot.
      backup = { slot = 5, size = 300, datastore_id = "slow", backup = false }
      pgdata = { slot = 1, size = 200, ssd = true }
    }
  }

  assert {
    condition = (
      proxmox_virtual_environment_vm.this.disk[1].interface == "scsi1" &&
      proxmox_virtual_environment_vm.this.disk[1].serial == "pgdata" &&
      proxmox_virtual_environment_vm.this.disk[1].size == 200 &&
      proxmox_virtual_environment_vm.this.disk[1].datastore_id == "local-lvm" &&
      proxmox_virtual_environment_vm.this.disk[1].ssd &&
      proxmox_virtual_environment_vm.this.disk[1].backup
    )
    error_message = "pgdata must sit in scsi1, on the VM datastore, with its name as serial."
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.disk[2].interface == "scsi5" &&
      proxmox_virtual_environment_vm.this.disk[2].serial == "backup" &&
      proxmox_virtual_environment_vm.this.disk[2].size == 300 &&
      proxmox_virtual_environment_vm.this.disk[2].datastore_id == "slow" &&
      !proxmox_virtual_environment_vm.this.disk[2].backup
    )
    error_message = "backup must sit in scsi5, on its own datastore, outside vzdump."
  }
  assert {
    condition     = [for d in proxmox_virtual_environment_vm.this.disk : d.interface] == ["scsi0", "scsi1", "scsi5"]
    error_message = "Disks must be ordered by slot, so that adding one does not show the others as changed."
  }
  assert {
    condition     = output.data_disks["pgdata"].device_path == "/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_pgdata"
    error_message = "The output must tell the guest where to find the disk."
  }
}

run "removing_a_data_disk_leaves_the_others_in_place" {
  command = plan
  variables {
    data_disks = {
      backup = { slot = 5, size = 300 }
    }
  }

  assert {
    condition = (
      length(proxmox_virtual_environment_vm.this.disk) == 2 &&
      proxmox_virtual_environment_vm.this.disk[1].interface == "scsi5" &&
      proxmox_virtual_environment_vm.this.disk[1].serial == "backup"
    )
    error_message = "A remaining disk must keep its slot when another one is removed."
  }
}

run "agent_can_be_disabled" {
  command = plan
  variables {
    agent_enabled = false
  }

  assert {
    condition = (
      !proxmox_virtual_environment_vm.this.agent[0].enabled &&
      length(proxmox_virtual_environment_vm.this.agent[0].wait_for_ip) == 0
    )
    error_message = "Without the agent the module must not wait for an IP address."
  }
}

run "static_address_is_known_before_apply" {
  command = plan
  variables {
    network_interfaces = [{ bridge = "vmbr0", ipv4_address = "192.0.2.10/24", ipv4_gateway = "192.0.2.1" }]
  }

  assert {
    condition     = output.ipv4_address == "192.0.2.10"
    error_message = "A static address must be reported without its prefix and without the agent."
  }
}

run "dhcp_address_comes_from_the_first_interface" {
  command = apply
  variables {
    # Lowercase on purpose: the agent may report another case.
    network_interfaces = [{ bridge = "vmbr0", mac_address = "bc:24:11:00:00:01" }]
  }

  assert {
    condition     = output.ipv4_address == "192.0.2.77"
    error_message = "The address must be matched by MAC, skipping loopback, docker0 and link-local addresses."
  }
}
