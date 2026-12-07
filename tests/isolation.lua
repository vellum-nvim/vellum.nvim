local support = dofile("tests/support/init.lua")

-- The runner owns an isolated stdpath; a test must never create the real one.
for _, name in ipairs({ "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME", "NVIM_APPNAME" }) do
    support.truthy(
        vim.env[name] ~= nil and vim.env[name] ~= "",
        name .. " is not set; run the suite through bash tests/run.sh"
    )
end

local function normalize(path)
    return vim.fs.normalize(path):gsub("\\", "/")
end

for _, kind in ipairs({ "config", "data", "cache", "state" }) do
    local path = normalize(vim.fn.stdpath(kind))
    local env_name = "XDG_" .. kind:upper() .. "_HOME"
    local expected = normalize(vim.env[env_name])
    support.truthy(path:sub(1, #expected) == expected, ("stdpath(%q) is outside %s: %s"):format(kind, env_name, path))
end

support.truthy(
    normalize(vim.fn.stdpath("data")):find(vim.env.NVIM_APPNAME, 1, true) ~= nil,
    "NVIM_APPNAME is not part of the data directory"
)

support.finish("isolation")
