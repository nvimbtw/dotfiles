zoxide init nushell | save -f ~/.zoxide.nu
$env.PATH = ($env.PATH | prepend [
    ($env.HOME | path join ".npm-global/bin")
    ($env.HOME | path join ".local/bin")
    ($env.HOME | path join ".opencode/bin")
    ($env.HOME | path join ".cargo/bin")
])
$env.MPD_HOST = ($env.HOME | path join ".config/mpd/socket")
