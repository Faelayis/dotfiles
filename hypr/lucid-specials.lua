-- written by Lucid Settings > Workspaces, and rewritten on every change there
return {
    keep = true,
    hide_on_switch = false,
    dim = 0.2,
    blur = false,
    gaps = 0,
    workspaces = {
        special = { enabled = false, apps = {} },
        music = { enabled = false, apps = {
            { name = "Spotify", cmd = "exec 'spotify'", class = { "spotify" }, title = { "Spotify", "Spotify Free", "Spotify Premium" } },
        } },
        comms = { enabled = false, apps = {
            { name = "Discord", cmd = "exec '/usr/bin/discord' '--url' '--'", class = { "discord" } },
        } },
        todo = { enabled = false, apps = {} },
        sysmon = { enabled = false, apps = {} },
    },
}
