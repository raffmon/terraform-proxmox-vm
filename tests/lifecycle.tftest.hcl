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

run "create_before_template_change" {
  command = apply
}

run "template_and_datastore_changes_do_not_replace_the_vm" {
  command = plan
  variables {
    template_id  = 9001
    datastore_id = "other"
  }

  assert {
    condition = (
      proxmox_virtual_environment_vm.this.clone[0].vm_id == 9000 &&
      proxmox_virtual_environment_vm.this.clone[0].datastore_id == "local-lvm"
    )
    error_message = "Any change to clone replaces the VM and destroys its disks, so it must be ignored after creation."
  }
  assert {
    condition     = proxmox_virtual_environment_vm.this.disk[0].datastore_id == "other"
    error_message = "A datastore change must still move the system disk."
  }
}
