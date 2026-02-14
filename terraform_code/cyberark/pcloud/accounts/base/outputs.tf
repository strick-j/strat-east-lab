# =====================================================================
# Account Information Outputs
# =====================================================================
output "default_ssh_key_id" {
  value       = idsec_pcloud_account.default_ssh_key_mapping.account_id
  description = "The account id of the default ssh key used in provisioning"
}

output "default_ssh_key_name" {
  value       = idsec_pcloud_account.default_ssh_key_mapping.name
  description = "The account name of the default ssh key used in provisioning"
}

output "default_win_local_admin_id" {
  value       = idsec_pcloud_account.default_win_local_admin.account_id
  description = "The account id of the default Windows local admin used in provisioning"
}

output "default_win_local_admin_name" {
  value       = idsec_pcloud_account.default_win_local_admin.name
  description = "The account name of the default Windows local admin used in provisioning"
}