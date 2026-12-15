# audiobookshelf-helm

Audiobookshelf deployed from the upstream chart, side by side with the legacy `audiobookshelf` Application
(plain manifests in `k8s/k3s_prod/audiobookshelf`). Both use the same NFS exports.

Differences from the legacy deployment: the chart has no Traefik ingress (see `cutover/ingress.yaml`),
no `TZ` setting, and mounts media through an in-pod NFS volume instead of a PV/PVC.

## Migration
1. Back up the NFS datasets `k3s_prod/audiobookshelf/{config,metadata}`.
2. `kubectl apply -n argocd -f audiobookshelf-application.yaml` (sync is manual).
3. Scale the legacy Deployment to 0 (SQLite: never run both pods at once), then sync `audiobookshelf-helm`
   and test the pod (`kubectl -n audiobookshelf-helm port-forward svc/audiobookshelf-helm 8080:80`).
4. Delete the legacy Application (`module "audiobookshelf-argocd"` in `terraform/platform/projects.tf`)
   and its manifests; its PVs are `Retain`, so the NFS data stays.
5. Move `cutover/ingress.yaml` to `manifests/`, enable auto-sync (prune + selfHeal) and sync.
