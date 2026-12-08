-- make traces: luajit tools/extract_traces.lua <folder> <saved-variables file>...
package.path = "tools/?.lua;" .. package.path
local Traces = require("traces")

local folder, paths = arg[1], {}
for i = 2, #arg do
  local f = io.open(arg[i], "r")
  if f then
    f:close()
    table.insert(paths, arg[i])
  end
end
if #paths == 0 then
  print("No ClothFlip settings file found. Log out or /reload in the game first.")
  os.exit(0)
end
local written = Traces.extract(folder, paths)
print(#written == 0 and "No new recordings." or ("New recordings:\n  " .. table.concat(written, "\n  ")))
