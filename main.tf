terraform {
  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = ">=0.6.0"
    }
    kubectl = {
      source  = "gavinbunney/kubectl"
      version = "1.19.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "2.35.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "2.16.1"
    }
  }
}


provider "kind" {}


resource "kind_cluster" "default" {
  name           = var.cluster_name
  wait_for_ready = true
  kind_config {
    api_version = "kind.x-k8s.io/v1alpha4"
    kind        = "Cluster"

    # Worker configuration
    node {
      role  = "worker"
      image = "kindest/node:v1.30.2"
      kubeadm_config_patches = [
        "kind: JoinConfiguration\nnodeRegistration:\n  kubeletExtraArgs:\n    node-labels: \"ingress-ready=true\"\n"
      ]
    }

    node {
      role  = "control-plane"
      image = "kindest/node:v1.30.2"
    }
  }
}


provider "kubectl" {
  host                   = kind_cluster.default.endpoint
  cluster_ca_certificate = kind_cluster.default.cluster_ca_certificate
  client_certificate     = kind_cluster.default.client_certificate
  client_key             = kind_cluster.default.client_key
}


provider "helm" {
  kubernetes {
    host                   = kind_cluster.default.endpoint
    cluster_ca_certificate = kind_cluster.default.cluster_ca_certificate
    client_certificate     = kind_cluster.default.client_certificate
    client_key             = kind_cluster.default.client_key
  }
}


provider "kubernetes" {
  host                   = kind_cluster.default.endpoint
  cluster_ca_certificate = kind_cluster.default.cluster_ca_certificate
  client_certificate     = kind_cluster.default.client_certificate
  client_key             = kind_cluster.default.client_key
}


resource "kubernetes_namespace" "sealed-secrets-ns" {
  depends_on = [kind_cluster.default]

  metadata {
    name = "sealed-secrets"
  }
}

resource "helm_release" "sealed_secrets" {
  depends_on = [
    time_sleep.wait_150_seconds,
    kubernetes_namespace.sealed-secrets-ns
  ]
  name             = "sealed-secrets"
  repository       = "https://bitnami.github.io/sealed-secrets"
  chart            = "sealed-secrets"
  version          = "2.19.0"
  namespace        = "sealed-secrets"
  create_namespace = false
  timeout          = 600
}



# Null resource to wait for Kind cluster to be ready
resource "null_resource" "wait_for_cluster" {
  # This depends on the Kind cluster being created first
  depends_on = [kind_cluster.default]
}



resource "time_sleep" "wait_150_seconds" {
  depends_on      = [kind_cluster.default]
  create_duration = "150s"
}



resource "kubernetes_namespace" "kafka" {
  depends_on = [kind_cluster.default]

  metadata {
    name = "kafka"
  }
}


resource "kubernetes_namespace" "argocd" {
  depends_on = [kind_cluster.default]

  metadata {
    name = "argocd"
  }
}








resource "helm_release" "argocd" {
  name = "argocd"
  depends_on = [
    time_sleep.wait_150_seconds,
    kubernetes_namespace.argocd
  ]
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  namespace        = "argocd"
  version          = "8.0.12"
  create_namespace = false
  timeout          = 900

}



