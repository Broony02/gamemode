PLUGIN.name        = "Clone Wars Scoreboard"
PLUGIN.author      = "You"
PLUGIN.description = "Custom scoreboard replacing the Helix default."

-- Shared config (both server and client need it)
AddCSLuaFile(PLUGIN.folder .. "/sh_config.lua")
include(PLUGIN.folder .. "/sh_config.lua")

if SERVER then
    AddCSLuaFile(PLUGIN.folder .. "/cl_scoreboard.lua")
    include(PLUGIN.folder .. "/sv_scoreboard.lua")
end

if CLIENT then
    include(PLUGIN.folder .. "/cl_scoreboard.lua")
end