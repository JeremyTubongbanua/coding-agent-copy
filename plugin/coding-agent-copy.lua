-- Register :CodingAgentCopy so the command works without calling setup().
-- setup() re-registers it if `command` is renamed or disabled.
if vim.g.loaded_coding_agent_copy then
  return
end
vim.g.loaded_coding_agent_copy = true

require("coding-agent-copy").create_command("CodingAgentCopy")
