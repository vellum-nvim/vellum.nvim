--- Colorscheme families and their selectable variants.
---
--- This is the single source for two things:
---   * the lazy plugin section of each family (used by `plugins/specs.lua`);
---   * the variant registry used by `:VellumColorscheme` and the theme.
---
--- A variant is keyed by a stable `id`; `label` is display-only, and `name` is
--- the colorscheme command to run. Display names never double as IDs.
---@class vellum.ColorschemeVariant
---@field id string Stable variant id used by options, completion, and the cache.
---@field label string? Display label; falls back to `id`.
---@field name string Colorscheme name passed to `:colorscheme`.
---@field background string
---@field transparent boolean?
---@field setup table|fun()?

---@type { name: string, repo: string, variants: vellum.ColorschemeVariant[] }[]
local families = {
    {
        name = "cyberdream",
        repo = "scottmckendry/cyberdream.nvim",
        variants = {
            {
                id = "cyberdream-dark",
                name = "cyberdream",
                background = "dark",
                transparent = true,
                setup = { variant = "dark" },
            },
            {
                id = "cyberdream-muted",
                name = "cyberdream",
                background = "dark",
                transparent = true,
                setup = { variant = "muted" },
            },
            {
                id = "cyberdream-light",
                name = "cyberdream",
                background = "light",
                setup = { variant = "light" },
            },
        },
    },
    {
        name = "everforest",
        repo = "sainnhe/everforest",
        variants = {
            {
                id = "everforest-dark",
                label = "everforest soft dark",
                name = "everforest",
                background = "dark",
                setup = function()
                    vim.g.everforest_background = "soft"
                end,
            },
            {
                id = "everforest-light",
                label = "everforest soft light",
                name = "everforest",
                background = "light",
                setup = function()
                    vim.g.everforest_background = "soft"
                end,
            },
        },
    },
    {
        name = "gruvbox",
        repo = "ellisonleao/gruvbox.nvim",
        variants = {
            {
                id = "gruvbox-dark",
                name = "gruvbox",
                background = "dark",
                transparent = true,
                setup = {
                    italic = {
                        strings = true,
                        operators = false,
                        comments = true,
                    },
                    contrast = "hard",
                },
            },
            {
                id = "gruvbox-light",
                name = "gruvbox",
                background = "light",
                setup = {
                    italic = {
                        strings = true,
                        operators = false,
                        comments = true,
                    },
                    contrast = "hard",
                },
            },
        },
    },
    {
        name = "kanagawa",
        repo = "rebelot/kanagawa.nvim",
        variants = {
            { id = "kanagawa-wave", name = "kanagawa-wave", background = "dark", transparent = true },
            { id = "kanagawa-dragon", name = "kanagawa-dragon", background = "dark", transparent = true },
            { id = "kanagawa-lotus", name = "kanagawa-lotus", background = "light" },
        },
    },
    {
        name = "monet",
        repo = "fynnfluegge/monet.nvim",
        variants = {
            {
                id = "monet-dark",
                name = "monet",
                background = "dark",
                transparent = true,
                setup = function()
                    local palette = require("monet.palette")
                    setmetatable(palette, { __index = palette.defaults })
                end,
            },
            {
                id = "monet-light",
                name = "monet",
                background = "light",
                setup = function()
                    local palette = require("monet.palette")
                    setmetatable(palette, { __index = palette.light_mode })
                end,
            },
        },
    },
    {
        name = "nightfox",
        repo = "EdenEast/nightfox.nvim",
        variants = {
            { id = "nightfox", name = "nightfox", background = "dark", transparent = true },
            {
                id = "nightfox-carbon",
                label = "carbonfox",
                name = "carbonfox",
                background = "dark",
                transparent = true,
            },
            { id = "nightfox-day", label = "dayfox", name = "dayfox", background = "light" },
            { id = "nightfox-dawn", label = "dawnfox", name = "dawnfox", background = "light" },
            { id = "nightfox-dusk", label = "duskfox", name = "duskfox", background = "dark", transparent = true },
            { id = "nightfox-nord", label = "nordfox", name = "nordfox", background = "dark", transparent = true },
            { id = "nightfox-tera", label = "terafox", name = "terafox", background = "dark", transparent = true },
        },
    },
    {
        name = "tokyonight",
        repo = "folke/tokyonight.nvim",
        variants = {
            {
                id = "tokyonight",
                name = "tokyonight",
                background = "dark",
                setup = {
                    style = "moon",
                    transparent = true,
                    styles = {
                        comments = { italic = true },
                        keywords = { italic = false },
                    },
                },
            },
        },
    },
    {
        name = "vague",
        repo = "vague-theme/vague.nvim",
        variants = {
            { id = "vague", name = "vague", background = "dark", transparent = true },
        },
    },
}

---@type table<string, vellum.ColorschemeVariant>
local variants = {}
for _, family in ipairs(families) do
    for _, variant in ipairs(family.variants) do
        variants[variant.id] = variant
    end
end

return {
    families = families,
    variants = variants,
}
