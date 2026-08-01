# Git Remote Line

Generate and share GitHub permalinks for code selections directly from Neovim.

![GRL Demo](https://raw.githubusercontent.com/wiki/shahnewaz-labib/git-remote-line.nvim/assets/output.gif)

## Prerequisites

- [gh](https://cli.github.com/) installed and authenticated
- A GitHub remote (`origin`, `upstream`, etc.)

## Installation

### Using [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  "shahnewaz-labib/git-remote-line.nvim",
  config = function()
    require("git-remote-line").setup()
    vim.keymap.set({ "n", "v" }, "<leader>grl", ":GRL copy<CR>", { desc = "Copy GitHub permalink" })
    vim.keymap.set({ "n", "v" }, "<leader>gro", ":GRL open<CR>", { desc = "Open GitHub permalink in browser" })
  end,
  dependencies = {
    "MunifTanjim/nui.nvim",
  },
}
```

## Usage

Git Remote Line provides the :GRL command with the following options:

| Command     | Description                                                     |
| ----------- | --------------------------------------------------------------- |
| `:GRL copy` | Generate a github permalink and copy it to the clipboard        |
| `:GRL open` | Generate a github permalink and open it in your default browser |

When running the command:

1. If there are multiple GitHub remotes, a selection menu will appear
2. Select the remote you want to use
3. `gh browse` generates a commit-pinned permalink for the current file and line(s)
4. The URL is either copied to the clipboard or opened in your browser
