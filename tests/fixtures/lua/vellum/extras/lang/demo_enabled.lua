return {
    enabled_plugins = {
        "fidget",
        "not-a-plugin",
    },
    plugins = {
        demo_extra = {
            "owner/demo-extra",
            opts = { extra = true },
        },
        demo_disabled = {
            "owner/demo-disabled",
        },
        telescope = {
            opts = { extra = true },
        },
        ["grug-far"] = {
            opts = { extra = true },
        },
    },
}
