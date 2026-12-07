--- The default plugin table.
---
--- This module is declarative: sections are data (`opts` may be a table or a
--- function) and behavior lives in `vellum.plugins.runtime.*`, `vellum.lsp.*`,
--- or `vellum.ui.*`. Building the table has no side effects.
local colorschemes = require("vellum.plugins.colorschemes")
local lsp = require("vellum.lsp")
local utils = require("vellum.core.utils")

local M = {}

--- Highlight groups indent-blankline cycles through. The rainbow groups only
--- exist when treesitter's rainbow-delimiters plugin is loaded, so they are
--- added when present instead of waiting for the `VellumAfter treesitter`
--- event (which never fires when treesitter is disabled).
---@return string[]
local function indent_highlight()
    local groups = { "IblIndent" }
    for _, group in ipairs({
        "RainbowDelimiterRed",
        "RainbowDelimiterYellow",
        "RainbowDelimiterBlue",
        "RainbowDelimiterOrange",
        "RainbowDelimiterGreen",
        "RainbowDelimiterViolet",
        "RainbowDelimiterCyan",
    }) do
        if vim.fn.hlexists(group) == 1 then
            groups[#groups + 1] = group
        end
    end
    return groups
end

---@param vellum_config table
---@param state table
---@return table<string, table>
function M.build(vellum_config, state)
    local sections = {}
    local symbols = state.symbols

    local function group_spec()
        local spec = {}
        for prefix, group in pairs(vellum_config.groups) do
            spec[#spec + 1] = { "<leader>" .. prefix, group = group }
        end
        table.sort(spec, function(a, b)
            return a[1] < b[1]
        end)
        return spec
    end

    sections.autopairs = {
        "windwp/nvim-autopairs",
        event = "InsertEnter",
        main = "nvim-autopairs",
        opts = {},
        config = function(opts)
            require("vellum.plugins.runtime.autopairs").setup(opts)
        end,
    }

    sections["better-escape"] = {
        "max397574/better-escape.nvim",
        event = "InsertEnter",
        main = "better_escape",
        opts = {
            default_mappings = false,
            mappings = { i = { j = { j = "<Esc>" } } },
        },
    }

    sections.colorizer = {
        "NvChad/nvim-colorizer.lua",
        main = "colorizer",
        event = "VellumLoad",
        opts = {
            lazy_load = true,
            options = {
                parsers = {
                    css = true,
                    css_fn = true,
                    names = false,
                },
                display = {
                    mode = "virtualtext",
                    virtualtext = { position = "after" },
                },
                always_update = true,
            },
        },
        config = function(opts)
            require("vellum.plugins.runtime.colorizer").setup(opts)
        end,
    }

    sections.dashboard = {
        "nvimdev/dashboard-nvim",
        event = "VellumAfter colorscheme",
        opts = {
            theme = "doom",
            config = {
                vertical_center = true,
                header = {
                    " ",
                    "██╗   ██╗███████╗██╗     ██╗     ██╗   ██║███╗   ███╗",
                    "██║   ██║██╔════╝██║     ██║     ██║   ██║████╗ ████║",
                    "██║   ██║█████╗  ██║     ██║     ██║   ██║██╔████╔██║",
                    "╚██╗ ██╔╝██╔══╝  ██║     ██║     ██║   ██║██║╚██╔╝██║",
                    " ╚████╔╝ ███████╗███████╗███████╗╚██████╔╝██║ ╚═╝ ██║",
                    "  ╚═══╝  ╚══════╝╚══════╝╚══════╝ ╚═════╝ ╚═╝     ╚═╝",
                    " ",
                    string.format("                      %s                       ", utils.version),
                    " ",
                },
                center = {
                    {
                        icon = " ",
                        desc = "Vellum Plugin Profile",
                        action = "VellumProfile",
                    },
                    {
                        icon = " ",
                        desc = "Edit user config",
                        action = "edit " .. vim.fs.joinpath(vim.fn.stdpath("config"), "init.lua"),
                    },
                    {
                        icon = " ",
                        desc = "Mason",
                        action = "execute 'doautocmd User Dashboard-Mason' | Mason",
                    },
                    {
                        icon = " ",
                        desc = "About Vellum",
                        action = "VellumAbout",
                    },
                },
                footer = { "📜 Hope that you enjoy using Vellum 😀😀😀" },
            },
        },
        config = function(opts)
            require("vellum.plugins.runtime.dashboard").setup(opts)
        end,
    }

    sections.fidget = {
        "j-hui/fidget.nvim",
        event = "VeryLazy",
        opts = {
            notification = {
                override_vim_notify = true,
                window = {
                    winblend = 0,
                    x_padding = 2,
                    align = "top",
                },
            },
            integration = {
                ["nvim-tree"] = {
                    enable = false,
                },
            },
        },
    }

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
    }

    sections.gitsigns = {
        "lewis6991/gitsigns.nvim",
        event = "VellumLoad",
        main = "gitsigns",
        opts = {},
        keys = {
            { "<leader>gn", "<Cmd>Gitsigns next_hunk<CR>", desc = "next hunk", silent = true },
            { "<leader>gp", "<Cmd>Gitsigns prev_hunk<CR>", desc = "prev hunk", silent = true },
            { "<leader>gP", "<Cmd>Gitsigns preview_hunk<CR>", desc = "preview hunk", silent = true },
            { "<leader>gs", "<Cmd>Gitsigns stage_hunk<CR>", desc = "stage hunk", silent = true },
            { "<leader>gu", "<Cmd>Gitsigns undo_stage_hunk<CR>", desc = "undo stage", silent = true },
            { "<leader>gr", "<Cmd>Gitsigns reset_hunk<CR>", desc = "reset hunk", silent = true },
            { "<leader>gB", "<Cmd>Gitsigns stage_buffer<CR>", desc = "stage buffer", silent = true },
            { "<leader>gb", "<Cmd>Gitsigns blame<CR>", desc = "git blame", silent = true },
            { "<leader>gl", "<Cmd>Gitsigns blame_line<CR>", desc = "git blame line", silent = true },
        },
    }

    sections["grug-far"] = {
        "MagicDuck/grug-far.nvim",
        opts = {
            startInInsertMode = true,
            windowCreationCommand = "tabnew %",
        },
        keys = {
            { "<leader>ug", "<Cmd>GrugFar<CR>", desc = "find and replace", silent = true },
        },
    }

    sections.hop = {
        "smoka7/hop.nvim",
        main = "hop",
        opts = function()
            return {
                hint_position = require("hop.hint").HintPosition.END,
                keys = "fjghdksltyrueiwoqpvbcnxmza",
            }
        end,
        keys = {
            { "<leader>hp", "<Cmd>HopWord<CR>", desc = "hop word", silent = true },
        },
    }

    sections["indent-blankline"] = {
        "lukas-reineke/indent-blankline.nvim",
        event = "VellumLoad",
        main = "ibl",
        opts = function()
            return {
                exclude = {
                    filetypes = { "dashboard", "terminal", "help", "log", "markdown", "TelescopePrompt" },
                },
                indent = {
                    highlight = indent_highlight(),
                },
            }
        end,
    }

    sections.lualine = {
        "nvim-lualine/lualine.nvim",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        event = "VellumLoad",
        main = "lualine",
        opts = {
            options = {
                theme = "auto",
                component_separators = { left = "", right = "" },
                section_separators = { left = "", right = "" },
                disabled_filetypes = { "nvim-undotree", "diff" },
            },
            extensions = { "nvim-tree" },
            sections = {
                lualine_b = {
                    function()
                        return vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
                    end,
                    "branch",
                    "diff",
                },
                lualine_c = {
                    { "filename", symbols = { modified = "%#WarningMsg#●" } },
                    { "diagnostics", update_in_insert = true },
                },
                lualine_x = {
                    "filesize",
                    { "fileformat", symbols = { unix = symbols.Unix, dos = symbols.Dos, mac = symbols.Mac } },
                    "encoding",
                    "filetype",
                },
            },
        },
    }

    sections.neogit = {
        "NeogitOrg/neogit",
        dependencies = { "nvim-lua/plenary.nvim" },
        main = "neogit",
        opts = {
            disable_hint = true,
            status = {
                recent_commit_count = 30,
            },
            commit_editor = {
                kind = "auto",
                show_staged_diff = false,
            },
        },
        keys = {
            { "<leader>gt", "<Cmd>Neogit<CR>", desc = "neogit", silent = true },
        },
        config = function(opts)
            require("vellum.plugins.runtime.neogit").setup(opts)
        end,
    }

    sections["render-markdown"] = {
        "MeanderingProgrammer/render-markdown.nvim",
        ft = "markdown",
        main = "render-markdown",
        opts = {
            latex = {
                enabled = false,
            },
            link = {
                wiki = {
                    enabled = true,
                },
            },
        },
    }

    sections.rustaceanvim = {
        "mrcjkb/rustaceanvim",
        ft = "rust",
    }

    sections.scrollview = {
        "dstein64/nvim-scrollview",
        event = "VellumLoad",
        main = "scrollview",
        opts = {
            excluded_filetypes = { "nvimtree" },
            current_only = true,
            winblend = 75,
            base = "right",
            column = 1,
        },
    }

    sections.surround = {
        "kylechui/nvim-surround",
        event = "VellumLoad",
    }

    sections.telescope = {
        "nvim-telescope/telescope.nvim",
        dependencies = {
            "nvim-lua/plenary.nvim",
            "nvim-tree/nvim-web-devicons",
            {
                "nvim-telescope/telescope-fzf-native.nvim",
                build = "cmake -S. -Bbuild -DCMAKE_BUILD_TYPE=Release && "
                    .. "cmake --build build --config Release && "
                    .. "cmake --install build --prefix build",
            },
        },
        cmd = "Telescope",
        opts = function()
            return require("vellum.plugins.runtime.telescope").opts()
        end,
        config = function(opts)
            require("vellum.plugins.runtime.telescope").setup(opts)
        end,
        keys = {
            { "<leader>tf", "<Cmd>Telescope find_files<CR>", desc = "find file", silent = true },
            { "<leader>t<C-f>", "<Cmd>Telescope live_grep<CR>", desc = "live grep", silent = true },
            {
                "<C-k><C-t>",
                function()
                    require("vellum.ui.pickers").select_colorscheme()
                end,
                desc = "select colorscheme",
            },
            {
                "<leader>uc",
                function()
                    require("vellum.ui.pickers").view_configuration()
                end,
                desc = "view configuration",
            },
            { "<leader>bi", "<Cmd>Telescope buffers<CR>", desc = "manage buffers" },
        },
    }

    sections["todo-comments"] = {
        "folke/todo-comments.nvim",
        dependencies = { "nvim-lua/plenary.nvim" },
        event = "VellumLoad",
        main = "todo-comments",
        opts = {},
        keys = {
            { "<leader>ut", "<Cmd>TodoTelescope<CR>", desc = "todo list", silent = true },
        },
    }

    sections.transparent = {
        "xiyaowong/transparent.nvim",
        event = "VeryLazy",
        opts = {
            extra_groups = {
                "NvimTreeNormal",
                "NvimTreeNormalNC",
                "TelescopeNormal",
            },
            exclude_groups = {
                "CursorLine",
            },
        },
        init = function()
            require("vellum.plugins.runtime.transparent").init()
        end,
        config = function(opts)
            require("vellum.plugins.runtime.transparent").setup(opts)
        end,
    }

    sections.tree = {
        "nvim-tree/nvim-tree.lua",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        opts = function()
            return require("vellum.plugins.runtime.tree").opts()
        end,
        keys = {
            { "<leader>uf", "<Cmd>NvimTreeToggle<CR>", desc = "toggle nvim tree", silent = true },
        },
    }

    sections.treesitter = {
        "nvim-treesitter/nvim-treesitter",
        version = "main",
        build = ":TSUpdate",
        dependencies = { "hiphish/rainbow-delimiters.nvim" },
        event = "VellumAfter colorscheme",
        opts = {
            ensure_installed = vellum_config.treesitter_parsers,
        },
        config = function(opts)
            require("vellum.plugins.runtime.treesitter").setup(opts)
        end,
    }

    sections["typst-preview"] = {
        "chomosuke/typst-preview.nvim",
        ft = "typst",
        build = function()
            require("typst-preview").update()
        end,
        opts = {},
        keys = {
            { "<A-b>", "<Cmd>TypstPreviewToggle<CR>", desc = "typst preview toggle", ft = "typst", silent = true },
        },
    }

    sections.ufo = {
        "kevinhwang91/nvim-ufo",
        dependencies = {
            "kevinhwang91/promise-async",
        },
        event = "VeryLazy",
        opts = {
            preview = {
                win_config = {
                    border = "rounded",
                    winhighlight = "Normal:Folded",
                    winblend = 0,
                },
            },
        },
        config = function(opts)
            vim.opt.foldenable = true
            require("ufo").setup(opts)
        end,
        keys = {
            {
                "zR",
                function()
                    require("ufo").openAllFolds()
                end,
                desc = "Open all folds",
            },
            {
                "zM",
                function()
                    require("ufo").closeAllFolds()
                end,
                desc = "Close all folds",
            },
            {
                "zp",
                function()
                    require("ufo").peekFoldedLinesUnderCursor()
                end,
                desc = "Preview folded content",
            },
        },
    }

    sections["which-key"] = {
        "folke/which-key.nvim",
        event = "VeryLazy",
        opts = {
            icons = {
                mappings = false,
            },
            plugins = {
                marks = true,
                registers = true,
                spelling = {
                    enabled = false,
                },
                presets = {
                    operators = false,
                    motions = true,
                    text_objects = true,
                    windows = true,
                    nav = true,
                    z = true,
                    g = true,
                },
            },
            spec = group_spec(),
            win = {
                border = "none",
                padding = { 1, 0, 1, 0 },
                wo = {
                    winblend = 0,
                },
                zindex = 1000,
            },
        },
    }

    sections.winsep = {
        "nvim-zh/colorful-winsep.nvim",
        event = "VellumAfter colorscheme",
        opts = {
            border = "single",
            highlight = function()
                vim.cmd("highlight link ColorfulWinsep VellumNormal")
            end,
            animate = {
                enabled = false,
            },
        },
    }

    -- Colorscheme plugins are lazy: the theme applies one through the loader
    -- without running its section config.
    for _, family in ipairs(colorschemes.families) do
        sections[family.name] = { family.repo, lazy = true }
    end

    for name, section in pairs(lsp.build()) do
        sections[name] = section
    end

    return sections
end

return M
