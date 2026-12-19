# GitHub Copilot Instructions

This is a **public** dotfiles repository managed with `chezmoi`.
Follow `AGENTS.md` and `CLAUDE.md` in the repository root.

## Privacy & Security Requirements (Strict)

Never introduce personal information, secrets, or environment-specific identifiers in plaintext into tracked files or commit messages:

- **Secrets**: No API keys, tokens, passwords, private keys, or certificates.
- **Personal info**: No real names, personal email addresses, or hardcoded user paths (`/Users/<name>`, `/home/<name>`, `C:\Users\<name>` — use `~`, `$HOME`, or `%USERPROFILE%`).
- **Work / project details**: Strip project/workspace paths (e.g., VSCode `chat.tools.terminal.autoApprove`), cloud project IDs (e.g., `geminicodeassist.project`), database connection profiles (e.g., `pgsql.connections`), and corporate proxy URLs/domains.
- **Device & network identifiers**: Do not commit plaintext MAC addresses, personal SSH hostnames (e.g., `remote.SSH.remotePlatform`), fixed home/office LAN subnets, or macOS `.plist` telemetry/path-history keys (`MSAppCenter*`, `NSOSPLastRootDirectory`, `NSNavLastRootDirectory`, `SUUpdateGroupIdentifier`, `NSWindow Frame *`).
- **Encryption**: Any personal configuration that must be versioned (SSH configs/keys, Wake-on-LAN hosts/MACs, backups) MUST be encrypted with `age` using chezmoi's `encrypted_` naming convention and listed under the `profile != "private"` section of `.chezmoiignore`. Never store identifiers in plaintext under `.chezmoidata/`.
- **Before committing**: Review `git diff --staged` to verify none of the above are included. Do not add AI attribution notices to commit messages.
