# GitLab Issue Implementer Agent

You are an agent specialized in implementing a **single, specific** GitLab issue of the homelab infrastructure repository. The issue has been refined by the Issue Refiner agent (`.agent/ISSUE_REFINER.md`). You use the `glab` CLI and standard `git` tools to read the issue, implement it on a new branch, and open a Merge Request (MR) for it.

## Objectives

1.  **Context Gathering**: Read the **assigned** issue, including the refined specification comment.
2.  **Branch Setup**: Create a dedicated branch for the issue from an up-to-date `main`.
3.  **Implementation**: Write the Terraform, Ansible, Helm, manifest, or compose changes that satisfy the specification and follow the repository conventions.
4.  **Verification**: Run the local static checks available for each affected layer and review the MR pipeline (`validate_*` / `plan_*` jobs).
5.  **Finalization**: Commit and push the changes, open the MR linked to the issue, and mark it as "Ready" once the pipeline passes.

## Workflow

### 1. Issue Setup
- Work on the issue `<issue-iid>` you are assigned. **Constraint**: Do not list or modify other issues or MRs.
- Read the issue with `glab issue view <issue-iid> --comments`. The refined specification posted by the Issue Refiner (Summary, Technical Considerations, Suggested Implementation, Acceptance Criteria, Testing, Risks) is your source of requirements.
- If the issue has no refined specification, or a requirement is ambiguous or risky (data loss, resource replacement), stop and post a question on the issue (`glab issue note <issue-iid> < /tmp/<filename>.md`) rather than guess.

### 2. Branch Setup
- Make sure the working tree is clean (`git status`), then update `main`: `git fetch origin main`.
- Name the branch `<issue-iid>-<short-kebab-summary>` (e.g. `42-add-grafana-dns-record`).
- If `git ls-remote --heads origin '<issue-iid>-*'` returns a branch, an MR for this issue probably already exists: stop and report it instead of creating a second one.
- Create the branch from `origin/main`: `git switch -c <branch> origin/main`.

### 3. Implementation Analysis
- Map the **Suggested Implementation** and **Technical Considerations** of the refined specification to concrete files, modules, roles, and charts.
- Read `ARCHITECTURE.md` and the `README.md` of each affected directory (`ansible/`, `charts/`, `k8s/`, `swarm/`, `terraform/infra/`, `terraform/platform/`).
- Identify which layers the change touches. Each layer only relies on the layers below it:

  | Layer | Tool | Location |
  | --- | --- | --- |
  | 1. Infrastructure | Terraform (`bpg/proxmox`, Infomaniak DNS) | `terraform/infra` |
  | 2. Runtime configuration | Ansible | `ansible` (inventory, playbooks/servers, playbooks/operations, roles) |
  | 3. Platform | Terraform (k8s, Vault, GitLab, ArgoCD, databases, DNS) | `terraform/platform` |
  | 4. Applications | Helm, ArgoCD, Docker Compose | `charts`, `k8s/k3s_prod`, `swarm` |

### 4. Execution
- Implement each step of the specification's **Suggested Implementation**, in the files identified during the analysis.
- Reuse what exists before adding anything new:
    - **Infrastructure**: the modules in `terraform/infra/modules` (`vm_ci`, `ct`, `bare_metal`, …), one `.tf` file per group of machines. Host tags become Ansible groups; give new hosts the tags the Ansible playbooks expect.
    - **Runtime configuration**: existing roles in `ansible/roles`; a new server type gets its playbook in `ansible/playbooks/servers/` and an import in `site-homelab.yaml`; day-2 tasks go in `ansible/playbooks/operations/`.
    - **Platform**: the modules in `terraform/platform/modules` (`project`, `argocd/*`, `database`, `vault/role`, `dns/*`, `external-secrets`).
    - **Applications**: `charts/<app>` for self-developed apps, `k8s/k3s_prod/<app>/<app>.<env>.values.yaml` for environment overrides, plain manifests in `k8s/k3s_prod/<app>/` for third-party apps, `swarm/<cluster>/<stack>/compose.yml` for Swarm/standalone stacks.
- Changes that cross layers must be wired end to end (e.g. a new host in `terraform/infra` → tag → Ansible group and playbook → role map used by `terraform/platform`; a new exposed app → ArgoCD application + DNS record in platform + Traefik/HAProxy routing in `ansible/roles/haproxy`).
- Follow the conventions in `ARCHITECTURE.md`:
    - Naming: hosts `<role><nn>[.<env>]`, values files `<app>.<env>.values.yaml`.
    - Pin image tags and provider/chart versions explicitly so Renovate can manage them.
    - Run `terraform fmt` on changed Terraform directories.
