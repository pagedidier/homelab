# Monitoring

Prometheus (kube-prometheus-stack) with a Thanos sidecar shipping TSDB blocks to Exoscale SOS.

```
Grafana ──> Thanos Query (thanos.twop.ch) ──┬──> Prometheus + sidecar  (recent data, local)
                                            └──> Store Gateway ──> SOS  (history)
                                                 Compactor ──────> SOS  (compaction, downsampling, retention)
```

| File | What |
|------|------|
| `kube-prometheus-stack-application.yaml` | Prometheus, operator, kube-state-metrics, rules and dashboards |
| `thanos-application.yaml` | Thanos Query, Store Gateway and Compactor ([thanos-community chart](https://github.com/thanos-community/helm-charts)) |

The SOS bucket `twop-thanos-k3s-prod` (`ch-gva-2`), its IAM role/key and the `thanos-objstore` secret
are managed in `terraform/platform/exoscale.tf`.

Bucket retention (Compactor): raw 30d, 5m 180d, 1h 2y.

## Migration from the old Prometheus

1. Apply `terraform/platform` to create the bucket, the IAM key and the `thanos-objstore` secret.
2. Check the secret exists: `kubectl -n monitoring get secret thanos-objstore`.
3. `helm uninstall prometheus -n monitoring`, delete the PVC `storage-volume-prometheus-server-0`
   and free the PV: `kubectl patch pv prometheus-pv -p '{"spec":{"claimRef":null}}'`.
4. Apply both Applications. The new Prometheus mounts the existing TSDB on `prometheus-pv` and the
   sidecar uploads all old blocks (`--shipper.upload-compacted`).
5. Once `thanos_shipper_uploads_total` stops increasing and the Thanos Query UI shows the old data,
   remove `shipper.upload-compacted`, set `retention: 2d`, drop `retentionSize`, and move `storageSpec`
   to `local-path` with ~20Gi.
6. Delete the `prometheus` and `prometheus-helm` namespaces and the `_prometheus-federation` SRV record.
