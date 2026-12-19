# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Chezmoi Reference

If you need help with chezmoi usage:
- Use web search for current information
- Refer to `@docs/chezmoi-guide.md` for comprehensive documentation

## Common Chezmoi Commands

### Initialization and Setup
- `chezmoi init` - Initialize chezmoi in current directory
- `chezmoi init --apply <repo>` - Clone and apply dotfiles from repository
- `chezmoi init --apply --verbose <repo>` - Clone and apply with verbose output

### Managing Files
- `chezmoi add <file>` - Add a file to chezmoi management
- `chezmoi add --template <file>` - Add as template file
- `chezmoi add --recursive <dir>` - Add directory recursively
- `chezmoi edit <file>` - Edit source file in your editor
- `chezmoi re-add <file>` - Update source from modified destination

### Reviewing Changes
- `chezmoi diff` - Show what changes would be made
- `chezmoi status` - List files that would be changed
- `chezmoi verify` - Verify destination matches source

### Applying Changes
- `chezmoi apply` - Apply all changes
- `chezmoi apply <file>` - Apply specific file
- `chezmoi update` - Pull latest changes and apply

### Version Control
- `chezmoi cd` - Enter source directory
- `chezmoi git <command>` - Run git command in source directory
- `chezmoi git status` - Check git status
- `chezmoi git add .` - Stage changes
- `chezmoi git commit -m "message"` - Commit changes

**Note**: When Claude Code creates commits, do not include Claude Code attribution or generation notices in commit messages.

## Repository Structure

### File Naming Conventions
- `dot_<name>` → `.name` (dotfiles)
- `<name>.tmpl` → Template file processed with Go templates
- `executable_<name>` → File with execute permissions
- `private_<name>` → File with 600 permissions
- `readonly_<name>` → File without write permissions
- `exact_<dir>` → Directory managed exactly (removes extra files)

### Special Directories and Files
- `.chezmoiignore` - Patterns to ignore (can be templated)
- `.chezmoitemplates/` - Reusable template snippets
- `.chezmoiscripts/` - Scripts that don't get copied to home
- `run_once_<name>` - Scripts that run once
- `run_onchange_<name>` - Scripts that run when content changes

## Cross-Platform Configuration

### Template Variables
- `{{ .chezmoi.os }}` - Operating system (linux/darwin/windows)
- `{{ .chezmoi.hostname }}` - Machine hostname
- `{{ .chezmoi.username }}` - Current username
- `{{ .chezmoi.arch }}` - Architecture (amd64/arm64 etc)

### OS-Specific Handling
```go
{{ if eq .chezmoi.os "darwin" -}}
# macOS specific configuration
{{ else if eq .chezmoi.os "linux" -}}
# Linux specific configuration
{{ else if eq .chezmoi.os "windows" -}}
# Windows specific configuration
{{ end -}}
```

## Important Guidelines for New Configurations

When adding new configurations, **always follow this planning process**:

1. **Identify target paths** for each OS:
   - Linux: Usually `~/.config/appname/`
   - macOS: May use `~/Library/Application Support/` or `~/.config/`
   - Windows: Often `%APPDATA%` or `%LOCALAPPDATA%`

2. **Determine if templating is needed**:
   - Different paths per OS
   - Machine-specific values (emails, usernames)
   - Conditional features based on environment

3. **Configure `.chezmoiignore.tmpl`**:
   - Exclude OS-specific files on other platforms
   - Prevent README.md from being copied to home

4. **Plan automation scripts** if needed:
   - `run_once_` for initial setup
   - `run_onchange_` for configuration that needs reloading

5. **Test changes** before applying:
   - Always run `chezmoi diff` first
   - Use `chezmoi apply --dry-run` for safety

## Configuration Patterns

### Shared Configuration Content
- Use `.chezmoitemplates/` for common content across multiple files
- Include shared templates: `{{ template "common_config.tmpl" . }}`
- Factor out repeated sections to avoid duplication

### Cross-Platform Application Settings
- **Same path on all OS**: Use `dot_config/appname/` directly
- **Different paths per OS**: Create multiple target paths, use `.chezmoiignore.tmpl` to exclude irrelevant ones
- **Platform-specific features**: Use conditional templating with `{{ if eq .chezmoi.os "..." }}`

### System Settings Integration
- **File-based settings**: Manage directly as dotfiles
- **Database/registry settings**: Export to files, use `run_onchange_` scripts to apply
- **Script pattern**: Hash content in comment to trigger on changes
  ```bash
  # config_file.ext hash: {{ include "config_file.ext" | sha256sum }}
  ```

