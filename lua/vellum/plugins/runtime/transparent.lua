--- Runtime configuration for the `transparent` plugin section.
---
--- transparent.nvim defines a `VellumNormal` highlight with the original
--- colors and clears the background of `Normal`. Other plugins read `Normal`
--- while they configure themselves, so this module installs a scoped patch of
--- `vim.api.nvim_get_hl` / `vim.api.nvim_set_hl` while the section is active.
--- The patch is isolated here and can be removed with `M.restore()`; see
--- `:help vellum-notes`.
local M = {}

local augroup
local autocommand
local patched = false
local original_get_hl
local original_set_hl

--- Create the autocommand that strips the background before transparent runs.
function M.init()
    augroup = vim.api.nvim_create_augroup("transparent", { clear = true })
    autocommand = vim.api.nvim_create_autocmd("ColorScheme", {
        group = augroup,
        callback = function()
            vim.api.nvim_set_hl(0, "Normal", { fg = vim.api.nvim_get_hl(0, { name = "Normal" }).fg })
        end,
    })
end

--- Restore `vim.api.nvim_get_hl` and `vim.api.nvim_set_hl`.
--- Safe to call when the patch is not installed.
function M.restore()
    if not patched then
        return
    end
    vim.api.nvim_get_hl = original_get_hl
    vim.api.nvim_set_hl = original_set_hl
    patched = false
end

--- Patch the highlight API so `Normal` keeps the transparent foreground and
--- `bg = "bg"` resolves against `VellumNormal`.
local function install_patch()
    if patched then
        return
    end

    original_get_hl = vim.api.nvim_get_hl
    original_set_hl = vim.api.nvim_set_hl
    patched = true

    ---@diagnostic disable-next-line: duplicate-set-field
    vim.api.nvim_get_hl = function(ns_id, opt)
        if opt ~= nil and opt.name == "Normal" then
            local attempt = original_get_hl(0, { name = "VellumNormal" })
            if next(attempt) ~= nil then
                opt.name = "VellumNormal"
            end
        end
        return original_get_hl(ns_id, opt)
    end

    ---@diagnostic disable-next-line: duplicate-set-field
    vim.api.nvim_set_hl = function(ns_id, name, val)
        if val.bg == "bg" then
            val.bg = original_get_hl(0, { name = "VellumNormal" }).bg
        end
        return original_set_hl(ns_id, name, val)
    end
end

---@param opts table
function M.setup(opts)
    if autocommand ~= nil then
        pcall(vim.api.nvim_del_autocmd, autocommand)
        autocommand = nil
    end

    augroup = augroup or vim.api.nvim_create_augroup("transparent", { clear = true })
    vim.api.nvim_create_autocmd("ColorScheme", {
        group = augroup,
        callback = function()
            local normal_hl = vim.api.nvim_get_hl(0, { name = "Normal" })
            local foreground = string.format("#%06x", normal_hl.fg)
            local background = string.format("#%06x", normal_hl.bg or 0)
            vim.cmd("highlight default VellumNormal guifg=" .. foreground .. " guibg=" .. background)

            require("transparent").clear()
        end,
    })

    local transparent_cache = vim.fs.joinpath(vim.fn.stdpath("data"), "transparent_cache")
    if not vim.uv.fs_stat(transparent_cache) then
        local file = io.open(transparent_cache, "w")
        if file then
            file:write("true")
            file:close()
        end
    end

    require("transparent").setup(opts)

    vim.api.nvim_exec_autocmds("ColorScheme", { group = "transparent" })

    install_patch()
end

return M
