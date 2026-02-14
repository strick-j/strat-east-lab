# ===========================
# AWS Variables
# ===========================
variable "aws_region" {
  description = "AWS cloud region for the deployment"
  type        = string
}
variable "statefile_bucket_name" {
  description = "The name of the S3 bucket where the remote state file is stored."
  type        = string
}

# ===========================
# Resource Tagging Variables 
# ===========================
variable "alias" {
  description = "Short alias identifier for naming resources (e.g., 'Papaya', 'Mango')"
  type        = string
}

variable "asset_owner_name" {
  description = "Name of the asset owner for tagging resources"
  type        = string
}

variable "iScheduler" {
  description = "Instance scheduler tag for automated shutdown"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for Windows target"
  type        = string
}

# ===========================
# Windows Domain Controller Variables
# ===========================
variable "domain_name" {
  description = "The fully qualified domain name (FQDN) for the Windows domain (e.g., 'corp.example.com')"
  type        = string
}
variable "netbios_name" {
  description = "The NetBIOS name for the Windows domain (e.g., 'CORP')"
  type        = string
}
variable "conjur_url" {
  description = "The URL for the Conjur instance (e.g., 'https://myorg.secretsmgr.cyberark.cloud/api')"
  type        = string
}
variable "conjur_account" {
  description = "The Conjur account name (e.g., 'conjur')"
  type        = string
}
variable "conjur_authn_id" {
  description = "The Conjur authentication ID for AWS IAM (e.g., 'prod-aws-iam')"
  type        = string
}
variable "conjur_secret_path" {
  description = "The Conjur variable path for the DSRM password (e.g., 'infrastructure/dc/dsrm-password')"
  type        = string
}


