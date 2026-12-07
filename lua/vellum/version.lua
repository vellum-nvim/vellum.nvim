---@class vellum.Version
---@field version string Semver release of this checkout.
---@field tag string Git tag that matches `version`.
---@field min_neovim string Lowest supported Neovim version.
---@field repository string Canonical source repository.
local M = {
    version = "0.2.0",
    tag = "v0.2.0",
    min_neovim = "0.12.0",
    repository = "https://github.com/vellum-nvim/vellum.nvim",
}

--- Whether this Neovim build satisfies the minimum supported version.
---@return boolean
function M.neovim_is_supported()
    return vim.version.ge(vim.version(), M.min_neovim)
end

--- Root directory of the loaded Vellum checkout.
--- A checkout loaded through the runtime path has no pack name even when other
--- plugins are managed by `vim.pack`.
---@return string|nil
function M.root()
    local init = vim.api.nvim_get_runtime_file("lua/vellum/init.lua", false)[1]
    if init == nil then
        return nil
    end
    return vim.fs.normalize(vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(init))))
end

--- Find the `vim.pack` name of the loaded Vellum checkout.
--- A local development checkout is loaded from the runtime path instead, so it
--- has no pack name even when other plugins are managed by `vim.pack`.
---@return string|nil name
function M.pack_name()
    local root = M.root()
    if root == nil then
        return nil
    end

    local ok, plugins = pcall(vim.pack.get)
    if not ok then
        return nil
    end

    for _, plugin in ipairs(plugins) do
        if vim.fs.normalize(plugin.path) == root then
            return plugin.spec.name
        end
    end

    return nil
end

--- Whether the loaded Vellum checkout itself is managed by `vim.pack`.
---@return boolean
function M.is_pack_managed()
    return M.pack_name() ~= nil
end

return M
