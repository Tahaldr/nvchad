require "nvchad.mappings"

-- add yours here

local map = vim.keymap.set

-- map("n", ";", ":", { desc = "CMD enter command mode" })

-- for switching to Normal Mode
map("i", "jk", "<ESC>")
map("i", "jj", "<ESC>")

-- for exiting terminal
map('t', '<ESC>', [[<C-\><C-n>]], { noremap = true, silent = true })

-- Move lines up/down (Normal mode)
map("n", "<A-j>", ":m .+1<CR>==", { desc = "Move line down" })
map("n", "<A-k>", ":m .-2<CR>==", { desc = "Move line up" })

-- Move selected block up/down (Visual mode)
map("v", "<A-j>", ":m '>+1<CR>gv=gv", { desc = "Move block down" })
map("v", "<A-k>", ":m '<-2<CR>gv=gv", { desc = "Move block up" })

-- Same with Alt+arrows (like VS Code)
map("n", "<A-Down>", ":m .+1<CR>==", { desc = "Move line down", silent = true })
map("n", "<A-Up>", ":m .-2<CR>==", { desc = "Move line up", silent = true })
map("v", "<A-Down>", ":m '>+1<CR>gv=gv", { desc = "Move block down", silent = true })
map("v", "<A-Up>", ":m '<-2<CR>gv=gv", { desc = "Move block up", silent = true })

-- Paste with Ctrl+v in normal & insert modes
vim.keymap.set("i", "<C-v>", '<C-r>+', { noremap = true, silent = true })
-- vim.keymap.set("n", "<C-v>", '"+p', { noremap = true, silent = true }) -- its taken by blockWise visual mode

-- map({ "n", "i", "v" }, "<C-s>", "<cmd> w <cr>")

-- Open diagnostic float on current line
map("n", "gl", vim.diagnostic.open_float, { noremap = true, silent = true, desc = "Show line diagnostics" })

-- Esc: clear search highlight + dismiss notifications
map("n", "<Esc>", "<cmd>noh<CR><cmd>Noice dismiss<CR>", { desc = "Clear highlight & dismiss notifications" })


-- Lspsaga
map("n", "gp", "<cmd>Lspsaga peek_definition<CR>", { desc = "Peek definition" })
map("n", "<leader>o", "<cmd>Lspsaga outline<CR>", { desc = "File outline" })

-- Run the current file in a floating terminal (reuses the same window on each run)
-- Which program runs each file type (to add a language: filetype = "program")
local runners = {
  python = "python",
  javascript = "node",
}

map("n", "<leader>rr", function()
  local program = runners[vim.bo.filetype]
  if not program then
    vim.notify("No runner for filetype: " .. vim.bo.filetype, vim.log.levels.WARN)
    return
  end
  vim.cmd "w" -- save the file first
  require("nvchad.term").runner {
    id = "runner",
    -- Terminal style: replace "float" below with one of these
    --   "float" = pop-up window in the middle of the screen
    --   "sp"    = split at the bottom (code stays visible above)
    --   "vsp"   = split on the right side (code stays visible on the left)
    pos = "float",
    cmd = function()
      return program .. " " .. vim.fn.shellescape(vim.fn.expand "%:p") -- e.g. node "C:\...\file.js"
    end,
  }
end, { desc = "Run current file (Python / JS)" })

-- csv / tsv: read the file in csvlens (scoop install csvlens), full screen in a float.
-- csvlens keys: hjkl move, / search, & filter rows, f freeze columns, w wrap, enter a cell, ? help.
-- q closes it and you're back in the file.
local function csvlens()
  local file = vim.fn.expand "%:p"
  if file == "" then
    return vim.notify("csvlens: save the file first", vim.log.levels.WARN)
  end
  if vim.fn.executable "csvlens" == 0 then
    return vim.notify("csvlens isn't installed: scoop install csvlens", vim.log.levels.WARN)
  end
  vim.cmd "silent! update" -- csvlens reads the file from disk
  local cmd = { "csvlens", file }
  if vim.bo.filetype == "tsv" or file:match "%.tsv$" then
    table.insert(cmd, "-t")
  end
  local w, h = math.floor(vim.o.columns * 0.95), math.floor(vim.o.lines * 0.9)
  local buf = vim.api.nvim_create_buf(false, true)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = w,
    height = h,
    col = math.floor((vim.o.columns - w) / 2),
    row = math.floor((vim.o.lines - h) / 2) - 1,
    style = "minimal",
    border = "rounded",
    title = " " .. vim.fn.fnamemodify(file, ":t") .. " ",
    title_pos = "center",
  })
  vim.fn.jobstart(cmd, {
    term = true,
    on_exit = function()
      if vim.api.nvim_win_is_valid(win) then
        vim.api.nvim_win_close(win, true)
      end
      if vim.api.nvim_buf_is_valid(buf) then
        vim.api.nvim_buf_delete(buf, { force = true })
      end
    end,
  })
  vim.keymap.set("t", "<Esc>", "<Esc>", { buffer = buf, nowait = true }) -- csvlens uses Esc itself
  vim.cmd "startinsert"
end

vim.api.nvim_create_user_command("Csvlens", csvlens, { desc = "Read this csv in csvlens" })
map("n", "<leader>cv", csvlens, { desc = "Read csv in csvlens" })

-- Ctrl+s in insert mode: hide / show the function signature popup without leaving insert mode.
-- Once hidden it stays hidden (typing "," / "(", Esc then i) until you press Ctrl+s again.
local sig_hidden = false
local function sig_hook()
  local sig = require "noice.lsp.signature"
  if sig._hidden_hook then
    return
  end
  local orig = sig.on_signature
  sig.on_signature = function(err, result, ctx, config)
    if sig_hidden and config and config.trigger then
      return -- an automatic popup while hidden: skip it
    end
    return orig(err, result, ctx, config)
  end
  sig._hidden_hook = true
end
pcall(sig_hook)

map("i", "<C-s>", function()
  pcall(sig_hook)
  local ok, docs = pcall(require, "noice.lsp.docs")
  local msg = ok and docs._messages.signature
  if msg and msg:win() then
    sig_hidden = true
    docs.hide(msg)
  else
    sig_hidden = false
    vim.lsp.buf.signature_help()
  end
end, { desc = "toggle signature help" })
