# =====================================================================
# Remote State - Identity Roles
# =====================================================================
data "terraform_remote_state" "identity_roles" {
  backend = "s3"
  config = {
    region = var.aws_region
    bucket = var.statefile_bucket_name
    key    = "terraform/cyberark/identity/roles/terraform.tfstate"
  }
}

# =====================================================================
# CyberArk Identity User Creation
# =====================================================================
resource "idsec_identity_user" "users" {
  for_each = { for user in var.users : join(".", [user.first_name, user.last_name]) => user }

  username          = "${lower(each.value.first_name)}.${lower(each.value.last_name)}@${var.domain_name}"
  display_name      = "${each.value.first_name} ${each.value.last_name}"
  suffix            = var.domain_name
  email             = each.value.email
  mobile_number     = each.value.mobile_number
  in_everybody_role = true
  send_email_invite = false
  send_sms_invite   = false

  lifecycle {
    ignore_changes = [
      send_email_invite,
      send_sms_invite,
      force_password_change_next,
      suffix,
      user_id,
      last_login,
      mobile_number
    ]
  }
}

# =====================================================================
# Map Users to Identity Roles
# =====================================================================
variable "user_role_assignments" {
  description = "A list of maps defining which users should be assigned to which roles. Each map should have the keys 'username' and 'role_name'"
  type        = list(object({ username = string, role_name = string }))
  default     = []
}
locals {
  # Creates a map of every user+role combination
  user_role_assignments = {
    for pair in setproduct(keys(idsec_identity_user.users), keys(data.terraform_remote_state.identity_roles.outputs.user_role_ids)) :
    "${pair[0]}-${pair[1]}" => {
      user    = pair[0]
      role    = pair[1]
      role_id = data.terraform_remote_state.identity_roles.outputs.user_role_ids[pair[1]]
    }
  }
}

resource "idsec_identity_role_member" "user_role_mappings" {
  for_each = local.user_role_assignments

  role_id     = each.value.role_id
  member_name = "${lower(each.value.user)}@${var.domain_name}"
  member_type = "USER"

  depends_on = [idsec_identity_user.users, data.terraform_remote_state.identity_roles]
}

