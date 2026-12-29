terraform {
  required_version = ">= 1.11.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.127.0, < 1.0.0"
    }
  }
}

# Set PROXMOX_VE_ENDPOINT and PROXMOX_VE_API_TOKEN in the environment.
provider "proxmox" {}
