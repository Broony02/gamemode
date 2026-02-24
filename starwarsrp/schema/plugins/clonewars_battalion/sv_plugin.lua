if not SERVER then return end

print("[CloneWars] sv_plugin.lua loaded!")

-- =====================================================
-- NET STRINGS
-- =====================================================
util.AddNetworkString("CW_RequestBattalionData")
util.AddNetworkString("CW_BattalionData")
util.AddNetworkString("CW_BattalionAction")
util.AddNetworkString("CW_BattalionActionResponse")
util.AddNetworkString("CW_ManageTag")
util.AddNetworkString("CW_AssignTag")
util.AddNetworkString("CW_RemoveTag")
util.AddNetworkString("CW_SetSubRegiment")
util.AddNetworkString("CW_SetRole")

-- =====================================================
-- HELPERS
-- =====================================================
local function CharGet(char, key, default)
    local v = char:GetVar(key, nil)
    if v ~= nil and v ~= "" then return v end
    return char:GetData(key, default)
end

local function GetRankIndex(rankName)
    if CW and CW.RankIndex and CW.RankIndex[rankName] then
        return CW.RankIndex[rankName]
    end
    return 0
end

local function GetBattalionTags(battalion)
    return ix.data.Get("cw_tags_" .. battalion, {})
end

local function SaveBattalionTags(battalion, tags)
    ix.data.Set("cw_tags_" .. battalion, tags)
end

local function SyncPlayer(target)
    if not IsValid(target) then return end
    local char = target:GetCharacter()
    if not char then return end
    CW.ApplyName(char, target)
    CW.ApplyBattalionData(char, target)
end

-- Resolve target from entity index (unique even for bots)
local function GetTargetByEntIndex(entIdx)
    local ent = Entity(entIdx)
    if IsValid(ent) and ent:IsPlayer() then return ent end
    return nil
end

local function SendError(client, msg)
    net.Start("CW_BattalionActionResponse")
        net.WriteString("error")
        net.WriteString(msg)
    net.Send(client)
end

local function SendSuccess(client, msg)
    net.Start("CW_BattalionActionResponse")
        net.WriteString("success")
        net.WriteString(msg)
    net.Send(client)
end

-- =====================================================
-- REQUEST: Send member list + tags to client
-- =====================================================
net.Receive("CW_RequestBattalionData", function(len, client)
    local char = client:GetCharacter()
    if not char then return end

    local battalion = CharGet(char, "battalion", "")
    if not battalion or battalion == "" then return end

    local myRank    = CharGet(char, "rank", "CR")
    local myRankIdx = GetRankIndex(myRank)

    local members = {}
    for _, ply in ipairs(player.GetAll()) do
        local pChar = ply:GetCharacter()
        if pChar then
            local pBat = CharGet(pChar, "battalion", "")
            if pBat == battalion then
                local pRank    = CharGet(pChar, "rank", "CR")
                local pRankIdx = GetRankIndex(pRank)
                local pTags    = CharGet(pChar, "cwTags", {})
                local pSub     = CharGet(pChar, "subRegiment", "")
                local pRole    = CharGet(pChar, "cwRole", "")
                table.insert(members, {
                    name        = ply:Name(),
                    steamID     = ply:SteamID(),
                    entIndex    = ply:EntIndex(),
                    rank        = pRank,
                    rankIdx     = pRankIdx,
                    tags        = pTags,
                    subRegiment = pSub,
                    role        = pRole,
                    online      = true
                })
            end
        end
    end

    table.sort(members, function(a, b) return a.rankIdx > b.rankIdx end)

    local tags = GetBattalionTags(battalion)

    net.Start("CW_BattalionData")
        net.WriteTable(members)
        net.WriteTable(tags)
        net.WriteUInt(myRankIdx, 8)
    net.Send(client)
end)

