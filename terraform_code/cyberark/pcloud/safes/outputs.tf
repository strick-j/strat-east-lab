# =====================================================================
# Safe outputs for reference in other modules
# =====================================================================
output "safe_names" {
  description = "Map of safe keys to their safe names"
  value       = { for k, v in idsec_pcloud_safe.safes : k => v.safe_name }
}

output "safes" {
  value = {
    for safe_key, safe in idsec_pcloud_safe.safes :
    safe_key => {
      safe_id        = safe.safe_id
      safe_name      = safe.safe_name
      description    = safe.description
      retention_days = safe.number_of_days_retention
    }
  }
}

output "default_credentials_safe" {
  value = {
    safe_id        = idsec_pcloud_safe.default_credentials_safe.safe_id
    safe_name      = idsec_pcloud_safe.default_credentials_safe.safe_name
    description    = idsec_pcloud_safe.default_credentials_safe.description
    retention_days = idsec_pcloud_safe.default_credentials_safe.number_of_days_retention
  }
}
