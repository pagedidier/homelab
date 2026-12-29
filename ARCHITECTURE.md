# Architecture

This document explains how the repository is organised and how its parts fit together.
For a general introduction and the tech stack, see the [README](./README.md).

## Guiding principle: layers

The homelab is built in four layers. Each layer has one tool and one place in the repository,
and each layer only relies on the layers below it.

```mermaid
flowchart TB
    subgraph L1["1. Infrastructure — terraform/infra"]
        PVE[Proxmox VMs / LXCs]
        BM[Bare metal & VPS declarations]
        DNS1[Host DNS records]
    end
    subgraph L2["2. Runtime configuration — ansible"]
        OS[OS packages, users, firewall]
        RT[k3s / Docker Swarm / HAProxy / WireGuard]
        MON[Exporters]
    end
    subgraph L3["3. Platform — terraform/platform"]
        NS[K8s namespaces & RBAC]
        VAULT[Vault auth & policies]
        GL[GitLab CI variables]
        ARGO[ArgoCD applications]
        DB[Databases]
        DNS2[Application DNS records]
    end
    subgraph L4["4. Applications — charts, k8s, swarm"]
        CH[Helm charts]
        VAL[Per-environment values & manifests]
        CMP[Swarm compose stacks]
    end

    L1 -- "inventory.yaml (generated)" --> L2
    L2 -- "role → host map (generated)" --> L3
    L3 -- "ArgoCD watches repo" --> L4
```

| Layer | Tool | Location | Responsibility |
| --- | --- | --- | --- |
| Infrastructure | Terraform | [`terraform/infra`](./terraform/infra) | Create machines and register their DNS names |
| Runtime configuration | Ansible | [`ansible`](./ansible) | Configure the OS and install runtimes on each machine |
| Platform | Terraform | [`terraform/platform`](./terraform/platform) | Prepare the shared services applications need |
| Applications | Helm, ArgoCD, Docker Compose | [`charts`](./charts), [`k8s`](./k8s), [`swarm`](./swarm) | Describe what runs on the clusters |

## Repository layout

```text
.
├── .ci/                    CI helper scripts (secret retrieval from Vault)
├── .gitlab-ci.yml          Pipeline: infra → ansible → platform → app version bumps
├── justfile                Local/CI tasks: tofu init/validate, inventory generation
├── renovate.json           Automated dependency updates (image tags, providers)
├── .pre-commit-config.yaml terraform fmt hook
│
├── terraform/
│   ├── infra/              Layer 1
│   │   ├── modules/        vm, vm_ci, ct, bare_metal, bare_metal_proxmox, k3s_cluster
│   │   ├── templates/      inventory.yaml.tftpl (Ansible inventory template)
│   │   └── *.tf            One file per group of machines (k3s_prod, nlb, vps, vpns, …)
│   └── platform/           Layer 3
│       ├── modules/        project, argocd/*, database, vault/role, dns/*, external-secrets
│       ├── role_exporter.py  Builds the role → host map from the Ansible files
│       └── *.tf            projects, vault, databases, dns_*, k3s_prod, uptimekuma
│
├── ansible/                Layer 2
│   ├── inventory/          group_vars + generated inventory.yaml
│   ├── playbooks/
│   │   ├── site-homelab.yaml   Entry point importing every server playbook
│   │   ├── servers/            One playbook per server type (initial setup)
│   │   └── operations/         Day-2 tasks (OS / k3s / swarm upgrades, HW summary)
│   └── roles/              Reusable units (common, users, ufw, k3s, swarm, haproxy, …)
│
├── charts/                 Layer 4 – Helm charts for self-developed apps
├── k8s/                    Layer 4 – what is deployed on Kubernetes
│   ├── k3s_prod/           Values files per app/env + raw manifests for third-party apps
│   └── boilerplates/       Reusable examples (cert-manager, node-exporter, NFS test…)
├── swarm/                  Layer 4 – Docker Swarm / standalone compose stacks
└── templates/              VM/OS template scripts (Ubuntu, NixOS notes)
```

## Layer 1 — Infrastructure (`terraform/infra`)

Declares every machine of the homelab, whether Terraform creates it or not:

