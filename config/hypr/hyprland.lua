local config_dir = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr/others/"

for _, mod in ipairs({ "monitors", "theme", "input", "autostart" }) do
    dofile(config_dir .. mod .. ".lua")
end
