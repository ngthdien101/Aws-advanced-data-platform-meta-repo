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