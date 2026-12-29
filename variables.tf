variable "name" {
  description = "VM name, also used as its hostname."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.name))
    error_message = "name must be a hostname of up to 63 lowercase letters, digits or hyphens, without dots."
  }
}

variable "node_name" {
  description = "Proxmox VE node that runs the VM. The template must be on this same node."
  type        = string
  nullable    = false

  validation {
    condition     = trimspace(var.node_name) != ""
    error_message = "node_name must not be blank."
  }
}

variable "template_id" {
  description = "VM ID of the cloud-init-ready template to clone. Used only at creation: later changes are ignored, because applying them would replace the VM and destroy its disks."
  type        = number
  nullable    = false

  validation {
    condition     = var.template_id >= 100 && var.template_id <= 999999999 && floor(var.template_id) == var.template_id
    error_message = "template_id must be an integer between 100 and 999999999."
  }
}

variable "datastore_id" {
  description = "Datastore for the system disk, the cloud-init drive and any data disk that does not set its own. Changing it moves the disks."
  type        = string
  nullable    = false

  validation {
    condition     = trimspace(var.datastore_id) != ""
    error_message = "datastore_id must not be blank."
  }
}

variable "vm_id" {
  description = "VM ID. When null, the provider picks a free one."
  type        = number
  default     = null

  validation {
    condition = var.vm_id == null ? true : (
      var.vm_id >= 100 && var.vm_id <= 999999999 && floor(var.vm_id) == var.vm_id && var.vm_id != var.template_id
    )
    error_message = "vm_id must be an integer between 100 and 999999999, different from template_id."
  }
}

variable "description" {
  description = "Description shown in Proxmox VE."
  type        = string
  default     = "Managed by Terraform"
  nullable    = false
}

variable "pool_id" {
  description = "Existing resource pool that receives the VM."
  type        = string
  default     = null

  validation {
    condition     = var.pool_id == null ? true : can(regex("^[A-Za-z0-9][A-Za-z0-9_.-]*(/[A-Za-z0-9][A-Za-z0-9_.-]*){0,2}$", var.pool_id))
    error_message = "pool_id must contain only letters, digits, dots, underscores or hyphens, with up to three levels separated by slashes."
  }
}

variable "tags" {
  description = "Tags for the VM. Order and duplicates do not matter."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for tag in var.tags : can(regex("^[a-z0-9_][a-z0-9_.+-]*$", tag))])
    error_message = "tags must contain only lowercase letters, digits, underscores, dots, plus signs or hyphens."
  }
}

variable "cpu_cores" {
  description = "Number of CPU cores."
  type        = number
  default     = 2
  nullable    = false

  validation {
    condition     = var.cpu_cores >= 1 && floor(var.cpu_cores) == var.cpu_cores
    error_message = "cpu_cores must be a positive integer."
  }
}

variable "cpu_type" {
  description = "Emulated CPU type. The default can migrate between different hosts; \"host\" exposes every feature of the node, including nested virtualization."
  type        = string
  default     = "x86-64-v2-AES"
  nullable    = false

  validation {
    condition     = trimspace(var.cpu_type) != ""
    error_message = "cpu_type must not be blank."
  }
}

variable "cpu_units" {
  description = "CPU weight relative to other VMs, applied only when they compete for CPU. When null, Proxmox VE uses its default."
  type        = number
  default     = null

  validation {
    condition     = var.cpu_units == null ? true : var.cpu_units >= 1 && var.cpu_units <= 262144 && floor(var.cpu_units) == var.cpu_units
    error_message = "cpu_units must be an integer between 1 and 262144."
  }
}

variable "memory" {
  description = "Memory in MiB."
  type        = number
  default     = 2048
  nullable    = false

  validation {
    condition     = var.memory >= 512 && floor(var.memory) == var.memory
    error_message = "memory must be an integer of at least 512 MiB."
  }
}

variable "system_disk_size" {
  description = "System disk size in GiB. It must be at least the size of the template disk, and it can only grow."
  type        = number
  default     = 20
  nullable    = false

  validation {
    condition     = var.system_disk_size >= 1 && floor(var.system_disk_size) == var.system_disk_size
    error_message = "system_disk_size must be a positive integer."
  }
}

variable "data_disks" {
  description = <<-EOT
    Data disks, keyed by name. The name becomes the disk serial, so the guest finds it at `/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_<name>`.

    - `slot`: SCSI position, from 1 to 30. Keep it for the life of the disk: changing it is not a safe way to move data.
    - `size`: size in GiB. It can only grow.
    - `datastore_id`: datastore for this disk. Defaults to the VM datastore.
    - `cache`: `none`, `directsync` or `writethrough`. Modes that can lose confirmed writes are rejected.
    - `ssd`: present the disk to the guest as an SSD.
    - `backup`: include the disk in Proxmox VE backups.
  EOT
  type = map(object({
    slot         = number
    size         = number
    datastore_id = optional(string)
    cache        = optional(string, "none")
    ssd          = optional(bool, false)
    backup       = optional(bool, true)
  }))
  default  = {}
  nullable = false

  # QEMU truncates serials longer than 20 characters.
  validation {
    condition     = alltrue([for name in keys(var.data_disks) : can(regex("^[a-z0-9][a-z0-9-]{0,19}$", name))])
    error_message = "data_disks names must have up to 20 lowercase letters, digits or hyphens."
  }
  validation {
    condition     = alltrue([for disk in var.data_disks : disk.slot >= 1 && disk.slot <= 30 && floor(disk.slot) == disk.slot])
    error_message = "data_disks slot must be an integer between 1 and 30; slot 0 is the system disk."
  }
  validation {
    condition     = length(distinct([for disk in var.data_disks : disk.slot])) == length(var.data_disks)
    error_message = "data_disks slots must be unique."
  }
  validation {
    condition     = alltrue([for disk in var.data_disks : disk.size >= 1 && floor(disk.size) == disk.size])
    error_message = "data_disks size must be a positive integer."
  }
  validation {
    condition     = alltrue([for disk in var.data_disks : contains(["none", "directsync", "writethrough"], disk.cache)])
    error_message = "data_disks cache must be none, directsync or writethrough."
  }
}

