# =====================================================================
# Remote State - Safes
# =====================================================================
data "terraform_remote_state" "safes" {
  backend = "s3"
  config = {
    region = var.aws_region
    bucket = var.statefile_bucket_name
    key    = "terraform/cyberark/pcloud/safes/terraform.tfstate"
  }
}

# =====================================================================
# Add default SSH Key to Default Cred Safe
# =====================================================================
resource "idsec_pcloud_account" "default_ssh_key_mapping" {
  name                         = "${lower(var.alias)}-provisioning-sshkey"
  platform_id                  = "UnixSSHKeys"
  username                     = "OS Dependency - Do Not Use"
  address                      = "OS Dependency - Do Not Use"
  secret                       = file("${path.module}/../../../../aws/.ssh/default_ssh_key.pem")
  automatic_management_enabled = false
  manual_management_reason     = "Account is used in default provisioning workflow"
  safe_name                    = data.terraform_remote_state.safes.outputs.default_credentials_safe.safe_name

  depends_on = [data.terraform_remote_state.safes]
}

# =====================================================================
# Generate Default Windows Local Admin and add to Default Cred Safe
# =====================================================================
resource "random_password" "win_local_password" {
  length           = 32
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "idsec_pcloud_account" "default_win_local_admin" {
  name                         = "${lower(var.alias)}-provisioning-winlocaladmin"
  platform_id                  = "WinServerLocal"
  username                     = "Administrator"
  address                      = "OS Dependency - Do Not Use"
  secret                       = random_password.win_local_password.result
  automatic_management_enabled = false
  manual_management_reason     = "Account is used in default provisioning workflow"
  safe_name                    = data.terraform_remote_state.safes.outputs.default_credentials_safe.safe_name

  depends_on = [data.terraform_remote_state.safes]
}
