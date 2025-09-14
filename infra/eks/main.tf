# Example: awslabs/data-on-eks (DoEKS) EKS baseline. Adjust to your VPC.

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "dp-vpc"
  cidr = "10.40.0.0/16"

  azs             = ["${var.region}a", "${var.region}b", "${var.region}c"]
  private_subnets = ["10.40.1.0/24", "10.40.2.0/24", "10.40.3.0/24"]
  public_subnets  = ["10.40.101.0/24", "10.40.102.0/24", "10.40.103.0/24"]

  enable_nat_gateway = true
}

module "eks" {
  source  = "aws-ia/eks-blueprints/aws"  # DoEKS under the hood (AWS IA)
  version = "~> 5.0"

  cluster_name    = "dp-eks"
  cluster_version = "1.29"

  vpc_id     = module.vpc.vpc_id
  subnet_ids = concat(module.vpc.private_subnets, module.vpc.public_subnets)

  manage_aws_auth_configmap = true

  eks_addons = {
    coredns    = {}
    kube-proxy = {}
    vpc-cni    = {}
  }

  enable_irsa = true
}

# Output kube access for downstream providers (simplified demo)
output "kube_host" { value = module.eks.eks_cluster_endpoint }
output "kube_ca"   { value = module.eks.eks_cluster_certificate_authority_data }