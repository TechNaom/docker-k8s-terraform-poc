# Level 3: the whole stack as code. `terraform apply` builds the image, creates the
# cluster and deploys the app; `terraform destroy` removes all of it.
# Same objects as ../k8s/*.yaml, written in HCL so Terraform can track them in its state.

terraform {
  required_version = ">= 1.6"
  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "~> 0.8"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.35"
    }
  }
}

variable "app_version" {
  description = "Image tag and APP_VERSION; change it and re-apply to roll out a new version"
  type        = string
  default     = "v1"
}

variable "replicas" {
  type    = number
  default = 3
}

# 1. The cluster: a Kubernetes node running as a Docker container
resource "kind_cluster" "poc" {
  name           = "poc-tf"
  wait_for_ready = true
  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"
    node {
      role = "control-plane"
      extra_port_mappings {
        container_port = 30080
        host_port      = 8080
      }
    }
  }
}

# 2. The image: built with Docker, then loaded into the cluster (no registry needed locally)
resource "terraform_data" "image" {
  triggers_replace = [var.app_version, filesha256("${path.module}/../app/main.py"), kind_cluster.poc.id]
  provisioner "local-exec" {
    command = <<-EOT
      docker build -t pocapi:${var.app_version} ${path.module}/../app
      kind load docker-image pocapi:${var.app_version} --name ${kind_cluster.poc.name}
    EOT
  }
}

# 3. Talk to the new cluster using the credentials kind just created
provider "kubernetes" {
  host                   = kind_cluster.poc.endpoint
  client_certificate     = kind_cluster.poc.client_certificate
  client_key             = kind_cluster.poc.client_key
  cluster_ca_certificate = kind_cluster.poc.cluster_ca_certificate
}

resource "kubernetes_namespace_v1" "poc" {
  metadata { name = "poc" }
}

resource "kubernetes_config_map_v1" "config" {
  metadata {
    name      = "pocapi-config"
    namespace = kubernetes_namespace_v1.poc.metadata[0].name
  }
  data = { GREETING = "hello from Terraform" }
}

resource "kubernetes_secret_v1" "secret" {
  metadata {
    name      = "pocapi-secret"
    namespace = kubernetes_namespace_v1.poc.metadata[0].name
  }
  data = { API_KEY = "demo-not-a-real-key" } # demo only; real values come from a vault or TF_VAR_*
}

resource "kubernetes_deployment_v1" "app" {
  depends_on = [terraform_data.image]
  metadata {
    name      = "pocapi"
    namespace = kubernetes_namespace_v1.poc.metadata[0].name
  }
  spec {
    replicas = var.replicas
    selector { match_labels = { app = "pocapi" } }
    strategy {
      type = "RollingUpdate"
      rolling_update {
        max_unavailable = 0
        max_surge       = 1
      }
    }
    template {
      metadata { labels = { app = "pocapi" } }
      spec {
        container {
          name              = "pocapi"
          image             = "pocapi:${var.app_version}"
          image_pull_policy = "IfNotPresent"
          port { container_port = 8000 }
          env {
            name  = "APP_VERSION"
            value = var.app_version
          }
          env_from {
            config_map_ref { name = kubernetes_config_map_v1.config.metadata[0].name }
          }
          env_from {
            secret_ref { name = kubernetes_secret_v1.secret.metadata[0].name }
          }
          readiness_probe {
            http_get {
              path = "/readyz"
              port = 8000
            }
            period_seconds = 3
          }
          liveness_probe {
            http_get {
              path = "/healthz"
              port = 8000
            }
            period_seconds = 5
          }
          resources {
            requests = { cpu = "50m", memory = "64Mi" }
            limits   = { cpu = "250m", memory = "128Mi" }
          }
        }
      }
    }
  }
}

resource "kubernetes_service_v1" "app" {
  metadata {
    name      = "pocapi"
    namespace = kubernetes_namespace_v1.poc.metadata[0].name
  }
  spec {
    type     = "NodePort"
    selector = { app = "pocapi" }
    port {
      port        = 80
      target_port = 8000
      node_port   = 30080
    }
  }
}

output "url" {
  value = "http://localhost:8080"
}

output "kubeconfig_path" {
  value = kind_cluster.poc.kubeconfig_path
}
