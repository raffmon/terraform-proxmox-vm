module "vm" {
  source = "../../"

  name         = "db-01"
  description  = "PostgreSQL"
  node_name    = "pve01"
  template_id  = 9000
  datastore_id = "local-lvm"
  vm_id        = 101
  pool_id      = "managed"
  tags         = ["database", "production"]

  cpu_cores        = 4
  cpu_type         = "x86-64-v3"
  cpu_units        = 150
  memory           = 8192
  system_disk_size = 40

  data_disks = {
    pgdata   = { slot = 1, size = 200, ssd = true }
    pgbackup = { slot = 2, size = 300, datastore_id = "slow", backup = false }
  }

  network_interfaces = [
    {
      bridge       = "vmbr0"
      vlan_id      = 30
      ipv4_address = "192.0.2.10/24"
      ipv4_gateway = "192.0.2.1"
    },
    {
      bridge       = "vmbr1"
      ipv4_address = "198.51.100.10/24"
    },
  ]
  dns_servers = ["192.0.2.53"]

  username        = "admin"
  ssh_public_keys = [var.ssh_public_key]

  # The data disks hold data that exists nowhere else.
  protection = true
}
