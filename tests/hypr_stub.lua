-- Ejecuta hyprland.lua con una API simulada para detectar errores de Lua.
local function any() return setmetatable({}, { __index = function() return any() end, __call = function() return {} end }) end
local binds = {}
hl = setmetatable({ bind = function(k) assert(not binds[k], "atajo repetido: " .. k); binds[k] = true end,
  on = function(_, f) f() end }, { __index = function() return any() end })
dofile(arg[1])
print("lua ok")
