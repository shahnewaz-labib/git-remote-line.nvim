local Menu = require("nui.menu")

---@param start_line number
---@param end_line number
---@return string
local function format_line_arg(start_line, end_line)
	if not end_line or end_line == start_line then
		return tostring(start_line)
	end
	return string.format("%d-%d", start_line, end_line)
end

---@param url string
local function copy_to_clipboard(url)
	vim.fn.setreg("+", url)
	vim.fn.setreg('"', url)
	print("URL copied to clipboard: " .. url)
end

---@param git_url string
---@return string|nil
local function parse_github_repo(git_url)
	local owner, repo = git_url:match("github%.com[:/]([^/]+)/([^/%s]+)")
	if owner and repo then
		-- only the .git suffix is not part of the name; repo names may contain dots
		return owner .. "/" .. repo:gsub("%.git$", "")
	end
	return nil
end

---@param remote_name string
---@return string
local function get_commit_hash(remote_name)
	local branch = vim.fn.system({ "git", "symbolic-ref", "--quiet", "--short", "HEAD" }):gsub("%s+", "")
	if vim.v.shell_error ~= 0 or branch == "" then
		-- detached HEAD: the checked-out commit is the one being viewed
		return vim.fn.system({ "git", "rev-parse", "HEAD" }):gsub("%s+", "")
	end

	-- ponytail: local remote-tracking ref first; only hit the network if it's missing
	local tracked = vim.fn.system({ "git", "rev-parse", "--verify", "--quiet", remote_name .. "/" .. branch })
	if vim.v.shell_error == 0 then
		return tracked:gsub("%s+", "")
	end

	local out = vim.fn.system({ "git", "ls-remote", remote_name, branch })
	local remote_hash = vim.v.shell_error == 0 and out:match("^(%x+)")
	if remote_hash then
		return remote_hash
	end

	print("Warning: Using local HEAD, couldn't find commit on remote")
	return vim.fn.system({ "git", "rev-parse", "HEAD" }):gsub("%s+", "")
end

---@return string|nil
local function get_file_relative_path()
	local file = vim.api.nvim_buf_get_name(0)
	if file == "" then
		return nil
	end

	-- quotePath=false keeps non-ASCII paths literal instead of octal-escaped
	local out = vim.fn.systemlist({
		"git",
		"-c",
		"core.quotePath=false",
		"ls-files",
		"--full-name",
		"--error-unmatch",
		"--",
		file,
	})
	if vim.v.shell_error ~= 0 or #out ~= 1 then
		return nil
	end
	return out[1]
end

---@param relative_path string
---@param start_line number
---@param end_line number
---@param repo string
---@param commit_hash string
---@return string|nil, string|nil
local function gh_browse(relative_path, start_line, end_line, repo, commit_hash)
	local out = vim.fn.systemlist({
		"gh",
		"browse",
		relative_path .. ":" .. format_line_arg(start_line, end_line),
		"--no-browser",
		"--commit=" .. commit_hash,
		"-R",
		repo,
	})

	if vim.v.shell_error ~= 0 or #out == 0 then
		local err = table.concat(out, "\n")
		return nil, err ~= "" and err or "gh browse failed"
	end
	return out[1]
end

---@return { name: string, url: string, repo: string }[]
local function get_github_remotes()
	local remotes = {}
	for _, line in ipairs(vim.fn.systemlist({ "git", "remote", "-v" })) do
		local name, url = line:match("^(%S+)%s+(%S+)%s+%(fetch%)")
		local repo = url and parse_github_repo(url)
		if repo then
			table.insert(remotes, { name = name, url = url, repo = repo })
		end
	end
	return remotes
end

---@param remote { name: string, repo: string }
---@param start_line number
---@param end_line number
---@param mode "copy"|"open"
local function share_lines(remote, start_line, end_line, mode)
	local relative_path = get_file_relative_path()
	if not relative_path then
		print("File is not tracked by git")
		return
	end

	local url, err = gh_browse(relative_path, start_line, end_line, remote.repo, get_commit_hash(remote.name))
	if not url then
		print("Failed to generate URL: " .. err)
		return
	end

	if mode == "copy" then
		copy_to_clipboard(url)
	else
		vim.ui.open(url)
		print("Opening in browser: " .. url)
	end
end

---@param start_line number
---@param end_line number
---@param mode "copy"|"open"
local function build_github_url(start_line, end_line, mode)
	vim.fn.system({ "git", "rev-parse", "--is-inside-work-tree" })
	if vim.v.shell_error ~= 0 then
		print("Not a git repo")
		return
	end

	if vim.fn.executable("gh") ~= 1 then
		print("gh CLI not found in PATH")
		return
	end

	local github_remotes = get_github_remotes()
	if #github_remotes == 0 then
		print("No GitHub remotes found")
		return
	end

	local menu_items = {}
	for _, remote in ipairs(github_remotes) do
		table.insert(menu_items, Menu.item(remote.name .. "  " .. remote.url))
	end

	local menu = Menu({
		position = "50%",
		size = {
			width = 80,
			height = 10,
		},
		border = {
			style = "single",
			text = {
				top = "Select a Git Remote",
				top_align = "center",
			},
		},
	}, {
		lines = menu_items,
		max_width = 80,
		keymap = {
			focus_next = { "j", "<Down>", "<Tab>" },
			focus_prev = { "k", "<Up>", "<S-Tab>" },
			close = { "<Esc>", "q" },
			submit = { "<CR>", "<Space>" },
		},
		on_submit = function(item)
			local remote_name = item.text:match("^(%S+)")
			local remote = vim.tbl_filter(function(r)
				return r.name == remote_name
			end, github_remotes)[1]

			if not remote then
				print("No remote found")
				return
			end

			share_lines(remote, start_line, end_line, mode)
		end,
	})

	menu:mount()
end

local M = {}

M.setup = function()
	vim.api.nvim_create_user_command("GRL", function(opts)
		if opts.args ~= "copy" and opts.args ~= "open" then
			print("Invalid mode. Usage: GRL copy|open")
			return
		end
		build_github_url(opts.line1, opts.line2, opts.args)
	end, {
		nargs = 1,
		range = true,
		desc = "GitHub Remote Line - Generate GitHub URL for current line(s)",
		complete = function()
			return { "copy", "open" }
		end,
	})
end

return M
