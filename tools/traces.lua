-- Reading recordings out of the game's saved settings, and writing them as Lua files the tests load.
local Traces = {}

local function sortedKeys(t)
  local keys = {}
  for k in pairs(t) do table.insert(keys, k) end
  table.sort(keys, function(a, b)
    if type(a) == type(b) then return a < b end
    return type(a) == "number"
  end)
  return keys
end

-- A value as Lua source, keys in a fixed order so a file only changes when its content does.
function Traces.serialize(value, indent)
  indent = indent or ""
  local kind = type(value)
  if kind == "string" then return string.format("%q", value) end
  if kind ~= "table" then return tostring(value) end
  if next(value) == nil then return "{}" end
  local inner, parts, array = indent .. "  ", {}, #value > 0
  for _, k in ipairs(sortedKeys(value)) do
    local key = ""
    if not (array and type(k) == "number" and k <= #value) then
      local plainKey = type(k) == "string" and k:match("^[%a_][%w_]*$")
      key = plainKey and (k .. " = ") or ("[" .. Traces.serialize(k) .. "] = ")
    end
    table.insert(parts, inner .. key .. Traces.serialize(value[k], inner))
  end
  return "{\n" .. table.concat(parts, ",\n") .. ",\n" .. indent .. "}"
end

-- The ClothFlipDB a saved-variables file sets, without running anything else from it.
function Traces.read(path)
  local chunk = assert(loadfile(path))
  local env = {}
  setfenv(chunk, env)
  chunk()
  return env.ClothFlipDB or {}
end

function Traces.fileName(session)
  local when = tostring(session.when or "unknown"):gsub("[^%w]+", "-")
  local name = tostring(session.name or session.item or "item"):lower():gsub("[^%w]+", "-")
  return when .. "-" .. name .. ".lua"
end

-- Writes each recorded session that is not there yet. Returns the names written.
function Traces.extract(folder, paths)
  local written = {}
  for _, path in ipairs(paths) do
    for _, session in ipairs(Traces.read(path).traces or {}) do
      local target = folder .. "/" .. Traces.fileName(session)
      local exists = io.open(target, "r")
      if exists then
        exists:close()
      else
        local out = assert(io.open(target, "w"))
        out:write("-- Recorded in the game with /cf record. Add `expect = { ... }` to turn a bug into a test.\n")
        out:write("return " .. Traces.serialize(session) .. "\n")
        out:close()
        table.insert(written, target)
      end
    end
  end
  return written
end

return Traces
