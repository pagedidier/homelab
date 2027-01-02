# justfile

set shell := ["bash", "-eu", "-o", "pipefail", "-c"]
set dotenv-load := true

projects := "infra platform vault/infra"
venv := ".venv"
python := "python3"
# CI installs py3-yaml with apk and uses the system python, no venv or pip needed
py := if env("CI", "") != "" { python } else { venv + "/bin/python" }
script := "role_exporter.py"
script_dir := "terraform/platform"

# GitLab-managed OpenTofu state (http backend). State name = project path with "/" -> "-"
# (infra, platform, vault-infra). In CI the job token is used, locally set
# TF_HTTP_USERNAME / TF_HTTP_PASSWORD (GitLab username + PAT with api scope) in .env
gitlab_api := env("CI_API_V4_URL", "https://gitlab.com/api/v4")
gitlab_project := env("CI_PROJECT_ID", "54910045")
export TF_HTTP_USERNAME := env("TF_HTTP_USERNAME", if env("CI_JOB_TOKEN", "") != "" { "gitlab-ci-token" } else { "" })
export TF_HTTP_PASSWORD := env("TF_HTTP_PASSWORD", env("CI_JOB_TOKEN", ""))

venv:
    {{ python }} -m venv {{ venv }}

install:
    #!/usr/bin/env bash
    set -euo pipefail
    [[ -n "${CI:-}" ]] && exit 0
    [[ -d {{ venv }} ]] || {{ python }} -m venv {{ venv }}
    {{ venv }}/bin/pip install --upgrade pip
    {{ venv }}/bin/pip install pyyaml

_check project:
    @if [[ ! " {{ projects }} " =~ " {{ project }} " ]]; then \
        echo "Unknown project: {{ project }}"; \
        exit 1; \
    fi

# Run any tofu command in a project, e.g. `just tf infra plan`
tf project *args: (_check project)
    tofu -chdir=terraform/{{ project }} {{ args }}

validate project: (_check project)
    tofu -chdir=terraform/{{ project }} init -backend=false -input=false
    tofu -chdir=terraform/{{ project }} validate

init project: (_check project)
    #!/usr/bin/env bash
    set -euo pipefail
    address="{{ gitlab_api }}/projects/{{ gitlab_project }}/terraform/state/{{ replace(project, "/", "-") }}"
    tofu -chdir=terraform/{{ project }} init -reconfigure -input=false \
        -backend-config="address=$address" \
        -backend-config="lock_address=$address/lock" \
        -backend-config="unlock_address=$address/lock" \
        -backend-config="lock_method=POST" \
        -backend-config="unlock_method=DELETE" \
        -backend-config="retry_wait_min=5"

# Reads the inventory output straight from the GitLab state API: no `tofu init`, so no
# provider downloads (same as `tofu output -raw inventory`)
generate_inventory_infra:
    curl -fsS -u "$TF_HTTP_USERNAME:$TF_HTTP_PASSWORD" \
        "{{ gitlab_api }}/projects/{{ gitlab_project }}/terraform/state/infra" \
        | jq -ej '.outputs.inventory.value' > ansible/inventory/inventory.yaml

generate_inventory_platform: generate_inventory_infra install
    cd {{ script_dir }} && {{ if py == python { python } else { "../../" + py } }} {{ script }} > inventory.yaml

generate_inventory_vault: generate_inventory_infra install
    {{ py }} {{ script_dir }}/{{ script }} > terraform/vault/infra/inventory.yaml

# Resource recommendations from Thanos (k8s/k3s_prod/monitoring), history in hours
krr history="168" *args="":
    #!/usr/bin/env bash
    set -euo pipefail
    kubectl -n monitoring port-forward svc/thanos-query 19090:9090 >/dev/null &
    trap "kill $!" EXIT
    until curl -sf localhost:19090/-/ready >/dev/null; do sleep 1; done
    krr simple -p http://localhost:19090 --history_duration {{ history }} {{ args }}
