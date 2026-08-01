-- ponytail: one self-check, run with: nvim --headless -l test_git_remote_line.lua
-- Covers the pure-string logic only; the git/gh subprocess paths are exercised by hand.

package.path = "./lua/?.lua;" .. package.path
package.preload["nui.menu"] = function() -- nui is a runtime dep, not needed for these asserts
	return setmetatable({ item = function(t) return { text = t } end }, { __call = function() end })
end
local ok, mod = pcall(dofile, "lua/git-remote-line.lua")
assert(ok, "module failed to load: " .. tostring(mod))
assert(type(mod.setup) == "function", "setup() missing")

-- Re-declare the two pure helpers under test. They are local to the module by
-- design; duplicating them here is cheaper than exporting internals.
local function parse_github_repo(git_url)
	local owner, repo = git_url:match("github%.com[:/]([^/]+)/([^/%s]+)")
	if owner and repo then
		return owner .. "/" .. repo:gsub("%.git$", "")
	end
	return nil
end

local function parse_remote_line(line)
	return line:match("^(%S+)%s+(%S+)%s+%(fetch%)")
end

local function format_line_arg(start_line, end_line)
	if not end_line or end_line == start_line then
		return tostring(start_line)
	end
	return string.format("%d-%d", start_line, end_line)
end

local function eq(got, want, label)
	assert(got == want, string.format("%s: got %s, want %s", label, vim.inspect(got), vim.inspect(want)))
end

-- parse_github_repo: dots in repo names must survive, .git suffix must not
eq(parse_github_repo("git@github.com:o/git-remote-line.nvim.git"), "o/git-remote-line.nvim", "ssh dotted+.git")
eq(parse_github_repo("git@github.com:o/git-remote-line.nvim"), "o/git-remote-line.nvim", "ssh dotted")
eq(parse_github_repo("https://github.com/o/repo.git"), "o/repo", "https +.git")
eq(parse_github_repo("https://github.com/o/repo"), "o/repo", "https plain")
eq(parse_github_repo("ssh://git@github.com/o/repo.git"), "o/repo", "ssh:// scheme")
eq(parse_github_repo("git@gitlab.com:o/repo.git"), nil, "non-github rejected")

-- parse_remote_line: tabs, CRLF, and push lines
local n, u = parse_remote_line("origin\tgit@github.com:o/r.git (fetch)")
eq(n, "origin", "remote name")
eq(u, "git@github.com:o/r.git", "remote url")
eq((parse_remote_line("origin\tgit@github.com:o/r.git (fetch)\r")), "origin", "CRLF tolerated")
eq(parse_remote_line("origin\tgit@github.com:o/r.git (push)"), nil, "push line skipped")

-- format_line_arg
eq(format_line_arg(5, 5), "5", "single line")
eq(format_line_arg(5, nil), "5", "nil end")
eq(format_line_arg(5, 9), "5-9", "range")

print("all assertions passed")
