--- Read-only floating windows: one place for the "buffer, float, close key"
--- boilerplate shared by the observability commands.
local utils = require("vellum.core.utils")

local M = {}

---@class vellum.FloatOpts
---@field title string?
---@field lines string[]? Content lines when `show()` creates the buffer.
---@field buf integer? Existing buffer when `open()` reuses one.
---@field width integer? Defaults to the longest line plus padding.
---@field height integer? Defaults to the content height, capped at 80% of the screen.
---@field row integer?
---@field footer string|false?

--- Open a float around an existing buffer and apply the shared window options.
---@param opts vellum.FloatOpts
---@return integer buf
---@return integer win
function M.open(opts)
    assert(opts.buf ~= nil, "ui.float.open() needs a buffer")

    local buf = opts.buf
    local width = opts.width or math.min(100, math.max(40, vim.o.columns - 4))
    local height = opts.height or math.max(1, math.min(vim.api.nvim_buf_line_count(buf), math.floor(vim.o.lines * 0.8)))

    local win = utils.centered_float({
        buf = buf,
        width = width,
        height = height,
        row = opts.row,
        title = opts.title,
        footer = opts.footer,
    })

    utils.config_window(win, buf)
    return buf, win
end

--- Create a buffer from `lines` and show it in a read-only float.
---@param opts vellum.FloatOpts
---@return integer buf
---@return integer win
function M.show(opts)
    local lines = opts.lines or {}
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

    local width = opts.width
    if width == nil then
        local longest = 0
        for _, line in ipairs(lines) do
            longest = math.max(longest, vim.fn.strdisplaywidth(line))
        end
        width = math.max(40, longest + 4)
    end

    return M.open({
        buf = buf,
        width = width,
        height = opts.height,
        row = opts.row,
        title = opts.title,
        footer = opts.footer,
    })
end

return M
