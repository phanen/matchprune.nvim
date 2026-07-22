local helpers = require('nvim-test.helpers')
local exec_lua = helpers.exec_lua
local eq = helpers.eq
local clear = helpers.clear

local function setup_rtp() exec_lua([[vim.opt.rtp:prepend(vim.fn.getcwd())]]) end

local always_true = 'function() return true end'
local always_false = 'function() return false end'

local function contains(sub)
  return ('function(t) return t:find(%q, 1, true) ~= nil end'):format(sub)
end

local function equals(s) return ('function(t) return t == %q end'):format(s) end

local function len_eq(n) return ('function(t) return #t == %d end'):format(n) end

describe('matchprune._forward', function()
  before_each(function()
    clear()
    setup_rtp()
  end)

  local function fwd(text, pos, matcher_src)
    return exec_lua([[
        local mod = require('matchprune')
        local matcher = ]] .. matcher_src .. [[
        return mod._forward(select(1, ...), select(2, ...), matcher)
      ]], text, pos)
  end

  it(
    'deletes one char at cursor and matches',
    function() eq({ text = 'acd', pos = 2 }, fwd('abcd', 2, contains('acd'))) end
  )

  it(
    'deletes multiple chars forward until match',
    function() eq({ text = 'foor', pos = 4 }, fwd('foobar', 4, equals('foor'))) end
  )

  it('returns nil when cursor is past end', function() eq(vim.NIL, fwd('abc', 4, always_true)) end)

  it(
    'deletes last char with always_true',
    function() eq({ text = 'ab', pos = 3 }, fwd('abc', 3, always_true)) end
  )

  it(
    'always_true stops after one deletion at start',
    function() eq({ text = 'bcdef', pos = 1 }, fwd('abcdef', 1, always_true)) end
  )

  it('always_false returns nil', function() eq(vim.NIL, fwd('abc', 1, always_false)) end)

  it(
    'deletes first char when pos=1',
    function() eq({ text = 'yz', pos = 1 }, fwd('xyz', 1, always_true)) end
  )

  it(
    'deletes single char to empty',
    function() eq({ text = '', pos = 1 }, fwd('x', 1, equals(''))) end
  )

  it(
    'clamps cursor after text when deleting to prefix',
    function() eq({ text = 'abc', pos = 4 }, fwd('abcdef', 4, equals('abc'))) end
  )

  it('returns nil when no forward match', function() eq(vim.NIL, fwd('abcd', 3, always_false)) end)

  it(
    'respects len_eq predicate',
    function() eq({ text = 'aef', pos = 2 }, fwd('abcdef', 2, len_eq(3))) end
  )
end)

describe('matchprune._backward', function()
  before_each(function()
    clear()
    setup_rtp()
  end)

  local function bwd(text, pos, matcher_src)
    return exec_lua([[
        local mod = require('matchprune')
        local matcher = ]] .. matcher_src .. [[
        return mod._backward(select(1, ...), select(2, ...), matcher)
      ]], text, pos)
  end

  it(
    'deletes one char before cursor',
    function() eq({ text = 'bcd', pos = 1 }, bwd('abcd', 2, always_true)) end
  )

  it(
    'returns nil when no intermediate match',
    function() eq(vim.NIL, bwd('abcde', 5, equals('abde'))) end
  )

  it('returns nil at pos=1', function() eq(vim.NIL, bwd('abc', 1, always_true)) end)

  it(
    'always_true stops after one deletion',
    function() eq({ text = 'abdef', pos = 3 }, bwd('abcdef', 4, always_true)) end
  )

  it('always_false returns nil', function() eq(vim.NIL, bwd('abcdef', 6, always_false)) end)

  it(
    'cannot reach empty when pos is too small',
    function() eq(vim.NIL, bwd('xyz', 2, equals(''))) end
  )

  it(
    'deletes from end to empty',
    function() eq({ text = '', pos = 1 }, bwd('xyz', 4, equals(''))) end
  )

  it('deletes from pos=2', function() eq({ text = 'bc', pos = 1 }, bwd('abc', 2, always_true)) end)

  it(
    'deletes single char to empty',
    function() eq({ text = '', pos = 1 }, bwd('a', 2, equals(''))) end
  )

  it(
    'deletes exactly the right number of chars',
    function() eq({ text = 'ab', pos = 2 }, bwd('aXYZb', 5, equals('ab'))) end
  )

  it('never goes past beginning', function() eq(vim.NIL, bwd('abc', 3, always_false)) end)

  it(
    'respects len_eq predicate',
    function() eq({ text = 'abf', pos = 3 }, bwd('abcdef', 6, len_eq(3))) end
  )
end)

