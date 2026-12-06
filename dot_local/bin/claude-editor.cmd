@echo off
rem GUI editor for Claude Code Ctrl+G on Windows.
rem A terminal editor (nvim) in the same console crashes Claude Code
rem (anthropics/claude-code#84264). --no-fork waits until Neovide exits.
neovide --no-fork %*
