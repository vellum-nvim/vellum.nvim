--- Prerequisite checks reported by `:checkhealth vellum`.
local state = require("vellum.state")
local utils = require("vellum.core.utils")

local M = {}

---@param names string[]
---@return string|nil
local function first_executable(names)
    for _, name in ipairs(names) do
        if vim.fn.executable(name) == 1 then
            return name
        end
    end
    return nil
end

---@param message string
local function optional(message)
    vim.health.warn(message)
end

---@param cmd string
---@param message string
local function check_optional(cmd, message)
    if vim.fn.executable(cmd) == 1 then
        vim.health.ok(cmd .. " is installed.")
    else
        optional(message)
    end
end

---@param names string[]
---@param label string
---@param message string
local function check_any(names, label, message)
    local found = first_executable(names)
    if found ~= nil then
        vim.health.ok(("%s is installed (%s)."):format(label, found))
    else
        optional(message)
    end
end

--- Whether blink.cmp's native fuzzy library exists.
---@return boolean|nil available nil when blink.cmp is not installed
local function blink_native_library()
    local ok, plugins = pcall(vim.pack.get)
    if not ok then
        return nil
    end
    for _, plugin in ipairs(plugins) do
        if plugin.spec.name == "blink.cmp" and plugin.path ~= nil then
            local libraries = vim.fn.glob(vim.fs.joinpath(plugin.path, "lib", "libblink_cmp_fuzzy.*"), false, true)
            return #libraries > 0
        end
    end
    return nil
end

M.check = function()
    vim.health.start("Vellum Prerequisites")
    vim.health.info("At least one [nerd font] should be installed; this is not checked.")

    check_any(
        { "curl", "wget" },
        "curl or wget",
        "curl or wget is recommended; Mason uses one of them to download packages."
    )
    check_any({ "fd", "fdfind" }, "fd", "fd is optional; Telescope file pickers work better when it is installed.")
    check_optional("rg", "rg is optional; Telescope live_grep uses it when it is installed.")
    check_optional("gcc", "gcc is optional; it is needed to build treesitter parsers from source.")
    check_optional("cmake", "cmake is optional; it is needed to build native plugins from source.")
    check_optional("node", "node is optional; most Mason language servers need it.")
    check_optional("npm", "npm is optional; most Mason language servers need it.")
    check_optional("yarn", "yarn is optional; some Mason packages use it.")
    check_optional("python3", "python3 is optional; Python-based Mason packages need it.")
    check_optional("pip3", "pip3 is optional; some Python Mason packages use it.")
    check_optional("tree-sitter", "the tree-sitter CLI is optional; nvim-treesitter can install parsers without it.")
    check_optional(
        "cargo",
        "cargo is optional; it builds blink.cmp's native fuzzy matcher "
            .. "(:VellumBuild blink-cmp). Without it, the Lua matcher is used."
    )

    if vim.fn.executable("gzip") == 1 or vim.fn.executable("7z") == 1 then
        vim.health.ok("One of gzip / 7zip is installed.")
    else
        optional("Mason needs one of gzip or 7zip to extract packages.")
    end

    if vim.fn.executable("tokei") == 1 then
        vim.health.ok("tokei is installed.")
    else
        optional("tokei is optional; install it to enable code counting (:VellumTokei).")
    end

    if utils.is_linux then
        vim.health.start("Vellum Prerequisites for Linux")
        vim.health.info("A [python virtualenv] is expected; this is not checked.")

        check_optional("unzip", "unzip is optional; Mason uses it to extract some packages.")
        check_optional("xclip", "xclip is optional; it provides system clipboard integration on X11.")
        check_optional("zip", "zip is optional; some Mason packages use it.")
    end

    if utils.is_windows or utils.is_wsl then
        vim.health.start("Vellum Optional Dependencies for Windows and WSL")

        if utils.is_windows then
            check_optional("cl", "cl.exe (MSVC) is optional; install it to build treesitter parsers from source.")
        end

        local uclip = vim.fs.joinpath(vim.fn.stdpath("config"), "bin/uclip.exe")
        if vim.fn.executable(uclip) == 1 then
            vim.health.ok("uclip.exe is installed.")
        else
            optional("uclip.exe enables correct unicode copy / paste; without it, clip.exe is used as a fallback.")
        end
    end

    vim.health.start("Vellum Completion")

    local native_fuzzy = blink_native_library()
    if native_fuzzy == nil then
        vim.health.info("blink.cmp is not installed; the native fuzzy matcher is not checked.")
    elseif native_fuzzy then
        vim.health.ok("blink.cmp's native fuzzy matcher is built.")
    else
        vim.health.warn(
            "blink.cmp's native fuzzy matcher is not built; the Lua matcher is used. "
                .. "Install Rust, run :VellumBuild blink-cmp, and restart."
        )
    end

    vim.health.start("Vellum Lsp Support")

    if state.lsp.rust and state.lsp.rust.enabled == true then
        vim.health.info("Rust")
        if vim.fn.executable("rust-analyzer") == 1 then
            vim.health.ok("rust-analyzer is installed.")
        else
            vim.health.warn("You have rust support enabled, which requires rust-analyzer.")
        end
    end

    if state.lsp.emmylua_ls and state.lsp.emmylua_ls.enabled == true then
        vim.health.info("Emmylua")
        if vim.fn.executable("emmylua_ls") == 1 then
            vim.health.ok("emmylua_ls is installed.")
        else
            vim.health.warn("You have emmylua_ls support enabled, which requires emmylua_ls.")
        end

        local has_luv = pcall(require, "luv")
        if not has_luv then
            vim.health.warn("For best experience with emmylua, you should add luv to your runtimepath.")
        end

        if state.lsp["lua-language-server"] and state.lsp["lua-language-server"].enabled == true then
            vim.health.warn("You have lua-language-server and emmylua_ls both enabled.")
        end
    end

    vim.health.start("Vellum Icons")

    vim.health.info("Take a look at whether the icons below render properly.")
    vim.health.info("If they do not display properly, you probably need to have a NERD FONT installed.")

    local item_width = 20
    local item_name_width = 15
    local win_width = vim.fn.winwidth(0)
    local columns = math.max(1, math.floor(win_width / item_width) - 1)

    local items_in_row = 0
    local line = ""
    for name, icon in utils.ordered_pair(state.symbols) do
        line = string.format(
            "%s%s%s%s%s",
            line,
            name,
            string.rep(" ", item_name_width - #name),
            icon,
            string.rep(" ", item_width - item_name_width - vim.fn.strdisplaywidth(icon))
        )

        items_in_row = items_in_row + 1

        if items_in_row == columns then
            vim.health.info(line)
            items_in_row = 0
            line = ""
        end
    end

    if line ~= "" then
        vim.health.info(line)
    end
end

return M
