--- Shared helpers for the Vellum test suite.
---
--- Tests run in a fresh Neovim process with an isolated `stdpath` (see
--- `tests/run.sh`). Each file is responsible for prepending the repository to
--- the runtime path and for keeping `vim.pack.add` away from the network.
local M = {}

M.root = vim.fn.getcwd()

--- Add the repository to the runtime path.
function M.prepend_rtp()
    vim.opt.rtp:prepend(M.root)
end

--- Add the test fixtures to the runtime path.
function M.prepend_fixtures()
    vim.opt.rtp:prepend(vim.fs.joinpath(M.root, "tests", "fixtures"))
end

--- Prepend the runtime path and call `setup()` once.
---@param opts table?
---@return table
function M.setup(opts)
    M.prepend_rtp()
    return require("vellum").setup(opts)
end

--- Fail loudly if a test reaches the real plugin installer.
function M.forbid_install()
    vim.pack.add = function()
        error("test called vim.pack.add(); pass plugins = false or stub the pack explicitly", 2)
    end
end

---@class vellum.TestPackStub
---@field specs table[]|nil Specs passed to the stubbed `vim.pack.add`.
---@field packadds string[]
---@field base string Temporary directory shared by the fake checkouts.
---@field paths table<string, string> Fake checkout path by pack name.
---@field restore fun()

--- Replace `vim.pack.add`, `vim.pack.get`, and `vim.cmd.packadd` with
--- recording fakes. Every spec except `opts.skip_sections` receives a fake
--- checkout and its `load` callback runs, mirroring `vim.pack.add()`.
---@param opts { skip_sections: table<string, boolean>? }?
---@return vellum.TestPackStub
function M.stub_pack(opts)
    opts = opts or {}
    local skip_sections = opts.skip_sections or {}

    local base = vim.fn.tempname()
    vim.fn.mkdir(base, "p")

    local original_add = vim.pack.add
    local original_get = vim.pack.get
    local original_packadd = vim.cmd.packadd

    local stub = { specs = nil, packadds = {}, base = base, paths = {} }

    local function pack_name(spec)
        return spec.name or spec.src:gsub("%.git$", ""):match("([^/]+)$")
    end

    local function is_skipped(spec)
        return spec.data ~= nil and spec.data.section ~= nil and skip_sections[spec.data.section] == true
    end

    vim.pack.add = function(specs, pack_opts)
        stub.specs = specs
        for _, spec in ipairs(specs) do
            spec.name = pack_name(spec)
            local path = vim.fs.joinpath(base, spec.name)
            vim.fn.mkdir(path, "p")
            stub.paths[spec.name] = path
            if not is_skipped(spec) then
                pack_opts.load({ spec = spec, path = path })
            end
        end
    end

    vim.pack.get = function()
        local installed = {}
        for _, spec in ipairs(stub.specs or {}) do
            if not is_skipped(spec) then
                installed[#installed + 1] = { spec = spec, path = stub.paths[spec.name], active = true }
            end
        end
        return installed
    end

    vim.cmd.packadd = function(name)
        stub.packadds[#stub.packadds + 1] = type(name) == "table" and name[1] or name
    end

    stub.restore = function()
        vim.pack.add = original_add
        vim.pack.get = original_get
        vim.cmd.packadd = original_packadd
    end

    return stub
end

--- The spec of a section in a pack stub.
---@param stub vellum.TestPackStub
---@param section string
---@return table|nil
function M.spec_of(stub, section)
    for _, spec in ipairs(stub.specs or {}) do
        if spec.data and spec.data.section == section then
            return spec
        end
    end
    return nil
end

--- Write a file inside the fake checkout directory of a pack name.
---@param base string
---@param pack string
---@param relative string
---@param content string
function M.write_checkout_file(base, pack, relative, content)
    local path = vim.fs.joinpath(base, pack, relative)
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    local file = assert(io.open(path, "w"), "could not write " .. path)
    file:write(content)
    file:close()
end

--- Capture `vim.notify` calls.
---@return { message: string, level: integer }[] messages
---@return fun() restore
function M.capture_notify()
    local messages = {}
    local original = vim.notify
    vim.notify = function(message, level)
        messages[#messages + 1] = { message = tostring(message), level = level }
    end
    return messages, function()
        vim.notify = original
    end
end

---@param list table
---@param value any
---@param message string?
function M.contains(list, value, message)
    if not vim.tbl_contains(list, value) then
        error(("%s: %s not found in %s"):format(message or "value missing", vim.inspect(value), vim.inspect(list)), 2)
    end
end

---@param actual any
---@param expected any
---@param message string?
function M.eq(actual, expected, message)
    if not vim.deep_equal(actual, expected) then
        error(
            ("%s: expected %s, got %s"):format(message or "values differ", vim.inspect(expected), vim.inspect(actual)),
            2
        )
    end
end

---@param value any
---@param message string?
function M.truthy(value, message)
    if not value then
        error(message or "expected a truthy value", 2)
    end
end

---@param value any
---@param message string?
function M.falsy(value, message)
    if value then
        error(message or "expected a falsy value", 2)
    end
end

---@param fn function
---@param pattern string?
---@param message string?
function M.expect_error(fn, pattern, message)
    local ok, err = pcall(fn)
    if ok then
        error((message or "expected an error") .. ": no error raised", 2)
    end
    if pattern ~= nil and not tostring(err):find(pattern, 1, true) then
        error(("%s: %s"):format(message or "wrong error", tostring(err)), 2)
    end
    return err
end

--- Poll a condition with a bounded wait.
---@param condition fun(): boolean
---@param message string?
---@param timeout integer?
function M.wait_for(condition, message, timeout)
    if not vim.wait(timeout or 5000, condition, 10) then
        error(message or "condition did not become true", 2)
    end
end

--- Print the success marker and exit.
---@param name string
function M.finish(name)
    print("ok - " .. name)
    vim.cmd("qa!")
end

return M
