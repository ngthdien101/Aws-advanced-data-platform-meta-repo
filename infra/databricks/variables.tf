variable "workspace_name" { 
  type = string 
  default = "dp-workspace" 
}

variable "uc_metastore_name" { 
  type = string 
  default = "dp-metastore" 
}

variable "s3_data_bucket" { 
  type = string 
}

variable "kms_key_arn" { 
  type = string 
}