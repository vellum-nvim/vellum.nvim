local opt = vim.opt

opt.number = true
opt.relativenumber = true
opt.cursorline = true
opt.colorcolumn = "80"
opt.signcolumn = "yes"
opt.termguicolors = true
opt.winborder = "rounded"
opt.showmode = false
opt.wrap = false

vim.api.nvim_create_autocmd("WinNew", {
    callback = function()
        vim.wo.wrap = false
    end,
})