describe('matchprune UTF-8', function()
  before_each(function()
    clear()
    setup_rtp()
  end)

  local function fwd(text, pos, matcher_src)
    return exec_lua([[
        local mod = require('matchprune')
        local matcher = ]] .. matcher_src .. [[
        return mod._forward(select(1, ...), select(2, ...), matcher)
      ]], text, pos)
  end

  local function bwd(text, pos, matcher_src)
    return exec_lua([[
        local mod = require('matchprune')
        local matcher = ]] .. matcher_src .. [[
        return mod._backward(select(1, ...), select(2, ...), matcher)
      ]], text, pos)
  end

  -- 2-byte char: ñ = 0xC3 0xB1
  it(
    'forward deletes 2-byte char as one unit',
    function() eq({ text = 'x', pos = 1 }, fwd('\195\177x', 1, always_true)) end
  )

  it(
    'backward deletes 2-byte char as one unit',
    function() eq({ text = 'x', pos = 2 }, bwd('x\195\177', 4, always_true)) end
  )

  -- 3-byte char: 中 = 0xE4 0xB8 0xAD
  it(
    'forward deletes 3-byte CJK char as one unit',
    function() eq({ text = 'x', pos = 1 }, fwd('\228\184\173x', 1, always_true)) end
  )

  it(
    'backward deletes 3-byte CJK char as one unit',
    function() eq({ text = 'x', pos = 2 }, bwd('x\228\184\173', 5, always_true)) end
  )

  -- 4-byte char emoji: 😀 = 0xF0 0x9F 0x98 0x80
  it(
    'forward deletes 4-byte emoji as one unit',
    function() eq({ text = 'x', pos = 1 }, fwd('\240\159\152\128x', 1, always_true)) end
  )

  it(
    'backward deletes 4-byte emoji as one unit',
    function() eq({ text = 'x', pos = 2 }, bwd('x\240\159\152\128', 6, always_true)) end
  )

  -- Mixed: "中文" = 6 bytes
  local zhong = '\228\184\173'
  local wen = '\230\150\135'
  it('forward on pure CJK matches substring', function()
    -- fwd("中文", 1, contains("文")): delete 中 (3 bytes) -> "文", matches
    eq({ text = wen, pos = 1 }, fwd(zhong .. wen, 1, contains(wen)))
  end)

  it('backward on pure CJK matches substring', function()
    -- bwd("中文", 7, contains("中")): delete 文 (3 bytes) -> "中", pos=4
    eq({ text = zhong, pos = 4 }, bwd(zhong .. wen, 7, contains(zhong)))
  end)

  -- ZWJ: 👨 (4) + ZWJ (3) + 👩 (4) = 11 bytes
  local man = '\240\159\145\168'
  local zwj = '\226\128\141'
  local woman = '\240\159\145\169'

  it('forward deletes ZWJ sequence codepoint-by-codepoint', function()
    -- fwd(man..zwj..woman.."x", 1, equals(man..zwj)): delete man -> zwj..woman.."x", no
    -- delete zwj -> woman.."x", no. delete woman -> "x", no.
    -- So always_false for non-matching. Use equals(man..zwj): delete man -> zwj..woman.."x", no
    -- We want: delete man -> zwj..woman.."x", then delete zwj -> woman.."x",
    -- then delete woman -> "x". none equals man..zwj.
    -- Instead: delete man, then zwj: man..zwj = "x"? No, that's not right either.
    -- Easier: test fwd deletes one codepoint at a time
    -- fwd("abcd", 1, equals("bcd")) = {text="bcd", pos=1}
    -- Use: fwd(man..zwj..woman, 1, equals(zwj..woman)):
    --   delete man -> zwj..woman. match!
    eq({ text = zwj .. woman, pos = 1 }, fwd(man .. zwj .. woman, 1, equals(zwj .. woman)))
  end)

  it('backward deletes ZWJ sequence codepoint-by-codepoint', function()
    -- bwd(man..zwj..woman, after end, equals(man..zwj)):
    -- total bytes = 4+3+4 = 11, pos=12
    -- delete woman -> man..zwj. match! pos=5
    eq({ text = man .. zwj, pos = 8 }, bwd(man .. zwj .. woman, 12, equals(man .. zwj)))
  end)

  -- Mixed CJK + ASCII + emoji
  it('handles mixed "a文😀b"', function()
    local mixed = 'a' .. zhong .. '\240\159\152\128' .. 'b'
    -- fwd: delete 'a' (1) -> "中😀b", delete 中 (3) -> "😀b", delete 😀 (4) -> "b", delete b -> ""
    -- With equals("😀b"): delete 'a' -> "中😀b", no. delete 中 -> "😀b", match!
    eq({ text = '\240\159\152\128b', pos = 1 }, fwd(mixed, 1, equals('\240\159\152\128b')))
  end)

  -- Boundary: empty text returns nil
  it('forward empty text returns nil', function() eq(vim.NIL, fwd('', 1, always_true)) end)

  it('backward empty text returns nil', function() eq(vim.NIL, bwd('', 1, always_true)) end)

  -- Lone continuation byte (defensive: not valid UTF-8 but should not crash)
  it('forward lone continuation byte treats as 1 byte', function()
    -- 0x80 0x80 'x' - invalid UTF-8. always_true stops after first codepoint
    -- deletion (pos=1 result). Use equals('x') to exercise multi-step deletion.
    eq({ text = 'x', pos = 1 }, fwd('\128\128x', 1, equals('x')))
  end)
end)

