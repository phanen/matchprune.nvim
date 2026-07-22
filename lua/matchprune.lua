---@alias matchprune.match_fn fun(text: string): boolean

---@class matchprune.result
---@field text string
---@field pos integer

---@class matchprune
local M = {}

---@param pattern string
---@return boolean
local function has_match(pattern)
  if pattern == '' then return true end
  local ok, res =
    pcall(vim.fn.searchcount, { recompute = true, pattern = pattern, maxcount = 1, timeout = 50 })
  return ok and type(res) == 'table' and not vim.tbl_isempty(res) and (res.total or 0) > 0
end

---@param b integer
---@return integer
local function utf8_byte_len(b)
  if b < 0x80 then
    return 1
  elseif b < 0xC0 then
    return 1
  elseif b < 0xE0 then
    return 2
  elseif b < 0xF0 then
    return 3
  else
    return 4
  end
end

---@param b integer?
---@return boolean
local function is_continuation(b) return b ~= nil and b >= 0x80 and b < 0xC0 end

---@param result matchprune.result?
local function apply(result)
  if result then vim.fn.setcmdline(result.text, result.pos) end
end

---@param text string
---@param pos integer
---@param match_fn matchprune.match_fn
---@return matchprune.result?
function M._forward(text, pos, match_fn)
  if pos > #text then return end
  local orig = text
  local r_end = pos - 1
  while r_end < #orig do
    local next_start = r_end + 1
    local b = orig:byte(next_start)
    if not b then break end
    local next_end = math.min(next_start + utf8_byte_len(b) - 1, #orig)
    r_end = next_end
    local new = orig:sub(1, pos - 1) .. orig:sub(r_end + 1)
    if match_fn(new) then return { text = new, pos = math.min(pos, #new + 1) } end
  end
  return
end

---@param text string
---@param pos integer
---@param match_fn matchprune.match_fn
---@return matchprune.result?
function M._backward(text, pos, match_fn)
  if pos <= 1 or #text == 0 then return end
  local orig = text
  pos = math.min(pos, #orig + 1)
  local r_start = pos
  while r_start > 1 do
    local scan = r_start - 1
    while scan > 1 and is_continuation(orig:byte(scan)) do
      scan = scan - 1
    end
    r_start = scan
    local new = orig:sub(1, r_start - 1) .. orig:sub(pos)
    if match_fn(new) then return { text = new, pos = math.min(r_start, #new + 1) } end
  end
  return
end

---@param text string
---@param pos integer
---@param match_fn matchprune.match_fn
---@return matchprune.result?
function M._dwim_forward(text, pos, match_fn)
  return M._forward(text, pos, match_fn) or M._backward(text, pos, match_fn)
end

---@param text string
---@param pos integer
---@param match_fn matchprune.match_fn
---@return matchprune.result?
function M._dwim_backward(text, pos, match_fn)
  return M._backward(text, pos, match_fn) or M._forward(text, pos, match_fn)
end

function M.delete_forward() apply(M._forward(vim.fn.getcmdline(), vim.fn.getcmdpos(), has_match)) end

function M.delete_backward() apply(M._backward(vim.fn.getcmdline(), vim.fn.getcmdpos(), has_match)) end

function M.delete_forward_dwim()
  apply(M._dwim_forward(vim.fn.getcmdline(), vim.fn.getcmdpos(), has_match))
end

function M.delete_backward_dwim()
  apply(M._dwim_backward(vim.fn.getcmdline(), vim.fn.getcmdpos(), has_match))
end

return M
