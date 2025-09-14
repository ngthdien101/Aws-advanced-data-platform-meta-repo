provider "aws" {
  region = var.region
}

# These will use your local kubeconfig after EKS is created
provider "kubernetes" {
  host                   = var.kube_host
  cluster_ca_certificate = base64decode(var.kube_ca)
  token                  = var.kube_token
}

provider "helm" {
  kubernetes {
    host                   = var.kube_host
    cluster_ca_certificate = base64decode(var.kube_ca)
    token                  = var.kube_token
  }
}

# For workspace-level resources
provider "databricks" {
  host  = var.databricks_host   # e.g., https://dbc-xxxxxxxx-xxxx.cloud.databricks.com
  token = var.databricks_token  # or configure oauth/azure-cli/aws-idp
}