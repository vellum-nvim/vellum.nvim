local config = require("vellum.config")
local state = require("vellum.state")

return {
    ["blink-cmp"] = {
        "saghen/blink.cmp",
        dependencies = { "saghen/blink.lib" },
        event = { "InsertEnter", "CmdlineEnter", "VellumLoad", "User Dashboard-Mason" },
        build = function()
            local cmp = require("blink.cmp")
            if type(cmp.build) ~= "function" then
                return
            end

            local was_available = type(cmp.library_available) == "function" and cmp.library_available()
            cmp.build():pwait()

            -- Blink moves the compiled library into lib/ before the build task
            -- resolves. The target/ directory is only a cache after that, so
            -- drop it; keep it when the build failed for easier debugging.
            local is_available = type(cmp.library_available) == "function" and cmp.library_available()
            if not was_available and is_available and type(cmp.get_repo_root) == "function" then
                local root = cmp.get_repo_root()
                if root ~= nil then
                    vim.fn.delete(vim.fs.joinpath(root, "target"), "rf")
                end
            end
        end,
        main = "blink.cmp",
        config = function(opts)
            local cmp = require("blink.cmp")

            -- Blink v2 tells lazy.nvim users to add a build step, which does
            -- not apply here. Use the Lua matcher instead of warning whenever
            -- the native library has not been built.
            local available = type(cmp.library_available) == "function" and cmp.library_available()
            if available == false then
                opts = vim.deepcopy(opts)
                opts.fuzzy = opts.fuzzy or {}
                if opts.fuzzy.implementation == nil then
                    opts.fuzzy.implementation = "lua"
                end

                if vim.fn.executable("cargo") == 1 then
                    vim.schedule(function()
                        vim.notify(
                            "Vellum: blink.cmp's native fuzzy matcher is not built; run :VellumBuild blink-cmp",
                            vim.log.levels.INFO
                        )
                    end)
                end
            end

            cmp.setup(opts)
        end,
        opts = {
            snippets = {
                preset = "default",
            },
            appearance = {
                kind_icons = state.symbols,
            },
            cmdline = {
                completion = {
                    menu = {
                        auto_show = true,
                    },
                },
                keymap = {
                    preset = "none",
                    ["<Tab>"] = { "accept" },
                    ["<C-k>"] = { "select_prev", "fallback" },
                    ["<C-j>"] = { "select_next", "fallback" },
                },
            },
            completion = {
                accept = {
                    auto_brackets = { enabled = true },
                },
                documentation = {
                    auto_show = true,
                    auto_show_delay_ms = 200,
                },
                ghost_text = {
                    enabled = true,
                    show_without_selection = true,
                },
                list = {
                    selection = {
                        preselect = false,
                        auto_insert = true,
                    },
                },
                menu = {
                    draw = {
                        columns = {
                            { "label", "label_description", gap = 1 },
                            { "kind_icon" },
                        },
                        treesitter = { "lsp" },
                    },
                },
                trigger = {
                    show_on_backspace_in_keyword = true,
                },
            },
            enabled = function()
                local filetype_is_allowed = not vim.tbl_contains({ "grug-far", "TelescopePrompt" }, vim.bo.filetype)

                local ok, stats = pcall(vim.uv.fs_stat, vim.api.nvim_buf_get_name(0))
                local filesize_is_allowed = true
                if ok and stats then
                    ---@diagnostic disable-next-line: need-check-nil
                    filesize_is_allowed = stats.size < (config.max_file_size or (1024 * 1024))
                end
                return filetype_is_allowed and filesize_is_allowed
            end,
            keymap = {
                preset = "none",
                ["<Tab>"] = {
                    function(cmp)
                        if not cmp.is_menu_visible() then
                            return
                        end

                        return cmp.select_and_accept({})
                    end,
                    "snippet_forward",
                    "fallback",
                },
                ["<S-Tab>"] = { "snippet_backward", "fallback" },
                ["<C-k>"] = { "select_prev", "fallback" },
                ["<C-j>"] = { "select_next", "fallback" },
                ["<A-c>"] = {
                    function(cmp)
                        if cmp.is_menu_visible() then
                            cmp.cancel()
                        else
                            cmp.show()
                        end
                    end,
                },
                ["<C-d>"] = { "scroll_documentation_down", "fallback" },
                ["<C-u>"] = { "scroll_documentation_up", "fallback" },
            },
            sources = {
                default = function()
                    local cmdwin_type = vim.fn.getcmdwintype()
                    if cmdwin_type == "/" or cmdwin_type == "?" then
                        return { "buffer" }
                    end
                    if cmdwin_type == ":" or cmdwin_type == "@" then
                        return { "cmdline" }
                    end

                    local source = { "lsp", "path", "snippets", "buffer" }
                    return source
                end,
            },
        },
    },
}
