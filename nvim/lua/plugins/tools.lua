return {
  {
    "kristijanhusak/vim-dadbod-ui",
    dependencies = {
      { "tpope/vim-dadbod", lazy = true },
      { "kristijanhusak/vim-dadbod-completion", ft = { "sql", "mysql", "plsql" }, lazy = true },
    },
    cmd = {
      "DBUI",
      "DBUIToggle",
      "DBUIAddConnection",
      "DBUIFindBuffer",
    },
    init = function()
      vim.g.db_ui_use_nerd_fonts = 1
    end,
    config = function()
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "dbui", "dbout", "sql" },
        callback = function()
          vim.b.auto_save = false
        end,
      })
    end,
  },
  {
    "ravitemer/mcphub.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    cmd = "MCPHub",
    build = "npm install -g mcp-hub@latest",
    config = function()
      require("mcphub").setup()
    end,
  },
  {
    "coder/claudecode.nvim",
    dependencies = { "folke/snacks.nvim" },
    opts = {
      terminal_cmd = vim.fn.expand "~/.local/bin/claude",
      split_width_percentage = 0.25,
    },
    init = function()
      -- Claude profiles: each one is a separate CLAUDE_CONFIG_DIR (own login, settings, history).
      -- Add entries here to get more; `env = {}` means the default ~/.claude account.
      local profiles = {
        default = {},
        assertive = { CLAUDE_CONFIG_DIR = vim.fn.expand "~/.claude-assertive" },
        stabyl = { CLAUDE_CONFIG_DIR = vim.fn.expand "~/.claude-stabyl" },
      }
      local order = { "default", "assertive", "stabyl" }
      local current, current_skip = "default", false
      local skip_flag = "--dangerously-skip-permissions"

      local function use_profile(name, skip)
        if not profiles[name] then
          return vim.notify("Unknown Claude profile: " .. tostring(name), vim.log.levels.ERROR)
        end
        require("lazy").load { plugins = { "claudecode.nvim" } }
        local terminal = require "claudecode.terminal"
        if name ~= current or skip ~= current_skip then
          terminal.close() -- a running session keeps its old account/flags, so end it first
          terminal.setup(nil, vim.fn.expand "~/.local/bin/claude", profiles[name])
          current, current_skip = name, skip
        end
        vim.notify("Claude profile: " .. name .. (skip and " (skip permissions)" or ""))
        terminal.focus_toggle(nil, skip and skip_flag or nil)
      end

      -- :ClaudeProfile [name] [yolo]  -- "yolo" adds --dangerously-skip-permissions
      vim.api.nvim_create_user_command("ClaudeProfile", function(args)
        local name, flag = unpack(vim.split(args.args, "%s+", { trimempty = true }))
        if name then
          return use_profile(name, flag == "yolo")
        end
        local choices = {}
        for _, n in ipairs(order) do
          table.insert(choices, { name = n, skip = false, label = n })
          table.insert(choices, { name = n, skip = true, label = n .. " (skip permissions)" })
        end
        vim.ui.select(choices, {
          prompt = "Claude profile (current: " .. current .. ")",
          format_item = function(c)
            return c.label
          end,
        }, function(choice)
          if choice then
            use_profile(choice.name, choice.skip)
          end
        end)
      end, {
        nargs = "*",
        complete = function(_, line)
          return #vim.split(line, "%s+") > 2 and { "yolo" } or order
        end,
        desc = "Pick which Claude account/profile to run",
      })
    end,
    keys = {
      { "<leader>aP", "<cmd>ClaudeProfile<cr>", desc = "Pick Claude profile (+ skip permissions)" },
      { "<leader>ac", "<cmd>ClaudeCode<cr>", desc = "Toggle Claude" },
      { "<leader>af", "<cmd>ClaudeCodeFocus<cr>", desc = "Focus Claude" },
      { "<leader>as", "<cmd>ClaudeCodeSend<cr>", mode = "v", desc = "Send to Claude" },
      { "<leader>am", "<cmd>ClaudeCodeSelectModel<cr>", desc = "Select Claude model" },
      { "<leader>ab", "<cmd>ClaudeCodeAdd %<cr>", desc = "Add buffer to Claude" },
      { "<leader>aa", "<cmd>ClaudeCodeDiffAccept<cr>", desc = "Accept diff" },
      { "<leader>ad", "<cmd>ClaudeCodeDiffDeny<cr>", desc = "Deny diff" },
      { "<leader>ar", "<cmd>ClaudeCode --resume<cr>", desc = "Resume Claude conversation" },
      { "<leader>ao", "<cmd>ClaudeCode --continue<cr>", desc = "Continue last Claude conversation" },
      { "<leader>ay", "<cmd>ClaudeCode --dangerously-skip-permissions<cr>", desc = "Claude (skip permissions)" },
    },
  },
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = { "markdown" },
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "nvim-tree/nvim-web-devicons",
    },
    opts = {
      injections = { enabled = false },
    },
  },
  {
    "sindrets/diffview.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewToggleFiles" },
    opts = {
      enhanced_diff_hl = true,
      hooks = {
        view_opened = function()
          vim.cmd [[highlight DiffAdd guibg=#266b21 guifg=NONE]]
          vim.cmd [[highlight DiffChange guibg=#21476b guifg=NONE]]
          vim.cmd [[highlight DiffDelete guibg=#700202 guifg=NONE]]
          vim.cmd [[highlight DiffText guibg=#1a1078 guifg=NONE]]
        end,
      },
    },
  },
}
