# Contributing

## Running the Issue Refiner workshop

The repository ships an [Ubuntu Workshop](https://ubuntu.com/workshop/docs/) definition
([`workshop.yaml`](./workshop.yaml)) that runs the Issue Refiner agent
([`.agent/ISSUE_REFINER.md`](./.agent/ISSUE_REFINER.md)) with Claude Code inside a sandboxed
LXD container. The agent reads a GitLab issue, explores the repository, and posts a refined,
implementation-ready specification back to the issue as a comment.

### Prerequisites

On the host machine:

- [Ubuntu Workshop](https://ubuntu.com/workshop/docs/) and LXD installed and initialised
- `secret-tool` (package `libsecret-tools`) with a running keyring (e.g. GNOME Keyring)
- [Claude Code](https://docs.claude.com/en/docs/claude-code) installed, to generate a token
- A Claude subscription
- A GitLab personal access token with the `api` scope (needed to post issue notes)

### 1. Store the secrets (one-time)

Secrets are kept in the host keyring and never written to the repository.
`secret-tool` prompts for each value.

```bash
# Generate a long-lived Claude token and copy the printed value
claude setup-token

# Store the Claude token
secret-tool store --label="claude code" --collection=default service claude-code

# Store the GitLab PAT (api scope)
secret-tool store --label="gitlab issue refiner" --collection=default service gitlab account issue-refiner
```

### 2. Launch the workshop and connect the secrets

From the repository root:

```bash
workshop launch
workshop connect homelab-claude/claude-code:oauth-token :claude-oauth
workshop connect homelab-claude/claude-code:gitlab-token :gitlab-token
```

`workshop launch` creates the `homelab-claude` container (Ubuntu 24.04) and mounts the
repository at `/project`. The `connect` commands wire the keyring secrets (`claude-oauth`,
`gitlab-token` slots) to the `claude-code` SDK inside the container.

### 3. Run the agent

**Headless, on a single issue:**

```bash
workshop run homelab-claude refine-issue <issue-iid>
```

`<issue-iid>` is the issue number in the GitLab project (e.g. `42`). The action:

1. installs or updates `glab` to the latest GitLab release (older builds can't read note
   bodies from stdin) and `jq` if missing;
2. runs `claude -p` with the Issue Refiner instructions appended to the system prompt;
3. streams Claude's progress (text, tool calls and a final summary line) to the terminal.

In headless mode Claude is restricted to read-only repository tools (`Read`, `Grep`, `Glob`),
the `glab issue view`, `glab repo view` and `glab issue note` commands, and reads/writes under
`/tmp` (for the note body, which `glab issue note <iid> < /tmp/<file>` then reads back).
Any other tool call is denied.

**Interactive session:**

```bash
workshop run homelab-claude refine-issue-interactive
```

Opens a regular Claude Code session in `/project` with the Issue Refiner instructions loaded
and `GITLAB_TOKEN` set. Extra arguments are passed through to `claude`. Useful for iterating
on the agent spec or refining an issue step by step.

### Running the Issue Implementer

```bash
workshop run homelab-claude implement-issue <issue-iid>
```

Runs the Issue Implementer agent ([`.agent/ISSUE_IMPLEMENTER.md`](./.agent/ISSUE_IMPLEMENTER.md))
headlessly on one refined issue: it creates a `<issue-iid>-<summary>` branch from `main`,
implements the issue, commits, pushes, opens a draft MR (`Closes #<issue-iid>`), marks it ready
once the pipeline passes and posts a summary note. It reuses the `gitlab-token` secret, which
must be allowed to push (a PAT with the `api` scope is enough).

- **Files**: Claude can only edit files inside the repository (plus `/tmp` for the MR note).
  The generated inventories and `.git/` are explicitly denied.
- **Commands**: only the `glab mr|issue|ci|repo` and `git` subcommands the spec needs
  (including `glab mr create` and `git switch`), plus
  `helm lint|template` and `yamllint`. `ssh`, `scp`, `rsync`, `terraform`, `tofu`, `ansible`,
  `git config|remote|-c` and force pushes are denied. Terraform/Ansible validation is left to
  the MR pipeline.
- **Git transport**: the SSH remote is rewritten to HTTPS with the GitLab token via
  process-scoped `GIT_CONFIG_*` variables, and SSH is disabled (`GIT_SSH_COMMAND=false`).
  The host's `.git/config` is not changed.
- **Working tree**: `/project` is your host checkout. The action refuses to start if tracked
  files have uncommitted changes, and switches back to your original branch when it ends.

### Changing the workshop

- The agent's behaviour lives in [`.agent/ISSUE_REFINER.md`](./.agent/ISSUE_REFINER.md);
  edit it there rather than in the prompt in `workshop.yaml`.
- If the agent needs a new tool, add it to `--allowedTools` in the `refine-issue` action.
  Keep the list minimal: the headless run should not be able to modify the repository.
- `.workshop.lock` is managed by Workshop; commit it together with changes to `workshop.yaml`.
