-- =====================================================
-- CLONE WARS HOOKS
-- Everything reads from sh_config.lua — no hardcoded values
-- Factions are loaded from schema/factions/ by Helix automatically
-- =====================================================
include("sh_config.lua")

-- =====================================================
-- HELPERS
-- =====================================================

function CW.GetRankIndex(rank)
    if not rank then return 0 end
    return CW.RankIndex[rank] or CW.RankIndex[rank:upper()] or 0
end

-- Base battalion model (no sub-regiment/role override)
function CW.GetBaseBattalionModel(battalion, rank)
    if not battalion or battalion == "" then
        return CW.RecruitConfig.model or CW.DefaultModel
    end

    local bat = CW.Battalions[battalion]
    if not bat then return CW.DefaultModel end

    local currentIndex = CW.GetRankIndex(rank)
    for i = currentIndex, 1, -1 do
        local r = CW.Ranks[i]
        if bat.models and bat.models[r] then
            return bat.models[r]
        end
    end

    return CW.DefaultModel
end

-- Full model with priority: Role > Sub-Regiment > Battalion rank
function CW.GetBattalionModel(battalion, rank, subRegiment, role)
    local base = CW.GetBaseBattalionModel(battalion, rank)

    -- Priority 2: Sub-Regiment override
    if subRegiment and subRegiment ~= "" then
        local bat = CW.Battalions[battalion]
        if bat and bat.subRegiments and bat.subRegiments[subRegiment] then
            local sub = bat.subRegiments[subRegiment]
            if sub.models then
                local currentIndex = CW.GetRankIndex(rank)
                for i = currentIndex, 1, -1 do
                    local r = CW.Ranks[i]
                    if sub.models[r] then
                        base = sub.models[r]
                        break
                    end
                end
            end
        end
    end

    -- Priority 1 (highest): Role override
    if role and role ~= "" and CW.Roles and CW.Roles[role] then
        local roleCfg = CW.Roles[role]
        -- Check for battalion+sub-regiment specific model first
        if subRegiment and subRegiment ~= "" and roleCfg.models then
            local comboKey = battalion .. "_" .. subRegiment
            if roleCfg.models[comboKey] then
                return roleCfg.models[comboKey]
            end
        end
        -- Then battalion-specific role model
        if roleCfg.models and roleCfg.models[battalion] then
            return roleCfg.models[battalion]
        end
    end

    return base
end

function CW.BuildName(character)
    local battalion    = character.vars.battalion or ""
    local rank         = character.vars.rank      or "CR"
    local cloneNum     = character:GetData("cloneNumber", "0000")
    local baseName     = character:GetData("baseName",    "Trooper")
    local role         = character:GetData("cwRole", "")
    local subRegiment  = character:GetData("subRegiment", "")

    if battalion == "" then
        return "CR " .. cloneNum .. " " .. baseName
    end

    local bat = CW.Battalions[battalion]

    -- Resolve sub-regiment prefix (e.g. "Ranger")
    local subPrefix = ""
    if subRegiment ~= "" and bat and bat.subRegiments and bat.subRegiments[subRegiment] then
        subPrefix = bat.subRegiments[subRegiment].prefix or ""
    end

    -- Check if this battalion shows role in name
    local showRole = false
    if role ~= "" and bat and bat.showRoleName then
        showRole = true
    end

    -- Build name: Battalion [SubPrefix] [Role] Rank BaseName
    -- e.g. "41st Ranger Medic PVT Trooper"
    local parts = { battalion }
    if subPrefix ~= "" then table.insert(parts, subPrefix) end
    if showRole then table.insert(parts, role) end
    table.insert(parts, rank)
    table.insert(parts, baseName)

    return table.concat(parts, " ")
end

function CW.ApplyName(character, client)
    local name = CW.BuildName(character)
    character:SetName(name)
    if IsValid(client) then
        client:SetName(name)
    end
end

