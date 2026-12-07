local support = dofile("tests/support/init.lua")
support.prepend_rtp()

-- Require every module and make sure none leaks a global. This is the
-- project's "no globals" contract without depending on an external linter.
local before = {}
for key in pairs(_G) do
    before[key] = true
end

local failures = 0
for _, file in ipairs(vim.fn.glob(support.root .. "/lua/**/*.lua", false, true)) do
    local module = file:sub(#support.root + 1):gsub("^/lua/", ""):gsub("/", "."):gsub("%.lua$", ""):gsub("%.init$", "")
    local ok, err = pcall(require, module)
    if not ok then
        failures = failures + 1
        print("require failed: " .. module .. ": " .. tostring(err))
    end
end

local leaked = {}
for key in pairs(_G) do
    if not before[key] then
        leaked[#leaked + 1] = tostring(key)
    end
end
table.sort(leaked)

support.eq(failures, 0, "a module failed to load")
support.eq(leaked, {}, "modules created globals: " .. table.concat(leaked, ", "))

support.finish("globals")