-- =====================================================
-- ACTION: promote / demote / kick
-- Uses entity index for reliable targeting
-- =====================================================
net.Receive("CW_BattalionAction", function(len, client)
    local char = client:GetCharacter()
    if not char then return end

    local action   = net.ReadString()
    local entIdx   = net.ReadUInt(16)

    local myRank    = CharGet(char, "rank", "CR")
    local myRankIdx = GetRankIndex(myRank)
    local battalion = CharGet(char, "battalion", "")

    local target = GetTargetByEntIndex(entIdx)
    if not target then
        SendError(client, "Player is not online.")
        return
    end

    local tChar = target:GetCharacter()
    if not tChar then return end

    local tRank    = CharGet(tChar, "rank", "CR")
    local tRankIdx = GetRankIndex(tRank)
    local tBat     = CharGet(tChar, "battalion", "")

    if tBat ~= battalion then
        SendError(client, "Target is not in your battalion.")
        return
    end

    local promoteRank = (CW and CW.CommandPermissions and CW.CommandPermissions.promote) or 13
    local kickRank    = (CW and CW.CommandPermissions and CW.CommandPermissions.kick)    or 16

    if action == "promote" then
        if myRankIdx < promoteRank then
            SendError(client, "You need 2LT+ to promote.")
            return
        end
        if tRankIdx >= myRankIdx - 1 then
            SendError(client, "Cannot promote to your own rank or above.")
            return
        end
        local newRankName = CW.Ranks[tRankIdx + 1]
        if newRankName then
            tChar.vars.rank = newRankName
            tChar:SetData("rank", newRankName)
            SyncPlayer(target)
            SendSuccess(client, target:Name() .. " promoted to " .. newRankName .. ".")
        end

    elseif action == "demote" then
        if myRankIdx < promoteRank then
            SendError(client, "You need 2LT+ to demote.")
            return
        end
        if tRankIdx <= 1 then
            SendError(client, "Cannot demote below minimum rank.")
            return
        end
        local newRankName = CW.Ranks[tRankIdx - 1]
        if newRankName then
            tChar.vars.rank = newRankName
            tChar:SetData("rank", newRankName)
            SyncPlayer(target)
            SendSuccess(client, target:Name() .. " demoted to " .. newRankName .. ".")
        end

    elseif action == "kick" then
        if myRankIdx < kickRank then
            SendError(client, "You need MAJ+ to kick.")
            return
        end
        tChar.vars.battalion = "CT"
        tChar.vars.rank      = "PVT"
        tChar:SetData("battalion", "CT")
        tChar:SetData("rank",      "PVT")
        tChar:SetData("subRegiment", "")
        tChar:SetData("cwRole", "")
        SyncPlayer(target)
        SendSuccess(client, target:Name() .. " removed from the battalion.")
    end
end)

-- =====================================================
-- MANAGE TAGS: create / delete
-- =====================================================
net.Receive("CW_ManageTag", function(len, client)
    local char = client:GetCharacter()
    if not char then return end

    local myRank        = CharGet(char, "rank", "CR")
    local myRankIdx     = GetRankIndex(myRank)
    local battalion     = CharGet(char, "battalion", "")
    local tagCreateRank = CW.TagCreateRank or 19

    if myRankIdx < tagCreateRank then
        SendError(client, "Only CCMD+ can manage tags.")
        return
    end

    local action = net.ReadString()

    if action == "create" then
        local name = net.ReadString()
        local r    = net.ReadUInt(8)
        local g    = net.ReadUInt(8)
        local b    = net.ReadUInt(8)
        local tags = GetBattalionTags(battalion)
        for _, t in ipairs(tags) do
            if t.name == name then
                SendError(client, "Tag '" .. name .. "' already exists.")
                return
            end
        end
        table.insert(tags, { name = name, color = { r = r, g = g, b = b } })
        SaveBattalionTags(battalion, tags)
        SendSuccess(client, "Tag '" .. name .. "' created.")

    elseif action == "delete" then
        local name = net.ReadString()
        local tags = GetBattalionTags(battalion)
        for i, t in ipairs(tags) do
            if t.name == name then table.remove(tags, i) break end
        end
        SaveBattalionTags(battalion, tags)
        SendSuccess(client, "Tag '" .. name .. "' deleted.")
    end
end)

-- =====================================================
-- ASSIGN TAG (entity index based)
-- =====================================================
net.Receive("CW_AssignTag", function(len, client)
    local char = client:GetCharacter()
    if not char then return end

    local myRank    = CharGet(char, "rank", "CR")
    local myRankIdx = GetRankIndex(myRank)
    local tagPerm   = CW.TagPermissionRank or 8

    if myRankIdx < tagPerm then
        SendError(client, "You need SGT+ to assign tags.")
        return
    end

    local entIdx  = net.ReadUInt(16)
    local tagName = net.ReadString()

    local target = GetTargetByEntIndex(entIdx)
    if not target then
        SendError(client, "Player must be online.")
        return
    end

    local tChar = target:GetCharacter()
    if not tChar then return end

    local currentTags = CharGet(tChar, "cwTags", {})
    for _, t in ipairs(currentTags) do
        if t.name == tagName then
            SendError(client, target:Name() .. " already has '" .. tagName .. "'.")
            return
        end
    end

    local battalion = CharGet(char, "battalion", "")
    local batTags   = GetBattalionTags(battalion)
    local tagData   = { name = tagName }
    for _, t in ipairs(batTags) do
        if t.name == tagName then tagData = t break end
    end

    table.insert(currentTags, tagData)
    tChar:SetData("cwTags", currentTags)
    SendSuccess(client, "Tag '" .. tagName .. "' assigned to " .. target:Name() .. ".")
end)

