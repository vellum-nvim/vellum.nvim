local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local colorschemes = require("vellum.plugins.colorschemes")

support.eq(#colorschemes.families, 8, "colorscheme family count")
support.eq(vim.tbl_count(colorschemes.variants), 21, "colorscheme variant count")

local ids = {}
for _, family in ipairs(colorschemes.families) do
    support.truthy(type(family.name) == "string" and family.name ~= "", "a family has no name")
    support.truthy(family.repo:find("/", 1, true) ~= nil, "a family has no repository")
    support.truthy(#family.variants > 0, "family " .. family.name .. " has no variants")
    for _, variant in ipairs(family.variants) do
        support.truthy(type(variant.id) == "string" and variant.id ~= "", "a variant has no id")
        support.falsy(ids[variant.id], "duplicate variant id: " .. variant.id)
        ids[variant.id] = true
        support.falsy(
            variant.id:find("%s") ~= nil or variant.id:find("👀") ~= nil,
            "a variant id is not stable: " .. variant.id
        )
        support.truthy(type(variant.name) == "string" and variant.name ~= "", "variant has no colorscheme name")
        support.contains({ "dark", "light" }, variant.background, "variant has an invalid background")
        support.truthy(
            variant.setup == nil or type(variant.setup) == "table" or type(variant.setup) == "function",
            "variant has an invalid setup value"
        )
        if variant.label ~= nil then
            support.truthy(type(variant.label) == "string" and variant.label ~= "", "variant label is empty")
        end
    end
end

support.truthy(colorschemes.variants.tokyonight ~= nil, "the default colorscheme variant is missing")
support.truthy(colorschemes.variants["everforest-dark"] ~= nil, "the everforest dark id is not stable")
support.falsy(colorschemes.variants["everforest-dark 👀💚"], "the old emoji colorscheme id still exists")

support.finish("plugins/colorschemes")
