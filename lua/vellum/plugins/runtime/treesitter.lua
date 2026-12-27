local config = require("vellum.config")

local M = {}

local builtin_syntax_filetypes = { sh = true, bash = true, zsh = true, ps1 = true }

---@param parsers string[]
---@return string[]
local function missing_parsers(parsers)
    local missing = {}
    for _, parser in ipairs(parsers or {}) do
        if not pcall(vim.treesitter.language.inspect, parser) then
            missing[#missing + 1] = parser
        end
    end
    return missing
end

--- Parsers from `parsers` that are not installed yet.
---@param parsers string[]?
---@return string[]
function M.missing(parsers)
    return missing_parsers(parsers or config.treesitter_parsers)
end

--- Install the given parsers, reporting failures without aborting.
---@param parsers string[]
---@return string[] installed Parsers whose install call was accepted.
function M.install(parsers)
    local treesitter_ok, treesitter = pcall(require, "nvim-treesitter")
    if not treesitter_ok then
        return {}
    end

    local installed = {}
    for _, parser in ipairs(parsers) do
        local ok, err = pcall(treesitter.install, parser)
        if ok then
            installed[#installed + 1] = parser
        else
            vim.notify(("Vellum: could not install parser %s: %s"):format(parser, err), vim.log.levels.WARN)
        end
    end
    return installed
end

--- Configure nvim-treesitter for the loaded session.
---@param opts table
function M.setup(opts)
    local treesitter = require("nvim-treesitter")
    treesitter.setup()

    vim.treesitter.language.register("latex", { "tex", "plaintex" })

    local pattern = {}
    for _, parser in ipairs(opts.ensure_installed or {}) do
        local has_parser = pcall(vim.treesitter.language.inspect, parser)

        if not has_parser then
            treesitter.install(parser)
        else
            for _, ft in ipairs(vim.treesitter.language.get_filetypes(parser)) do
                if not builtin_syntax_filetypes[ft] then
                    pattern[#pattern + 1] = ft
                end
            end
        end
    end

    local group = vim.api.nvim_create_augroup("NvimTreesitterFt", { clear = true })
    if #pattern > 0 then
        vim.api.nvim_create_autocmd("FileType", {
            group = group,
            pattern = pattern,
            callback = function(ev)
                local max_filesize = config.max_file_size
                local ok, stats = pcall(vim.uv.fs_stat, vim.api.nvim_buf_get_name(ev.buf))
                if not (ok and stats and stats.size > max_filesize) then
                    vim.treesitter.start()
                    if vim.bo.filetype ~= "dart" then
                        vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
                    end
                end
            end,
        })
    end

    local rainbow_delimiters = require("rainbow-delimiters")

    vim.g.rainbow_delimiters = {
        strategy = {
            [""] = rainbow_delimiters.strategy["global"],
            vim = rainbow_delimiters.strategy["local"],
        },
        query = {
            [""] = "rainbow-delimiters",
            lua = "rainbow-blocks",
        },
        highlight = {
            "RainbowDelimiterRed",
            "RainbowDelimiterYellow",
            "RainbowDelimiterBlue",
            "RainbowDelimiterOrange",
            "RainbowDelimiterGreen",
            "RainbowDelimiterViolet",
            "RainbowDelimiterCyan",
        },
    }
    rainbow_delimiters.enable()

    vim.treesitter.language.register("query", "scheme")

    vim.api.nvim_exec_autocmds("FileType", { group = "NvimTreesitterFt" })
end

return M