- **Proxmox guests** created through the `bpg/proxmox` provider:
  - `vm_ci` — cloud-init VMs (k3s nodes, NLB, GitLab runner, AI worker)
  - `ct` — LXC containers (database, WireGuard VPN)
  - Cloud images and the shared cloud-init config are in `proxmox.tf` and `cloud-init.tf`
- **Existing hosts** declared only so they appear in the inventory and DNS:
  - `bare_metal_proxmox` — the Proxmox nodes themselves
  - `bare_metal` — NAS, Proxmox Backup Server, VPS, TrueNAS
- **DNS** — every host gets an `A` record in the Infomaniak zone (`infomaniak_record`).

Every module exposes a common object (`name`, `ip`, `hostname`, `username`, `port`, `tags`).
`inventory.tf` passes these objects to `templates/inventory.yaml.tftpl`, which produces the Ansible inventory.
**Tags become Ansible groups**, and a tag such as `k3s_prod/init_dev` becomes a nested group (`k3s_prod` → `init_dev`).

## Layer 2 — Runtime configuration (`ansible`)

Ansible turns the bare machines into working nodes.

- **Inventory**: `inventory/inventory.yaml` is generated (`just generate_inventory_infra`) and is not edited by hand.
- **Server playbooks** (`playbooks/servers/*.yaml`): each one targets an inventory group and applies a list of roles.
  For example, `proxies.yaml` (group `nlb`) applies `users`, `geoblocking`, `keepalived`, `haproxy/nlb` and `certbot`.
- **`site-homelab.yaml`** imports all server playbooks so the whole fleet can be configured in one run.
- **Operation playbooks** (`playbooks/operations/`) cover recurring maintenance: rolling upgrades of Ubuntu, k3s and Swarm nodes.
- **Roles** are small and composable:

| Category | Roles |
| --- | --- |
| Base OS | `common/package`, `users`, `ufw`, `geoblocking`, `docker_post_setup` |
| Runtimes | `k3s`, `swarm`, `pve`, `pbs`, `wireguard` |
| Networking | `haproxy/{main,nlb,nohan}`, `keepalived`, `certbot` |
| Monitoring | `node_exporter`, `cadvisor/{docker,lxc}`, `graphite_exporter`, `ceph_exporter`, `microceph_exporter` |

## Layer 3 — Platform (`terraform/platform`)

Configures the shared services that applications depend on. It targets running services
(Kubernetes, Vault, GitLab, MySQL, Uptime Kuma, Infomaniak DNS) rather than machines.

- **Projects** (`projects.tf`, module `project`): for each self-developed app, create the namespace, the
  service accounts and RBAC used by its GitLab pipeline, the image pull secret, and the
  GitLab CI variables (including the kubeconfig).
- **GitOps** (`k3s_prod.tf`, modules `argocd/*`): installs ArgoCD, External Secrets, Vault (agent) and Headlamp with Helm,
  then registers ArgoCD objects:
  - `application-helm` → `charts/<app>` + `k8s/k3s_prod/<app>/<app>.<env>.values.yaml`
  - `application-manifests` → raw manifests in `k8s/k3s_prod/<app>`
  - `applicationset-manifests` → one preview environment per open merge request (e.g. `cheap-preview`)
- **Secrets** (`vault.tf`, module `vault/role`): Kubernetes auth backends and one Vault role per app/component.
- **Databases** (`databases.tf`, module `database`): MySQL databases and users, with credentials stored in Vault.
- **DNS** (`dns_app.tf`, `dns_prometheus.tf`): application hostnames and SRV records used by Prometheus for service discovery.
- **Monitoring** (`uptimekuma.tf`): HTTP monitors and Telegram notifications.

`role_exporter.py` reads the generated Ansible inventory and the server playbooks and prints a
**role → hosts/IPs map** (`terraform/platform/inventory.yaml`). Platform code uses this map, for example to
create an SRV record for each host running `node_exporter`.

## Layer 4 — Applications

### Kubernetes (k3s)

- **`charts/<app>`** — one Helm chart per self-developed application. Each chart has one folder per component
  (`api`, `webapp`, `worker`, `server`) with a deployment, a service and an ingress.
