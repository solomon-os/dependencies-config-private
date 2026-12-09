local base_opts = {
  backend = "terminal",
  -- Separate account homes can have stale background-server sockets.
  cmd = { "codex" },
  cwd = "root",
  focus_after_send = false,
  terminal = { auto_close = false }, -- Keep startup errors visible.
}

return {
  {
    "nwiizo/codex.nvim",
    cmd = {
      "Codex",
      "CodexAdd",
      "CodexContinue",
      "CodexDiff",
      "CodexFocus",
      "CodexHealth",
      "CodexReview",
      "CodexSendVisual",
    },
    keys = {
      { "<leader>zP", "<cmd>CodexProfile<cr>", desc = "Pick Codex profile (+ yolo)" },
      { "<leader>zc", "<cmd>CodexFocus<cr>", desc = "Focus or hide Codex" },
      { "<leader>zb", "<cmd>CodexAdd<cr>", desc = "Add buffer to Codex" },
      {
        "<leader>zs",
        function()
          vim.cmd("normal! \27") -- Clear the active Visual selection; '< and '> marks remain for Codex.
          vim.cmd("CodexSendVisual")
        end,
        mode = "x",
        desc = "Send selection to Codex",
      },
      { "<leader>zr", "<cmd>CodexReview --uncommitted<cr>", desc = "Review uncommitted changes with Codex" },
      { "<leader>zd", "<cmd>CodexDiff<cr>", desc = "Show latest Codex diff" },
      { "<leader>zo", "<cmd>CodexContinue<cr>", desc = "Continue last Codex conversation" },
    },
    opts = base_opts,
    init = function()
      -- Codex profiles: each one is a separate CODEX_HOME (own login, config, history).
      -- Add entries here to get more; `env = {}` means the default ~/.codex account.
      local profiles = {
        default = {},
        stabyl = { CODEX_HOME = vim.fn.expand "~/.codex-stabyl" },
      }
      local order = { "default", "stabyl" }
      local current, current_yolo = "default", false

      local function use_profile(name, yolo)
        if not profiles[name] then
          return vim.notify("Unknown Codex profile: " .. tostring(name), vim.log.levels.ERROR)
        end
        require("lazy").load { plugins = { "codex.nvim" } }
        local codex = require "codex"
        local terminal = require "codex.terminal"
        local function start()
          local cmd = vim.deepcopy(base_opts.cmd)
          if yolo then
            table.insert(cmd, "--yolo")
          end
          if profiles[name].CODEX_HOME then
            vim.fn.mkdir(profiles[name].CODEX_HOME, "p") -- codex exits immediately if CODEX_HOME is missing
          end
          codex.setup(vim.tbl_extend("force", base_opts, { cmd = cmd, env = profiles[name] }))
          current, current_yolo = name, yolo
          vim.notify("Codex profile: " .. name .. (yolo and " (yolo)" or ""))
          codex.open()
        end
        if name == current and yolo == current_yolo then
          return codex.toggle()
        end
        -- a running session keeps its old account/flags, so end it first and wait for the
        -- process to actually exit, otherwise open() just re-shows the old session
        if terminal.is_running() then
          terminal.stop()
          if not vim.wait(5000, function()
            return not terminal.is_running()
          end, 20) then
            return vim.notify("Codex did not exit; run :CodexStop and retry", vim.log.levels.ERROR)
          end
        end
        start()
      end

      -- :CodexProfile [name] [yolo]  -- "yolo" adds --yolo
      vim.api.nvim_create_user_command("CodexProfile", function(args)
        local name, flag = unpack(vim.split(args.args, "%s+", { trimempty = true }))
        if name then
          return use_profile(name, flag == "yolo")
        end
        local choices = {}
        for _, n in ipairs(order) do
          table.insert(choices, { name = n, yolo = false, label = n })
          table.insert(choices, { name = n, yolo = true, label = n .. " (yolo)" })
        end
        vim.ui.select(choices, {
          prompt = "Codex profile (current: " .. current .. ")",
          format_item = function(c)
            return c.label
          end,
        }, function(choice)
          if choice then
            use_profile(choice.name, choice.yolo)
          end
        end)
      end, {
        nargs = "*",
        complete = function(_, line)
          return #vim.split(line, "%s+") > 2 and { "yolo" } or order
        end,
        desc = "Pick which Codex account/profile to run",
      })
    end,
  },
}
