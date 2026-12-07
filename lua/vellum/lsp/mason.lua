--- The Mason pipeline: the `mason` plugin section, server install/enable
--- logic, and the post-update package sync used by `:VellumUpdate mason`.
local util = require("vellum.lsp.util")
local state = require("vellum.state")

local M = {}

--- Configure every enabled registration and start installs for missing ones.
local function setup_servers()
    local registry = require("mason-registry")

    local package_list = registry.get_all_package_names()
    if #package_list == 0 then
        registry.refresh()
    end

    ---@param package string
    ---@param on_installed fun()?
    ---@return boolean installed
    local function install(package, on_installed)
        local name = util.package_name(package)
        local ok, handle = pcall(registry.get_package, name)
        if not ok then
            return false
        end

        local installed_ok, installed = pcall(handle.is_installed, handle)
        if installed_ok and installed then
            return true
        end

        local started, err = pcall(handle.install, handle, {}, function(success)
            if success and on_installed ~= nil then
                vim.schedule(on_installed)
            end
        end)
        if not started then
            vim.schedule(function()
                vim.notify(("vellum: could not install %s: %s"):format(name, err), vim.log.levels.WARN)
            end)
        end
        return false
    end

    ---@param name string
    ---@return string state
    local function mason_state(name)
        local package = util.package_name(name)
        local ok, handle = pcall(registry.get_package, package)
        if not ok then
            return "external"
        end

        local installed_ok, installed = pcall(handle.is_installed, handle)
        if installed_ok and installed then
            return "installed"
        end
        return "missing"
    end

    local mappings = require("mason-lspconfig").get_mappings().package_to_lspconfig
    local configured = {}
    local enabled = {}

    ---@param lsp_name string
    local function enable(lsp_name)
        if configured[lsp_name] ~= true or enabled[lsp_name] == true then
            return
        end

        local ok, err = pcall(vim.lsp.enable, lsp_name)
        if not ok then
            vim.schedule(function()
                vim.notify(("vellum: could not enable LSP %s: %s"):format(lsp_name, err), vim.log.levels.WARN)
            end)
            return
        end
        enabled[lsp_name] = true
    end

    --- Configure a server before Mason finishes installing it. This lets a
    --- first install become usable in the same session.
    ---@param name string
    ---@param server table
    ---@return string|nil lsp_name
    local function configure(name, server)
        if server.managed_by_plugin == true then
            return nil
        end

        local lsp_name = mappings[name] or name
        local setup = server.setup
        if type(setup) == "function" then
            local ok, result = pcall(setup)
            if not ok then
                vim.schedule(function()
                    vim.notify(("vellum: setup() for LSP %s failed: %s"):format(name, result), vim.log.levels.WARN)
                end)
                return nil
            end
            setup = result
        end
        if type(setup) ~= "table" then
            setup = {}
        else
            setup = vim.deepcopy(setup)
        end

        if vim.lsp.config[lsp_name] == nil and setup.cmd == nil then
            vim.schedule(function()
                vim.notify(
                    ("vellum: custom LSP %q needs setup.cmd and setup.filetypes to be configured"):format(name),
                    vim.log.levels.WARN
                )
            end)
            return nil
        end

        -- Blink is optional: a configuration that disables it or the lsp extra
        -- must not break Mason setup.
        local capabilities = vim.lsp.protocol.make_client_capabilities()
        local blink_ok, blink = pcall(require, "blink.cmp")
        if blink_ok and type(blink.get_lsp_capabilities) == "function" then
            capabilities = blink.get_lsp_capabilities() or capabilities
        end
        capabilities.textDocument = capabilities.textDocument or {}
        capabilities.textDocument.foldingRange = {
            dynamicRegistration = false,
            lineFoldingOnly = true,
        }
        setup = vim.tbl_deep_extend("force", setup, {
            capabilities = capabilities,
        })

        local ok, err = pcall(vim.lsp.config, lsp_name, setup)
        if not ok then
            vim.schedule(function()
                vim.notify(("vellum: could not configure LSP %s: %s"):format(name, err), vim.log.levels.WARN)
            end)
            return nil
        end

        local resolved_ok, resolved = pcall(function()
            return vim.lsp.config[lsp_name]
        end)
        if not resolved_ok or type(resolved) ~= "table" then
            return nil
        end
        if type(resolved.filetypes) ~= "table" or #resolved.filetypes == 0 then
            vim.schedule(function()
                local message = ("vellum: LSP %q has no filetypes; add setup.filetypes "):format(name)
                    .. "or use a known server name"
                vim.notify(message, vim.log.levels.WARN)
            end)
            return nil
        end

        configured[lsp_name] = true
        return lsp_name
    end

    local requested_formatters = {}
    for _, name in ipairs(util.enabled_servers(state.lsp)) do
        local server = state.lsp[name]

        for _, formatter in ipairs(util.formatters(server)) do
            local package = util.package_name(formatter)
            if not requested_formatters[package] then
                requested_formatters[package] = true
                install(formatter)
            end
        end

        local lsp_name = configure(name, server)
        local package_state = mason_state(name)

        if package_state == "external" then
            -- A custom server is not managed by Mason; enable it as soon as
            -- its configuration is available.
            if lsp_name ~= nil then
                enable(lsp_name)
            end
        elseif package_state == "installed" then
            if lsp_name ~= nil then
                enable(lsp_name)
            end
        else
            install(name, function()
                if lsp_name ~= nil then
                    enable(lsp_name)
                end
            end)
        end
    end

    local symbols = state.symbols
    vim.diagnostic.config({
        update_in_insert = true,
        severity_sort = true,
        virtual_text = true,
        signs = {
            text = {
                [vim.diagnostic.severity.ERROR] = symbols.Error,
                [vim.diagnostic.severity.WARN] = symbols.Warn,
                [vim.diagnostic.severity.HINT] = symbols.Hint,
                [vim.diagnostic.severity.INFO] = symbols.Info,
            },
            numhl = {
                [vim.diagnostic.severity.ERROR] = "DiagnosticSignError",
                [vim.diagnostic.severity.WARN] = "DiagnosticSignWarn",
                [vim.diagnostic.severity.HINT] = "DiagnosticSignHint",
                [vim.diagnostic.severity.INFO] = "DiagnosticSignInfo",
            },
        },
    })

    vim.lsp.inlay_hint.enable()
