# audiobookshelf-helm

Audiobookshelf deployed from the upstream chart, side by side with the legacy `audiobookshelf` Application
(plain manifests in `k8s/k3s_prod/audiobookshelf`). Both use the same NFS exports.

Chart: [christianhuth/audiobookshelf](https://artifacthub.io/packages/helm/christianhuth/audiobookshelf).
The chart creates the PVCs; they bind to our NFS PVs (`manifests/pv.yaml`) through `claimRef`.

Differences from the legacy deployment: the Traefik ingress stays outside the chart (see `cutover/ingress.yaml`),
there is no `TZ` setting (the chart's `timezone` and `extraEnv` values are not used by its templates), the image
comes from Docker Hub instead of ghcr.io, and the container listens on 8080 instead of 80.

## Migration
1. Back up the NFS datasets `k3s_prod/audiobookshelf/{config,metadata}`.
2. `kubectl apply -n argocd -f audiobookshelf-application.yaml` (sync is manual).
3. Scale the legacy Deployment to 0 (SQLite: never run both pods at once), then sync `audiobookshelf-helm`
   and test the pod (`kubectl -n audiobookshelf-helm port-forward svc/audiobookshelf-helm 8080:8080`).
4. Delete the legacy Application (`module "audiobookshelf-argocd"` in `terraform/platform/projects.tf`)
   and its manifests; its PVs are `Retain`, so the NFS data stays.
5. Move `cutover/ingress.yaml` to `manifests/`, enable auto-sync (prune + selfHeal) and sync.