### Script Templates
- **Cross-platform shebang**: Always use `{{ template "shebang-bash.tmpl" . }}` instead of hardcoded `#!/bin/bash`
- **Handles Android/Termux**: Automatically uses correct bash path for different platforms
- **Template location**: `.chezmoitemplates/shebang-bash.tmpl` provides consistent shebang across all scripts
- **PowerShell scripts must be ASCII-only**: chezmoi runs `.ps1` scripts with Windows PowerShell 5.1, which reads BOM-less UTF-8 as the ANSI code page (cp932 on Japanese Windows). Multibyte characters (Japanese comments, em dashes, emoji) can swallow the following newline and comment out the next line, causing parse errors. Write comments and strings in `.chezmoiscripts/*.ps1.tmpl` and `.chezmoitemplates/*.ps1.tmpl` in English/ASCII.

## Best Practices

1. **Avoid hardcoding sensitive data** - Use templates and config variables
2. **Make scripts idempotent** - Safe to run multiple times
3. **Use meaningful commit messages** - Document what changed and why
4. **Run `chezmoi doctor`** periodically to check setup health
5. **Review changes with `chezmoi diff`** before applying
6. **Keep the repository structure clean** - Mirror home directory layout
7. **Document complex configurations** in comments or README

## Troubleshooting

- `chezmoi doctor` - Diagnose common issues
- `chezmoi execute-template` - Test template expressions
- Check file permissions if scripts fail to execute
- Verify paths exist before adding files

## File Creation Guidelines

- **Security Review**: Before adding any file, verify it doesn't contain sensitive information
- **Repository Appropriateness**: If a file shouldn't be in the public repository, add it to `.gitignore`
- **Dynamic Files**: Exclude auto-generated or session-specific files using `.chezmoiignore`

## Legacy Dotfiles Migration
- `@dotfiles_old/` contains the previous version of dotfiles that needs to be migrated to chezmoi
- Migration plan and progress are documented in `.claude/` directory
- Refer to `.claude/migration-plan.md` for detailed migration strategy and status

## Security Considerations for Public Repository

**IMPORTANT**: This repository is **publicly hosted on GitHub**. See also `AGENTS.md` (shared rules for all AI agents). Never commit personal information, secrets, or environment-specific identifiers in plaintext—including in commit messages or comments.

### Never Commit in Plaintext
- **Secrets & credentials**: SSH private keys, API tokens, passwords, certificates, session data.
- **Personal identifiers**: Real names, personal email addresses (use GitHub noreply email for commits), hardcoded user home paths (`/Users/<name>`, `/home/<name>`, `C:\Users\<name>` — use `~`, `$HOME`, or `%USERPROFILE%`).
- **Work & project-specific details**:
  - Workspace/project paths or command histories in app configs (e.g., VSCode `chat.tools.terminal.autoApprove`).
  - Cloud project/account IDs (e.g., `geminicodeassist.project`).
  - Local database names or connection profiles (e.g., VSCode `pgsql.connections`, `pgsql.serverGroups`).
  - Corporate proxy URLs or internal domains (manage via `.chezmoi.toml.tmpl` prompts).
- **Device & network identifiers**:
  - Personal/internal hostnames (e.g., VSCode `remote.SSH.remotePlatform`).
  - MAC addresses (e.g., Wake-on-LAN targets).
  - Fixed private IP addresses or specific home/office LAN subnets (e.g., `192.168.xx.*`).
  - Telemetry/device UUIDs and path history in macOS `.plist` exports (`MSAppCenter*`, `NSOSPLastRootDirectory`, `NSNavLastRootDirectory`, `SUUpdateGroupIdentifier`, `NSWindow Frame *`).

### Encryption & Templating Rules
- **Personal settings that must be stored** (SSH keys/configs, Wake-on-LAN host/MAC list in `dot_config/wol/encrypted_private_hosts.conf.age`, dconf/profile backups): encrypt with `age` (`encrypted_` prefix) and add their target paths to the `profile != "private"` section in `.chezmoiignore`.
- **Never store identifiers in plaintext under `.chezmoidata/`**.
- **Environment variables & templates**: Use `.chezmoi.toml.tmpl` and `~/.config/chezmoi/chezmoi.toml` (not in repo) for machine-specific settings such as git user/email and proxy configuration.
- **Personal plugins**: Most personal Neovim configurations have been made generic (`memo.nvim` is a public plugin).

### Pre-Commit Review Checklist
Before committing any change (especially when updating exported configs for VSCode, iTerm2, AltTab, Karabiner, or shell files):
1. Review `git diff --staged` for any email addresses, MAC addresses, private IP subnets, hostnames, cloud project IDs, DB names, workspace paths, or `.plist` telemetry/UUIDs.
2. Strip machine-local or auto-generated entries before staging.
3. Confirm new `encrypted_` files are properly `age`-encrypted and excluded in `.chezmoiignore` for `public` profiles.