if not CLIENT then return end

-- =====================================================
-- FONTS (matching scoreboard theme)
-- =====================================================
surface.CreateFont("CW_Title",  { font = "Helvetica", size = 22, weight = 700 })
surface.CreateFont("CW_Header", { font = "Helvetica", size = 14, weight = 600 })
surface.CreateFont("CW_Body",   { font = "Helvetica", size = 14, weight = 400 })
surface.CreateFont("CW_Small",  { font = "Helvetica", size = 11, weight = 400 })
surface.CreateFont("CW_Tag",    { font = "Helvetica", size = 11, weight = 700 })

-- =====================================================
-- COLOURS (matching scoreboard)
-- =====================================================
local COL_BG        = Color(15,  15,  20,  200)
local COL_HEADER    = Color(10,  10,  15,  220)
local COL_ROW       = Color(255, 255, 255, 6)
local COL_ROW_ALT   = Color(0,   0,   0,   0)
local COL_HOVER     = Color(255, 255, 255, 16)
local COL_DIVIDER   = Color(255, 255, 255, 18)
local COL_ACCENT    = Color(65,  130, 200)
local COL_GOLD      = Color(210, 170, 50)
local COL_TEXT      = Color(235, 235, 235)
local COL_SUBTEXT   = Color(150, 150, 162)
local COL_GREEN     = Color(80,  200, 120)
local COL_RED       = Color(220, 80,  80)
local COL_BTN       = Color(30,  30,  40,  200)

-- =====================================================
-- STATE
-- =====================================================
local batData           = {}
local batTags           = {}
local myRankIdx         = 0
local myBattalion       = ""
local activeDropdown    = nil
local activeDropdownRow = nil
local mainContainer     = nil

-- =====================================================
-- HELPERS
-- =====================================================
local function GetRankIndex(rankName)
    if CW and CW.RankIndex and CW.RankIndex[rankName] then
        return CW.RankIndex[rankName]
    end
    return 0
end

local function GetBattalionName(batKey)
    if CW and CW.Battalions and CW.Battalions[batKey] then
        return CW.Battalions[batKey].name or batKey
    end
    return batKey
end

local function GetBattalionColor(batKey)
    if CW and CW.Battalions and CW.Battalions[batKey] then
        return CW.Battalions[batKey].color or COL_ACCENT
    end
    return COL_ACCENT
end

local function CharGet(char, key, default)
    local v = char:GetVar(key, nil)
    if v ~= nil and v ~= "" then return v end
    return char:GetData(key, default)
end

local function MemberHasTag(member, tagName)
    if not member.tags then return false end
    for _, t in ipairs(member.tags) do
        if t.name == tagName then return true end
    end
    return false
end

