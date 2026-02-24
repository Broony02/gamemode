-- =====================================================
-- CW SCOREBOARD CONFIG
-- =====================================================
-- After editing, reload the plugin or restart the server.

CW_SB_CONFIG = CW_SB_CONFIG or {}

-- -------------------------------------------------
-- USERGROUP DISPLAY
-- -------------------------------------------------
-- Each key is the internal SAM rank name (lowercase).
--
-- "display"          = what shows on the scoreboard.
-- "color"            = the colour it renders in { r, g, b }.
-- "showInScoreboard" = if true, this rank appears in the
--                      expanded player info. If false or
--                      missing, the Usergroup field is hidden
--                      for players with this rank.
-- "headerTag"        = if set, players with this rank are
--                      counted in the header bar with this
--                      label. e.g. "Admins" or "GMs".
--                      Leave nil to not count them separately.
-- -------------------------------------------------
CW_SB_CONFIG.Usergroups = {
    ["superadmin"] = {
        display          = "Director",
        color            = { 220, 50, 50 },
        showInScoreboard = true,
        headerTag        = "Admins",
    },
    ["admin"] = {
        display          = "Admin",
        color            = { 210, 170, 50 },
        showInScoreboard = true,
        headerTag        = "Admins",
    },
    ["moderator"] = {
        display          = "Moderator",
        color            = { 100, 200, 235 },
        showInScoreboard = true,
        headerTag        = "Admins",
    },
    ["mod"] = {
        display          = "Moderator",
        color            = { 100, 200, 235 },
        showInScoreboard = true,
        headerTag        = "Admins",
    },
    ["gamemaster"] = {
        display          = "Game Master",
        color            = { 180, 100, 220 },
        showInScoreboard = true,
        headerTag        = "GMs",
    },
    ["gm"] = {
        display          = "Game Master",
        color            = { 180, 100, 220 },
        showInScoreboard = true,
        headerTag        = "GMs",
    },
    ["operator"] = {
        display          = "Operator",
        color            = { 120, 210, 120 },
        showInScoreboard = true,
        headerTag        = nil,
    },
    ["vip"] = {
        display          = "VIP",
        color            = { 180, 100, 220 },
        showInScoreboard = false,
        headerTag        = nil,
    },
    ["user"] = {
        display          = "Player",
        color            = { 150, 150, 162 },
        showInScoreboard = false,
        headerTag        = nil,
    },
    ["none"] = {
        display          = "—",
        color            = { 150, 150, 162 },
        showInScoreboard = false,
        headerTag        = nil,
    },
}

-- -------------------------------------------------
-- GENERAL SETTINGS
-- -------------------------------------------------
-- Show the LEVEL field in the expanded player info?
CW_SB_CONFIG.ShowLevel = true

-- Show the PLAYTIME field in the expanded player info?
CW_SB_CONFIG.ShowPlaytime = true