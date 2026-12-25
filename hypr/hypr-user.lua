hl.env("SSH_ASKPASS", "/home/fae/.local/bin/lucid-askpass")
hl.env("SSH_ASKPASS_REQUIRE", "prefer")
hl.env("XCURSOR_THEME", "lucid-cursors")
hl.env("QS_ICON_THEME", "AdwaitaLegacy")

hl.config({
    general = {
        gaps_out = 6,
    },
    input = {
        numlock_by_default = true,
    },
    cursor = {
        no_warps = true,
    },
    binds = {
        scroll_event_delay = 0,
    },
    render = {
        send_content_type = false,
        cm_auto_hdr = 0,
    },
})

-- Override Lucid's persistent workspaces 1-6 so empty workspaces collapse dynamically (GNOME-style)
for i = 1, 6 do
    hl.workspace_rule({ workspace = tostring(i), persistent = false })
end

-- Snappy workspace slide animations (320ms easeOutQuint curve)
hl.animation({ leaf = "workspaces",    enabled = true, speed = 3.2, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 3.2, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 3.2, bezier = "easeOutQuint", style = "slide" })

hl.on("hyprland.start", function()
    local flag = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/lucid-boot-lock"
    local f = io.open(flag, "w")
    if f then
        f:write("1\n")
        f:close()
    end
    -- Fail-safe fallback: if a Lucid update overwrote Lockscreen.qml and the flag
    -- is still present after 5s, lock via Quickshell IPC so autologin never fails open.
    hl.exec_cmd(string.format(
        "sh -c 'sleep 5; [ -f \"%s\" ] || exit 0; for _ in $(seq 1 80); do [ -f \"%s\" ] || exit 0; if qs ipc call lock lock >/dev/null 2>&1; then rm -f \"%s\"; exit 0; fi; sleep 0.1; done'",
        flag, flag, flag
    ))
end)

