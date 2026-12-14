#!/usr/bin/env bash
# Marble desktop bootstrap. Save this file anywhere and run: bash install.sh
# Target: an installed Arch Linux x86_64 system, from the intended user's login.
set -euo pipefail

usage() {
    cat <<'HELP'
Usage: bash install.sh [--check] [--docker-access] [--keep-login]
  --check          Report package availability and exit without changing anything.
  --docker-access  Allow this account to use the rootful Docker daemon (root-equivalent).
  --keep-login     Keep the existing greeter and login shell.
Default: install the Marble greetd login screen for next boot and use Nushell.
Needs internet, a normal sudo-capable user and a working user systemd session.
HELP
}
check=false
docker_access=false
keep_login=false
for arg in "$@"; do
    case "$arg" in
        --check) check=true ;;
        --docker-access) docker_access=true ;;
        --keep-login) keep_login=true ;;
        -h|--help) usage; exit ;;
        *) usage >&2; exit 2 ;;
    esac
done
die() { echo "Install stopped: $*" >&2; exit 1; }
skip() { printf '%s already installed, skipping\n' "$1"; }
[[ -f /etc/arch-release && $(uname -m) == x86_64 ]] || die 'Requires Arch Linux on x86_64.'
[[ $EUID != 0 ]] || die 'Run as your own user. The installer calls sudo for system changes.'
cfg="$HOME/.config"
bin="$HOME/.local/bin"
export PATH="$bin:$HOME/.npm-global/bin:$PATH"
user=$(id -un)
packages=(
    base-devel git curl rsync unzip jq python sudo
    hyprland hypridle hyprlock hyprshot quickshell greetd uwsm xorg-xwayland awww
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk xdg-user-dirs desktop-file-utils
    qt6-svg qt6-multimedia grim slurp satty imv wl-clipboard cliphist libnotify
    polkit brightnessctl inotify-tools lm_sensors bluez bluez-utils networkmanager
    pipewire pipewire-alsa pipewire-pulse wireplumber rtkit sof-firmware alsa-utils
    ghostty nushell tmux neovim starship zoxide ripgrep fd fzf bat clang cmake
    github-cli openai-codex docker docker-compose nodejs npm pnpm bun rust tree-sitter-cli
    bitwarden-cli task bc rofi pacman-contrib btop fastfetch television lazygit
    chromium thunar thunar-archive-plugin tumbler gvfs ffmpegthumbnailer xarchiver
    mpd mpc ncmpcpp mpv gammastep ffmpeg zathura zathura-pdf-poppler
    adwaita-fonts otf-monaspace-nerd ttf-jetbrains-mono-nerd noto-fonts-emoji papirus-icon-theme
    dconf gnome-keyring openssh socat playerctl obs-studio obsidian libreoffice-still
    opencode typst tinymist odin qt6-declarative zls zig rust-analyzer gopls go pyright
    lua-language-server typescript typescript-language-server jdk-openjdk dotnet-sdk-8.0
    dotnet-sdk-10.0 python-virtualenv chafa imagemagick 7zip zip
)
aur=(vesktop t3code-nightly-bin spotify spicetify-cli herdr-bin roslyn-language-server)
present() {
    pacman -Q "$1" >/dev/null 2>&1 && return 0
    case "$1" in
        satty|opencode|bun|lazygit) command -v "$1" >/dev/null ;;
        herdr-bin) command -v herdr >/dev/null ;;
        openai-codex) command -v codex >/dev/null ;;
        otf-monaspace-nerd) [[ -r /usr/local/share/fonts/marble/monaspace/MonaspiceNeNerdFont-Regular.otf ]] ;;
        *) return 1 ;;
    esac
}
missing=()
aur_missing=()
for pkg in "${packages[@]}"; do
    if present "$pkg"; then skip "$pkg"; else missing+=("$pkg"); echo "Needed: $pkg"; fi
done
for pkg in "${aur[@]}"; do
    if present "$pkg"; then skip "$pkg"; else aur_missing+=("$pkg"); echo "Needed (AUR): $pkg"; fi
done
if "$check"; then exit 0; fi
[[ ${XDG_CONFIG_HOME:-$cfg} == "$cfg" && ${XDG_DATA_HOME:-$HOME/.local/share} == "$HOME/.local/share" ]] || die 'This configuration expects the default XDG config and data paths.'
systemctl --user show-environment >/dev/null || die 'Run from a login session with a systemd user bus.'
if ! "$keep_login" && [[ -L /etc/systemd/system/display-manager.service ]] &&
   [[ $(basename "$(readlink -f /etc/systemd/system/display-manager.service)") != greetd.service ]]; then
    die 'Another display manager is enabled. Use --keep-login to install alongside it.'
