---@param name string
---@return string
local function action(name)
    return ("<Cmd>lua require('vscode').action('%s')<CR>"):format(name)
end

local M = {}

M.keymaps = {
    open_terminal = false,
    vertical_terminal = false,
    horizontal_terminal = false,
    close_terminal = false,
    lazygit = false,
    plugin_profile = false,

    format_buffer = { "n", "<leader>lf", action("editor.action.formatDocument") },
    format_selection = { "v", "<leader>lf", action("editor.action.formatSelection") },
    rename_symbol = { "n", "<leader>lr", action("editor.action.rename") },
    code_action = { "n", "<leader>lc", action("editor.action.quickFix") },
    goto_definition = { "n", "<leader>ld", action("editor.action.revealDefinition") },
    peek_definition = { "n", "<leader>lD", action("editor.action.peekDefinition") },
    goto_implementation = { "n", "<leader>li", action("editor.action.goToImplementation") },
    hover_documentation = { "n", "<leader>lh", action("editor.action.showHover") },
    find_references = { "n", "<leader>lR", action("editor.action.referenceSearch.trigger") },
    next_diagnostic = { "n", "<leader>ln", action("editor.action.marker.next") },
    prev_diagnostic = { "n", "<leader>lp", action("editor.action.marker.prev") },
    problems_panel = { "n", "<leader>lt", action("workbench.actions.view.problems") },
    find_file = { "n", "<leader>tf", action("workbench.action.quickOpen") },
    live_grep = { "n", "<leader>t<C-f>", action("workbench.action.findInFiles") },
    manage_buffers = { "n", "<leader>bi", action("workbench.action.showAllEditors") },
    view_configuration = { "n", "<leader>uc", action("workbench.action.openSettingsJson") },
    select_colorscheme = { "n", "<C-k><C-t>", action("workbench.action.selectTheme") },
    toggle_sidebar = { "n", "<leader>uf", action("workbench.action.toggleSidebarVisibility") },
    toggle_terminal = { "n", "<leader>st", action("workbench.action.terminal.toggleTerminal") },
    scm_view = { "n", "<leader>gt", action("workbench.view.scm") },
    next_hunk = { "n", "<leader>gn", action("editor.action.dirtydiff.next") },
    prev_hunk = { "n", "<leader>gp", action("editor.action.dirtydiff.prev") },
    stage_hunk = { "n", "<leader>gs", action("git.stageSelectedRanges") },
    unstage_hunk = { "n", "<leader>gu", action("git.unstageSelectedRanges") },
    reset_hunk = { "n", "<leader>gr", action("git.revertSelectedRanges") },
    open_all_folds = { "n", "zR", action("editor.unfoldAll") },
    close_all_folds = { "n", "zM", action("editor.foldAll") },
}

local function install_host()
    if vim.g.vscode_clipboard ~= nil then
        vim.g.clipboard = vim.g.vscode_clipboard
    end

    local ok, vscode = pcall(require, "vscode")
    if ok and vscode.notify then
        vim.notify = vscode.notify
    end
end

local profile = {
    load_core = function()
        require("vellum.vscode.core").load()
    end,
    after_pack = function()
        vim.api.nvim_create_autocmd("User", {
            once = true,
            pattern = "VeryLazy",
            callback = function()
                vim.api.nvim_exec_autocmds("User", { pattern = "VellumAfter colorscheme" })
            end,
        })
    end,
}

---@class vellum.VscodeSetupOpts
---@field leader string?
---@field localleader string?
---@field plugins table<string, table>?
---@field plugin_overrides table<string, function>?
---@field disabled_plugins string[]?
---@field keymaps table?
---@field hooks table?

---@param opts vellum.VscodeSetupOpts?
---@return table
function M.setup(opts)
    opts = opts or {}
    local hooks = opts.hooks or {}
    local before_core = hooks.before_core
    local after_setup = hooks.after_setup

    return require("vellum")._setup({
        preset = "vscode",
        leader = opts.leader,
        localleader = opts.localleader,
        plugins = opts.plugins,
        plugin_overrides = opts.plugin_overrides,
        disabled_plugins = opts.disabled_plugins,
        keymaps = vim.tbl_extend("force", M.keymaps, opts.keymaps or {}),
        hooks = {
            before_core = function()
                install_host()
                if before_core ~= nil then
                    before_core()
                end
            end,
            after_setup = after_setup,
        },
    }, profile)
end

return M
