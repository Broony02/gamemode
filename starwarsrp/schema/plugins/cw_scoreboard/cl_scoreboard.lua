if not CLIENT then return end

-- =====================================================
-- CW SCOREBOARD
-- =====================================================

surface.CreateFont("CW_SB_Title",   { font = "Helvetica", size = 26, weight = 700 })
surface.CreateFont("CW_SB_BatName", { font = "Helvetica", size = 15, weight = 700 })
surface.CreateFont("CW_SB_Small",   { font = "Helvetica", size = 13, weight = 400 })
surface.CreateFont("CW_SB_Body",    { font = "Helvetica", size = 15, weight = 500 })
surface.CreateFont("CW_SB_ColHdr",  { font = "Helvetica", size = 12, weight = 700 })
surface.CreateFont("CW_SB_InfoLbl", { font = "Helvetica", size = 11, weight = 700 })
surface.CreateFont("CW_SB_InfoVal", { font = "Helvetica", size = 13, weight = 400 })
surface.CreateFont("CW_SB_HdrSub",  { font = "Helvetica", size = 12, weight = 500 })

local COL_BG      = Color(15,  15,  20,  200)
local COL_HEADER  = Color(10,  10,  15,  220)
local COL_ROW_A   = Color(255, 255, 255, 6)
local COL_ROW_B   = Color(0,   0,   0,   0)
local COL_HOVER   = Color(255, 255, 255, 16)
local COL_DIVIDER = Color(255, 255, 255, 18)
local COL_TEXT    = Color(235, 235, 235)
local COL_SUBTEXT = Color(150, 150, 162)
local COL_ACCENT  = Color(65,  130, 200)
local COL_SELF    = Color(100, 180, 255)
local COL_GREEN   = Color(80,  200, 120)
local COL_RED     = Color(220, 80,  80)

-- =====================================================
-- STATE
-- =====================================================
local lastContainer   = nil
local collapsed       = {}
local expandedRow     = nil
local cachedInfo      = {}
local pendingReqs     = {}
local playerUsergroups = {}  -- [steamID] = "rank string"

local tweens     = {}
local EXPAND_H   = 90
local TWEEN_SECS = 0.20
local ROW_BASE_H = 52

local function ColX(w)
    local zone  = w * 0.45
    local start = w - zone
    local gap   = zone / 4
    return {
        name   = 56,
        kills  = start + gap * 0.5,
        deaths = start + gap * 1.5,
        score  = start + gap * 2.5,
        ping   = start + gap * 3.5,
    }
end

-- =====================================================
-- CONFIG HELPERS
-- =====================================================
local function GetUsergroupCfg(rawRank)
    local cfg = CW_SB_CONFIG and CW_SB_CONFIG.Usergroups
    if not cfg then return nil end
    return cfg[rawRank:lower()]
end

local function GetUsergroupDisplay(rawRank)
    local entry = GetUsergroupCfg(rawRank)
    if entry then
        local c = entry.color
        return entry.display or rawRank,
               c and Color(c[1], c[2], c[3]) or COL_SUBTEXT,
               entry.showInScoreboard == true
    end
    return rawRank, COL_SUBTEXT, false
end

-- Build the header subtitle string: "X Players  •  Y Admins  •  Z GMs"
local function BuildHeaderString(allPlys)
    local total = #allPlys

    -- Count by headerTag from config
    local tagCounts = {}  -- { tag = count }
    local tagOrder  = {}  -- preserve insertion order

    local cfg = CW_SB_CONFIG and CW_SB_CONFIG.Usergroups
    if cfg then
        for _, ply in ipairs(allPlys) do
            local ug = playerUsergroups[ply:SteamID()]
            if ug then
                local entry = cfg[ug:lower()]
                if entry and entry.headerTag then
                    local tag = entry.headerTag
                    if not tagCounts[tag] then
                        tagCounts[tag] = 0
                        table.insert(tagOrder, tag)
                    end
                    tagCounts[tag] = tagCounts[tag] + 1
                end
            end
        end
    end

    local parts = { total .. " Players" }
    for _, tag in ipairs(tagOrder) do
        table.insert(parts, tagCounts[tag] .. " " .. tag)
    end
    return table.concat(parts, "  •  ")
