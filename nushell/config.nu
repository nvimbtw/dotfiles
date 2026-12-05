if ((^tty | str trim) == "/dev/tty1") {
    exec uwsm start hyprland.desktop
}

$env.config.show_banner = false
$env.LANG = "en_US.UTF-8"
$env.LC_ALL = "en_US.UTF-8"

mkdir ($nu.data-dir | path join "vendor/autoload")
starship init nu | save -f ($nu.data-dir | path join "vendor/autoload/starship.nu")

$env.config.keybindings ++= [{
    name: history_hint_complete
    modifier: control
    keycode: char_y
    mode: [emacs vi_insert]
    event: {
        until: [
            { send: historyhintcomplete }
        ]
    }
}]
source ~/.zoxide.nu

alias music = ncmpcpp
