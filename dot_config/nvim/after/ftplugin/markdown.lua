-- vim-markdown は Insert の出入り・保存・CursorHold のたびに全行を走査し、コードブロックの言語を調べる。
-- 90KB で 1 回約 75ms かかるうえ、コードブロックの色付けは treesitter が担うため止める。
-- (同じグループの折りたたみ更新も止まるが、vim_markdown_folding_disabled = 1 なので影響しない)
pcall(vim.api.nvim_clear_autocmds, { group = "Mkd", buffer = 0 })
