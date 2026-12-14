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
the `glab issue view`, `glab repo view` and `glab issue note` commands, and writes under
`/tmp` (for the note body). Any other tool call is denied.

**Interactive session:**

```bash
workshop run homelab-claude refine-issue-interactive
```

Opens a regular Claude Code session in `/project` with the Issue Refiner instructions loaded
and `GITLAB_TOKEN` set. Extra arguments are passed through to `claude`. Useful for iterating
on the agent spec or refining an issue step by step.

### Changing the workshop

- The agent's behaviour lives in [`.agent/ISSUE_REFINER.md`](./.agent/ISSUE_REFINER.md);
  edit it there rather than in the prompt in `workshop.yaml`.
- If the agent needs a new tool, add it to `--allowedTools` in the `refine-issue` action.
  Keep the list minimal: the headless run should not be able to modify the repository.
- `.workshop.lock` is managed by Workshop; commit it together with changes to `workshop.yaml`.
