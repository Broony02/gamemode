PLUGIN.name        = "Clone Wars Battalion Menu"
PLUGIN.author      = "You"
PLUGIN.description = "Battalion tab menu with tags system."

if SERVER then
    AddCSLuaFile(PLUGIN.folder .. "/cl_plugin.lua")
    include(PLUGIN.folder .. "/sv_plugin.lua")
    include(PLUGIN.folder .. "/sv_testplayers.lua")
end

if CLIENT then
    include(PLUGIN.folder .. "/cl_plugin.lua")
end
