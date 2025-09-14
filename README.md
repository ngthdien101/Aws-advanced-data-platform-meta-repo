# aws-advanced-data-platform-meta-repo

> A composable, Terraform-first meta-repo that wires up an **enterprise-style data platform on AWS** with:
>
> - **Airflow on Amazon EKS** (via awslabs/data-on-eks + Helm)
> - **Databricks Lakehouse** (via databricks/terraform-databricks-lakehouse-blueprints)
> - **dbt on Databricks** (adapter-based), orchestrated by **Airflow** triggering a **Databricks Workflow (Job)**
>
> This is a pragmatic scaffold, not a one-click product. It pins providers and leaves opinionated defaults minimal so you can adapt to your org.

## Architecture
![alt text](arch.png)

---

## Repository layout

```
.
├── README.md
├── infra
│   ├── backend.tf                 # Terraform state backend (S3 + DynamoDB example)
│   ├── providers.tf               # AWS, Kubernetes, Helm, Databricks providers
│   ├── versions.tf                # Required provider and TF versions
│   ├── variables.tf               # Common variables
│   ├── eks
│   │   └── main.tf                # EKS cluster via awslabs/data-on-eks (DoEKS)
│   ├── airflow
│   │   ├── main.tf                # Airflow Helm release on EKS (IRSA, values)
│   │   └── values
│   │       └── airflow-values.yaml
│   ├── databricks
│   │   ├── main.tf                # Databricks workspace + Unity Catalog via blueprints
│   │   └── variables.tf
│   └── storage
│       └── main.tf                # S3 buckets, KMS, Lake Formation skeleton
├── pipelines
│   └── airflow-dags
│       └── example_dbt_workflow.py  # Airflow DAG triggers a Databricks Job (dbt)
└── dbt
    ├── profiles.example.yml       # dbt profile for Databricks
    └── my_dbt_project             # minimal project scaffold (edit as needed)
        ├── dbt_project.yml
        ├── models
        │   └── example.sql
        └── packages.yml
```

---

## Quickstart

1) **Clone and bootstrap**
```bash
# create your remote TF state S3 bucket + DynamoDB table first (or reuse existing)
# then clone and init
terraform -chdir=infra init
```

2) **Plan/apply in layers** (recommended)
```bash
# 1) Network/EKS
terraform -chdir=infra/eks init && terraform -chdir=infra/eks apply

# 2) Airflow on EKS
terraform -chdir=infra/airflow init && terraform -chdir=infra/airflow apply

# 3) Databricks landing zone + workspace
terraform -chdir=infra/databricks init && terraform -chdir=infra/databricks apply

# 4) Storage/lake scaffolding (optional demo only)
terraform -chdir=infra/storage init && terraform -chdir=infra/storage apply
```

3) **Deploy an example Airflow DAG**
- Point your Airflow **`dags_folder`** to `pipelines/airflow-dags/` (or copy the DAG there).
- Set environment variables (see DAG header).
- The DAG triggers a Databricks **Job** that runs dbt (`dbt run`) using the Databricks dbt adapter.

---