local function ApplyModel(character, client, model)
    if not model then
        print("[CW] WARNING: nil model passed to ApplyModel")
        return
    end

    if ix and ix.anim then
        ix.anim.SetModelClass(model, "player")
    end

    local short = model:match("([^/]+)%.mdl$") or model
    if not player_manager.TranslatePlayerModel(short) then
        player_manager.AddValidModel(short, model)
    end

    client:SetModel(model)
    character:SetModel(model)

    timer.Simple(0.15, function()
        if not IsValid(client) then return end
        client:SetupHands()
        client:AnimResetGestureSlot(GESTURE_SLOT_CUSTOM)
        client:AnimResetGestureSlot(GESTURE_SLOT_ATTACK_AND_RELOAD)
        client:AnimResetGestureSlot(GESTURE_SLOT_FLINCH)
    end)
end

function CW.ApplyBattalionData(character, client)
    if not IsValid(client) then return end

    local battalion    = character.vars.battalion    or ""
    local rank         = character.vars.rank         or "CR"
    local subRegiment  = character:GetData("subRegiment", "")
    local role         = character:GetData("cwRole", "")

    -- Sync vars to networked vars for cl_plugin
    character:SetVar("battalion",    battalion,   true)
    character:SetVar("rank",         rank,        true)
    character:SetVar("subRegiment",  subRegiment, true)
    character:SetVar("cwRole",       role,        true)

    if battalion == "" then
        local rc = CW.RecruitConfig
        client:SetHealth(rc.health  or 75)
        client:SetArmor(rc.armour   or 0)
        character:SetMoney(rc.salary or 15)
        client:StripWeapons()
        for _, wep in ipairs(rc.weapons or {}) do client:Give(wep) end
        ApplyModel(character, client, rc.model or CW.DefaultModel)
        return
    end

    local bat = CW.Battalions[battalion]
    if not bat then
        print("[CW] WARNING: No config for battalion '" .. battalion .. "'")
        return
    end

    client:SetHealth(bat.health or 100)
    client:SetArmor(bat.armour  or 50)
    character:SetMoney(bat.salary or 50)
    client:StripWeapons()
    for _, wep in ipairs(bat.weapons or {}) do client:Give(wep) end

    local model = CW.GetBattalionModel(battalion, rank, subRegiment, role)
    ApplyModel(character, client, model)
end

-- =====================================================
-- FACTION ASSIGNMENT
-- =====================================================
local function SetFactionByBattalion(client, battalion)
    if not IsValid(client) then return end
    if not ix or not ix.faction or not ix.faction.indices then return end

    local targetName = "Clone Recruit"

    if battalion and battalion ~= "" then
        local bat = CW.Battalions[battalion]
        if bat then
            targetName = bat.name
        end
    end

    for k, v in pairs(ix.faction.indices) do
        if type(v) == "table" and v.name == targetName then
            local index = tonumber(k)
            if index then
                client:SetTeam(index)
                local char = client:GetCharacter()
                if char then char:SetFaction(index) end
                print("[CW] " .. client:Nick() .. " → " .. targetName)
                return
            end
        end
    end

    print("[CW] WARNING: Faction not found: '" .. targetName .. "'")
end

-- =====================================================
-- MODEL REGISTRATION
-- =====================================================
hook.Add("InitializedSchema", "CW_RegisterModels", function()
    local registered = {}

    local function Reg(model)
        if not model or registered[model] then return end
        registered[model] = true
        local short = model:match("([^/]+)%.mdl$") or model
        player_manager.AddValidModel(short, model)
        if ix.anim then ix.anim.SetModelClass(model, "player") end
        print("[CW] Registered: " .. short)
    end

    Reg(CW.DefaultModel)
    Reg(CW.RecruitConfig.model)

    for _, bat in pairs(CW.Battalions) do
        for _, model in pairs(bat.models or {}) do
            Reg(model)
        end
        -- Register sub-regiment models
        for _, sub in pairs(bat.subRegiments or {}) do
            for _, model in pairs(sub.models or {}) do
                Reg(model)
            end
        end
    end

    -- Register role models
    for _, roleCfg in pairs(CW.Roles or {}) do
        for _, model in pairs(roleCfg.models or {}) do
            Reg(model)
        end
    end

    print("[CW] All models registered!")
end)

