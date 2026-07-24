## matchprune

The missing action for readline.

```lua
{ "phanen/matchprune.nvim" }
```

```lua
vim.keymap.set('c', '<M-w>', function() require('matchprune').delete_backward() end)
vim.keymap.set('c', '<M-d>', function() require('matchprune').delete_forward() end)
-- vim.keymap.set('c', '<M-w>', function() require('matchprune').delete_backward_dwim() end)
-- vim.keymap.set('c', '<M-d>', function() require('matchprune').delete_forward_dwim() end)
```

The `delete_*_dwim` variants fall through to the opposite direction on fail.

## TODO
completion/picker query integration
