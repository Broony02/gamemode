if not SERVER then return end

print("[CW] sv_commands.lua loaded!")

-- =====================================================
-- HELPERS
-- =====================================================

local function CanUseCommand(rank, cmd)
    local idx  = CW.GetRankIndex(rank)
    local req  = CW.CommandPermissions[cmd] or 99
    return idx >= req
end

local function HasHigherRank(rankA, rankB)
    return CW.GetRankIndex(rankA) > CW.GetRankIndex(rankB)
end

local function IsValidRank(rank)
    return CW.RankIndex[rank] ~= nil
end

local function IsValidBattalion(key)
    return CW.Battalions[key] ~= nil
end

local function SaveChar(char)
    char:SetData("battalion",    char.vars.battalion    or "")
    char:SetData("rank",         char.vars.rank         or "CR")
    char:SetData("subRegiment",  char.vars.subRegiment  or "")
    char:SetData("cwRole",       char.vars.cwRole       or "")
end

local function SyncPlayer(target)
    if not IsValid(target) then return end
    local char = target:GetCharacter()
    if not char then return end
    CW.ApplyName(char, target)
    CW.ApplyBattalionData(char, target)
end

-- =====================================================
-- COMMANDS
-- =====================================================
hook.Add("PlayerSay", "CW_Commands", function(client, text)
    local rawArgs = string.Split(text, " ")
    local cmd     = rawArgs[1] and rawArgs[1]:lower() or ""

    local clientChar = client:GetCharacter()
    if not clientChar then return end

    -- =====================================================
    -- ADMIN COMMANDS
    -- =====================================================

    -- /setbattalion <player> <battalion> <rank>
    if cmd == "/setbattalion" and client:IsSuperAdmin() then
        if #rawArgs < 4 then
            client:Notify("Usage: /setbattalion <player> <battalion> <rank>")
            return ""
        end

        local rank       = rawArgs[#rawArgs]:upper()
        local battalion  = rawArgs[#rawArgs - 1]
        local targetName = table.concat(rawArgs, " ", 2, #rawArgs - 2)
        local target     = ix.util.FindPlayer(targetName)

        if not IsValid(target) then
            client:Notify("Player not found: " .. targetName)
            return ""
        end

        if not IsValidBattalion(battalion) then
            client:Notify("Invalid battalion: " .. battalion)
            client:Notify("Valid: " .. table.concat(table.GetKeys(CW.Battalions), ", "))
            return ""
        end

        if not IsValidRank(rank) then
            client:Notify("Invalid rank: " .. rank)
            return ""
        end

        local char = target:GetCharacter()
        char.vars.battalion    = battalion
        char.vars.rank         = rank
        char.vars.subRegiment  = ""
        char.vars.cwRole       = ""
        SaveChar(char)
        SyncPlayer(target)

        client:Notify(target:Nick() .. " → " .. battalion .. " " .. rank)
        target:Notify("Assigned to " .. battalion .. " as " .. rank .. " by " .. client:Nick())
        return ""
    end

    -- /setrank <player> <rank>
    if cmd == "/setrank" and client:IsSuperAdmin() then
        if #rawArgs < 3 then
            client:Notify("Usage: /setrank <player> <rank>")
            return ""
        end

        local rank       = rawArgs[#rawArgs]:upper()
        local targetName = table.concat(rawArgs, " ", 2, #rawArgs - 1)
        local target     = ix.util.FindPlayer(targetName)

        if not IsValid(target) then
            client:Notify("Player not found: " .. targetName)
            return ""
        end

        if not IsValidRank(rank) then
            client:Notify("Invalid rank: " .. rank)
            return ""
        end

        local char = target:GetCharacter()
        char.vars.rank = rank
        SaveChar(char)
        SyncPlayer(target)

        client:Notify("Set " .. target:Nick() .. " → " .. rank)
        target:Notify("Your rank is now " .. rank)
        return ""
    end

    -- /setnco <player>
    if cmd == "/setnco" and client:IsSuperAdmin() then
        local targetName = table.concat(rawArgs, " ", 2)
        local target     = ix.util.FindPlayer(targetName)
        if not IsValid(target) then client:Notify("Player not found.") return "" end
        target:GetCharacter().vars.ncoCert = true
        client:Notify("Granted NCO cert to " .. target:Nick())
        target:Notify("NCO Certification granted by " .. client:Nick())
        return ""
    end

    -- /removenco <player>
    if cmd == "/removenco" and client:IsSuperAdmin() then
        local targetName = table.concat(rawArgs, " ", 2)
        local target     = ix.util.FindPlayer(targetName)
        if not IsValid(target) then client:Notify("Player not found.") return "" end
        target:GetCharacter().vars.ncoCert = false
        client:Notify("Removed NCO cert from " .. target:Nick())
        target:Notify("NCO Certification removed by " .. client:Nick())
        return ""
    end

    -- /factiondebug
    if cmd == "/factiondebug" and client:IsSuperAdmin() then
        client:Notify("Team: " .. tostring(client:Team()) .. " (" .. team.GetName(client:Team()) .. ")")
        if ix and ix.faction and ix.faction.indices then
            for k, v in pairs(ix.faction.indices) do
                if type(v) == "table" then
                    client:Notify("[" .. tostring(k) .. "] " .. tostring(v.name))
                end
            end
        end
        return ""
    end

    -- /modeldebug
    if cmd == "/modeldebug" and client:IsSuperAdmin() then
        local char = client:GetCharacter()
        client:Notify("Battalion: " .. tostring(char.vars.battalion))
        client:Notify("Rank: "      .. tostring(char.vars.rank))
        client:Notify("Model: "     .. tostring(client:GetModel()))
        local model = CW.GetBattalionModel(char.vars.battalion, char.vars.rank)
        client:Notify("Expected: "  .. tostring(model))
        return ""
    end

    -- =====================================================
    -- TRAINING
    -- =====================================================

    -- /trained <player>
    if cmd == "/trained" then
        local ncoCertRequired = CW.TrainingConfig and CW.TrainingConfig.ncoCertRequired

        if not client:IsSuperAdmin() then
            if ncoCertRequired and not clientChar.vars.ncoCert then
                client:Notify("Requires NCO Certification.")
                return ""
            end
        end

        local targetName = table.concat(rawArgs, " ", 2)
        local target     = ix.util.FindPlayer(targetName)

        if not IsValid(target) then
            client:Notify("Player not found: " .. targetName)
            return ""
        end

        local targetChar = target:GetCharacter()

        if targetChar.vars.battalion and targetChar.vars.battalion ~= "" then
            client:Notify(target:Nick() .. " is already trained.")
            return ""
        end

        targetChar.vars.battalion   = "CT"
        targetChar.vars.rank        = "PVT"
        targetChar.vars.subRegiment = ""
        targetChar.vars.cwRole      = ""
        SaveChar(targetChar)
        SyncPlayer(target)

        if CW.TrainingConfig and CW.TrainingConfig.ctBunksPos then
            target:SetPos(CW.TrainingConfig.ctBunksPos)
        end

        client:Notify("Trained " .. target:Nick() .. " → CT PVT")
        target:Notify("Training complete! Welcome to the Clone Trooper Corps.")
        return ""
    end

    -- Only battalion members can use commands below
    if not clientChar.vars.battalion or clientChar.vars.battalion == "" then return end

    -- =====================================================
    -- BATTALION COMMANDS
    -- =====================================================

    -- /invitebattalion <player>
    if cmd == "/invitebattalion" then
        if not CanUseCommand(clientChar.vars.rank, "invite") then
            client:Notify("Requires SGT+ to invite.")
            return ""
        end

        local targetName = table.concat(rawArgs, " ", 2)
        local target     = ix.util.FindPlayer(targetName)

        if not IsValid(target) then
            client:Notify("Player not found: " .. targetName)
            return ""
        end

        local targetChar = target:GetCharacter()

        if not targetChar.vars.battalion or targetChar.vars.battalion == "" then
            client:Notify(target:Nick() .. " must be trained first.")
            return ""
        end

        if targetChar.vars.battalion ~= "CT" then
            client:Notify(target:Nick() .. " is already in " .. targetChar.vars.battalion .. ".")
            return ""
        end

        targetChar.vars.battalion   = clientChar.vars.battalion
        targetChar.vars.rank        = "PVT"
        targetChar.vars.subRegiment = ""
        targetChar.vars.cwRole      = ""
        SaveChar(targetChar)
        SyncPlayer(target)

        client:Notify("Invited " .. target:Nick() .. " to " .. clientChar.vars.battalion)
        target:Notify("Invited to " .. clientChar.vars.battalion .. " by " .. client:Nick())
        return ""
    end

    -- /promote <player>
    if cmd == "/promote" then
        if not CanUseCommand(clientChar.vars.rank, "promote") then
            client:Notify("Requires 2LT+ to promote.")
            return ""
        end

        local targetName = table.concat(rawArgs, " ", 2)
        local target     = ix.util.FindPlayer(targetName)

        if not IsValid(target) then
            client:Notify("Player not found: " .. targetName)
            return ""
        end

        local targetChar = target:GetCharacter()

        if targetChar.vars.battalion ~= clientChar.vars.battalion then
            client:Notify(target:Nick() .. " is not in your battalion.")
            return ""
        end

        if not HasHigherRank(clientChar.vars.rank, targetChar.vars.rank) then
            client:Notify("Cannot promote equal or higher rank.")
            return ""
        end

        local idx = CW.GetRankIndex(targetChar.vars.rank)
        local new = CW.Ranks[idx + 1]

        if not new then
            client:Notify(target:Nick() .. " is already max rank.")
            return ""
        end

        targetChar.vars.rank = new
        SaveChar(targetChar)
        SyncPlayer(target)

        client:Notify("Promoted " .. target:Nick() .. " → " .. new)
        target:Notify("Promoted to " .. new .. " by " .. client:Nick())
        return ""
    end

    -- /demote <player>
    if cmd == "/demote" then
        if not CanUseCommand(clientChar.vars.rank, "demote") then
            client:Notify("Requires 2LT+ to demote.")
            return ""
        end

        local targetName = table.concat(rawArgs, " ", 2)
        local target     = ix.util.FindPlayer(targetName)

        if not IsValid(target) then
            client:Notify("Player not found: " .. targetName)
            return ""
        end

        local targetChar = target:GetCharacter()

        if targetChar.vars.battalion ~= clientChar.vars.battalion then
            client:Notify(target:Nick() .. " is not in your battalion.")
            return ""
        end

        if not HasHigherRank(clientChar.vars.rank, targetChar.vars.rank) then
            client:Notify("Cannot demote equal or higher rank.")
            return ""
        end

        local idx = CW.GetRankIndex(targetChar.vars.rank)
        local new = CW.Ranks[idx - 1]

        if not new then
            client:Notify(target:Nick() .. " is already minimum rank.")
            return ""
        end

        targetChar.vars.rank = new
        SaveChar(targetChar)
        SyncPlayer(target)

        client:Notify("Demoted " .. target:Nick() .. " → " .. new)
        target:Notify("Demoted to " .. new .. " by " .. client:Nick())
        return ""
    end

    -- /kickbattalion <player>
    if cmd == "/kickbattalion" then
        if not CanUseCommand(clientChar.vars.rank, "kick") then
            client:Notify("Requires MAJ+ to kick.")
            return ""
        end

        local targetName = table.concat(rawArgs, " ", 2)
        local target     = ix.util.FindPlayer(targetName)

        if not IsValid(target) then
            client:Notify("Player not found: " .. targetName)
            return ""
        end

        local targetChar = target:GetCharacter()

        if targetChar.vars.battalion ~= clientChar.vars.battalion then
            client:Notify(target:Nick() .. " is not in your battalion.")
            return ""
        end

        if not HasHigherRank(clientChar.vars.rank, targetChar.vars.rank) then
            client:Notify("Cannot kick equal or higher rank.")
            return ""
        end

        local old = clientChar.vars.battalion
        targetChar.vars.battalion   = "CT"
        targetChar.vars.rank        = "PVT"
        targetChar.vars.subRegiment = ""
        targetChar.vars.cwRole      = ""
        SaveChar(targetChar)
        SyncPlayer(target)

        client:Notify("Kicked " .. target:Nick() .. " from " .. old)
        target:Notify("Kicked from " .. old .. " by " .. client:Nick())
        return ""
    end

    -- /leavebattalion
    if cmd == "/leavebattalion" then
        if clientChar.vars.battalion == "CT" then
            client:Notify("Already in CT. Contact an admin.")
            return ""
        end

        local old = clientChar.vars.battalion
        clientChar.vars.battalion   = "CT"
        clientChar.vars.rank        = "PVT"
        clientChar.vars.subRegiment = ""
        clientChar.vars.cwRole      = ""
        SaveChar(clientChar)
        SyncPlayer(client)

        client:Notify("Left " .. old .. " → returned to CT PVT.")
        return ""
    end
end)