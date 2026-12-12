-- serialize.lua
-- Pure Lua table serializer. Produces Lua source that can be read back with
-- load("return " .. s)() (or loadstring in Lua 5.1). Works on Lua 5.1-5.4 and LuaJIT.
--
-- Usage:
--   local serialize = require("serialize")
--   print(serialize(t))                    -- compact: {1,2,x=3}
--   print(serialize(t, { indent = "  " })) -- pretty-printed
--
-- Options:
--   indent      string used for each level of indentation; nil/"" = compact
--   sort_keys   sort hash keys so output is deterministic (default true)
--   skip_bad    silently skip functions/userdata/threads instead of erroring

local type, tostring, pairs, next = type, tostring, pairs, next
local string_format, string_rep, string_match = string.format, string.rep, string.match
local table_concat, table_sort = table.concat, table.sort
local math_huge = math.huge
local math_type = math.type -- nil before Lua 5.3

local KEYWORDS = {}
for w in ([[and break do else elseif end false for function goto if in
  local nil not or repeat return then true until while]]):gmatch("%a+") do
  KEYWORDS[w] = true
end

local function is_identifier(s)
  return type(s) == "string" and string_match(s, "^[%a_][%w_]*$") ~= nil and not KEYWORDS[s]
end

local function serialize_number(n)
  if n ~= n then return "0/0" end
  if n == math_huge then return "math.huge" end
  if n == -math_huge then return "-math.huge" end
  if math_type and math_type(n) == "integer" then return tostring(n) end
  if n == math.floor(n) and n > -2^53 and n < 2^53 then
    -- Whole-valued float: keep it a float on 5.3+, plain integer text otherwise.
    local s = string_format("%d", n)
    if math_type then s = s .. ".0" end
    return s
  end
  -- %.17g round-trips any double exactly.
  local s = string_format("%.17g", n)
  -- Prefer the shortest representation that still round-trips.
  for p = 15, 16 do
    local short = string_format("%." .. p .. "g", n)
    if tonumber(short) == n then s = short break end
  end
  return s
end

local function serialize_string(s)
  -- %q yields a valid Lua literal; normalise the "\<newline>" form to "\n".
  return (string_format("%q", s):gsub("\\\n", "\\n"))
end

-- Ordering for mixed-type keys: numbers < strings < booleans < others.
local TYPE_RANK = { number = 1, string = 2, boolean = 3 }
local function key_less(a, b)
  local ta, tb = type(a), type(b)
  if ta ~= tb then
    return (TYPE_RANK[ta] or 4) < (TYPE_RANK[tb] or 4)
  end
  if ta == "number" or ta == "string" then return a < b end
  if ta == "boolean" then return (not a) and b end
  return tostring(a) < tostring(b)
end

local function serialize(value, opts)
  opts = opts or {}
  local indent = opts.indent or ""
  local pretty = indent ~= ""
  local sort_keys = opts.sort_keys ~= false
  local skip_bad = opts.skip_bad

  local buf, n = {}, 0
  local function emit(s) n = n + 1; buf[n] = s end
  local visiting = {} -- tables on the current path, for cycle detection

  local write -- forward declaration

  local function supported(v)
    local t = type(v)
    return t == "nil" or t == "boolean" or t == "number" or t == "string" or t == "table"
  end

  local function write_table(t, depth)
    if visiting[t] then error("serialize: cannot serialize a table with cycles", 0) end
    visiting[t] = true

    -- Array part: consecutive integer keys starting at 1.
    local arr_len = 0
    while t[arr_len + 1] ~= nil do arr_len = arr_len + 1 end

    -- Hash part: every other key.
    local keys, nk = {}, 0
    for k, v in pairs(t) do
      local is_arr = math_type and math_type(k) == "integer" or type(k) == "number" and k == math.floor(k)
      if not (is_arr and k >= 1 and k <= arr_len) then
        if supported(k) and supported(v) then
          nk = nk + 1; keys[nk] = k
        elseif not skip_bad then
          error("serialize: unsupported type '" .. (supported(k) and type(v) or type(k)) .. "'", 0)
        end
      end
    end
    if sort_keys then table_sort(keys, key_less) end

    if arr_len == 0 and nk == 0 then
      emit("{}")
      visiting[t] = nil
      return
    end

    local nl, pad, pad_close, sep, eq
    if pretty then
      nl = "\n"
      pad = string_rep(indent, depth + 1)
      pad_close = string_rep(indent, depth)
      sep, eq = ",", " = "
    else
      nl, pad, pad_close, sep, eq = "", "", "", ",", "="
    end

    emit("{"); emit(nl)
    local first = true
    local function item_start()
      if not first then emit(sep); emit(nl) end
      first = false
      emit(pad)
    end

    for i = 1, arr_len do
      local v = t[i]
      if supported(v) then
        item_start()
        write(v, depth + 1)
      elseif skip_bad then
        -- Keep positions intact: a hole would shift later items.
        item_start(); emit("nil")
      else
        error("serialize: unsupported type '" .. type(v) .. "'", 0)
      end
    end

    for i = 1, nk do
      local k = keys[i]
      item_start()
      if is_identifier(k) then
        emit(k)
      else
        emit("["); write(k, depth + 1); emit("]")
      end
      emit(eq)
      write(t[k], depth + 1)
    end

    emit(nl); emit(pad_close); emit("}")
    visiting[t] = nil
  end

  function write(v, depth)
    local tv = type(v)
    if tv == "table" then
      write_table(v, depth)
    elseif tv == "string" then
      emit(serialize_string(v))
    elseif tv == "number" then
      emit(serialize_number(v))
    elseif tv == "boolean" or tv == "nil" then
      emit(tostring(v))
    else
      error("serialize: unsupported type '" .. tv .. "'", 0)
    end
  end

  write(value, 0)
  return table_concat(buf)
end

-- Convenience inverse. Runs the string as code, so only use it on trusted input.
local function deserialize(s)
  local chunk_src = "return " .. s
  local f, err
  if setfenv then -- Lua 5.1 / LuaJIT
    f, err = loadstring(chunk_src, "=deserialize")
    if f then setfenv(f, { math = { huge = math_huge } }) end
  else
    f, err = load(chunk_src, "=deserialize", "t", { math = { huge = math_huge } })
  end
  if not f then return nil, err end
  return f()
end

return setmetatable({ serialize = serialize, deserialize = deserialize }, {
  __call = function(_, ...) return serialize(...) end,
})