describe('matchprune E2E with real buffer', function()
  before_each(function()
    clear()
    setup_rtp()
    exec_lua([[
      vim.opt.writebackup = false
      vim.opt.swapfile = false
      vim.api.nvim_buf_set_lines(0, 0, -1, false, {
        'hello world',
        'foo bar baz',
        'test hello again',
        'qux zzz foo',
      })
    ]])
  end)

  local function fwd_real(text, pos)
    return exec_lua(
      [[
        local mod = require('matchprune')
        local function real_match(pattern)
          if pattern == '' then return true end
          local ok, res = pcall(vim.fn.searchcount, {
            recompute = true, pattern = pattern, maxcount = 1, timeout = 50,
          })
          return ok and type(res) == 'table' and not vim.tbl_isempty(res) and (res.total or 0) > 0
        end
        return mod._forward(select(1, ...), select(2, ...), real_match)
      ]],
      text,
      pos
    )
  end

  local function bwd_real(text, pos)
    return exec_lua(
      [[
        local mod = require('matchprune')
        local function real_match(pattern)
          if pattern == '' then return true end
          local ok, res = pcall(vim.fn.searchcount, {
            recompute = true, pattern = pattern, maxcount = 1, timeout = 50,
          })
          return ok and type(res) == 'table' and not vim.tbl_isempty(res) and (res.total or 0) > 0
        end
        return mod._backward(select(1, ...), select(2, ...), real_match)
      ]],
      text,
      pos
    )
  end

  it(
    'forward deletes h -> ello matches hello',
    function() eq({ text = 'ello', pos = 1 }, fwd_real('hello', 1)) end
  )

  it(
    'backward deletes last t -> tes matches test',
    function() eq({ text = 'tes', pos = 4 }, bwd_real('test', 5)) end
  )

  it('forward returns nil past end', function() eq(vim.NIL, fwd_real('foo', 4)) end)

  it('backward returns nil at pos=1', function() eq(vim.NIL, bwd_real('foo', 1)) end)

  it('handles invalid regex safely', function()
    local r = fwd_real('[invalid', 1)
    eq('d', r and r.text)
  end)

  it(
    'backward xfoo stops at x (in qux)',
    function() eq({ text = 'x', pos = 2 }, bwd_real('xfoo', 5)) end
  )

  it(
    'forward fo -> o (o appears in buffer)',
    function() eq({ text = 'o', pos = 1 }, fwd_real('fo', 1)) end
  )

  it('forward QQQ exhausts to empty', function() eq({ text = '', pos = 1 }, fwd_real('QQQ', 1)) end)

  it(
    'forward wxyz stops at z (in qux)',
    function() eq({ text = 'z', pos = 1 }, fwd_real('wxyz', 1)) end
  )

  it(
    'backward wxyz stops at w (in world)',
    function() eq({ text = 'w', pos = 2 }, bwd_real('wxyz', 5)) end
  )

  it(
    'forward hello from pos=3 -> he',
    function() eq({ text = 'he', pos = 3 }, fwd_real('hello', 3)) end
  )

  it('empty text both directions return nil', function()
    eq(vim.NIL, fwd_real('', 1))
    eq(vim.NIL, bwd_real('', 1))
  end)
end)

