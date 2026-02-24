if not SERVER then return end

-- =====================================================
-- CONFIG
-- =====================================================
local BOT_NAMES = { "Dex", "John", "Kevin", "Damien", "Roman" }

local spawnedBots = {}

-- =====================================================
-- SETUP: Give bot CR rank, no battalion
-- =====================================================
local function SetupBot(bot)
    timer.Simple(0.5, function()
        if not IsValid(bot) then return end

        local char = bot:GetCharacter()
        if char then
            char:SetData("rank",      "CR")
            char:SetData("battalion", "")
            char:SetData("cwTags",    {})
        end

        -- Apply recruit model from config
        local model = CW and CW.RecruitConfig and CW.RecruitConfig.model
            or "models/cadet_blue/pm_training_cadet_alpha.mdl"
        bot:SetModel(model)

        -- Apply recruit health/armour
        if CW and CW.RecruitConfig then
            bot:SetMaxHealth(CW.RecruitConfig.health or 75)
            bot:SetHealth(CW.RecruitConfig.health    or 75)
            bot:SetArmor(CW.RecruitConfig.armour     or 0)
        end

        print("[CW] Bot spawned as CR: " .. bot:Name())
    end)
end

-- =====================================================
-- HOOK: Catch bot spawn
-- =====================================================
hook.Add("PlayerInitialSpawn", "CW_BotInit", function(ply)
    if not ply:IsBot() then return end
    for _, entry in ipairs(spawnedBots) do
        if entry.bot == ply then
            SetupBot(ply)
            break
        end
    end
end)

-- =====================================================
-- /players — spawn 5 bots as CRs
-- =====================================================
ix.command.Add("players", {
    description = "Spawn 5 test bots as Clone Recruits",
    adminOnly   = true,
    OnRun = function(self, client)
        if #spawnedBots > 0 then
            client:ChatPrint("[CW] Bots already spawned. Use /resetplayers first.")
            return
        end

        for _, name in ipairs(BOT_NAMES) do
            local bot = player.CreateNextBot(name)
            if IsValid(bot) then
                table.insert(spawnedBots, { bot = bot })
                SetupBot(bot)
            else
                client:ChatPrint("[CW] Failed to spawn: " .. name)
            end
        end

        client:ChatPrint("[CW] Spawned " .. #spawnedBots .. " Clone Recruit bots.")
    end
})

-- =====================================================
-- /resetplayers — remove all bots
-- =====================================================
ix.command.Add("resetplayers", {
    description = "Remove all test bots",
    adminOnly   = true,
    OnRun = function(self, client)
        local count = 0
        for _, entry in ipairs(spawnedBots) do
            if IsValid(entry.bot) then
                entry.bot:Kick("Test bot removed")
                count = count + 1
            end
        end
        spawnedBots = {}
        client:ChatPrint("[CW] Removed " .. count .. " bots.")
    end
})

hook.Add("ShutDown", "CW_KickBots", function()
    for _, entry in ipairs(spawnedBots) do
        if IsValid(entry.bot) then entry.bot:Kick("") end
    end
end)

print("[CloneWars] Bot commands loaded!")