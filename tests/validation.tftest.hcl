mock_provider "proxmox" {}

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

run "reject_name_with_dots" {
  command = plan
  variables {
    name = "web.example.com"
  }
  expect_failures = [var.name]
}

run "reject_blank_node_name" {
  command = plan
  variables {
    node_name = " "
  }
  expect_failures = [var.node_name]
}

run "reject_template_id_below_100" {
  command = plan
  variables {
    template_id = 99
  }
  expect_failures = [var.template_id]
}

run "reject_blank_datastore_id" {
  command = plan
  variables {
    datastore_id = ""
  }
  expect_failures = [var.datastore_id]
}

run "reject_vm_id_equal_to_template_id" {
  command = plan
  variables {
    vm_id = 9000
  }
  expect_failures = [var.vm_id]
}

run "reject_fractional_vm_id" {
  command = plan
  variables {
    vm_id = 100.5
  }
  expect_failures = [var.vm_id]
}

run "reject_invalid_pool_id" {
  command = plan
  variables {
    pool_id = "../other"
  }
  expect_failures = [var.pool_id]
}

run "reject_uppercase_tag" {
  command = plan
  variables {
    tags = ["Web"]
  }
  expect_failures = [var.tags]
}

run "reject_fractional_cpu_cores" {
  command = plan
  variables {
    cpu_cores = 1.5
  }
  expect_failures = [var.cpu_cores]
}

run "reject_blank_cpu_type" {
  command = plan
  variables {
    cpu_type = ""
  }
  expect_failures = [var.cpu_type]
}

run "reject_cpu_units_out_of_range" {
  command = plan
  variables {
    cpu_units = 0
  }
  expect_failures = [var.cpu_units]
}

run "reject_too_little_memory" {
  command = plan
  variables {
    memory = 256
  }
  expect_failures = [var.memory]
}

run "reject_fractional_system_disk_size" {
  command = plan
  variables {
    system_disk_size = 20.5
  }
  expect_failures = [var.system_disk_size]
}

run "reject_root_username" {
  command = plan
  variables {
    username = "root"
  }
  expect_failures = [var.username]
}

run "reject_no_ssh_key" {
  command = plan
  variables {
    ssh_public_keys = []
  }
  expect_failures = [var.ssh_public_keys]
}

run "reject_private_ssh_key" {
  command = plan
  variables {
    ssh_public_keys = ["-----BEGIN OPENSSH PRIVATE KEY-----"]
  }
  expect_failures = [var.ssh_public_keys]
}

run "reject_dns_server_with_prefix" {
  command = plan
  variables {
    dns_servers = ["192.0.2.53/24"]
  }
  expect_failures = [var.dns_servers]
}

run "reject_no_network_interface" {
  command = plan
  variables {
    network_interfaces = []
  }
  expect_failures = [var.network_interfaces]
}

run "reject_blank_bridge" {
  command = plan
  variables {
    network_interfaces = [{ bridge = "" }]
  }
  expect_failures = [var.network_interfaces]
}

run "reject_reserved_vlan" {
  command = plan
  variables {
    network_interfaces = [{ bridge = "vmbr0", vlan_id = 4095 }]
  }
  expect_failures = [var.network_interfaces]
}

run "reject_invalid_mac_address" {
  command = plan
  variables {
    network_interfaces = [{ bridge = "vmbr0", mac_address = "not-a-mac" }]
  }
  expect_failures = [var.network_interfaces]
}

run "reject_dhcp_with_gateway" {
  command = plan
  variables {
    network_interfaces = [{ bridge = "vmbr0", ipv4_gateway = "192.0.2.1" }]
  }
  expect_failures = [var.network_interfaces]
}

run "reject_address_without_prefix" {
  command = plan
  variables {
    network_interfaces = [{ bridge = "vmbr0", ipv4_address = "192.0.2.10" }]
  }
  expect_failures = [var.network_interfaces]
}

run "reject_ipv6_in_ipv4_address" {
  command = plan
  variables {
    network_interfaces = [{ bridge = "vmbr0", ipv4_address = "2001:db8::1/64" }]
  }
  expect_failures = [var.network_interfaces]
}

run "reject_invalid_gateway" {
  command = plan
  variables {
    network_interfaces = [{ bridge = "vmbr0", ipv4_address = "192.0.2.10/24", ipv4_gateway = "gateway" }]
  }
  expect_failures = [var.network_interfaces]
}

run "reject_two_gateways" {
  command = plan
  variables {
    network_interfaces = [
      { bridge = "vmbr0", ipv4_address = "192.0.2.10/24", ipv4_gateway = "192.0.2.1" },
      { bridge = "vmbr1", ipv4_address = "198.51.100.10/24", ipv4_gateway = "198.51.100.1" },
    ]
  }
  expect_failures = [var.network_interfaces]
}

run "reject_disk_name_too_long_for_a_serial" {
  command = plan
  variables {
    data_disks = { this-name-is-too-long = { slot = 1, size = 10 } }
  }
  expect_failures = [var.data_disks]
}

run "reject_system_disk_slot" {
  command = plan
  variables {
    data_disks = { pgdata = { slot = 0, size = 10 } }
  }
  expect_failures = [var.data_disks]
}

run "reject_slot_out_of_range" {
  command = plan
  variables {
    data_disks = { pgdata = { slot = 31, size = 10 } }
  }
  expect_failures = [var.data_disks]
}

run "reject_duplicate_slot" {
  command = plan
  variables {
    data_disks = {
      pgdata = { slot = 1, size = 10 }
      backup = { slot = 1, size = 10 }
    }
  }
  expect_failures = [var.data_disks]
}

run "reject_fractional_disk_size" {
  command = plan
  variables {
    data_disks = { pgdata = { slot = 1, size = 1.5 } }
  }
  expect_failures = [var.data_disks]
}

run "reject_unsafe_disk_cache" {
  command = plan
  variables {
    data_disks = { pgdata = { slot = 1, size = 10, cache = "writeback" } }
  }
  expect_failures = [var.data_disks]
}
