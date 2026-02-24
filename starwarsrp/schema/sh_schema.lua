Schema.name        = "Clone Wars RP"
Schema.author      = "You"
Schema.description = "Modular Clone Battalion System"

-- CRITICAL: Config loads first
ix.util.Include("sh_config.lua")

ix.util.Include("cl_schema.lua")
ix.util.Include("sv_schema.lua")

ix.util.Include("cl_hooks.lua")
ix.util.Include("sh_hooks.lua")
ix.util.Include("sv_hooks.lua")

ix.util.Include("sv_commands.lua")

ix.util.Include("meta/sh_character.lua")
ix.util.Include("meta/sh_player.lua")


ix.config.Set("weaponAlwaysRaised", true)
function Schema:ShouldHideBars()
    return true
end
function Schema:CanDrawAmmoHUD()
    return false
end