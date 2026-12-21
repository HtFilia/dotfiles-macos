-- A stand-in for the Rex API, so init.lua can be loaded outside Rex.
-- Every call is appended to the file named by REX_STUB_LOG, one line each:
--   bind<TAB>key<TAB>action    set<TAB>key<TAB>value    mode<TAB>name    action<TAB>name
-- HOME is redirected to REX_STUB_HOME, so a test never reads the real one.
local log_path = os.getenv("REX_STUB_LOG")
local stub_home = os.getenv("REX_STUB_HOME")

local function record(...)
  if not log_path then return end
  local f = assert(io.open(log_path, "a"))
  f:write(table.concat({ ... }, "\t"), "\n")
  f:close()
end

local real_getenv = os.getenv
os.getenv = function(name)
  if name == "HOME" then return stub_home end
  return real_getenv(name)
end

-- Any rex.layout.* or rex.session.* function returns an empty table.
local function table_of_stubs()
  return setmetatable({}, { __index = function() return function() return {} end end })
end

rex = {
  bind = function(key, action) record("bind", tostring(key), tostring(action)) end,
  mode = function(name) record("mode", tostring(name)) end,
  action = function(spec) record("action", tostring(spec and spec.name)) end,
  set = function(key, value) record("set", tostring(key), tostring(value)) end,
  layout = table_of_stubs(),
  session = table_of_stubs(),
  block = table_of_stubs(),
}
