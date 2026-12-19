# Repository Rules for AI Agents

This repository is a **public** dotfiles repository managed with [chezmoi](https://www.chezmoi.io/).
All agents (Antigravity, GitHub Copilot, Claude Code, etc.) MUST strictly prevent personal information, secrets, and environment-specific identifiers from being committed in plaintext.

## Mandatory Privacy & Security Rules

### 1. Never Commit in Plaintext
Before editing, adding, or committing any file, ensure none of the following are included in plaintext (including in commit messages and comments):

- **Credentials & Secrets**: API keys, personal access tokens, passwords, private keys, certificates, or session tokens.
- **Personal Identifiers**: Real names, personal email addresses (use GitHub noreply email for Git commits), or hardcoded user home paths (`/Users/<user>`, `/home/<user>`, `C:\Users\<user>` — use `~`, `$HOME`, or `%USERPROFILE%` instead).
- **Work / Project-Specific Details**:
  - Project/campaign names or local workspace paths in tool configs (e.g., VSCode `chat.tools.terminal.autoApprove`).
  - Cloud project IDs (e.g., `geminicodeassist.project`, GCP/AWS/Azure account or project IDs).
  - Local database names or connection profiles (e.g., VSCode `pgsql.connections`, `pgsql.serverGroups`).
  - Corporate proxy URLs, internal domains, or internal service endpoints (always prompt/template via `.chezmoi.toml.tmpl`).
- **Device & Network Identifiers**:
  - Personal or internal hostnames (e.g., VSCode `remote.SSH.remotePlatform`).
  - MAC addresses (e.g., Wake-on-LAN targets).
  - Fixed private IP addresses or specific home/office LAN subnets (e.g., `192.168.xx.*`).
  - Telemetry/device UUIDs and path history embedded in exported macOS `.plist` files (e.g., `MSAppCenter*`, `NSOSPLastRootDirectory`, `NSNavLastRootDirectory`, `SUUpdateGroupIdentifier`, `NSWindow Frame *`).

### 2. Encrypt Personal Settings with `age`
When personal or device-identifying configuration must be stored in this repository (e.g., SSH keys, SSH host configs, Wake-on-LAN host/MAC lists, dconf dumps, exported editor profiles):

- Encrypt the file with `age` using chezmoi's `encrypted_` prefix (e.g., `dot_config/wol/encrypted_private_hosts.conf.age`).
- Add its target path to the `profile != "private"` block in `.chezmoiignore` so `public` machines do not require the `age` private key.
- Never place MAC addresses, hostnames, or other identifying values in plaintext data files under `.chezmoidata/`.

### 3. Pre-Commit Checklist
Whenever importing/syncing app configs (VSCode, iTerm2, AltTab, Karabiner, etc.) or creating a commit:

1. Inspect `git diff --staged` line by line.
2. Strip any auto-generated telemetry, UUIDs, window frames, SSH host names, DB profiles, cloud project IDs, or workspace-specific command approvals.
3. Verify no personal email address, MAC address, private IP subnet, or hardcoded username path appears in the diff or commit message.
4. Keep PowerShell scripts (`.ps1` / `.ps1.tmpl`) ASCII-only per `CLAUDE.md`.
5. Do not add AI attribution lines to commit messages.
