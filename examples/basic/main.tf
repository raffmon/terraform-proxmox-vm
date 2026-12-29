module "vm" {
  source = "../../"

  name            = "web-01"
  node_name       = "pve01"
  template_id     = 9000
  datastore_id    = "local-lvm"
  username        = "admin"
  ssh_public_keys = [var.ssh_public_key]

  network_interfaces = [
    { bridge = "vmbr0" },
  ]
}
