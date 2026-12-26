import yaml
from pathlib import Path
from collections import defaultdict

ANSIBLE_ROOT = Path(__file__).resolve().parents[2] / "ansible"
INVENTORY = ANSIBLE_ROOT / "inventory" / "inventory.yaml"
PLAYBOOK_DIR = ANSIBLE_ROOT / "playbooks" / "servers"
ROLES_DIR = ANSIBLE_ROOT / "roles"


def load_yaml(file):
    with open(file, "r") as f:
        return yaml.safe_load(f)


def collect_all_hosts(inv):
    """
    Collect all host metadata from all.hosts.
    Returns:
      - host_ip: mapping of inventory host name -> resolved address/hostname
    """
    host_ip = {}

    all_section = inv.get("all", {}) or {}
    hosts = all_section.get("hosts", {}) or {}

    if isinstance(hosts, dict):
        for host, params in hosts.items():
            if isinstance(params, dict):
                host_ip[host] = (
                    params.get("hostname")
                    or params.get("ansible_host")
                    or host
                )
            else:
                # Host exists but has no params in inventory
                host_ip[host] = host

    return host_ip


def parse_inventory_group(name, data, hosts_by_group):
    """
    Recursively parse an inventory group and return all host names
    belonging to this group (including hosts from nested children).
    """
    collected_hosts = []

    # --- Process hosts under this group ---
    hosts = data.get("hosts", {}) or {}
    if isinstance(hosts, dict):
        for host in hosts.keys():
            collected_hosts.append(host)

    # --- Process children recursively ---
    children = data.get("children", {}) or {}
    if isinstance(children, dict):
        for child_name, child_data in children.items():
            child_hosts = parse_inventory_group(child_name, child_data, hosts_by_group)
            collected_hosts.extend(child_hosts)

    # Remove duplicates but preserve order
    collected_hosts = list(dict.fromkeys(collected_hosts))

    # Register the aggregated host list for this group
    hosts_by_group[name] = collected_hosts

    return collected_hosts


def collect_inventory_hosts():
    inv = load_yaml(INVENTORY)

    hosts_by_group = {}
    host_ip = collect_all_hosts(inv)

    top = inv.get("all", {}) or {}
    top_children = top.get("children", {}) or {}

    # Recurse through all first-level children under 'all'
    for group_name, group_data in top_children.items():
        parse_inventory_group(group_name, group_data, hosts_by_group)

    return hosts_by_group, host_ip


def role_name_of(role):
    if isinstance(role, dict):
        return role.get("role")
    return role


def resolve_role_dependencies(role_name, seen=None):
    """
    Return the role and all the roles it depends on (meta/main.yml), recursively.
    """
    if seen is None:
        seen = []
    if role_name in seen:
        return seen
    seen.append(role_name)

    meta_file = ROLES_DIR / role_name / "meta" / "main.yml"
    if meta_file.exists():
        meta = load_yaml(meta_file) or {}
        for dependency in meta.get("dependencies", []) or []:
            dependency_name = role_name_of(dependency)
            if dependency_name:
                resolve_role_dependencies(dependency_name, seen)

    return seen


def collect_roles_from_playbooks():
    role_to_groups = defaultdict(set)

    for playbook_file in PLAYBOOK_DIR.glob("*.yaml"):
        playbook = load_yaml(playbook_file)
        if not playbook:
            continue

        for block in playbook:
            group = block.get("hosts")
            if not group:
                continue

            for role in block.get("roles", []):
                role_name = role_name_of(role)
                if not role_name:
                    continue
                for resolved_role in resolve_role_dependencies(role_name):
                    role_to_groups[resolved_role].add(group)

    return role_to_groups


def build_role_maps():
    """
    Returns:
      - role_to_ips: role -> resolved address/hostname of each host
      - role_to_hosts: role -> inventory host names
    """
    hosts_by_group, host_ip = collect_inventory_hosts()
    roles_to_groups = collect_roles_from_playbooks()
    role_to_ips = defaultdict(list)
    role_to_hosts = defaultdict(list)

    for role, groups in roles_to_groups.items():
        for group in groups:
            if group in hosts_by_group:
                hosts = hosts_by_group[group]
            else:
                # If a playbook targets a single host directly
                hosts = [group] if group in host_ip else []

            for host in hosts:
                if host in host_ip:
                    role_to_ips[role].append(host_ip[host])
                    role_to_hosts[role].append(host)

    return role_to_ips, role_to_hosts


if __name__ == "__main__":
    role_to_ips, role_to_hosts = build_role_maps()
    output = {
        "roles": {role: ips for role, ips in role_to_ips.items()},
        "role_hosts": {role: hosts for role, hosts in role_to_hosts.items()},
    }
    print(yaml.dump(output, sort_keys=False))