- **`k8s/k3s_prod/<app>/<app>.<env>.values.yaml`** — environment overrides (`dev`, `staging`, `prod`): domain, resources and image `version`.
- **`k8s/k3s_prod/<app>/*.yaml`** — plain manifests for third-party apps (Nextcloud, Uptime Kuma, Audiobookshelf, Prometheus, Vault…)
  or an ArgoCD `Application` that points to an upstream chart (Jellyfin).
- **Traefik** is the in-cluster ingress controller (`k8s/k3s_prod/traefik`).

### Docker Swarm / standalone Docker

`swarm/<cluster>/<stack>/compose.yml` lists what runs where (for example `vps/traefik`, `vps/vault`, `vps/mysql`,
`standalone/gl-runner`). Stacks are deployed with `swarm/install.sh <cluster> <stack>` through a Docker context.

## Network entry point

All traffic enters through a single point:

```text
Internet ──► nlb01 (HAProxy + keepalived floating IPs)
               ├─ web_public  (public VIP :80/:443, TLS by certbot)  ──► Traefik on k3s / Swarm
               ├─ web_private (private VIP :80/:443)                 ──► internal services
               └─ k3s_api     (:6443, SNI routing)                   ──► k3s prod / dev API servers
WireGuard (vpn LXC) ──► remote access to the private network
```

Host routing is done with HAProxy map files (`ansible/roles/haproxy/*/templates`). DNS names are managed in
Terraform: host records in the infra layer and application records in the platform layer.

## Delivery flow

### Infrastructure and platform changes (`.gitlab-ci.yml`)

```text
MR / push touching terraform/infra    → validate_infra → plan_infra → apply_infra (manual, main only)
push to main touching terraform/infra → generate_inventory_infra  (artifact: ansible/inventory/inventory.yaml)
push touching infra or server plays   → generate_inventory_platform (artifact: terraform/platform/inventory.yaml)
MR / push touching terraform/platform → validate_platform → plan_platform → apply_platform (manual, main only)
```

- Jobs run on self-hosted GitLab runners (`glrunner`).
- The validate/plan/apply jobs come from the [OpenTofu CI/CD component](https://gitlab.com/components/opentofu)
  (`validate`, `plan`, `apply` templates, one set per root: `infra`, `vault/infra`, `platform`).
- Secrets: the plan/apply jobs log in to Vault with an AppRole and `.ci/retrieve_secrets.sh` writes the
  `repos/homelab/*` secrets to files (e.g. `*.tfvars`); provider credentials are read with ephemeral resources.
- State is stored in GitLab's HTTP backend (`backend "http" {}`), states `infra`, `vault-infra` and `platform`.
  In CI `gitlab-tofu` configures it with the job token; locally `just init <project>` does, with
  `TF_HTTP_USERNAME`/`TF_HTTP_PASSWORD` (GitLab PAT) from `.env`.
- The platform jobs get the k3s kubeconfig from Vault.
- Ansible is currently run from a workstation against the generated inventory.

### Application releases (GitOps)

```text
App repo pipeline ──trigger──► homelab `update-version` job
                                 └─ yq sets .version in k8s/k3s_prod/<app>/<app>.<env>.values.yaml and commits
ArgoCD (auto-sync, prune, self-heal) ──► detects the commit ──► helm upgrade in namespace <app>
Pods ──► Vault (k8s auth role) / External Secrets ──► runtime secrets
```

The `k8s/k3s_prod/install.sh` script is the manual equivalent of this flow (merge the values with the
version, then run `helm upgrade --install`).

## Secrets

- **Vault** is the single secret store: CI credentials, Terraform variables, kubeconfigs, database credentials and app secrets.
- Secret files retrieved in CI and generated inventories are git-ignored and never committed.
- Inside Kubernetes, apps read secrets through Vault Kubernetes auth or External Secrets (`ClusterSecretStore` defined in the platform layer).

## Conventions

- **One source of truth**: anything configured by hand should eventually be described here.
- **Generated, never edited**: `ansible/inventory/inventory.yaml`, `terraform/platform/inventory.yaml`.
- **Naming**: hosts use `<role><nn>[.<env>]` (e.g. `k3s-server01.prod`); values files use `<app>.<env>.values.yaml`.
- **Formatting**: `terraform fmt` runs as a pre-commit hook.
- **Dependencies**: Renovate opens merge requests for image tags and provider versions.
