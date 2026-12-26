-- MargayOS - Hyprland (primary session)
-- Hyprland 0.57+ reads Lua only: hyprland.conf is ignored.
-- Docs: https://wiki.hypr.land/configuring/
-- Shortcuts: Settings > Shortcuts, or SUPER+F1 for the list.

local home = os.getenv("HOME")

---- MONITORS ----
-- Settings > Screens sets up each screen (through kanshi) and wins over these lines.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
-- until then: a size that fits the screen, also when one is plugged in
local size = loadfile((os.getenv("XDG_RUNTIME_DIR") or "") .. "/margay-screens.lua")
if size then size() end
hl.on("monitor.added", function() hl.exec_cmd("/usr/local/lib/margay-screens plugged") end)
-- X11 programs (Steam, many games): sharp and in the screen's own resolution, unless that would make them tiny
local sharp
local function x11()
    local most = 1
    for _, m in ipairs(hl.get_monitors()) do most = math.max(most, m.scale) end
    if sharp ~= (most < 1.6) then sharp = most < 1.6; hl.config({ xwayland = { force_zero_scaling = sharp } }) end
end
x11()
hl.on("monitor.layout_changed", x11)

---- ENVIRONMENT ----
-- Bibata if installed, otherwise Adwaita.
local bibata = io.open("/usr/share/icons/Bibata-Modern-Classic/index.theme", "r")
if bibata then bibata:close() end
hl.env("XCURSOR_THEME", bibata and "Bibata-Modern-Classic" or "Adwaita")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")

---- AUTOSTART ----
hl.on("hyprland.start", function() hl.exec_cmd("margay-autostart hyprland") end)

---- LOOK AND FEEL ----
hl.config({
    general = {
        gaps_in     = 3,   -- 6 px between windows
        gaps_out    = 10,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgb(E5A63F)", "rgb(B4472A)" }, angle = 45 },
            inactive_border = "rgb(33281f)",
        },
        layout = "dwindle",
    },
    decoration = {
        rounding = 10,
        -- Off by default for old iGPUs; see "EYE CANDY" below.
        blur   = { enabled = false },
        shadow = { enabled = false },
    },
    animations = { enabled = true },
    dwindle    = { preserve_split = true },
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        force_default_wallpaper  = 0,
    },
    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },
    input = {
        -- Settings > Keyboard sets the layout and the key repeat, see below
        kb_layout    = os.getenv("XKB_DEFAULT_LAYOUT") or "us",
        kb_variant   = os.getenv("XKB_DEFAULT_VARIANT") or "",
        kb_options   = os.getenv("XKB_DEFAULT_OPTIONS") or "",
        follow_mouse = 1,
        touchpad     = { natural_scroll = true },
    },
})
-- The keyboard of Settings > Keyboard. To set your own, add hl.config({ input = { ... } }) after this line.
local keyboard = loadfile((os.getenv("XDG_RUNTIME_DIR") or "") .. "/margay-keyboard.lua")
if keyboard then keyboard() end

-- Short, simple animations. Set animations.enabled = false on very weak GPUs.
hl.curve("snappy", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.animation({ leaf = "global",     enabled = true,  speed = 3, bezier = "snappy" })
hl.animation({ leaf = "windows",    enabled = true,  speed = 3, bezier = "snappy", style = "popin 90%" })
hl.animation({ leaf = "workspaces", enabled = true,  speed = 2, bezier = "snappy", style = "fade" })
hl.animation({ leaf = "border",     enabled = false })

---- EYE CANDY (optional; needs a decent GPU) ----
-- Remove the "--[[" and "]]" lines to turn on blur and shadows.
--[[
hl.config({
    decoration = {
        blur   = { enabled = true, size = 6, passes = 2 },
        shadow = { enabled = true, range = 12, render_power = 3, color = "rgba(0E0D0Ccc)" },
        inactive_opacity = 0.95,
    },
})
]]

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

---- WINDOW RULES ----
hl.window_rule({
    name  = "margay-float-tools",
    match = { class = "^(org\\.pulseaudio\\.pavucontrol|pavucontrol|blueman-manager|nm-connection-editor|galculator|org\\.margaylinux\\.settings|calamares|io\\.calamares\\.calamares)$" },
    float = true,
})
-- terminals that Settings, updates and reminders open: in front, in the middle
hl.window_rule({
    name   = "margay-terminal",
    match  = { class = "^margay-terminal$" },
    float  = true,
    size   = "monitor_w*0.7 monitor_h*0.7",
    center = true,
})
hl.window_rule({
    name  = "suppress-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({ name = "no-lock-in-fullscreen", match = { class = ".*" }, idle_inhibit = "fullscreen" })

---- SHORTCUTS ----
-- Settings > Shortcuts writes them to this file. Add your own there, or below with hl.bind(...).
dofile(home .. "/.config/hypr/margay-keys.lua")

local mod = "SUPER"
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