-- =====================================================
-- REMOVE TAG (entity index based)
-- =====================================================
net.Receive("CW_RemoveTag", function(len, client)
    local char = client:GetCharacter()
    if not char then return end

    local myRank    = CharGet(char, "rank", "CR")
    local myRankIdx = GetRankIndex(myRank)
    local tagPerm   = CW.TagPermissionRank or 8

    if myRankIdx < tagPerm then
        SendError(client, "You need SGT+ to remove tags.")
        return
    end

    local entIdx  = net.ReadUInt(16)
    local tagName = net.ReadString()

    local target = GetTargetByEntIndex(entIdx)
    if not target then
        SendError(client, "Player must be online.")
        return
    end

    local tChar = target:GetCharacter()
    if not tChar then return end

    local currentTags = CharGet(tChar, "cwTags", {})
    local removed = false
    for i, t in ipairs(currentTags) do
        if t.name == tagName then
            table.remove(currentTags, i)
            removed = true
            break
        end
    end

    if removed then
        tChar:SetData("cwTags", currentTags)
        SendSuccess(client, "Tag '" .. tagName .. "' removed from " .. target:Name() .. ".")
    else
        SendError(client, target:Name() .. " doesn't have '" .. tagName .. "'.")
    end
end)

-- =====================================================
-- SET SUB-REGIMENT (entity index based)
-- =====================================================
net.Receive("CW_SetSubRegiment", function(len, client)
    local char = client:GetCharacter()
    if not char then return end

    local myRank    = CharGet(char, "rank", "CR")
    local myRankIdx = GetRankIndex(myRank)
    local minRank   = CW.SubRegimentRank or 13

    if myRankIdx < minRank then
        SendError(client, "You need 2LT+ to assign sub-regiments.")
        return
    end

    local entIdx      = net.ReadUInt(16)
    local subRegiment = net.ReadString()

    local target = GetTargetByEntIndex(entIdx)
    if not target then
        SendError(client, "Player must be online.")
        return
    end

    local tChar = target:GetCharacter()
    if not tChar then return end

    local battalion = CharGet(char, "battalion", "")
    local tBat      = CharGet(tChar, "battalion", "")

    if tBat ~= battalion then
        SendError(client, "Target is not in your battalion.")
        return
    end

    if subRegiment ~= "" then
        local bat = CW.Battalions[battalion]
        if not bat or not bat.subRegiments or not bat.subRegiments[subRegiment] then
            SendError(client, "Invalid sub-regiment: " .. subRegiment)
            return
        end
    end

    tChar:SetData("subRegiment", subRegiment)
    tChar:SetVar("subRegiment", subRegiment, true)
    SyncPlayer(target)

    local msg = subRegiment ~= "" and
        (target:Name() .. " assigned to " .. subRegiment .. ".") or
        (target:Name() .. " removed from sub-regiment.")
    SendSuccess(client, msg)
end)

-- =====================================================
-- SET ROLE (entity index based)
-- =====================================================
net.Receive("CW_SetRole", function(len, client)
    local char = client:GetCharacter()
    if not char then return end

    local myRank    = CharGet(char, "rank", "CR")
    local myRankIdx = GetRankIndex(myRank)
    local minRank   = CW.RoleRank or 8

    if myRankIdx < minRank then
        SendError(client, "You need SGT+ to assign roles.")
        return
    end

    local entIdx   = net.ReadUInt(16)
    local roleName = net.ReadString()

    local target = GetTargetByEntIndex(entIdx)
    if not target then
        SendError(client, "Player must be online.")
        return
    end

    local tChar = target:GetCharacter()
    if not tChar then return end

    local battalion = CharGet(char, "battalion", "")
    local tBat      = CharGet(tChar, "battalion", "")

    if tBat ~= battalion then
        SendError(client, "Target is not in your battalion.")
        return
    end

    if roleName ~= "" then
        if not CW.Roles or not CW.Roles[roleName] then
            SendError(client, "Invalid role: " .. roleName)
            return
        end
    end

    tChar:SetData("cwRole", roleName)
    tChar:SetVar("cwRole", roleName, true)
    SyncPlayer(target)

    local msg = roleName ~= "" and
        (target:Name() .. " assigned role: " .. roleName .. ".") or
        (target:Name() .. " role cleared.")
    SendSuccess(client, msg)
end)