end

--- The `mason` plugin section.
---@return table
function M.build()
    local symbols = state.symbols
    return {
        "mason-org/mason.nvim",
        dependencies = {
            "neovim/nvim-lspconfig",
            "mason-org/mason-lspconfig.nvim",
        },
        event = "VellumLoad",
        cmd = "Mason",
        opts = {
            ui = {
                icons = {
                    package_installed = symbols.Affirmative,
                    package_pending = symbols.Pending,
                    package_uninstalled = symbols.Negative,
                },
            },
        },
        config = function(opts)
            require("mason").setup(opts)
            setup_servers()
        end,
    }
end

--- Install the Mason packages of every enabled registration and formatter.
--- The Mason section must already be loaded; `:VellumUpdate mason` owns the
--- load and the user-facing messages.
---@return string[]|nil missing Packages whose install was started.
---@return string|nil err
function M.sync()
    local registry_ok, registry = pcall(require, "mason-registry")
    if not registry_ok then
        return nil, "mason-registry is unavailable; run :Mason manually."
    end

    if #registry.get_all_package_names() == 0 then
        registry.refresh()
    end

    local installed_set = {}
    for _, name in ipairs(registry.get_installed_package_names()) do
        installed_set[name] = true
    end

    local missing = {}
    for package in pairs(util.packages(state.lsp)) do
        if not installed_set[package] then
            local package_ok, handle = pcall(registry.get_package, package)
            if package_ok then
                local install_ok, install_err = pcall(handle.install, handle)
                if install_ok then
                    missing[#missing + 1] = package
                else
                    vim.notify(("Vellum: could not install %s: %s"):format(package, install_err), vim.log.levels.WARN)
                end
            end
        end
    end

    table.sort(missing)
    return missing
end

return M
