data "aws_caller_identity" "current" {}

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
# Remote State - AWS Networking
# =====================================================================
data "terraform_remote_state" "aws_networking" {
  backend = "s3"
  config = {
    region = var.aws_region
    bucket = var.statefile_bucket_name
    key    = "terraform/aws/networking/terraform.tfstate"
  }
}

resource "idsec_policy_vm" "windows_local_access" {
  metadata = {
    name        = "${var.alias} Windows Local User Access",
    description = "Grants access to Windows Local VMs in AWS for Windows Users role",
    status = {
      status = "Active"
    },
    policy_entitlement = {
      target_category = "VM",
      location_type   = "AWS"
    },
    policy_tags = ["AWS", "Windows", "Local", "Terraform"],
    time_zone   = "America/New_York"
  }
  principals = [
    {
      id   = data.terraform_remote_state.identity_roles.outputs.user_role_ids["Windows"],
      name = "${var.alias} Windows Users",
      type = "ROLE"
    }
  ]
  conditions = {
    access_window = {
      days_of_the_week = [1, 2, 3, 4, 5, 6],
      from_hour        = "09:00",
      to_hour          = "17:00"
    },
    max_session_duration = 8
  }
  targets = {
    aws_resource = {
      account_ids = [data.aws_caller_identity.current.account_id],
      regions     = [var.aws_region],
      vpc_ids     = [data.terraform_remote_state.aws_networking.outputs.vpc_id],
      tags = [
        {
          "key": "Environment",
          "value": [
            "Dev"
          ]
        },
        {
          "key": "ManagedBy",
          "value": [
            "terraform"
          ]
        },
        {
          "key": "Project",
          "value": [
            var.alias
          ]
        },
        {
          "key": "OS",
          "value": [
            "Windows"
          ]
        }
      ]
    }
  }
  behavior = {
    rdp_profile = {
      local_ephemeral_user = {
        assign_groups = [
          "Remote Desktop Users",
          "Administrators"
        ],
        enable_ephemeral_user_reconnect = true,
      }
    }
  }
}
