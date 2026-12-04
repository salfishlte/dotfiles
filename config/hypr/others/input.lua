hl.config({
    input = {
        kb_layout = "us,ru",
        kb_options = "grp:alt_shift_toggle",
        repeat_rate = 40,
        repeat_delay = 300,
        touchpad = {
            natural_scroll = true,
            tap_to_click = true,
            disable_while_typing = true,
        },
    },
})

hl.bind("SUPER + Q", hl.dsp.window.close())
hl.bind("SUPER + W", hl.dsp.exec_cmd("google-chrome-stable"))
hl.bind("SUPER + E", hl.dsp.exec_cmd("nautilus"))
hl.bind("SUPER + R", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
hl.bind("SUPER + T", hl.dsp.exec_cmd("kitty"))
hl.bind("SUPER + S", hl.dsp.exec_cmd("sh -c 'g=$(slurp) && grim -g \"$g\" - | wl-copy'"))

for i = 1, 5 do
    hl.bind("SUPER + " .. i, hl.dsp.focus({ workspace = i }))
end

hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })

local osd_binds = {
    { "XF86AudioRaiseVolume", "vol-up", { locked = true, repeating = true } },
    { "XF86AudioLowerVolume", "vol-down", { locked = true, repeating = true } },
    { "XF86AudioMute", "vol-mute", { locked = true } },
    { "XF86MonBrightnessUp", "bright-up", { locked = true, repeating = true } },
    { "XF86MonBrightnessDown", "bright-down", { locked = true, repeating = true } },
    { "XF86WLAN", "wifi-toggle", { locked = true } },
    { "XF86Bluetooth", "bt-sync", { locked = true } },
}

for _, b in ipairs(osd_binds) do
    hl.bind(b[1], hl.dsp.exec_cmd("qs ipc call osd act " .. b[2]), b[3])
end

hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
