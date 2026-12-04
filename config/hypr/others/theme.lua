hl.config({
    general = {
        border_size = 0,
        gaps_in = 4,
        gaps_out = 8,
    },
    decoration = {
        rounding = 4,
        blur = {
            enabled = false,
        },
    },
    misc = {
        disable_splash_rendering = true,
        animate_manual_resizes = false,
        animate_mouse_windowdragging = false,
        enable_swallow = true,
    },
    animations = {
        enabled = true,
    },
})

hl.curve("ease", { type = "bezier", points = { { 0.25, 1 }, { 0.5, 1 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 3, bezier = "ease" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "ease", style = "popin 90%" })
hl.animation({ leaf = "fade", enabled = true, speed = 2, bezier = "ease" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "ease" })
