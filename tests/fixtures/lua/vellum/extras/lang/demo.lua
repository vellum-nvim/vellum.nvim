return {
    description = "Demo extra used by the test suite",
    lsp = {
        pyright = { enabled = true },
        texlab = { enabled = true },
    },
    parsers = { "zig" },
    plugins = {
        demo = {
            "owner/demo",
            opts = { extra = true },
        },
    },
    keymaps = {
        demo_map = { "n", "<leader>xd", "<Cmd>echo 'demo'<CR>" },
    },
    groups = {
        x = "+extra",
    },
    disabled_plugins = { "dashboard" },
}
