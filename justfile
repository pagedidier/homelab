# justfile

set shell := ["bash", "-eu", "-o", "pipefail", "-c"]
set dotenv-load := true

projects := "infra platform"
venv := ".venv"
python := "python3"
script := "role_exporter.py"
script_dir := "terraform/platform"

venv:
    {{ python }} -m venv {{ venv }}

install: venv
    {{ venv }}/bin/pip install --upgrade pip
    {{ venv }}/bin/pip install pyyaml

_tf_cd project cmd:
    @if [[ ! " {{ projects }} " =~ " {{ project }} " ]]; then \
        echo "Unknown project: {{ project }}"; \
        exit 1; \
    fi
    cd terraform/{{ project }} && {{ cmd }}

validate project:
    just _tf_cd {{ project }} "terraform validate"

init project:
    just _tf_cd {{ project }} "terraform init -backend-config=backend-config.json"

generate_inventory_infra:
    just init infra
    cd terraform/infra && terraform output -raw inventory > ../../ansible/inventory/inventory.yaml

generate_inventory_platform: generate_inventory_infra install
    cd {{ script_dir }} && ../../{{ venv }}/bin/python {{ script }} > inventory.yaml

generate_inventory_vault: generate_inventory_infra install
    {{ venv }}/bin/python {{ script_dir }}/{{ script }} > terraform/vault/infra/inventory.yaml

# Resource recommendations from Thanos (k8s/k3s_prod/monitoring), history in hours
krr history="168" *args="":
    #!/usr/bin/env bash
    set -euo pipefail
    kubectl -n monitoring port-forward svc/thanos-query 19090:9090 >/dev/null &
    trap "kill $!" EXIT
    until curl -sf localhost:19090/-/ready >/dev/null; do sleep 1; done
    krr simple -p http://localhost:19090 --history_duration {{ history }} {{ args }}
