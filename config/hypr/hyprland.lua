-- Escritorio del Chromebook. Super = tecla Buscar (la de la lupa).
local terminal = "kitty --single-instance"
local mod      = "SUPER"
local ipc      = "noctalia msg "

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

hl.on("hyprland.start", function()
  hl.exec_cmd("noctalia")
  hl.exec_cmd("sh -c 'sleep 2; exec deck startup-apply'")
  -- La primera vez el tema aún no existe: se recarga cuando ya está creado.
  hl.exec_cmd("sh -c 'sleep 5; hyprctl reload'")
end)

hl.env("XCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "catppuccin-latte-pink-cursors")

-- Colores del tema activo. El archivo lo crea Noctalia al arrancar.
local ok, theme = pcall(function() return require("noctalia") end)
if ok and type(theme) == "table" and theme.apply_theme then theme.apply_theme() end

hl.config({
  general = {
    gaps_in = 4, gaps_out = 12, border_size = 2,
    resize_on_border = true, layout = "dwindle",
  },
  decoration = {
    rounding = 14, rounding_power = 2,
    active_opacity = 1.0, inactive_opacity = 0.94,
    -- Apagados por los 4 GB y la gráfica. Prueba blur = true si va sobrado.
    blur   = { enabled = false },
    shadow = { enabled = false },
  },
  animations = { enabled = true },
  dwindle    = { preserve_split = true },
  cursor     = { enable_hyprcursor = false }, -- si no, el puntero sale azul
  misc       = { disable_hyprland_logo = true, force_default_wallpaper = 0 },
  input = {
    kb_layout = "@XKB@",
    follow_mouse = 1,
    touchpad = { natural_scroll = true },
  },
})

hl.curve("suave", { type = "bezier", points = { {0.23, 1}, {0.32, 1} } })
hl.animation({ leaf = "windows",    enabled = true, speed = 3, bezier = "suave", style = "popin 90%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 2, bezier = "suave" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "suave", style = "slide" })

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Aplicaciones
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + B",      hl.dsp.exec_cmd("firefox"))
hl.bind(mod .. " + E",      hl.dsp.exec_cmd(terminal .. " yazi"))
hl.bind(mod .. " + D",      hl.dsp.exec_cmd("kitty --class deck-panel deck tools"))
hl.bind(mod .. " + H",      hl.dsp.exec_cmd("kitty --class deck-panel deck keys"))
hl.bind(mod .. " + Space",  hl.dsp.exec_cmd(ipc .. "panel-toggle launcher"))
hl.bind(mod .. " + S",      hl.dsp.exec_cmd(ipc .. "panel-toggle control-center"))
hl.bind(mod .. " + comma",  hl.dsp.exec_cmd(ipc .. "settings-toggle"))
hl.bind(mod .. " + C",      hl.dsp.exec_cmd(ipc .. "panel-toggle clipboard"))
hl.bind(mod .. " + W",      hl.dsp.exec_cmd(ipc .. "panel-toggle wallpaper"))
hl.bind(mod .. " + Escape", hl.dsp.exec_cmd(ipc .. "panel-toggle session"))
hl.bind(mod .. " + L",      hl.dsp.exec_cmd(ipc .. "session lock"))
hl.bind(mod .. " + K",      hl.dsp.exec_cmd("kitty --class deck-status deck status"))
hl.bind(mod .. " + P",      hl.dsp.exec_cmd(ipc .. "screenshot-region"))
hl.bind("ALT + Tab",        hl.dsp.exec_cmd(ipc .. "window-switcher hold"))


-- Ventanas
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())

for _, dir in ipairs({ "left", "right", "up", "down" }) do
  hl.bind(mod .. " + " .. dir, hl.dsp.focus({ direction = dir }))
  hl.bind(mod .. " + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }))
end

for i = 1, 5 do
  hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
  hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mod .. " + Tab", hl.dsp.focus({ workspace = "previous" }))

-- Cambiar el tamaño: Super+R, flechas, Esc
hl.bind(mod .. " + R", hl.dsp.submap("tamano"))
hl.define_submap("tamano", function()
  local step = { left = { -40, 0 }, right = { 40, 0 }, up = { 0, -40 }, down = { 0, 40 } }
  for key, d in pairs(step) do
    hl.bind(key, hl.dsp.window.resize({ x = d[1], y = d[2], relative = true }), { repeating = true })
  end
  hl.bind("Escape", hl.dsp.submap("reset"))
  hl.bind("Return", hl.dsp.submap("reset"))
end)

-- Puntero sin ratón. Super+G: letras para saltar a un punto y pulsar.
hl.bind(mod .. " + G", hl.dsp.exec_cmd("wl-kbptr -o modes=tile,bisect,click"))
-- Super+M: mover el puntero con las flechas. Enter pulsa, Espacio es clic derecho.
hl.bind(mod .. " + M", hl.dsp.submap("raton"))
hl.define_submap("raton", function()
  local move = { left = "-20 0", right = "20 0", up = "0 -20", down = "0 20" }
  local fine = { left = "-4 0", right = "4 0", up = "0 -4", down = "0 4" }
  for key in pairs(move) do
    hl.bind(key, hl.dsp.exec_cmd("wlrctl pointer move " .. move[key]), { repeating = true })
    hl.bind("SHIFT + " .. key, hl.dsp.exec_cmd("wlrctl pointer move " .. fine[key]), { repeating = true })
  end
  hl.bind("Return", hl.dsp.exec_cmd("wlrctl pointer click left"))
  hl.bind("Space",  hl.dsp.exec_cmd("wlrctl pointer click right"))
  hl.bind("Prior",  hl.dsp.exec_cmd("wlrctl pointer scroll -15 0"), { repeating = true })
  hl.bind("Next",   hl.dsp.exec_cmd("wlrctl pointer scroll 15 0"), { repeating = true })
  hl.bind("Escape", hl.dsp.submap("reset"))
end)

-- El ratón también vale, pero nunca hace falta
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Teclas de volumen y brillo
local held = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd(ipc .. "volume-up"), held)
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd(ipc .. "volume-down"), held)
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd(ipc .. "volume-mute"), { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(ipc .. "brightness-up"), held)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(ipc .. "brightness-down"), held)

-- Sin esto, las ventanas flotantes a veces se abren ocupándolo todo.
hl.window_rule({ name = "sin-maximizar", match = { class = ".*" }, suppress_event = "maximize" })

hl.window_rule({
  name = "noctalia-settings",
  match = { class = "dev.noctalia.Noctalia" },
  float = true, size = "monitor_w*0.75 monitor_h*0.85",
})

hl.window_rule({
  name = "deck-panel",
  match = { class = "deck-panel" },
  float = true, size = "980 660", center = true,
})

-- The startup terminal (terminal mode) floats and shows the clock and the sticker.
-- Option B: Claude Desktop floats centered so the wallpaper shows around it.
hl.window_rule({
  name = "claude-big",
  match = { class = "(?i)^claude" },
  float = true, size = "82% 84%", center = true,
})

hl.window_rule({
  name = "deck-status",
  match = { class = "deck-status" },
  float = true, size = "560 400", center = true,
})

hl.window_rule({
  name = "deck-float",
  match = { class = "deck-float" },
  float = true, size = "740 470", move = "monitor_w-772 170",
})

hl.window_rule({ name = "ws1", match = { class = "deck-ws1" }, workspace = "1" })
hl.window_rule({ name = "ws3", match = { class = "deck-ws3" }, workspace = "3" })

hl.layer_rule({
  name = "noctalia-no-anim",
  match = { namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$" },
  no_anim = true,
})