variable "network_interfaces" {
  description = <<-EOT
    Network interfaces, in order. The first one is the primary interface, reported by the `ipv4_address` output.

    - `bridge`: existing bridge on the node.
    - `vlan_id`: VLAN tag, from 1 to 4094.
    - `mac_address`: fixed MAC address. Generated when omitted.
    - `firewall`: apply Proxmox VE firewall rules to the interface.
    - `ipv4_address`: address in CIDR notation, or `dhcp`.
    - `ipv4_gateway`: default gateway. At most one interface can set it.
  EOT
  type = list(object({
    bridge       = string
    vlan_id      = optional(number)
    mac_address  = optional(string)
    firewall     = optional(bool, false)
    ipv4_address = optional(string, "dhcp")
    ipv4_gateway = optional(string)
  }))
  nullable = false

  validation {
    condition     = length(var.network_interfaces) > 0
    error_message = "network_interfaces must have at least one interface."
  }
  validation {
    condition     = alltrue([for nic in var.network_interfaces : trimspace(nic.bridge) != ""])
    error_message = "network_interfaces bridge must not be blank."
  }
  validation {
    condition = alltrue([
      for nic in var.network_interfaces :
      nic.vlan_id == null ? true : nic.vlan_id >= 1 && nic.vlan_id <= 4094 && floor(nic.vlan_id) == nic.vlan_id
    ])
    error_message = "network_interfaces vlan_id must be an integer between 1 and 4094."
  }
  validation {
    condition = alltrue([
      for nic in var.network_interfaces :
      nic.mac_address == null ? true : can(regex("^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}$", nic.mac_address))
    ])
    error_message = "network_interfaces mac_address must look like BC:24:11:00:00:01."
  }
  validation {
    condition     = alltrue([for nic in var.network_interfaces : nic.ipv4_address == "dhcp" || can(cidrnetmask(nic.ipv4_address))])
    error_message = "network_interfaces ipv4_address must be an IPv4 address in CIDR notation, or dhcp."
  }
  validation {
    condition = alltrue([
      for nic in var.network_interfaces :
      nic.ipv4_gateway == null ? true : nic.ipv4_address != "dhcp" && can(cidrnetmask("${nic.ipv4_gateway}/32"))
    ])
    error_message = "network_interfaces ipv4_gateway must be an IPv4 address, and cannot be combined with dhcp."
  }
  validation {
    condition     = length([for nic in var.network_interfaces : nic if nic.ipv4_gateway != null]) <= 1
    error_message = "Only one of the network_interfaces can set ipv4_gateway."
  }
}

variable "dns_servers" {
  description = "DNS servers set through cloud-init. When empty, Proxmox VE uses the settings of the node."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for server in var.dns_servers : !strcontains(server, "/") && can(cidrhost("${server}/32", 0))])
    error_message = "dns_servers must contain IP addresses without a prefix."
  }
}

variable "username" {
  description = "Administrative user created by cloud-init. root is not accepted."
  type        = string
  nullable    = false

  validation {
    condition     = var.username != "root" && can(regex("^[a-z_][a-z0-9_-]{0,31}$", var.username))
    error_message = "username must be a valid Linux user name other than root."
  }
}

variable "ssh_public_keys" {
  description = "OpenSSH public keys authorized for username. At least one is required, because no password is set."
  type        = list(string)
  nullable    = false

  validation {
    condition = length(var.ssh_public_keys) > 0 && alltrue([
      for key in var.ssh_public_keys :
      can(regex("^(sk-)?(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(256|384|521))(@openssh\\.com)? [A-Za-z0-9+/]+={0,2}( [^\r\n]*)?$", trimspace(key)))
    ])
    error_message = "ssh_public_keys must contain at least one OpenSSH public key, and never a private key."
  }
}

variable "start_on_boot" {
  description = "Start the VM when the node boots."
  type        = bool
  default     = true
  nullable    = false
}

variable "protection" {
  description = "Make Proxmox VE refuse to remove the VM or its disks. A destroy still shuts the VM down before failing."
  type        = bool
  default     = false
  nullable    = false
}

variable "agent_enabled" {
  description = "Use the QEMU guest agent, which must be installed in the template. When false, the module does not wait for an address, and DHCP addresses are not reported."
  type        = bool
  default     = true
  nullable    = false
}