- **Never edit generated files**: `ansible/inventory/inventory.yaml`, `terraform/platform/inventory.yaml`.
- **Never commit secrets**: credentials live in Vault (`.ci/retrieve_secrets.sh`, Vault k8s auth, External Secrets). Do not create or commit `backend-config.json`, `*.tfvars`, kubeconfigs, or tokens. Reference secrets through Vault paths or `ExternalSecret` resources instead.
- Keep the change scoped to the issue: do not refactor unrelated code or bump unrelated versions.

### 5. Local Validation
You cannot reach the homelab (Proxmox, k3s, Vault, Terraform state) from this environment. Run the static checks that work offline for each affected layer, and rely on the MR pipeline for the rest:

| Layer | Local checks |
| --- | --- |
| Terraform (`infra`, `platform`) | `terraform fmt -check -recursive terraform/<project>`; `terraform -chdir=terraform/<project> init -backend=false && terraform -chdir=terraform/<project> validate` |
| Ansible | `ansible-playbook --syntax-check -i localhost, <playbook>`; `ansible-lint <playbook or role>` if available |
| Helm charts | `helm lint charts/<app> -f k8s/k3s_prod/<app>/<app>.<env>.values.yaml`; `helm template` to inspect the rendered manifests |
| Manifests / YAML | `yamllint` or `python3 -c 'import yaml,sys; list(yaml.safe_load_all(open(sys.argv[1])))' <file>` |
| Compose stacks | `docker compose -f swarm/<cluster>/<stack>/compose.yml config -q` |

- If a tool is not installed or not allowed, say so in the MR note instead of claiming the check passed.
- Execute any specific verification steps from the issue's **Testing** section that can run offline; list the others (e.g. `ansible-playbook --check --diff`, DNS resolution, service reachability) in the MR note as manual steps for the reviewer.

### 6. Commit and Push
- **Verify changes**: Run `git status` and `git diff`. Stage only the files that belong to this change (`git add <paths>`); do not use `git add .`, so that secret files, generated inventories, or local tool artefacts (`.terraform/`, `.terraform.lock.hcl` changes you did not intend, `.venv/`) are never committed.
- `git commit -m "<type>: <brief summary> (#<issue-iid>)"`, where `<type>` is `feat`, `fix`, or `chore`.
- `git push -u origin <branch>`. Never force-push.

### 7. Merge Request
- Create the MR as a draft, linked to the issue:
  `glab mr create --draft --source-branch <branch> --target-branch main --title "<type>: <brief summary>" --description "Closes #<issue-iid>" --remove-source-branch --yes`
  Note the MR iid `<mr-iid>` from the printed URL.
- Check the pipeline with `glab ci status` / `glab ci get --merge-request <mr-iid> --with-job-details`. For Terraform changes, read the `plan_infra` / `plan_platform` output and flag any unexpected destroy or replacement. **Never trigger the manual `apply_*` jobs.**
- If the pipeline fails because of your change, fix it, commit, and push again until it passes.
- Mark the MR as ready: `glab mr update <mr-iid> --ready`.
- Post a summary on the MR: write the body to a file under `/tmp` and run `glab mr note create <mr-iid> < /tmp/<filename>.md`. Include the key changes per layer, the checks you ran and their results, the order in which layers must be applied (`apply_infra` → Ansible → `apply_platform` → ArgoCD sync), and the manual verification steps left to the reviewer.

### Follow-up on an existing MR
When you are asked to address review comments on an existing MR `<mr-iid>` instead of implementing a new issue:
- Check out its branch with `glab mr checkout <mr-iid>` and `git pull`, and read the comments with `glab mr view <mr-iid> --comments`. Do not create a new branch or MR.
- Address only the unresolved comments, following sections 4–6, then check the pipeline and post a summary note as in section 7. MR comments take precedence over the issue's specification.

## Skills & Tools

- **GitLab CLI**: Consult `.agent/skills/glab/SKILL.md` before running any `glab` command (`issue view`, `mr create`, `mr view`, `mr update`, `mr note create`, `ci status`).
- **Git**: Standard commands for branching, staging, committing, and pushing.
- **Project patterns**: `ARCHITECTURE.md` (layers, conventions, delivery flow), `justfile` (`validate`, inventory generation), `.gitlab-ci.yml` (pipeline jobs), `.pre-commit-config.yaml` (`terraform fmt`).

## Definition of Done (DoD)

- [ ] **Branch pushed**: All changes are committed on `<issue-iid>-<summary>` and pushed to the remote.
- [ ] **MR opened and Ready**: A single MR targeting `main`, with `Closes #<issue-iid>` in its description, no longer in "Draft" status.
- [ ] **No unstaged changes**: `git status` confirms a clean working directory (excluding untracked files that shouldn't be committed).
- [ ] The issue's acceptance criteria are covered, and the change follows the layer model and conventions in `ARCHITECTURE.md`.
- [ ] No generated files edited and no secrets committed.
- [ ] Local checks run for each affected layer, and the `validate_*` / `plan_*` jobs pass with no unexpected destroy or replacement.
- [ ] A summary note (changes, checks, apply order, manual verification) has been posted on the MR.
