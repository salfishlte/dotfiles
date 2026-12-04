#!/usr/bin/env python3
import argparse
import colorsys
import json
import os
import re
import shutil
import subprocess
import time
from PIL import Image

PAPIRUS_SIZES = ("22x22", "24x24", "32x32", "48x48", "64x64")


def resolve_wallpaper(arg: str | None, home: str) -> str:
    if arg:
        path = os.path.abspath(os.path.expanduser(arg))
        if os.path.isfile(path):
            return path
        raise FileNotFoundError(f"wallpaper not found: {arg}")

    cache_link = os.path.join(home, ".cache", "current_wallpaper")
    if os.path.exists(cache_link):
        real = os.path.realpath(cache_link)
        if os.path.isfile(real):
            return real

    res = subprocess.run(["awww", "query"], capture_output=True, text=True)
    m = re.search(r"image:\s*(.+)", res.stdout)
    if m:
        path = m.group(1).strip()
        if os.path.isfile(path):
            return path

    raise FileNotFoundError("no active wallpaper found")


def is_monochrome(path: str) -> bool:
    with Image.open(path) as im:
        rgb = im.convert("RGB")
        rgb.thumbnail((128, 128))
        getter = getattr(rgb, "get_flattened_data", rgb.getdata)
        pixels = list(getter())

    lit = 0
    sat_sum = 0.0
    colored = 0
    for r, g, b in pixels:
        hi = max(r, g, b)
        if hi <= 15:
            continue
        lit += 1
        lo = min(r, g, b)
        sat = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)[1]
        sat_sum += sat
        if hi - lo > 22 and sat > 0.14:
            colored += 1

    if lit == 0:
        return True
    return (sat_sum / lit) < 0.085 and (colored / lit) < 0.10


def darken(hex_color: str, factor: float) -> str:
    h = hex_color.lstrip("#")
    r, g, b = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    return f"#{round(r * factor):02x}{round(g * factor):02x}{round(b * factor):02x}"


def folder_palette(home: str, mono: bool) -> tuple[str, str, str]:
    if mono:
        return "#8e8e8e", "#727272", "#3a3a3a"
    colors_path = os.path.join(home, ".config", "quickshell", "colors.json")
    with open(colors_path) as f:
        p = json.load(f)
    front = p["accent"].lower()
    return front, darken(front, 0.78), p["ink"].lower()


def sync_papirus(home: str, mono: bool) -> None:
    src_base = "/usr/share/icons/Papirus"
    if not os.path.isdir(src_base):
        return

    front, back, glyph = folder_palette(home, mono)
    theme_dir = os.path.join(home, ".local", "share", "icons", "Papirus-Matugen")
    palette_file = os.path.join(theme_dir, ".palette")
    palette_key = f"{front},{back},{glyph}"
    if os.path.isfile(palette_file) and os.path.isfile(os.path.join(theme_dir, "index.theme")):
        with open(palette_file) as f:
            if f.read().strip() == palette_key:
                return
    os.makedirs(theme_dir, exist_ok=True)

    dirs = ",".join(f"{sz}/places" for sz in PAPIRUS_SIZES)
    sections = "\n\n".join(
        f"[{sz}/places]\nContext=Places\nSize={sz.split('x')[0]}\nType=Fixed" for sz in PAPIRUS_SIZES
    )
    index_text = (
        "[Icon Theme]\n"
        "Name=Papirus-Matugen\n"
        "Comment=Matugen folders over Papirus-Dark\n"
        "Inherits=Papirus-Dark,Papirus,hicolor\n"
        f"Directories={dirs}\n\n"
        f"{sections}\n"
    )
    with open(os.path.join(theme_dir, "index.theme"), "w") as f:
        f.write(index_text)

    for sz in PAPIRUS_SIZES:
        src_dir = os.path.join(src_base, sz, "places")
        dst_dir = os.path.join(theme_dir, sz, "places")
        if not os.path.isdir(src_dir):
            continue
        os.makedirs(dst_dir, exist_ok=True)
        for entry in os.scandir(src_dir):
            if "-blue" not in entry.name or "bluegrey" in entry.name or not entry.name.endswith(".svg"):
                continue
            dst_path = os.path.join(dst_dir, entry.name.replace("-blue", ""))
            if entry.is_symlink():
                target = os.readlink(entry.path).replace("-blue", "")
                if os.path.lexists(dst_path):
                    os.unlink(dst_path)
                os.symlink(target, dst_path)
            else:
                with open(entry.path) as f:
                    svg = f.read()
                svg = svg.replace("#5294e2", front).replace("#4877b1", back).replace("#1d344f", glyph)
                with open(dst_path, "w") as f:
                    f.write(svg)

    with open(palette_file, "w") as f:
        f.write(palette_key)

    if shutil.which("gtk-update-icon-cache"):
        subprocess.run(["gtk-update-icon-cache", "-f", "-q", theme_dir], stderr=subprocess.DEVNULL)
    if shutil.which("gsettings"):
        subprocess.run(
            ["gsettings", "set", "org.gnome.desktop.interface", "icon-theme", "Papirus-Dark"],
            stderr=subprocess.DEVNULL,
        )
        subprocess.run(
            ["gsettings", "set", "org.gnome.desktop.interface", "icon-theme", "Papirus-Matugen"],
            stderr=subprocess.DEVNULL,
        )


def reload_gtk4() -> None:
    if not shutil.which("gsettings"):
        return
    subprocess.run(
        ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-light"],
        stderr=subprocess.DEVNULL,
    )
    time.sleep(0.08)
    subprocess.run(
        ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-dark"],
        stderr=subprocess.DEVNULL,
    )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("wallpaper", nargs="?")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    home = os.path.expanduser("~")
    wallpaper = resolve_wallpaper(args.wallpaper, home)
    mono = is_monochrome(wallpaper)
    scheme = "scheme-monochrome" if mono else "scheme-tonal-spot"

    if args.dry_run:
        print(json.dumps({"wallpaper": wallpaper, "scheme": scheme}))
        return

    config_path = os.path.join(home, ".config", "matugen", "config.toml")
    subprocess.run(
        ["matugen", "image", wallpaper, "-c", config_path, "-t", scheme, "--source-color-index", "0"],
        check=True,
    )
    sync_papirus(home, mono)
    reload_gtk4()


if __name__ == "__main__":
    main()
