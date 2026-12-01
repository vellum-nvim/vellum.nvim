-- Loaded only when Neovim runs inside vscode-neovim: the editor owns the UI and
-- the LSP client, so `vellum.plugins.pack` loads just the plugin sections
-- marked `vscode = true` and the mappings below hand everything else over to
-- VS Code itself.
--
-- The module is deliberately named `vellum.core.vscode` and never `vscode`:
-- the extension ships a `vscode` Lua module of its own, and a module of the
-- same name in the config would shadow it.
local M = {}

local function action(name)
    return ("<Cmd>lua require('vscode').action('%s')<CR>"):format(name)
end

function M.apply(keymaps)
    vim.g.clipboard = vim.g.vscode_clipboard

    keymaps.open_terminal = nil

    keymaps.format_buffer = { "n", "<leader>lf", action("editor.action.formatDocument") }
    keymaps.format_selection = { "v", "<leader>lf", action("editor.action.formatSelection") }
    keymaps.rename_symbol = { "n", "<leader>lr", action("editor.action.rename") }
    keymaps.code_action = { "n", "<leader>lc", action("editor.action.quickFix") }
    keymaps.goto_definition = { "n", "<leader>ld", action("editor.action.revealDefinition") }
    keymaps.peek_definition = { "n", "<leader>lD", action("editor.action.peekDefinition") }
    keymaps.goto_implementation = { "n", "<leader>li", action("editor.action.goToImplementation") }
    keymaps.hover_documentation = { "n", "<leader>lh", action("editor.action.showHover") }
    keymaps.find_references = { "n", "<leader>lR", action("editor.action.referenceSearch.trigger") }
    keymaps.next_diagnostic = { "n", "<leader>ln", action("editor.action.marker.next") }
    keymaps.prev_diagnostic = { "n", "<leader>lp", action("editor.action.marker.prev") }
    keymaps.problems_panel = { "n", "<leader>lt", action("workbench.actions.view.problems") }
    keymaps.find_file = { "n", "<leader>tf", action("workbench.action.quickOpen") }
    keymaps.live_grep = { "n", "<leader>t<C-f>", action("workbench.action.findInFiles") }
    keymaps.manage_buffers = { "n", "<leader>bi", action("workbench.action.showAllEditors") }
    keymaps.view_configuration = { "n", "<leader>uc", action("workbench.action.openSettingsJson") }
    keymaps.select_colorscheme = { "n", "<C-k><C-t>", action("workbench.action.selectTheme") }
    keymaps.toggle_sidebar = { "n", "<leader>uf", action("workbench.action.toggleSidebarVisibility") }
    keymaps.toggle_terminal = { "n", "<leader>st", action("workbench.action.terminal.toggleTerminal") }
    keymaps.scm_view = { "n", "<leader>gt", action("workbench.view.scm") }
    keymaps.next_hunk = { "n", "<leader>gn", action("editor.action.dirtydiff.next") }
    keymaps.prev_hunk = { "n", "<leader>gp", action("editor.action.dirtydiff.prev") }
    keymaps.stage_hunk = { "n", "<leader>gs", action("git.stageSelectedRanges") }
    keymaps.unstage_hunk = { "n", "<leader>gu", action("git.unstageSelectedRanges") }
    keymaps.reset_hunk = { "n", "<leader>gr", action("git.revertSelectedRanges") }
    keymaps.open_all_folds = { "n", "zR", action("editor.unfoldAll") }
    keymaps.close_all_folds = { "n", "zM", action("editor.foldAll") }

    local has_vscode_api, vscode = pcall(require, "vscode")
    if has_vscode_api and vscode.notify then
        vim.notify = vscode.notify
    end
end

return M
