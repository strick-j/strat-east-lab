# =====================================================================
# REMOTE STATE - Foundation Layer
# =====================================================================
data "terraform_remote_state" "aws_foundation" {
  backend = "s3"
  config = {
    region = var.aws_region
    bucket = var.statefile_bucket_name
    key    = "terraform/aws/networking/terraform.tfstate"
  }
}

# =====================================================================
# CyberArk Identity Security - CMGR Resources
# =====================================================================
resource "idsec_cmgr_network" "cmgr_network" {
  name = var.alias
}

resource "idsec_cmgr_pool" "cmgr_pool" {
  name                 = var.alias
  description          = "Pool created by Terraform for the ${var.alias} AWS ${var.aws_region} Network"
  assigned_network_ids = [idsec_cmgr_network.cmgr_network.network_id]
}

resource "idsec_cmgr_pool_identifier" "aws_account" {
  type    = "AWS_ACCOUNT_ID"
  value   = var.aws_account_id
  pool_id = idsec_cmgr_pool.cmgr_pool.pool_id
}

resource "idsec_cmgr_pool_identifier" "aws_vpc" {
  type    = "AWS_VPC"
  value   = data.terraform_remote_state.aws_foundation.outputs.vpc_id
  pool_id = idsec_cmgr_pool.cmgr_pool.pool_id
}


resource "idsec_cmgr_pool_identifier" "aws_subnet_a" {
  type    = "AWS_SUBNET"
  value   = "${data.terraform_remote_state.aws_foundation.outputs.vpc_id}/${data.terraform_remote_state.aws_foundation.outputs.private_subnet_id_a}"
  pool_id = idsec_cmgr_pool.cmgr_pool.pool_id
}

resource "idsec_cmgr_pool_identifier" "aws_subnet_b" {
  type    = "AWS_SUBNET"
  value   = "${data.terraform_remote_state.aws_foundation.outputs.vpc_id}/${data.terraform_remote_state.aws_foundation.outputs.private_subnet_id_b}"
  pool_id = idsec_cmgr_pool.cmgr_pool.pool_id
}

resource "idsec_cmgr_pool_identifier" "general_fqdn" {
  type    = "GENERAL_FQDN"
  value   = var.lab_domain
  pool_id = idsec_cmgr_pool.cmgr_pool.pool_id
}