local function MakeFlatBtn(parent, x, y, w, h, label, col, onClick)
    local btn = vgui.Create("DButton", parent)
    btn:SetPos(x, y)
    btn:SetSize(w, h)
    btn:SetText("")
    btn.col = col or COL_BTN
    btn.Paint = function(self, sw, sh)
        local c = self:IsHovered()
            and Color(math.min(self.col.r + 25, 255), math.min(self.col.g + 25, 255), math.min(self.col.b + 25, 255))
            or self.col
        draw.RoundedBox(4, 0, 0, sw, sh, c)
        surface.SetDrawColor(255, 255, 255, 15)
        surface.DrawOutlinedRect(0, 0, sw, sh, 1)
        draw.SimpleText(label, "CW_Body", sw/2, sh/2, COL_TEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    btn.DoClick = onClick
    return btn
end

-- Normalize color tables: handles both { r=X, g=Y, b=Z } and { X, Y, Z }
local function NCol(c, fallbackR, fallbackG, fallbackB)
    if not c then return fallbackR or 150, fallbackG or 150, fallbackB or 150 end
    local r = c.r or c[1] or fallbackR or 150
    local g = c.g or c[2] or fallbackG or 150
    local b = c.b or c[3] or fallbackB or 150
    return r, g, b
end

local function MakeScrollbar(scroll, batColor)
    local sbar = scroll:GetVBar()
    sbar:SetWide(3)
    sbar.Paint = function(self, w, h)
        surface.SetDrawColor(0, 0, 0, 40)
        surface.DrawRect(0, 0, w, h)
    end
    sbar.btnUp.Paint   = function() end
    sbar.btnDown.Paint = function() end
    sbar.btnGrip.Paint = function(self, w, h)
        surface.SetDrawColor(batColor.r, batColor.g, batColor.b, 180)
        surface.DrawRect(0, 0, w, h)
    end
end

-- =====================================================
-- CLOSE HELPERS
-- =====================================================
local function CloseAllBatUI()
    if IsValid(CWCONFIRM)  then CWCONFIRM:Remove()  end
    if IsValid(CWTAGAPPLY) then CWTAGAPPLY:Remove() end
    if IsValid(CWTAGMGR)   then CWTAGMGR:Remove()   end
    if IsValid(activeDropdown) then
        activeDropdown:Remove()
        activeDropdown    = nil
        activeDropdownRow = nil
    end
end

local function CloseDropdown()
    if IsValid(activeDropdown) then
        activeDropdown:Remove()
        activeDropdown    = nil
        activeDropdownRow = nil
    end
end

local function RefreshRoster()
    net.Start("CW_RequestBattalionData")
    net.SendToServer()
end

-- =====================================================
-- POPUP BASE
-- =====================================================
local function MakePopupFrame(w, h, title, accentColor)
    local frame = vgui.Create("DFrame")
    frame:SetSize(w, h)
    frame:Center()
    frame:SetTitle("")
    frame:SetDraggable(true)
    frame:MakePopup()

    frame.Paint = function(self, fw, fh)
        surface.SetDrawColor(COL_BG)
        surface.DrawRect(0, 0, fw, fh)
        surface.SetDrawColor(COL_HEADER)
        surface.DrawRect(0, 0, fw, 42)
        surface.SetDrawColor(accentColor.r, accentColor.g, accentColor.b, 180)
        surface.DrawRect(0, 41, fw, 1)
        draw.SimpleText(title, "CW_Header", 14, 21, COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end

    local closeBtn = vgui.Create("DButton", frame)
    closeBtn:SetPos(w - 28, 11)
    closeBtn:SetSize(18, 18)
    closeBtn:SetText("✕")
    closeBtn:SetFont("CW_Small")
    closeBtn:SetTextColor(COL_SUBTEXT)
    closeBtn.Paint = function(self, bw, bh)
        if self:IsHovered() then
            draw.RoundedBox(3, 0, 0, bw, bh, Color(255, 255, 255, 15))
        end
    end
    closeBtn.DoClick = function() frame:Remove() end

    return frame
end

-- =====================================================
-- CONFIRM DIALOG
-- =====================================================
function ConfirmAction(message, onConfirm)
    if IsValid(CWCONFIRM) then CWCONFIRM:Remove() end
    local frame = MakePopupFrame(320, 124, "Confirm Action", COL_RED)
    CWCONFIRM = frame

    local basePaint = frame.Paint
    frame.Paint = function(self, w, h)
        basePaint(self, w, h)
        draw.SimpleText(message, "CW_Body", w/2, 72, COL_SUBTEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    MakeFlatBtn(frame, 10,  84, 145, 30, "Confirm", COL_RED, function()
        onConfirm()
        frame:Remove()
    end)
    MakeFlatBtn(frame, 165, 84, 145, 30, "Cancel", COL_BTN, function()
        frame:Remove()
    end)
end

-- =====================================================
-- TAG APPLY POPUP
-- =====================================================
function OpenTagApply(targetEntIndex, targetName, targetMember)
    if IsValid(CWTAGAPPLY) then CWTAGAPPLY:Remove() end
    if not batTags or #batTags == 0 then
        chat.AddText(COL_RED, "[Battalion] No tags exist. A CCMD must create tags first.")
        return
    end

    local rowH   = 44
    local frameH = math.Clamp(58 + #batTags * (rowH + 2) + 8, 120, 480)
    local frame  = MakePopupFrame(360, frameH, "Tags  —  " .. targetName, COL_ACCENT)
    CWTAGAPPLY = frame

    local scroll = vgui.Create("DScrollPanel", frame)
    scroll:SetPos(8, 50)
    scroll:SetSize(frame:GetWide() - 16, frameH - 58)
    MakeScrollbar(scroll, COL_ACCENT)

    for _, tag in ipairs(batTags) do
        local tc      = tag.color or { r = 200, g = 160, b = 50 }
        local tagName = tag.name
        local hasTag  = MemberHasTag(targetMember, tagName)

        local row = vgui.Create("DPanel", scroll)
        row:SetSize(scroll:GetWide() - 4, rowH)
        row:Dock(TOP)
        row:DockMargin(0, 2, 0, 0)
        row.Paint = function(self, w, h)
            surface.SetDrawColor(COL_ROW.r, COL_ROW.g, COL_ROW.b, COL_ROW.a)
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(tc.r, tc.g, tc.b, 180)
            surface.DrawRect(0, 0, 3, h)
            surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
            surface.DrawRect(0, h - 1, w, 1)
        end

        local pillW = math.max(60, #tagName * 7 + 16)
        local pill  = vgui.Create("DPanel", row)
        pill:SetPos(12, rowH/2 - 10)
        pill:SetSize(pillW, 20)
        pill.Paint = function(self, w, h)
            draw.RoundedBox(10, 0, 0, w, h, Color(tc.r, tc.g, tc.b, 40))
            surface.SetDrawColor(tc.r, tc.g, tc.b, 140)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText(tagName, "CW_Tag", w/2, h/2, Color(tc.r, tc.g, tc.b), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        local rowW     = scroll:GetWide() - 4
        local btnLabel = hasTag and "− Remove" or "+ Add"
        local btnColor = hasTag and COL_RED or COL_GREEN

        MakeFlatBtn(row, rowW - 80, rowH/2 - 13, 72, 26, btnLabel, btnColor, function()
            if hasTag then
                net.Start("CW_RemoveTag")
                    net.WriteUInt(targetEntIndex, 16)
                    net.WriteString(tagName)
                net.SendToServer()
            else
                net.Start("CW_AssignTag")
                    net.WriteUInt(targetEntIndex, 16)
                    net.WriteString(tagName)
                net.SendToServer()
            end
            frame:Remove()
            timer.Simple(0.3, RefreshRoster)
        end)
    end
end

-- =====================================================
-- TAG MANAGER
-- =====================================================
local function OpenTagManager()
    if IsValid(CWTAGMGR) then CWTAGMGR:Remove() end
    local frame = MakePopupFrame(460, 370, "Manage Tags", COL_ACCENT)
    CWTAGMGR = frame

    local secCreate = vgui.Create("DPanel", frame)
    secCreate:SetPos(10, 52)
    secCreate:SetSize(440, 132)
    secCreate.Paint = function(self, w, h)
        surface.SetDrawColor(COL_HEADER)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
        surface.DrawRect(0, h - 1, w, 1)
        draw.SimpleText("New Tag", "CW_Small", 10, 8, COL_SUBTEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    end

    local nameEntry = vgui.Create("DTextEntry", secCreate)
    nameEntry:SetPos(10, 24)
    nameEntry:SetSize(420, 28)
    nameEntry:SetFont("CW_Body")
    nameEntry:SetPlaceholderText("Tag name  e.g.  LOA · NCO · ARC Trooper")
    nameEntry.Paint = function(self, w, h)
        surface.SetDrawColor(25, 25, 30, 255)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 180)
        surface.DrawRect(0, h - 1, w, 1)
        self:DrawTextEntryText(COL_TEXT, COL_ACCENT, COL_TEXT)
    end

    local function MakeSlider(lbl, x, y, w, default)
        local lb = vgui.Create("DLabel", secCreate)
        lb:SetPos(x, y)
        lb:SetSize(14, 20)
        lb:SetText(lbl)
        lb:SetFont("CW_Small")
        lb:SetTextColor(COL_SUBTEXT)
        local sl = vgui.Create("DNumSlider", secCreate)
        sl:SetPos(x + 16, y)
        sl:SetSize(w - 16, 20)
        sl:SetMin(0)
        sl:SetMax(255)
        sl:SetDecimals(0)
        sl:SetValue(default)
        sl.Label:SetVisible(false)
        return sl
    end

    local rSlider = MakeSlider("R", 8,   58, 136, 200)
    local gSlider = MakeSlider("G", 152, 58, 136, 160)
    local bSlider = MakeSlider("B", 296, 58, 144, 50)

    local preview = vgui.Create("DPanel", secCreate)
    preview:SetPos(10, 86)
    preview:SetSize(420, 22)
    preview.Paint = function(self, w, h)
        local r = math.Clamp(math.Round(rSlider:GetValue()), 0, 255)
        local g = math.Clamp(math.Round(gSlider:GetValue()), 0, 255)
        local b = math.Clamp(math.Round(bSlider:GetValue()), 0, 255)
        surface.SetDrawColor(r, g, b, 40)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(r, g, b, 140)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("preview", "CW_Small", w/2, h/2, Color(r, g, b), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    local secExist = vgui.Create("DPanel", frame)
    secExist:SetPos(10, 196)
    secExist:SetSize(440, 112)
    secExist.Paint = function(self, w, h)
        surface.SetDrawColor(COL_HEADER)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
        surface.DrawRect(0, h - 1, w, 1)
        draw.SimpleText("Existing Tags  —  click to delete", "CW_Small", 10, 8, COL_SUBTEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    end

    local tagFlow = vgui.Create("DIconLayout", secExist)
    tagFlow:SetPos(8, 24)
    tagFlow:SetSize(424, 82)
    tagFlow:SetSpaceX(5)
    tagFlow:SetSpaceY(5)

    local function RefreshTagList()
        tagFlow:Clear()
        if not batTags or #batTags == 0 then
            local empty = vgui.Create("DLabel", tagFlow)
            empty:SetSize(200, 22)
            empty:SetText("No tags yet.")
            empty:SetFont("CW_Small")
            empty:SetTextColor(COL_SUBTEXT)
            return
        end
        for _, tag in ipairs(batTags) do
            local tc = tag.color or { r = 200, g = 160, b = 50 }
            local pill = vgui.Create("DButton", tagFlow)
            pill:SetSize(math.max(60, #tag.name * 7 + 28), 24)
            pill:SetText("")
            pill.Paint = function(self, w, h)
                draw.RoundedBox(10, 0, 0, w, h, Color(tc.r, tc.g, tc.b, self:IsHovered() and 80 or 30))
                surface.SetDrawColor(tc.r, tc.g, tc.b, self:IsHovered() and 220 or 120)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                draw.SimpleText("✕  " .. tag.name, "CW_Tag", w/2, h/2, Color(tc.r, tc.g, tc.b), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
            local tagName = tag.name
            pill.DoClick = function()
                net.Start("CW_ManageTag")
                    net.WriteString("delete")
                    net.WriteString(tagName)
                net.SendToServer()
                for i, t in ipairs(batTags) do
                    if t.name == tagName then table.remove(batTags, i) break end
                end
                RefreshTagList()
                timer.Simple(0.3, RefreshRoster)
            end
        end
    end
    RefreshTagList()

    MakeFlatBtn(frame, 10, 320, 440, 36, "+ Create Tag", COL_ACCENT, function()
        local name = nameEntry:GetValue()
        if not name or name:Trim() == "" then
            chat.AddText(COL_RED, "[Battalion] Enter a tag name first.")
            return
        end
        local r = math.Clamp(math.Round(rSlider:GetValue()), 0, 255)
        local g = math.Clamp(math.Round(gSlider:GetValue()), 0, 255)
        local b = math.Clamp(math.Round(bSlider:GetValue()), 0, 255)
        net.Start("CW_ManageTag")
            net.WriteString("create")
            net.WriteString(name:Trim())
            net.WriteUInt(r, 8)
            net.WriteUInt(g, 8)
            net.WriteUInt(b, 8)
        net.SendToServer()
        table.insert(batTags, { name = name:Trim(), color = { r = r, g = g, b = b } })
        nameEntry:SetValue("")
        RefreshTagList()
        timer.Simple(0.3, RefreshRoster)
    end)
end

-- =====================================================
-- INLINE DROPDOWN (right-click context menu)
-- Fixed: member data is passed directly, not matched by screen pos
-- =====================================================
local function OpenInlineDropdown(canvas, anchorPanel, member, mRankIdx, isSelf)
    if activeDropdownRow == anchorPanel then
        CloseDropdown()
        return
    end
    CloseDropdown()

    local entIndex = member.entIndex
    local name     = member.name

    local promoteRank = (CW and CW.CommandPermissions and CW.CommandPermissions.promote) or 13
    local kickRank    = (CW and CW.CommandPermissions and CW.CommandPermissions.kick)    or 16
    local tagRank     = (CW and CW.TagPermissionRank) or 8
    local subRegRank  = (CW and CW.SubRegimentRank) or 13
    local roleRank    = (CW and CW.RoleRank) or 8

    local options = {}
    -- Tags, sub-regiment, role: allowed on self and others
    if myRankIdx >= tagRank then
        table.insert(options, { label = "Add / Remove Tag",      col = COL_ACCENT, action = "tag" })
    end
    -- Only show sub-regiment if this battalion has any defined
    local bat = CW and CW.Battalions and CW.Battalions[myBattalion]
    local hasSubs = bat and bat.subRegiments and next(bat.subRegiments) ~= nil
    if myRankIdx >= subRegRank and hasSubs then
        table.insert(options, { label = "Set Sub-Regiment",      col = Color(100, 200, 235), action = "subreg" })
    end
    if myRankIdx >= roleRank then
        table.insert(options, { label = "Set Role",              col = Color(180, 100, 220), action = "role" })
    end
    -- Promote, demote, kick: NOT allowed on self
    if not isSelf then
        if myRankIdx >= promoteRank and mRankIdx < myRankIdx - 1 then
            table.insert(options, { label = "Promote",               col = COL_GREEN, action = "promote" })
        end
        if myRankIdx >= promoteRank and mRankIdx > 1 then
            table.insert(options, { label = "Demote",                col = COL_GOLD,  action = "demote" })
        end
        if myRankIdx >= kickRank then
            table.insert(options, { label = "Kick from Battalion",   col = COL_RED,   action = "kick" })
        end
    end

    if #options == 0 then return end

    local itemH  = 32
    local totalH = #options * itemH + 8
    local dropW  = anchorPanel:GetWide()

    local drop = vgui.Create("DPanel", canvas)
    drop:SetSize(dropW, 0)
    drop:SetZPos(10)
    drop.Paint = function(self, w, h)
        surface.SetDrawColor(COL_HEADER)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 60)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
    end

    local startTime = SysTime()
    local duration  = 0.10

    drop.Think = function(self)
        if not IsValid(anchorPanel) then self:Remove() return end
        local _, ay = anchorPanel:GetPos()
        drop:SetPos(0, ay + anchorPanel:GetTall())
        local t     = math.Clamp((SysTime() - startTime) / duration, 0, 1)
        local eased = 1 - (1 - t) * (1 - t)
        self:SetTall(math.Round(eased * totalH))
    end

    for i, opt in ipairs(options) do
        local item = vgui.Create("DButton", drop)
        item:SetPos(0, (i - 1) * itemH + 4)
        item:SetSize(dropW, itemH)
        item:SetText("")
        item.Paint = function(self, w, h)
            if self:IsHovered() then
                surface.SetDrawColor(opt.col.r, opt.col.g, opt.col.b, 25)
                surface.DrawRect(0, 0, w, h)
                surface.SetDrawColor(opt.col.r, opt.col.g, opt.col.b, 60)
                surface.DrawRect(0, 0, 2, h)
            end
            surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
            surface.DrawRect(0, h - 1, w, 1)
            draw.SimpleText(opt.label, "CW_Body", 14, h/2, self:IsHovered() and COL_TEXT or opt.col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end

        local action = opt.action

        item.DoClick = function()
            CloseDropdown()
            if action == "tag" then
                OpenTagApply(entIndex, name, member)
            elseif action == "subreg" then
                OpenSubRegimentPopup(entIndex, name, member)
            elseif action == "role" then
                OpenRolePopup(entIndex, name, member)
            elseif action == "promote" then
                net.Start("CW_BattalionAction")
                    net.WriteString("promote")
                    net.WriteUInt(entIndex, 16)
                net.SendToServer()
                timer.Simple(0.4, RefreshRoster)
            elseif action == "demote" then
                ConfirmAction("Demote " .. name .. "?", function()
                    net.Start("CW_BattalionAction")
                        net.WriteString("demote")
                        net.WriteUInt(entIndex, 16)
                    net.SendToServer()
                    timer.Simple(0.4, RefreshRoster)
                end)
            elseif action == "kick" then
                ConfirmAction("Kick " .. name .. " from battalion?", function()
                    net.Start("CW_BattalionAction")
                        net.WriteString("kick")
                        net.WriteUInt(entIndex, 16)
                    net.SendToServer()
                    timer.Simple(0.4, RefreshRoster)
                end)
            end
        end
    end

    activeDropdown    = drop
    activeDropdownRow = anchorPanel
end

-- =====================================================
-- SUB-REGIMENT POPUP
-- =====================================================
function OpenSubRegimentPopup(targetEntIndex, targetName, targetMember)
    local bat = CW and CW.Battalions and CW.Battalions[myBattalion]
    local subs = bat and bat.subRegiments or {}

    local subNames = {}
    for k in pairs(subs) do table.insert(subNames, k) end
    table.sort(subNames)

    if #subNames == 0 then
        chat.AddText(COL_RED, "[Battalion] No sub-regiments defined for this battalion.")
        return
    end

    local rowH   = 38
    local frameH = math.Clamp(58 + (#subNames + 1) * (rowH + 2) + 8, 120, 400)
    local frame  = MakePopupFrame(340, frameH, "Sub-Regiment  —  " .. targetName, Color(100, 200, 235))

    local scroll = vgui.Create("DScrollPanel", frame)
    scroll:SetPos(8, 50)
    scroll:SetSize(frame:GetWide() - 16, frameH - 58)
    MakeScrollbar(scroll, Color(100, 200, 235))

    local currentSub = targetMember.subRegiment or ""

    -- "None" option to clear
    local noneRow = vgui.Create("DButton", scroll)
    noneRow:Dock(TOP)
    noneRow:SetTall(rowH)
    noneRow:DockMargin(0, 2, 0, 0)
    noneRow:SetText("")
    local isNone = (currentSub == "")
    noneRow.Paint = function(self, w, h)
        surface.SetDrawColor(isNone and 40 or 20, isNone and 40 or 20, isNone and 45 or 25, 255)
        surface.DrawRect(0, 0, w, h)
        if self:IsHovered() then surface.SetDrawColor(255, 255, 255, 10); surface.DrawRect(0, 0, w, h) end
        surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
        surface.DrawRect(0, h - 1, w, 1)
        if isNone then
            surface.SetDrawColor(COL_GREEN.r, COL_GREEN.g, COL_GREEN.b, 200)
            surface.DrawRect(0, 0, 3, h)
        end
        draw.SimpleText("None (clear)", "CW_Body", 14, h/2, isNone and COL_GREEN or COL_SUBTEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    noneRow.DoClick = function()
        net.Start("CW_SetSubRegiment")
            net.WriteUInt(targetEntIndex, 16)
            net.WriteString("")
        net.SendToServer()
        frame:Remove()
        timer.Simple(0.4, RefreshRoster)
    end

    for _, subName in ipairs(subNames) do
        local sub = subs[subName]
        local sr, sg, sb = NCol(sub.color, 150, 150, 150)
        local isCurrent = (currentSub == subName)

        local row = vgui.Create("DButton", scroll)
        row:Dock(TOP)
        row:SetTall(rowH)
        row:DockMargin(0, 2, 0, 0)
        row:SetText("")
        row.Paint = function(self, w, h)
            surface.SetDrawColor(isCurrent and 35 or 20, isCurrent and 35 or 20, isCurrent and 40 or 25, 255)
            surface.DrawRect(0, 0, w, h)
            if self:IsHovered() then surface.SetDrawColor(255, 255, 255, 10); surface.DrawRect(0, 0, w, h) end
            surface.SetDrawColor(sr, sg, sb, isCurrent and 200 or 60)
            surface.DrawRect(0, 0, 3, h)
            surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
            surface.DrawRect(0, h - 1, w, 1)
            draw.SimpleText(subName, "CW_Body", 14, h/2, isCurrent and Color(sr, sg, sb) or COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            if isCurrent then
                draw.SimpleText("current", "CW_Small", w - 10, h/2, COL_GREEN, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            end
        end
        local sn = subName
        row.DoClick = function()
            net.Start("CW_SetSubRegiment")
                net.WriteUInt(targetEntIndex, 16)
                net.WriteString(sn)
            net.SendToServer()
            frame:Remove()
            timer.Simple(0.4, RefreshRoster)
        end
    end
end

-- =====================================================
-- ROLE POPUP
-- =====================================================
function OpenRolePopup(targetEntIndex, targetName, targetMember)
    local roles = CW and CW.Roles or {}

    local roleNames = {}
    for k in pairs(roles) do table.insert(roleNames, k) end
    table.sort(roleNames)

    if #roleNames == 0 then
        chat.AddText(COL_RED, "[Battalion] No roles defined in config.")
        return
    end

    local rowH   = 38
    local frameH = math.Clamp(58 + (#roleNames + 1) * (rowH + 2) + 8, 120, 400)
    local frame  = MakePopupFrame(340, frameH, "Role  —  " .. targetName, Color(180, 100, 220))

    local scroll = vgui.Create("DScrollPanel", frame)
    scroll:SetPos(8, 50)
    scroll:SetSize(frame:GetWide() - 16, frameH - 58)
    MakeScrollbar(scroll, Color(180, 100, 220))

    local currentRole = targetMember.role or ""

    -- "None" option
    local noneRow = vgui.Create("DButton", scroll)
    noneRow:Dock(TOP)
    noneRow:SetTall(rowH)
    noneRow:DockMargin(0, 2, 0, 0)
    noneRow:SetText("")
    local isNone = (currentRole == "")
    noneRow.Paint = function(self, w, h)
        surface.SetDrawColor(isNone and 40 or 20, isNone and 40 or 20, isNone and 45 or 25, 255)
        surface.DrawRect(0, 0, w, h)
        if self:IsHovered() then surface.SetDrawColor(255, 255, 255, 10); surface.DrawRect(0, 0, w, h) end
        surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
        surface.DrawRect(0, h - 1, w, 1)
        if isNone then
            surface.SetDrawColor(COL_GREEN.r, COL_GREEN.g, COL_GREEN.b, 200)
            surface.DrawRect(0, 0, 3, h)
        end
        draw.SimpleText("None (clear)", "CW_Body", 14, h/2, isNone and COL_GREEN or COL_SUBTEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    noneRow.DoClick = function()
        net.Start("CW_SetRole")
            net.WriteUInt(targetEntIndex, 16)
            net.WriteString("")
        net.SendToServer()
        frame:Remove()
        timer.Simple(0.4, RefreshRoster)
    end

    for _, roleName in ipairs(roleNames) do
        local roleCfg = roles[roleName]
        local rr, rg, rb = NCol(roleCfg.color, 150, 150, 150)
        local isCurrent = (currentRole == roleName)

        local row = vgui.Create("DButton", scroll)
        row:Dock(TOP)
        row:SetTall(rowH)
        row:DockMargin(0, 2, 0, 0)
        row:SetText("")
        row.Paint = function(self, w, h)
            surface.SetDrawColor(isCurrent and 35 or 20, isCurrent and 35 or 20, isCurrent and 40 or 25, 255)
            surface.DrawRect(0, 0, w, h)
            if self:IsHovered() then surface.SetDrawColor(255, 255, 255, 10); surface.DrawRect(0, 0, w, h) end
            surface.SetDrawColor(rr, rg, rb, isCurrent and 200 or 60)
            surface.DrawRect(0, 0, 3, h)
            surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
            surface.DrawRect(0, h - 1, w, 1)
            draw.SimpleText(roleName, "CW_Body", 14, h/2, isCurrent and Color(rr, rg, rb) or COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            if isCurrent then
                draw.SimpleText("current", "CW_Small", w - 10, h/2, COL_GREEN, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
            end
        end
        local rn = roleName
        row.DoClick = function()
            net.Start("CW_SetRole")
                net.WriteUInt(targetEntIndex, 16)
                net.WriteString(rn)
            net.SendToServer()
            frame:Remove()
            timer.Simple(0.4, RefreshRoster)
        end
    end
end

-- =====================================================
-- REBUILD ROWS
-- =====================================================
local function RebuildRows(scrollCanvas, batColor)
    if not IsValid(scrollCanvas) then return end
    scrollCanvas:Clear()
    CloseDropdown()

    if not batData or #batData == 0 then
        local lbl = vgui.Create("DLabel", scrollCanvas)
        lbl:SetText("No battalion members found.")
        lbl:SetFont("CW_Body")
        lbl:SetTextColor(COL_SUBTEXT)
        lbl:Dock(TOP)
        lbl:DockMargin(10, 10, 0, 0)
        return
    end

    local ROW_H = 52

    for i, member in ipairs(batData) do
        local mRankIdx = GetRankIndex(member.rank or "")
        local isSelf   = member.steamID == LocalPlayer():SteamID()
        local isAlt    = (i % 2 == 0)
        local tagCount = member.tags and #member.tags or 0

        local row = vgui.Create("DButton", scrollCanvas)
        row:SetTall(ROW_H)
        row:Dock(TOP)
        row:SetText("")

        -- FIX: Use DoRightClick directly on the row panel
        -- This ensures the correct member is always targeted
        -- Allow self for tags/role/subreg but dropdown filters out promote/demote/kick
        row.DoRightClick = function()
            OpenInlineDropdown(scrollCanvas, row, member, mRankIdx, isSelf)
        end

        row.Paint = function(self, w, h)
            local isActive = (activeDropdownRow == self)

            if self:IsHovered() or isSelf or isActive then
                surface.SetDrawColor(COL_HOVER.r, COL_HOVER.g, COL_HOVER.b, isActive and 28 or COL_HOVER.a)
                surface.DrawRect(0, 0, w, h)
            else
                local bg = isAlt and COL_ROW or COL_ROW_ALT
                surface.SetDrawColor(bg.r, bg.g, bg.b, bg.a)
                surface.DrawRect(0, 0, w, h)
            end

            if isSelf then
                surface.SetDrawColor(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 200)
                surface.DrawRect(0, 0, 2, h)
            end

            if isActive then
                surface.SetDrawColor(batColor.r, batColor.g, batColor.b, 200)
                surface.DrawRect(0, 0, 2, h)
            end

            surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
            surface.DrawRect(0, h - 1, w, 1)

            -- Online dot
            local dotCol = member.online and COL_GREEN or COL_SUBTEXT
            draw.RoundedBox(99, 10, h/2 - 4, 8, 8, dotCol)

            -- Rank badge
            local rankCol = mRankIdx >= 19 and COL_GOLD or batColor
            surface.SetDrawColor(rankCol.r, rankCol.g, rankCol.b, 30)
            surface.DrawRect(26, h/2 - 10, 56, 20)
            surface.SetDrawColor(rankCol.r, rankCol.g, rankCol.b, 80)
            surface.DrawOutlinedRect(26, h/2 - 10, 56, 20, 1)
            draw.SimpleText(member.rank or "?", "CW_Small", 54, h/2, rankCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

            -- Name
            local nameCol = isSelf and Color(100, 180, 255) or COL_TEXT
            draw.SimpleText(member.name or "Unknown", "CW_Body", 92, h/2 - (((member.subRegiment or "") ~= "" or (member.role or "") ~= "") and 6 or 0), nameCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

            -- Sub-regiment / role subtitle
            local subtitle = {}
            if member.subRegiment and member.subRegiment ~= "" then
                table.insert(subtitle, member.subRegiment)
            end
            if member.role and member.role ~= "" then
                table.insert(subtitle, member.role)
            end
            if #subtitle > 0 then
                draw.SimpleText(table.concat(subtitle, "  •  "), "CW_Small", 92, h/2 + 7, COL_SUBTEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end

            -- Tags on the right
            if tagCount > 0 then
                local totalTagW = 0
                for _, tag in ipairs(member.tags) do
                    totalTagW = totalTagW + math.max(50, #tag.name * 7 + 18) + 5
                end
                local tx = w - totalTagW - 10
                for _, tag in ipairs(member.tags) do
                    local tc = tag.color or { r = 200, g = 160, b = 50 }
                    local tw = math.max(50, #tag.name * 7 + 18)
                    draw.RoundedBox(10, tx, h/2 - 10, tw, 20, Color(tc.r, tc.g, tc.b, 35))
                    surface.SetDrawColor(tc.r, tc.g, tc.b, 120)
                    surface.DrawOutlinedRect(tx, h/2 - 10, tw, 20, 1)
                    draw.SimpleText(tag.name, "CW_Tag", tx + tw/2, h/2, Color(tc.r, tc.g, tc.b), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                    tx = tx + tw + 5
                end
            end
        end
    end
end

-- =====================================================
-- MAIN PANEL
-- =====================================================
local function BuildBattalionPanel(container)
    container:Clear()
    CloseAllBatUI()
    mainContainer = container

    local client = LocalPlayer()
    if not IsValid(client) then return end

    local char = client:GetCharacter()
    if not char then
        local lbl = vgui.Create("DLabel", container)
        lbl:SetText("No character loaded.")
        lbl:SetFont("CW_Body")
        lbl:SetTextColor(COL_SUBTEXT)
        lbl:Dock(TOP)
        lbl:DockMargin(10, 10, 10, 0)
        return
    end

    myBattalion  = CharGet(char, "battalion", "")
    local myRank = CharGet(char, "rank", "CR")
    myRankIdx    = GetRankIndex(myRank)

    if not myBattalion or myBattalion == "" then
        local lbl = vgui.Create("DLabel", container)
        lbl:SetText("You are not assigned to a battalion.")
        lbl:SetFont("CW_Body")
        lbl:SetTextColor(COL_SUBTEXT)
        lbl:Dock(TOP)
        lbl:DockMargin(10, 10, 10, 0)
        return
    end

    local batDisplayName = GetBattalionName(myBattalion)
    local batColor       = GetBattalionColor(myBattalion)

    -- Outer
    local outerBg = vgui.Create("DPanel", container)
    outerBg:Dock(FILL)
    outerBg.Paint = function(self, w, h)
        surface.SetDrawColor(COL_BG)
        surface.DrawRect(0, 0, w, h)
    end

    -- Header
    local header = vgui.Create("DPanel", outerBg)
    header:Dock(TOP)
    header:SetTall(50)
    header.Paint = function(self, w, h)
        surface.SetDrawColor(COL_HEADER)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(batColor.r, batColor.g, batColor.b, 160)
        surface.DrawRect(0, h - 1, w, 1)
        draw.SimpleText(batDisplayName:upper(), "CW_Title", 18, h/2, COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        draw.SimpleText("Rank: " .. myRank, "CW_Small", w - 110, h/2, COL_SUBTEXT, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end

    -- Manage Tags button
    local manageBtn = vgui.Create("DButton", header)
    manageBtn:SetSize(90, 24)
    manageBtn:SetText("")
    manageBtn.Paint = function(self, w, h)
        surface.SetDrawColor(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, self:IsHovered() and 40 or 20)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, self:IsHovered() and 160 or 80)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        draw.SimpleText("Manage Tags", "CW_Small", w/2, h/2, COL_ACCENT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    manageBtn.DoClick = function() OpenTagManager() end
    header.PerformLayout = function(self, w, h)
        manageBtn:SetPos(w - 100, h/2 - 12)
    end

    -- Column headers
    local colHdr = vgui.Create("DPanel", outerBg)
    colHdr:Dock(TOP)
    colHdr:SetTall(26)
    colHdr.Paint = function(self, w, h)
        surface.SetDrawColor(0, 0, 0, 55)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(COL_DIVIDER.r, COL_DIVIDER.g, COL_DIVIDER.b, COL_DIVIDER.a)
        surface.DrawRect(0, h - 1, w, 1)
        draw.SimpleText("RANK", "CW_Small", 26,     h/2, COL_SUBTEXT, TEXT_ALIGN_LEFT,  TEXT_ALIGN_CENTER)
        draw.SimpleText("NAME", "CW_Small", 92,     h/2, COL_SUBTEXT, TEXT_ALIGN_LEFT,  TEXT_ALIGN_CENTER)
        draw.SimpleText("TAGS", "CW_Small", w - 10, h/2, COL_SUBTEXT, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
    end

    -- Scroll list
    local scroll = vgui.Create("DScrollPanel", outerBg)
    scroll:Dock(FILL)
    MakeScrollbar(scroll, batColor)

    -- Request data
    net.Start("CW_RequestBattalionData")
    net.SendToServer()

    net.Receive("CW_BattalionData", function()
        batData = net.ReadTable()
        batTags = net.ReadTable()
        local serverRankIdx = net.ReadUInt(8)
        myRankIdx = serverRankIdx

        if IsValid(scroll) then
            RebuildRows(scroll:GetCanvas(), batColor)
        end
    end)
end

-- =====================================================
-- NET: Action feedback
-- =====================================================
net.Receive("CW_BattalionActionResponse", function()
    local status  = net.ReadString()
    local message = net.ReadString()
    chat.AddText(status == "success" and COL_GREEN or COL_RED, "[Battalion] " .. message)
end)

-- =====================================================
-- HELIX HOOKS
-- =====================================================
function PLUGIN:CreateMenuButtons(tabs)
    tabs["Battalion"] = {
        Create = function(self, container)
            BuildBattalionPanel(container)
        end,
        OnSelected = function(self, panel)
            BuildBattalionPanel(panel)
        end
    }
    if ix.lang and ix.lang.AddTable then
        ix.lang.AddTable("english", { Battalion = "Battalion" })
    end
end

hook.Add("OnContextMenuClose", "CW_CloseAll", function()
    CloseAllBatUI()
end)

hook.Add("ixMenuClosed", "CW_CloseAllMenu", function()
    CloseAllBatUI()
end)