variable "region" { 
  type = string 
}

variable "tf_state_bucket" { 
  type = string 
}

variable "tf_lock_table" { 
  type = string 
}

# Filled from EKS outputs (or data sources)
variable "kube_host" { 
  type = string
  default = "" 
}
variable "kube_ca" { 
  type = string
  default = "" 
}
variable "kube_token" { 
  type = string
  default = "" 
}

# Databricks
variable "databricks_host" { 
  type = string 
}

variable "databricks_token" { 
  type = string 
  sensitive = true 
}