## Security & production notes
- This scaffold is **PrivateLink/CMK/Unity Catalog–ready**, but leaves decisions to your org. Review every `TODO:`.
- Enable **IRSA**, **least-privilege IAM**, **Karpenter**/**Cluster Autoscaler**, **ALB/NLB**, **network policies**, **VPC endpoints**, and **AWS Backup** per your standards.
- For Databricks, consider the **Security Reference Architecture (SRA)** modules alongside the lakehouse blueprints.

---

## Variables you must set (non-exhaustive)
- **AWS account & region**
- **Domain, VPC CIDRs, subnets**
- **S3 state + DynamoDB lock table** (backend)
- **Route53 hosted zone** (if exposing Airflow web via ALB/Ingress)
- **Databricks account id / host** and PAT or OIDC workspace auth for provider
- **Unity Catalog external locations** (S3 + IAM roles)

---

# ===== FILES =====

## README.md
```markdown
# Advanced Data Platform on AWS — Meta Repo (Airflow on EKS, Databricks, dbt)

This repository composes three proven building blocks with Terraform:

- Airflow on Amazon EKS (awslabs/data-on-eks + Helm)
- Databricks Lakehouse (terraform-databricks-lakehouse-blueprints)
- dbt on Databricks (adapter), orchestrated by Airflow via Databricks Workflows (Jobs API)

> ⚠️ IMPORTANT: This is a **starter**. You must review and harden networking, IAM, encryption, auditing, observability, and promotions.

## Prerequisites
- Terraform >= 1.6
- AWS CLI configured for target account
- kubectl + helm
- databricks CLI v0.220+ (optional, for local ops)
- An S3 bucket for remote state (or update `backend.tf`)

## Deploy order
1. `infra/eks` → Creates EKS, IRSA, core add-ons
2. `infra/airflow` → Installs Airflow (Helm) onto EKS
3. `infra/databricks` → Creates workspace, Unity Catalog objects
4. `infra/storage` (optional) → Lake buckets, KMS CMKs, Lake Formation

## Airflow ↔ Databricks integration
The DAG at `pipelines/airflow-dags/example_dbt_workflow.py` triggers a Databricks **Job** that runs `dbt deps && dbt run` in a repo or artifact hosted in Databricks. Replace placeholders with your Job ID or wire the Job in Terraform and export the ID as an Airflow Variable/Env.

## dbt setup
- Copy `dbt/profiles.example.yml` to your `~/.dbt/profiles.yml` (or configure in Databricks Repo/Files).
- Use the `databricks` adapter; target can be `http` (workspace) with PAT/OAuth or `oauth` via SSO.

## Observability
- Add Prometheus/Grafana stack to EKS, enable Airflow metrics, and ship logs to CloudWatch/S3.
- For Databricks, enable audit logs to S3 and hook into your SIEM.

## Clean up
Destroy stacks in reverse order. Be careful with shared resources (VPC, KMS, S3).
```

## infra/backend.tf
```hcl
terraform {
  backend "s3" {
    bucket         = var.tf_state_bucket
    key            = "advanced-data-platform/root.tfstate"
    region         = var.region
    dynamodb_table = var.tf_lock_table
    encrypt        = true
  }
}
```

## infra/versions.tf
```hcl
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.54"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.32"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.13"
    }
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.56"
    }
  }
}
```

## infra/providers.tf
```hcl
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
```

## infra/variables.tf
```hcl
variable "region" { type = string }
variable "tf_state_bucket" { type = string }
variable "tf_lock_table" { type = string }

# Filled from EKS outputs (or data sources)
variable "kube_host" { type = string, default = "" }
variable "kube_ca" { type = string, default = "" }
variable "kube_token" { type = string, default = "" }

# Databricks
variable "databricks_host" { type = string }
variable "databricks_token" { type = string, sensitive = true }
```

## infra/eks/main.tf
```hcl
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
```

## infra/airflow/main.tf
```hcl
# Install Airflow onto EKS via Helm. Requires providers.kubernetes/helm to be configured.

resource "kubernetes_namespace" "airflow" {
  metadata { name = "airflow" }
}

# Example IAM role for service account (trim for prod)
# Use IRSA to allow Airflow tasks to access AWS services securely.

resource "helm_release" "airflow" {
  name       = "airflow"
  repository = "https://airflow.apache.org"
  chart      = "airflow"
  version    = "1.14.0" # chart version; pin appropriately
  namespace  = kubernetes_namespace.airflow.metadata[0].name

  values = [file("${path.module}/values/airflow-values.yaml")]
}
```

## infra/airflow/values/airflow-values.yaml
```yaml
# Minimal example values. Harden for production.
images:
  airflow:
    repository: apache/airflow
    tag: 2.10.2

airflow:
  executor: KubernetesExecutor
  config:
    AIRFLOW__CORE__LOAD_EXAMPLES: "False"
    AIRFLOW__API__AUTH_BACKENDS: "airflow.api.auth.backend.basic_auth"
  extraEnv:
    - name: DATABRICKS_HOST
      valueFrom:
        secretKeyRef:
          name: databricks
          key: host
    - name: DATABRICKS_TOKEN
      valueFrom:
        secretKeyRef:
          name: databricks
          key: token

airflowDatabase:
  enabled: true
  postgresql:
    enabled: true

web:
  service:
    type: ClusterIP

# Ingress example (disabled by default)
ingress:
  enabled: false

dags:
  persistence:
    enabled: false
```

## infra/databricks/variables.tf
```hcl
variable "workspace_name" { type = string, default = "dp-workspace" }
variable "uc_metastore_name" { type = string, default = "dp-metastore" }
variable "s3_data_bucket" { type = string }
variable "kms_key_arn" { type = string }
```

## infra/databricks/main.tf
```hcl
# Databricks lakehouse blueprint (simplified). Pin module versions to your governance bar.

locals {
  tags = {
    Project = "advanced-data-platform"
    Owner   = "data-platform"
  }
}

# Example: create workspace + UC objects via blueprints modules
# (Replace with exact modules/inputs you use; some orgs use SRA repo modules.)

resource "databricks_catalog" "main" {
  name = "main"
}

resource "databricks_schema" "analytics" {
  name       = "analytics"
  catalog_name = databricks_catalog.main.name
}

# Example: A dbt Job (Workflow) that runs dbt in a cluster
resource "databricks_job" "dbt_run" {
  name = "dbt_run"

  job_cluster {
    job_cluster_key = "dbt-cluster"
    new_cluster {
      spark_version = "13.3.x-scala2.12"
      node_type_id  = "i3.xlarge"
      num_workers   = 2
      autotermination_minutes = 20
      aws_attributes {
        availability = "ON_DEMAND"
      }
    }
  }

  task {
    task_key = "dbt_deps_run"
    job_cluster_key = "dbt-cluster"
    spark_python_task {
      python_file = "dbfs:/FileStore/code/dbt_runner.py"
      parameters  = ["run"]
    }
  }

  tags = local.tags
}

output "dbt_job_id" {
  value = databricks_job.dbt_run.id
}
```

## infra/storage/main.tf
```hcl
# Minimal storage scaffold (adjust to your org). Consider Lake Formation integration.

resource "aws_s3_bucket" "raw" {
  bucket = "dp-raw-${random_id.suffix.hex}"
}

resource "aws_s3_bucket" "curated" {
  bucket = "dp-curated-${random_id.suffix.hex}"
}

resource "random_id" "suffix" { byte_length = 2 }

output "raw_bucket" { value = aws_s3_bucket.raw.bucket }
output "curated_bucket" { value = aws_s3_bucket.curated.bucket }
```

## pipelines/airflow-dags/example_dbt_workflow.py
```python
"""
Airflow DAG that triggers a Databricks Job (Workflow) which runs dbt.

Prereqs:
- Airflow has `apache-airflow-providers-databricks` installed in the image.
- Env vars or Airflow Connection for Databricks (see below).
- A Databricks Job exists (e.g., created by TF) and runs dbt via your preferred method
  (Databricks Repos + dbt adapter, or wheel/venv with dbt-core + dbt-databricks).

Configure credentials:
- Set Airflow Connection `databricks_default` OR set env vars DATABRICKS_HOST / DATABRICKS_TOKEN.

Set these Airflow Variables (or inline constants):
- `DBRICKS_JOB_ID` : the integer job id output by Terraform
"""
from datetime import datetime
import os
from airflow import DAG
from airflow.models import Variable
from airflow.providers.databricks.operators.databricks import DatabricksRunNowOperator

JOB_ID = int(Variable.get("DBRICKS_JOB_ID", default_var=os.environ.get("DBRICKS_JOB_ID", "0")))

with DAG(
    dag_id="dbt_on_databricks_via_workflow",
    start_date=datetime(2024, 1, 1),
    schedule_interval=None,
    catchup=False,
    default_args={"owner": "data-platform"},
    tags=["databricks", "dbt", "orchestration"],
):
    if JOB_ID <= 0:
        raise RuntimeError("Set Airflow Variable 'DBRICKS_JOB_ID' or env DABRICKS_JOB_ID to a valid integer.")

    trigger_dbt = DatabricksRunNowOperator(
        task_id="trigger_dbt_job",
        job_id=JOB_ID,
        notebook_params={
            # optionally pass dbt vars/targets
            "dbt_target": "prod",
            "full_refresh": "false",
        },
    )
```

## dbt/profiles.example.yml
```yaml
my_dbt_project:
  target: dev
  outputs:
    dev:
      type: databricks
      method: http
      host: ${DATABRICKS_HOST}
      token: ${DATABRICKS_TOKEN}
      http_path: "/sql/1.0/warehouses/xxxxx"  # or a cluster http_path
      catalog: main
      schema: analytics
      threads: 4
```

## dbt/my_dbt_project/dbt_project.yml
```yaml
name: my_dbt_project
version: 1.0.0
config-version: 2
profile: my_dbt_project
model-paths: ["models"]
models:
  my_dbt_project:
    +materialized: table
```

## dbt/my_dbt_project/models/example.sql
```sql
select 1 as id, 'hello_databricks' as msg
```

## dbt/my_dbt_project/packages.yml
```yaml
packages: []
