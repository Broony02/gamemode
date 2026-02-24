-- =====================================================
-- CLONE WARS MASTER CONFIG - EDIT EVERYTHING HERE
-- =====================================================

CW = CW or {}

-- =====================================================
-- RANK LADDER (lowest → highest)
-- =====================================================
CW.Ranks = {
    "CR", "PVT", "PFC", "SPC", "LCPL", "CPL",
    "SGT", "SSGT", "SFC", "MSG", "SGM",
    "2LT", "1LT", "CPT", "MAJ", "LTC", "COL",
    "CCMD", "SCCMD", "CMC"
}

CW.RankIndex = {}
for i, v in ipairs(CW.Ranks) do
    CW.RankIndex[v] = i
end

-- =====================================================
-- COMMAND PERMISSIONS (minimum rank index)
-- =====================================================
CW.CommandPermissions = {
    invite  = 8,  -- SGT
    promote = 13, -- 2LT
    demote  = 13, -- 2LT
    kick    = 16  -- MAJ
}

-- =====================================================
-- BATTALION MENU PERMISSIONS
-- =====================================================
CW.MenuViewRank      = 3   -- PVT
CW.TagPermissionRank = 8   -- SGT
CW.TagCreateRank     = 18  -- CCMD
CW.SubRegimentRank   = 13  -- 2LT (minimum rank to assign sub-regiments)
CW.RoleRank          = 8   -- SGT (minimum rank to assign roles)

-- =====================================================
-- RECRUIT CONFIG
-- =====================================================
CW.RecruitConfig = {
    salary  = 15,
    health  = 75,
    armour  = 0,
    weapons = {},
    model   = "models/cadet_blue/pm_training_cadet_alpha.mdl"
}

-- =====================================================
-- DEFAULT FALLBACK MODEL
-- =====================================================
CW.DefaultModel = "models/cadet_blue/pm_training_cadet_alpha.mdl"

-- =====================================================
-- TRAINING CONFIG
-- =====================================================
CW.TrainingConfig = {
    ctBunksPos      = Vector(-1000, -1000, 100),
    ncoCertRequired = true
}

-- =====================================================
-- ROLES (shared across all battalions)
-- =====================================================
-- Model priority (highest wins):
--   1. Role model (if role has a model for that battalion)
--   2. Sub-Regiment model (if sub-reg has a model for that rank)
--   3. Battalion rank model (default)
-- =====================================================
CW.Roles = {
    ["Medic"] = {
        color  = { 120, 220, 160 },
        models = {
            ["41st"]  = "models/aussiwozzi/cgi/base/41st_medic.mdl",
            -- ["501st"] = "models/player/501st_medic.mdl",
        },
    },
    ["Heavy"] = {
        color  = { 200, 100, 100 },
        models = {
            -- ["41st"]  = "models/player/41st_heavy.mdl",
        },
    },
    ["ARC"] = {
        color  = { 200, 180, 50 },
        models = {
            ["41st"]  = "models/aussiwozzi/cgi/base/41st_arc.mdl",
        },
    },
    ["Pilot"] = {
        color  = { 100, 160, 220 },
        models = {
            -- ["41st"]  = "models/player/41st_pilot.mdl",
        },
    },
}