-- =====================================================
-- WHITELIST BYPASS
-- =====================================================
hook.Add("CanPlayerUseCharacter", "CW_WhitelistBypass", function(client, character)
    return true
end)

-- =====================================================
-- 1. CHARACTER LOAD
-- =====================================================
hook.Add("PlayerLoadedCharacter", "CW_CharInit", function(client, character)
    if client:IsBot() then return end

    -- Generate permanent clone number on first load
    local cloneNumber = character:GetData("cloneNumber", nil)
    if not cloneNumber then
        cloneNumber = string.format("%04d", math.random(1000, 9999))
        character:SetData("cloneNumber", cloneNumber)
        print("[CW] Generated clone number: " .. cloneNumber)
    end
    character.vars.cloneNumber = cloneNumber

    -- Save base name from character creation
    local baseName = character:GetData("baseName", nil)
    if not baseName then
        local raw = character:GetName() or "Trooper"
        raw = raw:match("^%a+%s+%d+%s+(.+)$") or
              raw:match("^%a+%s+%a+%s+(.+)$")  or
              raw:match("^%a+%s+(.+)$")          or
              raw
        baseName = raw:Trim()
        character:SetData("baseName", baseName)
        print("[CW] Stored base name: " .. baseName)
    end
    character.vars.baseName = baseName

    -- Load saved battalion/rank or default to CR
    local battalion = character:GetData("battalion", nil)
    local rank      = character:GetData("rank",      nil)

    if battalion and battalion ~= "" then
        character.vars.battalion = battalion
        character.vars.rank      = rank or "CR"
    else
        character.vars.battalion = ""
        character.vars.rank      = "CR"
        character:SetData("battalion", "")
        character:SetData("rank",      "CR")
        print("[CW] New character — assigned to Clone Recruit")
    end

    SetFactionByBattalion(client, character.vars.battalion)
    CW.ApplyName(client:GetCharacter(), client)
    CW.ApplyBattalionData(client:GetCharacter(), client)
end)

-- =====================================================
-- 2. VARS CHANGED
-- =====================================================
hook.Add("OnCharVarsChanged", "CW_VarsSync", function(character, oldVars)
    local client = character:GetPlayer()
    if not IsValid(client) then return end

    if oldVars.battalion == character.vars.battalion and
       oldVars.rank      == character.vars.rank then
        return
    end

    SetFactionByBattalion(client, character.vars.battalion)
    CW.ApplyName(character, client)
    CW.ApplyBattalionData(character, client)
end)

-- =====================================================
-- 3. SPAWN (respawn safety)
-- =====================================================
hook.Add("PlayerSpawn", "CW_SpawnSync", function(client)
    if client:IsBot() then return end
    timer.Simple(0.1, function()
        if not IsValid(client) then return end
        local char = client:GetCharacter()
        if not char then return end
        CW.ApplyBattalionData(char, client)
        CW.ApplyName(char, client)
    end)
end)

-- =====================================================
-- 4. BOTS (always spawn as CR)
-- =====================================================
hook.Add("PlayerSpawn", "CW_BotSpawn", function(client)
    if not client:IsBot() then return end
    timer.Simple(0.1, function()
        if not IsValid(client) then return end
        local char = client:GetCharacter()
        if not char then return end

        char:SetData("battalion", "")
        char:SetData("rank",      "CR")
        char:SetData("cwTags",    {})
        char.vars.battalion = ""
        char.vars.rank      = "CR"

        local cn = char:GetData("cloneNumber", nil)
        if not cn then
            cn = string.format("%04d", math.random(1000, 9999))
            char:SetData("cloneNumber", cn)
        end
        char.vars.cloneNumber = cn

        local bn = char:GetData("baseName", nil)
        if not bn then
            bn = client:Name()
            char:SetData("baseName", bn)
        end
        char.vars.baseName = bn

        CW.ApplyName(char, client)
        CW.ApplyBattalionData(char, client)
        print("[CW] Bot " .. client:Name() .. " → CR")
    end)
end)

-- =====================================================
-- 5. NO VEHICLES
-- =====================================================
function Schema:CanDrive(client, entity)
    return false
end