describe('matchprune._dwim_forward', function()
  before_each(function()
    clear()
    setup_rtp()
  end)

  local function dwim_fwd(text, pos, matcher_src)
    return exec_lua([[
        local mod = require('matchprune')
        local matcher = ]] .. matcher_src .. [[
        return mod._dwim_forward(select(1, ...), select(2, ...), matcher)
      ]], text, pos)
  end

  it(
    'returns forward result when forward matches first',
    function() eq({ text = 'o', pos = 1 }, dwim_fwd('fo', 1, always_true)) end
  )

  it('falls back to backward when forward has no match', function()
    local matcher = 'function(t) return t:find("b", 1, true) ~= nil end'
    -- forward at pos=2 of 'abc': keeps prefix 'a', varies suffix.
    --   delete 'b' -> 'ac' (no 'b'), delete 'bc' -> 'a' (no 'b'). forward fails.
    -- backward at pos=2 of 'abc': keeps suffix 'bc', varies prefix.
    --   delete 'a' -> 'bc' (has 'b'). backward succeeds.
    eq({ text = 'bc', pos = 1 }, dwim_fwd('abc', 2, matcher))
  end)

  it(
    'returns nil when both directions fail',
    function() eq(vim.NIL, dwim_fwd('abc', 1, always_false)) end
  )

  it('falls back to backward when past end', function()
    -- pos=4 is past end of 'abc'. _forward returns nil. _backward at pos=4 with always_true succeeds: deletes 'c' to give 'ab'.
    eq({ text = 'ab', pos = 3 }, dwim_fwd('abc', 4, always_true))
  end)
end)

