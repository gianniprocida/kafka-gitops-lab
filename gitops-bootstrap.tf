variable "argocd_deploy_key_path" {
  description = "Path to the private half of the read-only GitHub deploy key."
  type        = string
}

locals {
  argocd_root_values = file("${path.module}/argocd/root.yaml")
}

resource "kubernetes_secret_v1" "argocd_repository" {
  metadata {
    name      = "kafka-gitops-lab-repository"
    namespace = kubernetes_namespace.argocd.metadata[0].name
    labels = {
      "argocd.argoproj.io/secret-type" = "repository"
    }
  }

  type = "Opaque"
  data = {
    type          = "git"
    url           = yamldecode(local.argocd_root_values).applications[0].source.repoURL
    sshPrivateKey = sensitive(file(pathexpand(var.argocd_deploy_key_path)))
  }
}

resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = "1.6.2"
  namespace  = kubernetes_namespace.argocd.metadata[0].name
  values     = [local.argocd_root_values]

  depends_on = [
    helm_release.argocd,
    helm_release.sealed_secrets,
    kubernetes_secret_v1.argocd_repository,
  ]
}
