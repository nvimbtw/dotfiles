zoxide init nushell | save -f ~/.zoxide.nu

$env.PATH = ($env.PATH | prepend "/home/x_x/.cargo/bin")
$env.PATH = ($env.Path | prepend "/home/x_x/.opencode/bin")
$env.PATH = ($env.PATH | prepend "/home/x_x/.local/bin")
$env.PATH = ($env.PATH | prepend "/home/x_x/.npm-global/bin")
$env.MPD_HOST = "/home/x_x/.config/mpd/socket"

$env.DISCORD_COLLAB_TOKEN = (
    do {
        cd /home/x_x/Programming/Personal/llm_discord_bot
        ^.venv/bin/python -c 'from scripts.test_mcp import read_token; print(read_token())'
    } | str trim
)
