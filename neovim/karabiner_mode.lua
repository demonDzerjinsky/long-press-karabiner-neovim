-- Syncs Neovim Normal/Visual mode state to a Karabiner-Elements variable
-- so long-pressing j/k/l repeats cursor movement in Normal/Visual mode
-- while keeping home-row modifiers unchanged in Insert/Command/Terminal modes.
--
-- Usage:
--   Copy this file to ~/.config/nvim/lua/karabiner_mode.lua
--   Add to ~/.config/nvim/init.lua:
--     require("karabiner_mode").setup()

local M = {}

local DEFAULT_CLI = "/Library/Application Support/org.pqrs/Karabiner-Elements/bin/karabiner_cli"
local DEFAULT_VAR = "vim_normal_mode"

local REPEAT_MODES = {
  n = true,       -- Normal
  nt = true,      -- Terminal-Normal (<C-\><C-n>)
  v = true,       -- Visual charwise
  V = true,       -- Visual linewise
  ["\22"] = true, -- Visual blockwise (<C-v>)
}

local state = {
  cli = DEFAULT_CLI,
  variable = DEFAULT_VAR,
  last_value = nil,
  enabled = false,
  in_flight = false,
  pending_value = nil,
}

local function is_repeat_mode(mode)
  return REPEAT_MODES[mode] == true
end

local function build_cmd(value)
  local payload = string.format('{"%s":%d}', state.variable, value)
  return { state.cli, "--set-variables", payload }
end

local dispatch_async

local function on_async_done()
  state.in_flight = false
  if state.pending_value ~= nil then
    local next_value = state.pending_value
    state.pending_value = nil
    dispatch_async(next_value)
  end
end

dispatch_async = function(value)
  if state.in_flight then
    state.pending_value = value
    return
  end

  state.in_flight = true
  local cmd = build_cmd(value)

  if vim.system then
    local ok = pcall(vim.system, cmd, {}, function()
      vim.schedule(on_async_done)
    end)
    if not ok then
      state.in_flight = false
    end
  else
    local job_id = vim.fn.jobstart(cmd, {
      on_exit = function()
        vim.schedule(on_async_done)
      end,
    })
    if type(job_id) ~= "number" or job_id <= 0 then
      state.in_flight = false
    end
  end
end

local function set_karabiner_var(value, opts)
  opts = opts or {}
  if not state.enabled then
    return
  end
  if not opts.force and state.last_value == value then
    return
  end
  state.last_value = value

  if opts.sync then
    state.pending_value = nil
    local cmd = build_cmd(value)
    if vim.system then
      pcall(function()
        vim.system(cmd):wait(200)
      end)
    else
      pcall(vim.fn.system, cmd)
    end
    return
  end

  dispatch_async(value)
end

function M.sync(mode, opts)
  local current_mode = mode or vim.api.nvim_get_mode().mode
  set_karabiner_var(is_repeat_mode(current_mode) and 1 or 0, opts)
end

function M.disable()
  set_karabiner_var(0, { sync = true, force = true })
  state.enabled = false
  pcall(vim.api.nvim_del_augroup_by_name, "KarabinerModeSync")
end

function M.setup(opts)
  opts = opts or {}
  state.cli = opts.cli or DEFAULT_CLI
  state.variable = opts.variable or DEFAULT_VAR
  state.last_value = nil
  state.in_flight = false
  state.pending_value = nil

  -- Silently no-op on systems where Karabiner-Elements is not installed (e.g., Linux).
  if vim.fn.executable(state.cli) ~= 1 then
    state.enabled = false
    return
  end

  state.enabled = true

  local group = vim.api.nvim_create_augroup("KarabinerModeSync", { clear = true })

  vim.api.nvim_create_autocmd("ModeChanged", {
    group = group,
    pattern = "*:*",
    callback = function()
      local new_mode = (vim.v.event and vim.v.event.new_mode) or vim.api.nvim_get_mode().mode
      M.sync(new_mode)
    end,
  })

  vim.api.nvim_create_autocmd({ "VimEnter", "FocusGained", "VimResume" }, {
    group = group,
    callback = function()
      M.sync(nil, { force = true })
    end,
  })

  vim.api.nvim_create_autocmd({ "FocusLost", "VimSuspend" }, {
    group = group,
    callback = function()
      set_karabiner_var(0, { force = true })
    end,
  })

  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      set_karabiner_var(0, { sync = true, force = true })
    end,
  })

  -- Sync immediately in case setup() runs after VimEnter (e.g., lazy-loaded plugin).
  M.sync(nil, { force = true })
end

return M
