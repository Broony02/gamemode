if not SERVER then return end

util.AddNetworkString("CW_ScoreboardPlayerInfo")
util.AddNetworkString("CW_ScoreboardHeader")

-- =====================================================
-- Resolve SAM playtime — tries every known API pattern
-- =====================================================
local function GetSAMPlaytime(ply)
    -- sam.player.get_playtime(ply) — newer SAM versions
    if sam and sam.player then
        if sam.player.get_playtime then
            local ok, pt = pcall(sam.player.get_playtime, ply)
            if ok and pt and pt > 0 then return pt end
        end
        if sam.player.get_time then
            local ok, pt = pcall(sam.player.get_time, ply)
            if ok and pt and pt > 0 then return pt end
        end
    end

    -- ply:sam_get_playtime() — player method variant
    if ply.sam_get_playtime then
        local ok, pt = pcall(ply.sam_get_playtime, ply)
        if ok and pt and pt > 0 then return pt end
    end

    -- ply.sam_playtime direct field
    if ply.sam_playtime and ply.sam_playtime > 0 then
        return ply.sam_playtime
    end

    -- sam.GetPlaytime / sam.get_playtime global
    if sam then
        if sam.GetPlaytime then
            local ok, pt = pcall(sam.GetPlaytime, ply)
            if ok and pt and pt > 0 then return pt end
        end
        if sam.get_playtime then
            local ok, pt = pcall(sam.get_playtime, ply)
            if ok and pt and pt > 0 then return pt end
        end
    end

    -- SAM stores playtime in its SQL — try direct query via player SteamID64
    if sam and sam.db and sam.db.get_player then
        local ok, data = pcall(sam.db.get_player, ply:SteamID64())
        if ok and data and data.playtime and data.playtime > 0 then
            return data.playtime
        end
    end

    return nil  -- signal that SAM didn't have it
end

-- =====================================================
-- Resolve usergroup
-- =====================================================
local function GetUsergroup(ply)
    if sam and sam.GetRank then
        local ok, rank = pcall(sam.GetRank, ply)
        if ok and rank and rank ~= "" then return rank end
    end
    if SAM and SAM.GetRank then
        local ok, rank = pcall(SAM.GetRank, ply)
        if ok and rank and rank ~= "" then return rank end
    end
    if ply.GetSAMRank then
        local ok, rank = pcall(ply.GetSAMRank, ply)
        if ok and rank and rank ~= "" then return rank end
    end
    if ply.GetUserGroup then
        local ok, rank = pcall(ply.GetUserGroup, ply)
        if ok and rank and rank ~= "" then return rank end
    end
    return "user"
end

-- =====================================================
-- Player info request
-- =====================================================
net.Receive("CW_ScoreboardPlayerInfo", function(len, client)
    local targetID = net.ReadString()

    local target = nil
    for _, ply in ipairs(player.GetAll()) do
        if ply:SteamID() == targetID then target = ply break end
    end
    if not IsValid(target) then return end

    -- Playtime: try SAM first, fall back to Helix
    local playtime = GetSAMPlaytime(target)
    if not playtime then
        playtime = 0
        local char = target:GetCharacter()
        if char then
            playtime = char:GetData("totalPlaytime", 0)
        end
        local joinTime = target:GetData("joinTime", nil)
        if joinTime then
            playtime = playtime + (os.time() - joinTime)
        end
    end

    -- Usergroup
    local usergroup = GetUsergroup(target)

    -- Level
    local level = 0
    local char = target:GetCharacter()
    if char then
        level = char:GetData("level", 0)
    end

    net.Start("CW_ScoreboardPlayerInfo")
        net.WriteString(targetID)
        net.WriteString(target:SteamID())
        net.WriteString(target:SteamID64())
        net.WriteUInt(math.max(0, playtime), 32)
        net.WriteUInt(level, 16)
        net.WriteString(usergroup)
    net.Send(client)
end)

-- =====================================================
-- Header info — send usergroup list for all players
-- so the client can count admins/GMs/etc.
-- =====================================================
net.Receive("CW_ScoreboardHeader", function(len, client)
    local groups = {}
    for _, ply in ipairs(player.GetAll()) do
        groups[ply:SteamID()] = GetUsergroup(ply)
    end
    net.Start("CW_ScoreboardHeader")
        net.WriteTable(groups)
    net.Send(client)
end)

-- =====================================================
-- Session tracking (Helix fallback)
-- =====================================================
hook.Add("PlayerInitialSpawn", "CW_TrackJoinTime", function(ply)
    ply:SetData("joinTime", os.time())
end)

hook.Add("PlayerDisconnected", "CW_SavePlaytime", function(ply)
    local char = ply:GetCharacter()
    local joinTime = ply:GetData("joinTime", nil)
    if char and joinTime then
        local session = os.time() - joinTime
        local total   = char:GetData("totalPlaytime", 0)
        char:SetData("totalPlaytime", total + session)
    end
end)