## dotfiles
umbriel-based setup for my thinkpad t490. lightweight, fast and minimalistic dots for community  
using quickshell + automatic color sync with wallpaper via matugen

<p align="center">
  <img src="https://img.shields.io/badge/-arch%20linux-233d2e?style=flat-square&labelColor=15261c&logo=archlinux&logoColor=d8f3dc" height="26" alt="os">&nbsp;&nbsp;
  <img src="https://img.shields.io/badge/-umbriel-233d2e?style=flat-square&labelColor=15261c&logo=wayland&logoColor=d8f3dc" height="26" alt="wm">&nbsp;&nbsp;
  <img src="https://img.shields.io/github/stars/salfishlte/dotfiles?style=flat-square&label=&color=233d2e&labelColor=15261c&logo=github&logoColor=d8f3dc&v=2" height="26" alt="stars">&nbsp;&nbsp;
  <img src="https://img.shields.io/github/last-commit/salfishlte/dotfiles?style=flat-square&label=&color=233d2e&labelColor=15261c&logo=git&logoColor=d8f3dc&v=2" height="26" alt="last commit">&nbsp;&nbsp;
  <img src="https://img.shields.io/github/repo-size/salfishlte/dotfiles?style=flat-square&label=&color=233d2e&labelColor=15261c&logo=files&logoColor=d8f3dc" height="26" alt="repo size">
</p>

---

<details>
<summary>preview</summary>

<img width="1920" height="1080" alt="image" src="https://github.com/user-attachments/assets/c67dacf7-fd0d-48dc-8805-c42f8b8229bb" />

</details>

<details>
<summary>installation</summary>

1. clone repo

```bash
git clone https://github.com/salfishlte/dotfiles
cd dotfiles
```

2. install dependencies

```bash
sudo pacman -S --needed umbriel xdg-desktop-portal-umbriel quickshell awww matugen pipewire wireplumber grim slurp wl-clipboard brightnessctl polkit-gnome networkmanager ttf-jetbrains-mono-nerd papirus-icon-theme noto-fonts kitty fish nautilus
```

> btw `super + w` uses `google-chrome-stable` by default and can be changed in `.config/umbriel/others/input.toml`

3. copy configs and apply wallpaper theme

```bash
mkdir -p ~/.config ~/.cache ~/Pictures/wallpapers
cp -r config/* ~/.config/ && cp wallpaper/* ~/Pictures/wallpapers/
ln -sf ~/Pictures/wallpapers/1.jpg ~/.cache/current_wallpaper
matugen image ~/Pictures/wallpapers/1.jpg -c ~/.config/matugen/config.toml -t scheme-tonal-spot --source-color-index 0
```

4. start session from tty with `start-umbriel`

</details>

<details>
<summary>dependencies</summary>

| part | tool |
| :--- | :--- |
| wm | `umbriel` |
| portal | `xdg-desktop-portal-umbriel` |
| ui | `quickshell` |
| wallpaper | `awww` |
| theme | `matugen`, `papirus-icon-theme` |
| terminal | `kitty`, `fish` |
| files | `nautilus` |
| font | `ttf-jetbrains-mono-nerd`, `noto-fonts` |

</details>

<details>
<summary>keybinds</summary>

| bind | action |
| :--- | :--- |
| `super + t` | terminal |
| `super + w` | browser |
| `super + e` | files |
| `super + r` | launcher |
| `super + space` | wallpaper & theme picker |
| `super + s` | screenshot |
| `super + q` | close window |
| `super + v` | toggle floating |
| `super + 1..5` | switch workspace |
| `super + lmb / rmb` | move / resize window |
| `alt + shift` | switch layout |
