-- Escritorio del Chromebook. Super = tecla Buscar (la de la lupa).
local terminal = "kitty --single-instance"
local mod      = "SUPER"
local ipc      = "noctalia msg "

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

hl.on("hyprland.start", function()
  hl.exec_cmd("noctalia")
  -- La primera vez el tema aún no existe: se recarga cuando ya está creado.
  hl.exec_cmd("sh -c 'sleep 5; hyprctl reload'")
  hl.exec_cmd(terminal .. " sh -c 'sleep 1; fastfetch; exec bash'")
end)

hl.env("XCURSOR_SIZE", "24")

-- Colores del tema activo. El archivo lo crea Noctalia al arrancar.
local ok, theme = pcall(function() return require("noctalia") end)
if ok and type(theme) == "table" and theme.apply_theme then theme.apply_theme() end

hl.config({
  general = {
    gaps_in = 4, gaps_out = 10, border_size = 2,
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
hl.bind(mod .. " + E",      hl.dsp.exec_cmd("thunar"))
hl.bind(mod .. " + Space",  hl.dsp.exec_cmd(ipc .. "panel-toggle launcher"))
hl.bind(mod .. " + S",      hl.dsp.exec_cmd(ipc .. "panel-toggle control-center"))
hl.bind(mod .. " + comma",  hl.dsp.exec_cmd(ipc .. "settings-toggle"))
hl.bind(mod .. " + L",      hl.dsp.exec_cmd(ipc .. "session lock"))
hl.bind(mod .. " + P",      hl.dsp.exec_cmd(ipc .. "screenshot-region"))
hl.bind("ALT + Tab",        hl.dsp.exec_cmd(ipc .. "window-switcher hold"))

-- Tema siguiente: pastel, neon, retro
hl.bind(mod .. " + T", hl.dsp.exec_cmd("deck theme next"))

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

hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Teclas de volumen y brillo
local held = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd(ipc .. "volume-up"), held)
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd(ipc .. "volume-down"), held)
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd(ipc .. "volume-mute"), { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(ipc .. "brightness-up"), held)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(ipc .. "brightness-down"), held)

hl.window_rule({
  name = "noctalia-settings",
  match = { class = "dev.noctalia.Noctalia" },
  float = true, size = "monitor_w*0.75 monitor_h*0.85",
})

hl.layer_rule({
  name = "noctalia-no-anim",
  match = { namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$" },
  no_anim = true,
})