describe('matchprune._dwim_backward', function()
  before_each(function()
    clear()
    setup_rtp()
  end)

  local function dwim_bwd(text, pos, matcher_src)
    return exec_lua([[
        local mod = require('matchprune')
        local matcher = ]] .. matcher_src .. [[
        return mod._dwim_backward(select(1, ...), select(2, ...), matcher)
      ]], text, pos)
  end

  it(
    'returns backward result when backward matches first',
    function() eq({ text = 'ab', pos = 2 }, dwim_bwd('aXYZb', 5, contains('ab'))) end
  )

  it('falls back to forward when backward has no match', function()
    -- backward at pos=2 of 'ab': keeps suffix 'b', varies prefix.
    --   delete 'a' -> 'b'. matcher('b')? equals('a') no. Fail.
    -- forward at pos=2 of 'ab': keeps prefix 'a', varies suffix.
    --   delete 'b' -> 'a'. matcher('a')? equals('a') yes. Return {text='a', pos=2}.
    eq({ text = 'a', pos = 2 }, dwim_bwd('ab', 2, equals('a')))
  end)

  it(
    'returns nil when both directions fail',
    function() eq(vim.NIL, dwim_bwd('abc', 2, always_false)) end
  )

  it('falls back to forward when at start', function()
    -- pos=1 triggers _backward to return nil. _forward at pos=1 with always_true succeeds: deletes 'a' to give 'bc'.
    eq({ text = 'bc', pos = 1 }, dwim_bwd('abc', 1, always_true))
  end)
end)

describe('matchprune DWIM public APIs', function()
  before_each(function()
    clear()
    setup_rtp()
  end)

  -- Mock cmdline functions since vim.fn.setcmdline requires active cmdline mode.
  local function with_cmdline(text, pos, action_chunk)
    return exec_lua(string.format(
      [[
          local _state = { text = %q, pos = %d }
          local _orig_gcl = vim.fn.getcmdline
          local _orig_gcp = vim.fn.getcmdpos
          local _orig_scl = vim.fn.setcmdline
          vim.fn.getcmdline = function() return _state.text end
          vim.fn.getcmdpos = function() return _state.pos end
          vim.fn.setcmdline = function(t, p)
            _state.text = t
            _state.pos = p or #t + 1
          end
          local ok, err = pcall(function() %s end)
          local result = { _state.text, _state.pos, ok, err }
          vim.fn.getcmdline = _orig_gcl
          vim.fn.getcmdpos = _orig_gcp
          vim.fn.setcmdline = _orig_scl
          return result
        ]],
      text,
      pos,
      action_chunk
    ))
  end

  it('delete_forward_dwim leaves cmdline untouched when no match in either direction', function()
    -- Buffer has 'x'; 'abc' and any of its prefix deletions do not match.
    exec_lua([[ vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'x' }) ]])
    eq(
      { 'abc', 2, true, nil },
      with_cmdline('abc', 2, 'require("matchprune").delete_forward_dwim()')
    )
  end)

  it('delete_backward_dwim leaves cmdline untouched when no match in either direction', function()
    exec_lua([[ vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'x' }) ]])
    eq(
      { 'abc', 2, true, nil },
      with_cmdline('abc', 2, 'require("matchprune").delete_backward_dwim()')
    )
  end)

  it('delete_forward_dwim past end falls back to backward', function()
    -- pos=4 is past end of 'abc'. _forward returns nil. _backward with empty-buffer has_match
    -- eventually matches empty string, returning {text='', pos=1}.
    eq({ '', 1, true, nil }, with_cmdline('abc', 4, 'require("matchprune").delete_forward_dwim()'))
  end)

  it('delete_backward_dwim at start falls back to forward', function()
    -- pos=1 makes _backward return nil. _forward with empty-buffer has_match eventually matches empty string.
    eq({ '', 1, true, nil }, with_cmdline('abc', 1, 'require("matchprune").delete_backward_dwim()'))
  end)

  it('delete_forward_dwim uses smart match when buffer has match', function()
    exec_lua([[
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'hello world' })
    ]])
    eq(
      { 'ello', 1, true, nil },
      with_cmdline('hello', 1, 'require("matchprune").delete_forward_dwim()')
    )
  end)

  it('delete_backward_dwim uses smart match when buffer has match', function()
    exec_lua([[
      vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'test something' })
    ]])
    eq(
      { 'tes', 4, true, nil },
      with_cmdline('test', 5, 'require("matchprune").delete_backward_dwim()')
    )
  end)
end)
