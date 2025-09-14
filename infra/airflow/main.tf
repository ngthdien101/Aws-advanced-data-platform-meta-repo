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