local autocmd = vim.api.nvim_create_autocmd
local augroup = vim.api.nvim_create_augroup
local usercmd = vim.api.nvim_create_user_command

-- user event that loads after UIEnter + only if file buf is there
autocmd({ "UIEnter", "BufReadPost", "BufNewFile" }, {
  group = augroup("NvFilePost", { clear = true }),
  callback = function(args)
    if not vim.api.nvim_buf_is_valid(args.buf) then
      args.buf = vim.api.nvim_get_current_buf()
    end

    local file = vim.api.nvim_buf_get_name(args.buf)
    local buftype = vim.api.nvim_get_option_value("buftype", { buf = args.buf })

    if not vim.g.ui_entered and args.event == "UIEnter" then
      vim.g.ui_entered = true
    end

    if file ~= "" and buftype ~= "nofile" and vim.g.ui_entered then
      vim.api.nvim_exec_autocmds("User", { pattern = "FilePost", modeline = false })
      vim.api.nvim_del_augroup_by_name("NvFilePost")

      vim.schedule(function()
        vim.api.nvim_exec_autocmds("FileType", {})

        if vim.g.editorconfig then
          require("editorconfig").config(args.buf)
        end
      end)
    end
  end,
})

-- Restore cursor position
autocmd("BufReadPost", {
  pattern = "*",
  callback = function()
    local line = vim.fn.line("'\"")
    if
      line > 1
      and line <= vim.fn.line("$")
      and vim.bo.filetype ~= "commit"
      and vim.fn.index({ "xxd", "gitrebase" }, vim.bo.filetype) == -1
    then
      vim.cmd('normal! g`"')
    end
  end,
})

autocmd("TextYankPost", {
  desc = "Highlight when yanking (copying) text",
  group = augroup("highlight-on-yank", { clear = true }),
  callback = function()
    vim.hl.on_yank({ timeout = 500 })
  end,
})

autocmd("TermOpen", {
  callback = function()
    vim.opt_local.foldcolumn = "1"
    vim.keymap.set("n", "<C-i>", "<Nop>", { buffer = true })
  end,
})

autocmd("FileType", {
  pattern = "css",
  callback = function()
    vim.opt_local.formatoptions:remove("r")
  end,
})

local available, installed
local installing = {}
autocmd("FileType", {
  callback = function(args)
    if vim.bo[args.buf].buftype ~= "" then
      return
    end

    local lang = vim.treesitter.language.get_lang(args.match)
    if not lang then
      return
    end

    if pcall(vim.treesitter.start, args.buf, lang) then
      vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
      return
    end

    if not available then
      local ts = require("nvim-treesitter")
      available, installed = {}, {}
      for _, l in ipairs(ts.get_available()) do
        available[l] = true
      end
      for _, l in ipairs(ts.get_installed()) do
        installed[l] = true
      end
    end

    if available[lang] and not installed[lang] and not installing[lang] then
      installing[lang] = true
      require("nvim-treesitter").install(lang):await(function()
        installing[lang] = nil
        installed[lang] = true
        if vim.api.nvim_buf_is_valid(args.buf) then
          pcall(vim.treesitter.start, args.buf, lang)
          vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end
      end)
    end
  end,
})

-- wrap, linebreak and spellcheck on markdown and text files
autocmd("FileType", {
  pattern = { "markdown", "text", "gitcommit" },
  callback = function(args)
    vim.opt_local.wrap = true
    vim.opt_local.linebreak = true
    -- vim.opt_local.spell = true

    local opts = { expr = true, silent = true, buf = args.buf }
    vim.keymap.set("n", "j", "v:count == 0 ? 'gj' : 'j'", opts)
    vim.keymap.set("n", "k", "v:count == 0 ? 'gk' : 'k'", opts)
  end,
})

usercmd("TSInstallAll", function()
  local spec = require("lazy.core.config").plugins["nvim-treesitter"]
  local opts = type(spec.opts) == "table" and spec.opts or {}
  require("nvim-treesitter").install(opts.ensure_installed)
end, {})

usercmd("ToggleFormat", function()
  vim.b.disable_format = not vim.b.disable_format
end, {})
