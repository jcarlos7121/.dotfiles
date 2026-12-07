--- A small JSON decoder for where Hammerspoon's hs.json is not available (Linux,
--- plain `lua`). It reads what herdr prints: objects, arrays, strings with their
--- escapes, numbers, true, false and null. null decodes to nil, so a key holding
--- null is simply absent from the table.
local M = {}

local escapes = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }

local function utf8_char(code)
  if code < 0x80 then
    return string.char(code)
  elseif code < 0x800 then
    return string.char(0xC0 | (code >> 6), 0x80 | (code & 0x3F))
  elseif code < 0x10000 then
    return string.char(0xE0 | (code >> 12), 0x80 | ((code >> 6) & 0x3F), 0x80 | (code & 0x3F))
  end
  return string.char(
    0xF0 | (code >> 18),
    0x80 | ((code >> 12) & 0x3F),
    0x80 | ((code >> 6) & 0x3F),
    0x80 | (code & 0x3F)
  )
end

local decode_value

local function skip(str, pos)
  return str:find("[^ \t\r\n]", pos) or #str + 1
end

local function decode_string(str, pos)
  -- pos is just past the opening quote
  local parts, i = {}, pos
  while true do
    local stop = str:find('["\\]', i)
    if not stop then
      error "unterminated string"
    end
    parts[#parts + 1] = str:sub(i, stop - 1)
    if str:sub(stop, stop) == '"' then
      return table.concat(parts), stop + 1
    end
    local kind = str:sub(stop + 1, stop + 1)
    if kind == "u" then
      local code = tonumber(str:sub(stop + 2, stop + 5), 16)
      if not code then
        error "bad \\u escape"
      end
      i = stop + 6
      -- A surrogate pair spells one character above U+FFFF in two escapes.
      if code >= 0xD800 and code <= 0xDBFF and str:sub(i, i + 1) == "\\u" then
        local low = tonumber(str:sub(i + 2, i + 5), 16)
        if low and low >= 0xDC00 and low <= 0xDFFF then
          code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
          i = i + 6
        end
      end
      parts[#parts + 1] = utf8_char(code)
    elseif escapes[kind] then
      parts[#parts + 1] = escapes[kind]
      i = stop + 2
    else
      error("bad escape \\" .. kind)
    end
  end
end

local function decode_array(str, pos)
  local result, n = {}, 0
  pos = skip(str, pos)
  if str:sub(pos, pos) == "]" then
    return result, pos + 1
  end
  while true do
    local value
    value, pos = decode_value(str, pos)
    n = n + 1
    result[n] = value
    pos = skip(str, pos)
    local char = str:sub(pos, pos)
    if char == "]" then
      return result, pos + 1
    elseif char ~= "," then
      error "expected , or ] in array"
    end
    pos = pos + 1
  end
end

local function decode_object(str, pos)
  local result = {}
  pos = skip(str, pos)
  if str:sub(pos, pos) == "}" then
    return result, pos + 1
  end
  while true do
    pos = skip(str, pos)
    if str:sub(pos, pos) ~= '"' then
      error "expected a string key"
    end
    local key
    key, pos = decode_string(str, pos + 1)
    pos = skip(str, pos)
    if str:sub(pos, pos) ~= ":" then
      error "expected : after key"
    end
    local value
    value, pos = decode_value(str, pos + 1)
    result[key] = value
    pos = skip(str, pos)
    local char = str:sub(pos, pos)
    if char == "}" then
      return result, pos + 1
    elseif char ~= "," then
      error "expected , or } in object"
    end
    pos = pos + 1
  end
end

local literals = { ["true"] = true, ["false"] = false, ["null"] = nil }

function decode_value(str, pos)
  pos = skip(str, pos)
  local char = str:sub(pos, pos)
  if char == "{" then
    return decode_object(str, pos + 1)
  elseif char == "[" then
    return decode_array(str, pos + 1)
  elseif char == '"' then
    return decode_string(str, pos + 1)
  end
  for word in pairs { ["true"] = 1, ["false"] = 1, ["null"] = 1 } do
    if str:sub(pos, pos + #word - 1) == word then
      return literals[word], pos + #word
    end
  end
  local number = str:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
  if number and number ~= "" and number ~= "-" then
    return tonumber(number), pos + #number
  end
  error("unexpected character at " .. pos)
end

--- Same contract as hs.json.decode: a value, or an error for malformed input
--- (herdr.lua calls it through pcall).
---@param str string
function M.decode(str)
  if type(str) ~= "string" then
    error "expected a string"
  end
  local value, pos = decode_value(str, 1)
  if skip(str, pos) <= #str then
    error "trailing characters after JSON value"
  end
  return value
end

return M
