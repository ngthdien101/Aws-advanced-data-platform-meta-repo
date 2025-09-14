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