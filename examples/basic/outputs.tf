output "ipv4_address" {
  description = "Address assigned by DHCP."
  value       = module.vm.ipv4_address
}
