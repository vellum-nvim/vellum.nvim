local config = require("vellum.config")
local state = require("vellum.state")
local symbols = state.symbols
local sections = {}

sections["flutter-tools"] = {
    "nvim-flutter/flutter-tools.nvim",
    ft = "dart",
    dependencies = {
        "nvim-lua/plenary.nvim",
    },
    main = "flutter-tools",
    opts = {
        ui = {
            border = "rounded",
        },
        decorations = {
            statusline = {
                app_version = true,
                device = true,
            },
        },
    },
    enabled = function()
        return state.lsp.flutter.enabled == true
    end,
}

sections.rustaceanvim = {
    "mrcjkb/rustaceanvim",
    ft = "rust",
    enabled = function()
        return state.lsp.rust.enabled == true
    end,
}

sections["typst-preview"] = {
    "chomosuke/typst-preview.nvim",
    ft = "typst",
    enabled = function()
        return state.lsp.tinymist.enabled == true
    end,
    build = function()
        require("typst-preview").update()
    end,
    opts = {},
    keys = {
        { "<A-b>", "<Cmd>TypstPreviewToggle<CR>", desc = "typst preview toggle", ft = "typst", silent = true },
    },
}

sections.mason = {
    "mason-org/mason.nvim",
    dependencies = {
        "neovim/nvim-lspconfig",
        "mason-org/mason-lspconfig.nvim",
    },
    event = "VellumAfter blink-cmp",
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

        local registry = require("mason-registry")

        local package_list = registry.get_all_package_names()
        if #package_list == 0 then
            registry.refresh()
        end

        local function package_name(name)
            return config.mason_aliases[name] or name
        end

        ---@param package string
        ---@param on_installed fun()?
        ---@return boolean installed
        local function install(package, on_installed)
            local name = package_name(package)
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
            local package = package_name(name)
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
        local requested_formatters = {}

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

            local capabilities = require("blink.cmp").get_lsp_capabilities()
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

        local server_names = vim.tbl_keys(state.lsp)
        table.sort(server_names)

        for _, name in ipairs(server_names) do
            local server = state.lsp[name]
            if type(server) == "table" and server.enabled == true then
                local formatters = server.formatter
                if type(formatters) == "string" then
                    formatters = { formatters }
                end
                for _, formatter in ipairs(formatters or {}) do
                    local package = package_name(formatter)
                    if not requested_formatters[package] then
                        requested_formatters[package] = true
                        install(formatter)
                    end
                end

                local lsp_name = configure(name, server)
                local package_state = mason_state(name)

                if package_state == "external" then
                    -- A custom server is not managed by Mason; enable it as
                    -- soon as its configuration is available.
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
        end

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
    end,
}

return sections
