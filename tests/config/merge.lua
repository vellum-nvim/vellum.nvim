local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local merge = require("vellum.config.merge")

support.eq(merge.is_array({ 1, 2 }), true, "a consecutive list is an array")
support.eq(merge.is_array({ 1, 2, x = 3 }), false, "a mixed table is not an array")
support.eq(merge.is_array({}), false, "an empty table is not an array")

local base = { keep = 1, nested = { left = 2 }, list = { 1, 2 } }
local merged = merge.merge_override(vim.deepcopy(base), { nested = { right = 3 }, list = { 9 } })
support.eq(merged.keep, 1, "merge_override keeps base fields")
support.eq(merged.nested.left, 2, "merge_override merges nested maps")
support.eq(merged.nested.right, 3, "merge_override adds nested fields")
support.eq(merged.list, { 9 }, "arrays replace the base array")

local defaults = {
    demo = {
        "owner/demo",
        opts = { keep = 1, nested = { left = 2 }, list = { 1, 2 } },
        event = "VellumLoad",
    },
}

local sections = merge.merge_plugin_sections(defaults, {
    demo = {
        opts = { nested = { right = 3 }, list = { 9 } },
        event = "VeryLazy",
    },
})
support.eq(sections.demo[1], "owner/demo", "section source survives the merge")
support.eq(sections.demo.event, "VeryLazy", "scalar fields override")
support.eq(sections.demo.opts.keep, 1, "default opts survive the merge")
support.eq(sections.demo.opts.nested, { left = 2, right = 3 }, "opts deep-merge")
support.eq(sections.demo.opts.list, { 9 }, "arrays inside opts replace")

local replaced = merge.merge_plugin_sections(defaults, {
    demo = { replace = true, "owner/other", opts = { only = true } },
})
support.eq(replaced.demo[1], "owner/other", "replace = true replaces the section")
support.falsy(replaced.demo.opts.keep, "replace = true drops default opts")
support.eq(replaced.demo.opts.only, true, "replace = true keeps user opts")

local cleared = merge.merge_plugin_sections(defaults, {
    demo = { opts = false },
})
support.eq(cleared.demo.opts, false, "opts = false disables the default opts")
support.falsy(cleared.demo._default_opts, "opts = false does not keep default opts")

local default_opts_fn = function()
    return { keep = 1 }
end
local function_section = merge.merge_plugin_sections(
    { demo = { "owner/demo", opts = default_opts_fn } },
    { demo = { opts = { added = 2 } } }
)
support.eq(type(function_section.demo._default_opts), "function", "a function replacing default opts is stored")
support.eq(function_section.demo.opts.added, 2, "user opts replace the function default")

local appended = merge.merge_plugin_sections(defaults, {
    brand_new = { "owner/new" },
})
support.eq(appended.brand_new[1], "owner/new", "new sections are appended")

support.expect_error(function()
    merge.merge_plugin_sections(defaults, { demo = "not a table" })
end, "must be a table", "non-table section is rejected")

local unique = { "a" }
merge.append_unique(unique, { "a", "b", "b", "c" })
support.eq(unique, { "a", "b", "c" }, "append_unique keeps order and removes duplicates")

support.finish("config/merge")