end

-- =====================================================
-- TWEEN
-- =====================================================
local function TweenTo(sid, target)
    local tw  = tweens[sid]
    local cur = tw and tw.current or ROW_BASE_H
    tweens[sid] = { startH = cur, target = target, startTime = SysTime(), current = cur }
end

local function TweenH(sid)
    local tw = tweens[sid]
    if not tw then return ROW_BASE_H end
    local t = math.Clamp((SysTime() - tw.startTime) / TWEEN_SECS, 0, 1)
    local e = t < 0.5 and (2 * t * t) or (1 - ((-2 * t + 2) ^ 2) / 2)
    local h = math.Round(tw.startH + (tw.target - tw.startH) * e)
    tw.current = h
    return h
end

-- =====================================================
-- HELPERS
-- =====================================================
local function PingColor(p)
    if p < 80 then return COL_GREEN
    elseif p < 150 then return Color(230, 200, 60)
    else return COL_RED end
end

local function FormatPlaytime(s)
    if s <= 0 then return "0h 0m" end
    return math.floor(s / 3600) .. "h " .. math.floor((s % 3600) / 60) .. "m"
end

local function GetBattalion(ply)
    if ply.GetCharacter then
        local c = ply:GetCharacter()
        if c then
            local b = c:GetVar("battalion", "")
            if b ~= "" then return b end
        end
    end
    if CW and CW.Battalions then
        local n = ply:Nick()
        for k in pairs(CW.Battalions) do
            if n:sub(1, #k + 1) == k .. " " then return k end
        end
    end
    return ""
end

local function GetRankIdx(ply)
    if ply.GetCharacter then
        local c = ply:GetCharacter()
        if c then
            local r = c:GetVar("rank", "")
            return (CW and CW.RankIndex and CW.RankIndex[r]) or 0
        end
    end
    return 0
end

-- =====================================================
-- NET
-- =====================================================
net.Receive("CW_ScoreboardPlayerInfo", function()
    local sid = net.ReadString()
    cachedInfo[sid] = {
        sid       = net.ReadString(),
        sid64     = net.ReadString(),
        playtime  = net.ReadUInt(32),
        level     = net.ReadUInt(16),
        usergroup = net.ReadString(),
    }
    pendingReqs[sid] = nil
end)

net.Receive("CW_ScoreboardHeader", function()
    playerUsergroups = net.ReadTable()
end)

hook.Add("OnCharVarChanged", "CW_SB_Refresh", function(ply, key)
    if (key == "battalion" or key == "rank") and IsValid(lastContainer) then
        timer.Simple(0.3, function()
            if IsValid(lastContainer) then BuildScoreboardPanel(lastContainer) end
        end)
    end
end)

-- =====================================================
-- MAIN BUILD
-- =====================================================
function BuildScoreboardPanel(container)
    container:Clear()
    lastContainer = container

    -- Request usergroups for header counts
    net.Start("CW_ScoreboardHeader")
    net.SendToServer()

    local client  = LocalPlayer()
    local allPlys = player.GetAll()

    -- Group by battalion
    local grouped = {}
    local noGroup = {}
    for _, ply in ipairs(allPlys) do
        local b = GetBattalion(ply)
        if b ~= "" then
            grouped[b] = grouped[b] or {}
            table.insert(grouped[b], ply)
        else
            table.insert(noGroup, ply)
        end
    end
    for _, g in pairs(grouped) do
        table.sort(g, function(a, b) return GetRankIdx(a) > GetRankIdx(b) end)
    end

    local batOrder = {}
    if CW and CW.Battalions then
        for k in pairs(CW.Battalions) do
            if grouped[k] then table.insert(batOrder, k) end
        end
    end
    for k in pairs(grouped) do
        local found = false
        for _, v in ipairs(batOrder) do if v == k then found = true; break end end
        if not found then table.insert(batOrder, k) end
    end
    table.sort(batOrder)

    -- Outer
    local outer = vgui.Create("DPanel", container)
    outer:Dock(FILL)
    outer.Paint = function(s, w, h)
        surface.SetDrawColor(COL_BG)
        surface.DrawRect(0, 0, w, h)
    end

    -- Header
    local hdr = vgui.Create("DPanel", outer)
    hdr:Dock(TOP)
    hdr:SetTall(50)
    hdr.Paint = function(s, w, h)
        surface.SetDrawColor(COL_HEADER)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 160)
        surface.DrawRect(0, h - 1, w, 1)

        draw.SimpleText("SCOREBOARD", "CW_SB_Title", 18, h / 2, COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        -- Right side: "X Players  •  Y Admins  •  Z GMs"
        local info = BuildHeaderString(allPlys)
        draw.SimpleText(info, "CW_SB_HdrSub", w - 18, h / 2, COL_SUBTEXT, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end

    -- Column headers
    local ch = vgui.Create("DPanel", outer)
    ch:Dock(TOP)
    ch:SetTall(26)
    ch.Paint = function(s, w, h)
        surface.SetDrawColor(0, 0, 0, 55)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
        surface.DrawRect(0, h - 1, w, 1)
        local c = ColX(w)
        draw.SimpleText("PLAYER", "CW_SB_ColHdr", c.name,   h / 2, COL_SUBTEXT, TEXT_ALIGN_LEFT,   TEXT_ALIGN_CENTER)
        draw.SimpleText("KILLS",  "CW_SB_ColHdr", c.kills,  h / 2, COL_SUBTEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("DEATHS", "CW_SB_ColHdr", c.deaths, h / 2, COL_SUBTEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("SCORE",  "CW_SB_ColHdr", c.score,  h / 2, COL_SUBTEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText("PING",   "CW_SB_ColHdr", c.ping,   h / 2, COL_SUBTEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    -- Scroll
    local scroll = vgui.Create("DScrollPanel", outer)
    scroll:Dock(FILL)
    local sb = scroll:GetVBar()
    sb:SetWide(3)
    sb.Paint         = function(s, w, h) surface.SetDrawColor(0, 0, 0, 40); surface.DrawRect(0, 0, w, h) end
    sb.btnUp.Paint   = function() end
    sb.btnDown.Paint = function() end
    sb.btnGrip.Paint = function(s, w, h) surface.SetDrawColor(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 180); surface.DrawRect(0, 0, w, h) end

    local canvas = scroll:GetCanvas()
    local rowIdx = 0

    -- ------------------------------------------------
    -- ROW BUILDER
    -- ------------------------------------------------
    local function BuildRow(parent, ply, bCol)
        rowIdx = rowIdx + 1
        local isAlt  = (rowIdx % 2 == 0)
        local isSelf = (ply == client)
        local sid    = ply:SteamID()
        bCol = bCol or COL_ACCENT

        if not tweens[sid] then
            local isExpanded = (expandedRow == sid)
            local h = isExpanded and (ROW_BASE_H + EXPAND_H) or ROW_BASE_H
            tweens[sid] = { startH = h, target = h, startTime = 0, current = h }
        end

        local wrapper = vgui.Create("DPanel", parent)
        wrapper:Dock(TOP)
        wrapper:SetTall(TweenH(sid))
        wrapper.Paint = function() end
        wrapper.Think = function(self)
            local h = TweenH(sid)
            if math.abs(self:GetTall() - h) > 0.5 then self:SetTall(h) end
        end

        local row = vgui.Create("DButton", wrapper)
        row:SetPos(0, 0)
        row:SetSize(wrapper:GetWide(), ROW_BASE_H)
        row:SetText("")

        wrapper.PerformLayout = function(self, w, h)
            row:SetWide(w)
            if IsValid(self.infoPanel) then self.infoPanel:SetWide(w) end
        end

        local av = vgui.Create("AvatarImage", row)
        av:SetSize(34, 34)
        av:SetPos(10, ROW_BASE_H / 2 - 17)
        av:SetPlayer(ply, 32)

        row.Paint = function(self, w, h)
            local bg = isAlt and COL_ROW_A or COL_ROW_B
            surface.SetDrawColor(bg.r, bg.g, bg.b, bg.a)
            surface.DrawRect(0, 0, w, h)
            if self:IsHovered() or expandedRow == sid then
                surface.SetDrawColor(COL_HOVER.r, COL_HOVER.g, COL_HOVER.b, COL_HOVER.a)
                surface.DrawRect(0, 0, w, h)
            end
            if expandedRow == sid then
                surface.SetDrawColor(bCol.r, bCol.g, bCol.b, 230)
                surface.DrawRect(0, 0, 2, h)
            elseif isSelf then
                surface.SetDrawColor(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 200)
                surface.DrawRect(0, 0, 2, h)
            end
            surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
            surface.DrawRect(0, h - 1, w, 1)

            local c    = ColX(w)
            local midY = h / 2
            draw.SimpleText(ply:Nick(),                                     "CW_SB_Body", c.name,   midY, isSelf and COL_SELF or COL_TEXT, TEXT_ALIGN_LEFT,   TEXT_ALIGN_CENTER)
            draw.SimpleText(tostring(ply:Frags()),                          "CW_SB_Body", c.kills,  midY, COL_TEXT,                        TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText(tostring(ply:Deaths()),                         "CW_SB_Body", c.deaths, midY, COL_SUBTEXT,                     TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText(tostring(ply.GetScore and ply:GetScore() or 0), "CW_SB_Body", c.score,  midY, COL_ACCENT,                      TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText(ply:Ping() .. "ms",                             "CW_SB_Body", c.ping,   midY, PingColor(ply:Ping()),            TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        row.DoClick = function()
            if expandedRow == sid then
                expandedRow = nil
                TweenTo(sid, ROW_BASE_H)
            else
                if expandedRow then TweenTo(expandedRow, ROW_BASE_H) end
                expandedRow = sid
                TweenTo(sid, ROW_BASE_H + EXPAND_H)
                if not cachedInfo[sid] and not pendingReqs[sid] then
                    pendingReqs[sid] = true
                    net.Start("CW_ScoreboardPlayerInfo")
                        net.WriteString(sid)
                    net.SendToServer()
                end
            end
        end

        row.DoRightClick = function()
            local sid64 = ply:SteamID64()
            local menu  = DermaMenu()
            menu:AddOption("Open Steam Profile", function()
                gui.OpenURL("https://steamcommunity.com/profiles/" .. sid64)
            end):SetIcon("icon16/user.png")
            menu:AddOption("Copy Steam ID", function()
                SetClipboardText(sid)
                chat.AddText(COL_ACCENT, "[SB] ", COL_TEXT, "Copied: " .. sid)
            end):SetIcon("icon16/page_copy.png")
            menu:AddOption("Copy Steam ID64", function()
                SetClipboardText(sid64)
                chat.AddText(COL_ACCENT, "[SB] ", COL_TEXT, "Copied: " .. sid64)
            end):SetIcon("icon16/page_copy.png")
            menu:Open()
        end

        -- ---- EXPANDED INFO PANEL ----
        local info_panel = vgui.Create("DPanel", wrapper)
        info_panel:SetPos(0, ROW_BASE_H)
        info_panel:SetSize(wrapper:GetWide(), EXPAND_H)
        wrapper.infoPanel = info_panel

        info_panel.Paint = function(self, w, h)
            local openPx = TweenH(sid) - ROW_BASE_H
            if openPx <= 2 then return end
            local prog  = math.Clamp(openPx / EXPAND_H, 0, 1)
            local alpha = math.Round(255 * prog)

            surface.SetDrawColor(bCol.r, bCol.g, bCol.b, math.Round(10 * prog))
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(bCol.r, bCol.g, bCol.b, math.Round(50 * prog))
            surface.DrawRect(0, 0, w, 1)

            local info = cachedInfo[sid]
            if not info then
                draw.SimpleText("Loading...", "CW_SB_Small", w / 2, h / 2,
                    Color(COL_SUBTEXT.r, COL_SUBTEXT.g, COL_SUBTEXT.b, alpha),
                    TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                return
            end

            -- Build fields in order: SteamID, SteamID64, Playtime, Level, Usergroup
            local showLevel    = not CW_SB_CONFIG or CW_SB_CONFIG.ShowLevel ~= false
            local showPlaytime = not CW_SB_CONFIG or CW_SB_CONFIG.ShowPlaytime ~= false

            local ugDisplay, ugColor, ugVisible = GetUsergroupDisplay(info.usergroup)

            local fields = {}
            table.insert(fields, { label = "STEAM ID",   value = info.sid,  col = COL_TEXT })
            table.insert(fields, { label = "STEAM ID64", value = info.sid64, col = COL_TEXT })
            if showPlaytime then
                table.insert(fields, { label = "PLAYTIME", value = FormatPlaytime(info.playtime), col = COL_TEXT })
            end
            if showLevel then
                table.insert(fields, { label = "LEVEL", value = info.level > 0 and tostring(info.level) or "—", col = COL_TEXT })
            end
            if ugVisible then
                table.insert(fields, { label = "USERGROUP", value = ugDisplay, col = ugColor })
            end

            -- Evenly distribute
            local pad  = 14
            local lh   = 13
            local cols = #fields
            if cols == 0 then return end
            local colW = (w - pad * 2) / cols
            local rowY = (h / 2) - (lh + 4)

            for i, f in ipairs(fields) do
                local x = pad + colW * (i - 1)
                draw.SimpleText(f.label, "CW_SB_InfoLbl", x, rowY,
                    Color(bCol.r, bCol.g, bCol.b, math.Round(200 * prog)),
                    TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
                local valCol = f.col or COL_TEXT
                draw.SimpleText(f.value, "CW_SB_InfoVal", x, rowY + lh + 4,
                    Color(valCol.r, valCol.g, valCol.b, alpha),
                    TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            end
        end

        -- Copy buttons
        local copiesBuilt = false
        info_panel.Think = function(self)
            if copiesBuilt then return end
            local info = cachedInfo[sid]
            if not info then return end
            copiesBuilt = true

            -- Count fields to get correct column width
            local showLevel    = not CW_SB_CONFIG or CW_SB_CONFIG.ShowLevel ~= false
            local showPlaytime = not CW_SB_CONFIG or CW_SB_CONFIG.ShowPlaytime ~= false
            local _, _, ugVisible = GetUsergroupDisplay(info.usergroup)

            local fieldCount = 2  -- sid, sid64
            if showPlaytime then fieldCount = fieldCount + 1 end
            if showLevel then fieldCount = fieldCount + 1 end
            if ugVisible then fieldCount = fieldCount + 1 end

            local w    = self:GetWide()
            local pad  = 14
            local colW = math.max(1, (w - pad * 2) / fieldCount)
            local lh   = 13
            local rowY = (EXPAND_H / 2) - (lh + 4)
            local btnH = lh + 20

            local function MakeCopyBtn(idx, tag, value)
                local x = pad + colW * (idx - 1)
                local btn = vgui.Create("DButton", self)
                btn:SetPos(x, rowY - 2)
                btn:SetSize(colW - 6, btnH)
                btn:SetText("")
                btn.Paint = function(s, bw, bh)
                    if not s:IsHovered() then return end
                    surface.SetDrawColor(255, 255, 255, 10)
                    surface.DrawRect(0, 0, bw, bh)
                    draw.SimpleText("click to copy", "CW_SB_InfoLbl", bw / 2, bh,
                        Color(COL_SUBTEXT.r, COL_SUBTEXT.g, COL_SUBTEXT.b, 140),
                        TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
                end
                btn.DoClick = function()
                    SetClipboardText(value)
                    chat.AddText(COL_ACCENT, "[SB] ", COL_TEXT, "Copied " .. tag .. ": " .. value)
                end
                btn:SetCursor("hand")
            end

            MakeCopyBtn(1, "SteamID",   info.sid)
            MakeCopyBtn(2, "SteamID64", info.sid64)
        end
    end

    -- ------------------------------------------------
    -- SECTION BUILDER
    -- ------------------------------------------------
    local function BuildSection(parent, key, members, bCol, label)
        local hdrBtn = vgui.Create("DButton", parent)
        hdrBtn:Dock(TOP)
        hdrBtn:SetTall(36)
        hdrBtn:DockMargin(0, 2, 0, 0)
        hdrBtn:SetText("")
        hdrBtn.Paint = function(self, w, h)
            surface.SetDrawColor(math.Round(bCol.r * .10), math.Round(bCol.g * .10), math.Round(bCol.b * .10), 245)
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(bCol.r, bCol.g, bCol.b, 255)
            surface.DrawRect(0, 0, 3, h)
            if self:IsHovered() then
                surface.SetDrawColor(255, 255, 255, 8)
                surface.DrawRect(0, 0, w, h)
            end
            surface.SetDrawColor(bCol.r, bCol.g, bCol.b, 30)
            surface.DrawRect(0, h - 1, w, 1)
            local arrow = collapsed[key] and "▶" or "▼"
            draw.SimpleText(arrow,                  "CW_SB_Small",   12,     h / 2, bCol,       TEXT_ALIGN_LEFT,  TEXT_ALIGN_CENTER)
            draw.SimpleText(label:upper(),           "CW_SB_BatName", 28,     h / 2, bCol,       TEXT_ALIGN_LEFT,  TEXT_ALIGN_CENTER)
            draw.SimpleText(#members .. " members", "CW_SB_Small",   w - 12, h / 2, COL_SUBTEXT, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end

        local rowWrap = vgui.Create("DPanel", parent)
        rowWrap:Dock(TOP)
        rowWrap:SetTall(0)
        rowWrap.Paint = function() end

        local function Refresh()
            rowWrap:Clear()
            if collapsed[key] then
                rowWrap:SetTall(0)
                rowWrap.Think = nil
                return
            end
            for _, ply in ipairs(members) do
                BuildRow(rowWrap, ply, bCol)
            end
            rowWrap.Think = function(self)
                local total = 0
                for _, child in ipairs(self:GetChildren()) do
                    total = total + child:GetTall()
                end
                if math.abs(self:GetTall() - total) > 0.5 then self:SetTall(total) end
            end
            rowWrap:SizeToChildren(false, true)
        end

        Refresh()

        hdrBtn.DoClick = function()
            collapsed[key] = not collapsed[key]
            Refresh()
        end
    end

    for _, k in ipairs(batOrder) do
        local bat = CW and CW.Battalions and CW.Battalions[k]
        BuildSection(canvas, k, grouped[k], (bat and bat.color) or COL_ACCENT, (bat and bat.name) or k)
    end

    if #noGroup > 0 then
        BuildSection(canvas, "__unassigned", noGroup, COL_SUBTEXT, "Unassigned")
    end
end

-- =====================================================
-- REGISTER TAB
-- =====================================================
function PLUGIN:CreateMenuButtons(tabs)
    tabs["scoreboard"] = nil
    tabs["Scoreboard"] = {
        Create     = function(self, panel) BuildScoreboardPanel(panel) end,
        OnSelected = function(self, panel) BuildScoreboardPanel(panel) end,
    }
    if ix.lang and ix.lang.AddTable then
        ix.lang.AddTable("english", { Scoreboard = "Scoreboard" })
    end
end