-- =====================================================
-- BATTALION DEFINITIONS
-- =====================================================
-- showRoleName: if true, role appears in player name
--   e.g. "41st Medic PVT Trooper" instead of "41st PVT Trooper"
--   Set to false (or omit) to keep names unchanged by role.
-- =====================================================
CW.Battalions = {
    ["CT"] = {
        name         = "Clone Troopers",
        description  = "The backbone of the Grand Army of the Republic.",
        color        = Color(220, 220, 220),
        salary       = 30,
        health       = 100,
        armour       = 50,
        showRoleName = false,
        weapons      = {"weapon_dc15a"},
        models       = {
            PVT   = "models/player/clone_trooper.mdl",
            PFC   = "models/player/clone_trooper.mdl",
            SPC   = "models/player/clone_trooper.mdl",
            LCPL  = "models/player/clone_trooper.mdl",
            CPL   = "models/player/clone_trooper.mdl",
            SGT   = "models/player/clone_trooper.mdl",
            SSGT  = "models/player/clone_trooper.mdl",
            SFC   = "models/player/clone_trooper.mdl",
            MSG   = "models/player/clone_trooper.mdl",
            SGM   = "models/player/clone_trooper.mdl"
        },
        subRegiments = {},
    },
    ["501st"] = {
        name         = "501st Legion",
        description  = "Vader's Fist.",
        color        = Color(100, 150, 255),
        salary       = 50,
        health       = 100,
        armour       = 75,
        showRoleName = false,
        weapons      = {"weapon_dc15a"},
        models       = {
            PVT   = "models/aussiwozzi/cgi/base/501st_trooper.mdl",
            SGT   = "models/aussiwozzi/cgi/base/501st_officer.mdl",
            CPT   = "models/aussiwozzi/cgi/base/501st_appo.mdl",
            MAJ   = "models/aussiwozzi/cgi/base/501st_officer.mdl",
            CCMD  = "models/aussiwozzi/cgi/base/501st_fives.mdl"
        },
        subRegiments = {},
    },
    ["212th"] = {
        name         = "212th Attack Battalion",
        description  = "The Ghost Company.",
        color        = Color(255, 200, 100),
        salary       = 55,
        health       = 100,
        armour       = 75,
        showRoleName = false,
        weapons      = {"weapon_dc15a", "weapon_dc17"},
        models       = {
            PVT   = "models/player/clone_trooper.mdl",
            SGT   = "models/player/clone_trooper.mdl",
            CCMD  = "models/player/clone_trooper.mdl"
        },
        subRegiments = {},
    },
    ["327th"] = {
        name         = "327th Star Corps",
        description  = "The Yellow Army.",
        color        = Color(255, 255, 100),
        salary       = 50,
        health       = 100,
        armour       = 50,
        showRoleName = false,
        weapons      = {"weapon_dc15a"},
        models       = {
            PVT   = "models/player/clone_trooper.mdl",
            SGT   = "models/player/clone_trooper.mdl"
        },
        subRegiments = {},
    },
    ["41st"] = {
        name         = "41st Elite Corps",
        description  = "The Green Company.",
        color        = Color(100, 200, 100),
        salary       = 52,
        health       = 100,
        armour       = 50,
        showRoleName = true,  -- "41st Medic PVT Trooper"
        weapons      = {"weapon_dc15a"},
        models       = {
            PVT   = "models/aussiwozzi/cgi/base/41st_trooper.mdl",
            SGT   = "models/player/clone_trooper.mdl"
        },
        subRegiments = {
            ["Ranger Platoon"] = {
                prefix = "Ranger",  -- Name becomes: "41st Ranger PVT Trooper"
                color  = { 80, 180, 80 },
                models = {
                    PVT = "models/aussiwozzi/cgi/base/41st_ranger.mdl",
                    SGT = "models/aussiwozzi/cgi/base/41st_ranger_officer.mdl",
                },
            },
            ["Green Company"] = {
                prefix = "GC",   -- Name becomes: "41st Green PVT Trooper"
                color  = { 60, 160, 60 },
                models = {
                    PVT = "models/aussiwozzi/cgi/base/41st_havoc.mdl",
                    SGT = "models/player/41st_green_officer.mdl",
                },
            },
        },
    },
    ["104th"] = {
        name         = "104th Wolfpack",
        description  = "The Wolfpack Battalion.",
        color        = Color(180, 180, 180),
        salary       = 50,
        health       = 100,
        armour       = 50,
        showRoleName = false,
        weapons      = {"weapon_dc15a"},
        models       = {
            PVT   = "models/player/clone_trooper.mdl",
            SGT   = "models/player/clone_trooper.mdl"
        },
        subRegiments = {},
    }
}