fi
if ! grep -qw avx2 /proc/cpuinfo && [[ ! -x $bin/voxtype ]]; then
    die 'The Parakeet dictation binary needs AVX2. Install a compatible ONNX build at ~/.local/bin/voxtype first.'
fi
sudo -v
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
backup="$HOME/.local/state/marble/install-backups/$(date +%Y%m%d-%H%M%S)-$$"
install -d -m 700 "$backup"
if (( ${#missing[@]} )); then sudo pacman -Syu --needed -- "${missing[@]}"; fi
if ! locale -a | grep -Fxi en_US.utf8 >/dev/null; then
    sudo sed -i --follow-symlinks 's/^#en_US.UTF-8 UTF-8$/en_US.UTF-8 UTF-8/' /etc/locale.gen
    sudo locale-gen
    locale -a | grep -Fxi en_US.utf8 >/dev/null || die 'Enable en_US.UTF-8 in /etc/locale.gen.'
fi
if (( ${#aur_missing[@]} )); then
    if ! command -v yay >/dev/null; then
        git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$work/yay"
        (cd "$work/yay" && makepkg -si --needed)
    fi
    yay -S --needed -- "${aur_missing[@]}"
fi
if command -v claude >/dev/null; then skip 'Claude Code'; else npm install --prefix "$HOME/.npm-global" -g @anthropic-ai/claude-code; fi

# Stage a clean revision, independent of where the downloaded script was saved.
repo="$work/dotfiles"
git clone --depth 1 --branch rice/marble-quickshell https://github.com/nvimbtw/dotfiles.git "$repo"
overlay="$work/home"
python "$repo/bootstrap/stage.py" "$repo" "$overlay" "$HOME" "$user"
mkdir -p "$bin" "$cfg/mpd/playlists" "$HOME"/{Pictures/Screenshots,Music,Downloads,Documents,Programming}
# Never delete untracked files. Back up every replaced file, including symlinks.
rsync -rlpc --itemize-changes --backup --backup-dir="$backup/home" "$overlay/" "$HOME/"

nvim_rev=$(git -C "$repo" rev-parse HEAD:nvim)
if [[ -e "$cfg/nvim" && ! -e "$cfg/nvim/.git" ]]; then
    mv -- "$cfg/nvim" "$backup/nvim"
fi
if [[ -e "$cfg/nvim/.git" ]]; then
    [[ $(git -C "$cfg/nvim" rev-parse HEAD) == "$nvim_rev" ]] ||
        die "Existing Neovim checkout at $cfg/nvim differs from the required $nvim_rev. Move it aside or select that revision and rerun."
    skip 'Neovim config'
else
    git clone https://github.com/nvimbtw/nvim.git "$work/nvim"
    git -C "$work/nvim" checkout --detach "$nvim_rev"
    mv "$work/nvim" "$cfg/nvim"
fi
clone_plugin() {
    local dest="$HOME/.tmux/plugins/${1##*/}"
    if [[ -d "$dest/.git" ]]; then skip "$1"; else git clone --depth 1 "https://github.com/$1.git" "$dest"; fi
}
mkdir -p "$HOME/.tmux/plugins"
for plugin in tmux-plugins/tpm sainnhe/tmux-fzf tmux-plugins/tmux-resurrect tmux-plugins/tmux-continuum; do clone_plugin "$plugin"; done
nvim --headless '+Lazy! install' +qa
if [[ ! -f "$HOME/.zoxide.nu" ]]; then zoxide init nushell > "$HOME/.zoxide.nu"; fi
trace="af_unix:dgram:/run/user/$(id -u)/marble-git.sock"
if [[ $(git config --global --get trace2.eventTarget || :) == "$trace" ]]; then skip 'Git island events'
else git config --global trace2.eventTarget "$trace"; fi

download() { curl --fail --location --retry 3 --silent --show-error --output "$2" "$1"; }
verified() { printf '%s  %s\n' "$2" "$1" | sha256sum --check --status || die "Checksum mismatch: $1"; }
if [[ -x "$bin/voxtype" ]]; then skip Voxtype; else
    download https://github.com/peteonrails/voxtype/releases/download/v1.2.2/voxtype-1.2.2-linux-x86_64-onnx-avx2 "$work/voxtype"
    verified "$work/voxtype" 31e7f584ff5e416654976f8e054b9227e3d774122e51bcf695f4db50c9be8212
    install -m755 "$work/voxtype" "$bin/voxtype"
fi
model=parakeet-tdt-0.6b-v3-int8
model_dir="$HOME/.local/share/voxtype/models/$model"
if [[ -s "$model_dir/encoder-model.int8.onnx" && -s "$model_dir/decoder_joint-model.int8.onnx" && -s "$model_dir/vocab.txt" && -s "$model_dir/config.json" ]]; then
    skip "$model"
else
    "$bin/voxtype" setup --download --model "$model"
fi

icons="$HOME/.local/share/icons/Marble"
if [[ -s "$icons/cursors/left_ptr" ]]; then skip 'Marble cursors'; else
    download https://github.com/phisch/phinger-cursors/releases/download/v2.2/phinger-cursors-variants.tar.bz2 "$work/cursors.tar.bz2"
    verified "$work/cursors.tar.bz2" 46d4cfc30a38c19cada3339027b5a78f7b0bf74f3220eba7001c4fdd9d5a6e56
    tar -xf "$work/cursors.tar.bz2" -C "$work"
    python "$cfg/theme/cursors/recolor.py" "$work/phinger-cursors-light" "$work/Marble"
    rsync -rlic --backup --backup-dir="$backup/cursor" "$work/Marble/" "$icons/"
fi
fonts=/usr/local/share/fonts/marble/fraunces
for style in Fraunces Fraunces-Italic; do
    name="$style[SOFT,WONK,opsz,wght].ttf"
    if [[ -s "$fonts/$name" ]]; then skip "$style"; continue; fi
    download "https://raw.githubusercontent.com/google/fonts/4662aa00aa3cbe69de11428b65ead922c2ab9683/ofl/fraunces/$style%5BSOFT%2CWONK%2Copsz%2Cwght%5D.ttf" "$work/font"
    case "$style" in
        Fraunces) verified "$work/font" 177ff6c0f14e5550a3c624247cd1189611d4eb65d000b14944c63d967958abbb ;;
        Fraunces-Italic) verified "$work/font" b24448c43702fac4ee856781d461a0dfba8d8e594b6e8e190234b75fed2c0e01 ;;
    esac
    sudo install -Dm644 "$work/font" "$fonts/$name"
done
if [[ ! -f "$fonts/OFL.txt" ]]; then
    download https://raw.githubusercontent.com/google/fonts/4662aa00aa3cbe69de11428b65ead922c2ab9683/ofl/fraunces/OFL.txt "$work/OFL.txt"
    sudo install -Dm644 "$work/OFL.txt" "$fonts/OFL.txt"
fi
fc-cache >/dev/null
"$cfg/theme/chromium/install"
"$cfg/theme/thunar/install"
systemctl --user daemon-reload
sudo systemctl enable --now NetworkManager bluetooth docker.socket
if "$docker_access" && ! id -nG "$user" | tr ' ' '\n' | grep -Fx docker >/dev/null; then sudo usermod -aG docker "$user"; fi

if ! "$keep_login"; then
    greeter="$work/greetd"
    mkdir -p "$greeter/marble/components" "$greeter/marble/assets"
    cp "$cfg/quickshell/greeter/"{config.toml,hyprland.lua} "$greeter/"
    cp "$cfg/quickshell/greeter/"{shell.qml,greeter.json} "$cfg/quickshell/Theme.qml" "$cfg/theme/out/dark/colors.json" "$greeter/marble/"
    cp "$cfg/quickshell/components/Flora.qml" "$greeter/marble/components/"
    cp -R "$cfg/quickshell/assets/flora" "$greeter/marble/assets/"
    sudo rsync -rlci --chmod=D755,F644 --backup --backup-dir="/var/backups/marble/${backup##*/}/greetd" "$greeter/" /etc/greetd/
    sudo mkdir -p /usr/local/share/icons/Marble
    sudo rsync -rlci --chmod=D755,F644 "$icons/" /usr/local/share/icons/Marble/
    sudo systemctl enable greetd
    if [[ $(getent passwd "$user" | cut -d: -f7) != /usr/bin/nu ]]; then sudo usermod -s /usr/bin/nu "$user"; fi
fi
if ! id -nG "$user" | tr ' ' '\n' | grep -Fx docker >/dev/null; then
    echo 'Docker insights need Docker socket access. Rerun with --docker-access to enable it for this account.'
fi
printf '\nMarble installed. Backups: %s\nLog in again to start the desktop. Sign in to T3 Code, your agents, GitHub CLI (gh auth login), and Bitwarden. Start tmux in Ghostty on workspace 1 for worktree review.\n' "$backup"
