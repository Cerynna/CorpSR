--[[--------------------------------------------------------------------------
    CorpSR - vue « Mes SR »

    Regles du 02/01/2027 : les SR se posent session par session. En haut,
    la session (celles ouvertes qui prennent des SR ; celles deja
    verrouillees se consultent), puis une case par SR qu elle permet, sur
    n importe quels objets de n importe quels raids. On gagne les points
    d un SR quand l objet tombe et qu on est dans le raid.
    La liste : tous les objets connus de la guilde (appris en tombant, ou
    ajoutes par n importe qui : glisser un objet sur « + Objet », ou taper
    son numero), filtres par raid et par recherche.
    Clic gauche : un SR de plus sur l objet ; clic droit : un de moins ;
    clic sur une case de SR : la vider. Points en cours et en reserve sur
    chaque objet. Les SR des autres ne se montrent qu apres le verrouillage.
----------------------------------------------------------------------------]]

local _, ns = ...
local L = ns.L
local UI = ns.UI
local J = ns.Journal

ns.ui = ns.ui or {}
local V = { group = "*", query = "" }
local MAX_SLOTS = 10   -- une case par SR permis dans la session (10 au plus)
local SLOTS_Y = -58    -- premiere rangee de cases, sous la session

-- groupes d objets (un par raid) encore suivis
local function groups()
    local out = {}
    for _, r in ipairs(ns.Raids()) do out[#out + 1] = r end
    return out
end

-- boss d un raid, dans l ordre de ses objets (import de Dungeon Journal)
local function bossesOf(r)
    local out, seen = {}, {}
    for _, i in ipairs(r.list) do
        local b = r.boss and r.boss[i]
        if b and not seen[b] then
            seen[b] = true
            out[#out + 1] = b
        end
    end
    return out
end

-- filtre « raid » ou « raid|boss » -> cle du raid, boss (ou nil)
local function splitGroup(v)
    local k, b = tostring(v):match("^(.-)|(.+)$")
    if k then return k, b end
    return v, nil
end

-- groupe d un objet (le premier qui le contient)
local function groupOf(st, item)
    for _, k in ipairs(st.raidOrder) do
        local r = st.raids[k]
        if not r.gone and r.items[item] then return r end
    end
    return nil
end

--- La session choisie en haut ; par defaut, la prochaine ou l on peut encore
-- poser des SR, sinon la derniere verrouillee. nil : aucune n en prend.
function V.Session()
    local free, locked = ns.Distrib.SRSessions()
    for _, list in ipairs({ free, locked }) do
        for _, s in ipairs(list) do
            if s.id == ns.ui.mine then return s end
        end
    end
    return free[1] or locked[#locked]
end

-- SR des autres (apres le verrouillage) : [itemID] = { cles }
local function guildSR(st, s)
    local out = {}
    for p, items in pairs(J.SRs(st, s, ns.Week())) do
        for _, i in ipairs(items) do
            out[i] = out[i] or {}
            table.insert(out[i], p)
        end
    end
    return out
end

local function mine(st, s)
    local list = {}
    for i, v in ipairs(s and J.SR(st, s, ns.Me(), ns.Week()) or {}) do list[i] = v end
    return list
end

--- Change ses SR dans la session choisie : delta +1 (ajoute item) ou -1 (en
-- retire un).
function V.Change(item, delta)
    if not ns.InGuild() then return ns.Panel.Notice(L.MINE_NOT_GUILD, true) end
    local st, s = ns.State(), V.Session()
    if not s then return ns.Panel.Notice(L.MINE_NO_SESSION, true) end
    if J.Locked(st, s) then return ns.Panel.Notice(s.nsr and L.MINE_S_FROZEN or L.MINE_LOCKED, true) end
    local list = mine(st, s)
    if delta > 0 then
        local max = J.MaxSR(st, s)
        if #list >= max then return ns.Panel.Notice(L.MINE_FULL:format(max), true) end
        if not st.cfg.dbl then
            for _, i in ipairs(list) do
                if i == item then return ns.Panel.Notice(L.MINE_NODBL, true) end
            end
        end
        list[#list + 1] = item
    else
        local found
        for x = #list, 1, -1 do
            if list[x] == item and not found then
                table.remove(list, x)
                found = true
            end
        end
        if not found then return end
    end
    local ok, why = ns.WriteSR(s, list)
    if not ok then return ns.Panel.Notice(L.WRITE_FAILED:format(tostring(why)), true) end
    ns.Panel.Notice(ns.demo and L.MINE_SAVED_DEMO or L.MINE_SAVED)
end

--- Ajoute un objet a la liste de la guilde (ouvert a tous) : dans le groupe
-- choisi, sinon dans l instance de raid ou l on est, sinon « a la main ».
-- ajout d un objet (Raid.AddItem : sans raid a creer) et son message
local ADD_WHY = { bad = "RAIDS_BAD_ID", guild = "MINE_NOT_GUILD", known = "MINE_KNOWN" }
function V.AddItem(id, group)
    local gk = splitGroup(V.group)
    local ok, why = ns.Raid.AddItem(id, group or ((gk ~= "*") and gk or nil))
    if ok then return ns.Panel.Notice(L.MINE_ADDED), true end
    if ADD_WHY[why] then return ns.Panel.Notice(L[ADD_WHY[why]], why ~= "known") end
    return ns.Panel.Notice(L.WRITE_FAILED:format(tostring(why)), true)
end

local function buildRow(list)
    local r = UI.Row(list)
    r.icon = UI.Icon(r, 18)
    r.icon:SetPoint("LEFT", 4, 0)
    r.cols = UI.Columns(r, {
        { "pad", 24 }, { "name" }, { "raid", 110 }, { "mine", 50, "CENTER" }, { "pts", 56, "RIGHT" },
        { "state", 70, "RIGHT" }, { "guild", 44, "RIGHT" },
    })
    r:SetScript("OnClick", function(self, button)
        V.Change(self.d.item, (button == "RightButton") and -1 or 1)
    end)
    r:SetScript("OnEnter", function(self)
        local d = self.d
        local lines = { { L.TIP_POINTS:format(d.pts), 1, 0.82, 0.25 } }
        if d.boss then
            lines[#lines + 1] = { L.TIP_BOSS:format(d.boss, d.group and ns.RaidName(d.group) or ""), 0.85, 0.85, 0.85 }
        end
        if d.mine > 0 then lines[#lines + 1] = L.TIP_MINE:format(d.mine) end
        if d.locked then
            local names = {}
            for _, p in ipairs(d.who or {}) do names[#names + 1] = ns.ColorName(p) end
            lines[#lines + 1] = (#names > 0) and L.TIP_WHO:format(table.concat(names, ", ")) or L.TIP_NOBODY
        else
            lines[#lines + 1] = { L.TIP_HIDDEN, 0.6, 0.6, 0.6 }
        end
        lines[#lines + 1] = { L.TIP_DROP_RULE, 0.6, 0.6, 0.6 }
        lines[#lines + 1] = { L.TIP_CLICK, 0.6, 0.6, 0.6 }
        UI.Tip(self, nil, lines, d.item)
    end)
    r:SetScript("OnLeave", UI.HideTip)
    return r
end

local function updateRow(r, d, index)
    r.d = d
    r:Shade(index, d.mine > 0)
    r.icon:SetItem(d.item)
    r.cols.name:SetText(ns.ItemText(d.item))
    r.cols.raid:SetText(UI.Hex("dim") .. (d.boss or (d.group and ns.RaidName(d.group)) or "") .. "|r")
    r.cols.mine:SetText(d.mine > 0 and (UI.Hex("accent") .. "SR ×" .. d.mine .. "|r") or "")
    r.cols.pts:SetText(d.pts > 0 and (UI.Hex("gold") .. L.PTS:format(d.pts) .. "|r") or UI.Hex("dim") .. "0|r")
    if d.mine > 0 then
        r.cols.state:SetText(UI.Hex("good") .. L.STATE_CURRENT .. "|r")
    elseif d.pts > 0 then
        r.cols.state:SetText(UI.Hex("dim") .. L.STATE_RESERVE .. "|r")
    else
        r.cols.state:SetText("")
    end
    r.cols.guild:SetText(d.locked and (#(d.who or {}) > 0 and L.SR_COUNT:format(#d.who) or "") or "")
end

local function idBox(parent, width, onEnter)
    return UI.Field(parent, width, { placeholder = L.RAIDS_ID, numeric = true, max = 8, onEnter = onEnter })
end

local layoutSlots

local function build(parent)
    local f = CreateFrame("Frame", nil, parent)
    V.frame = f
    -- ligne 1 : filtre par raid, recherche, ajouter un objet
    local group = UI.Cycle(f, 170, function()
        local out = { { "*", L.GROUP_ALL } }
        for _, r in ipairs(groups()) do
            out[#out + 1] = { r.key, ns.RaidName(r) }
            -- ses boss juste dessous (objets importes de Dungeon Journal)
            for _, b in ipairs(bossesOf(r)) do
                out[#out + 1] = { r.key .. "|" .. b, "   " .. UI.Hex("dim") .. "›|r " .. b }
            end
        end
        return out
    end, function() return V.group end, function(v)
        V.group = v
        ns.Panel.Refresh()
    end)
    group:SetPoint("TOPLEFT", 0, 0)
    group.tip = { L.RAID, { L.CYCLE_TIP } }
    f.group = group

    local search = UI.Search(f, 150, function(text)
        V.query = text
        if f:IsShown() then ns.Panel.Refresh() end
    end)
    search:SetPoint("TOPLEFT", group, "TOPRIGHT", 6, -1)

    local add = UI.Button(f, L.MINE_ADD, 84)
    add:SetPoint("TOPLEFT", search, "TOPRIGHT", 6, 1)
    local function dropped()
        if not GetCursorInfo then return end
        local kind, id = GetCursorInfo()
        if kind == "item" and type(id) == "number" and not ns.issecret(id) then
            if ClearCursor then ClearCursor() end
            V.AddItem(id)
        end
    end
    add:SetScript("OnReceiveDrag", dropped)
    add:SetScript("OnClick", dropped)
    add.tip = { L.MINE_ADD, { L.MINE_ADD_TIP } }
    f.add = add
    local num = idBox(f, 104, V.AddItem)
    num:SetPoint("LEFT", add, "RIGHT", 4, 0)
    f.num = num

    -- ligne 2 : la session ou l on pose ses SR
    local slabel = UI.Text(f, "GameFontNormal")
    slabel:SetPoint("TOPLEFT", 2, -33)
    slabel:SetPoint("TOPRIGHT", f, "TOPLEFT", 70, -33)
    slabel:SetHeight(16)
    slabel:SetText(L.TAB_SESSION)
    local session = UI.Select(f, 340, function()
        local out = {}
        for _, list in ipairs({ ns.Distrib.SRSessions() }) do
            for _, s in ipairs(list) do out[#out + 1] = { s.id, ns.SessionChoice(s) } end
        end
        if #out == 0 then out[1] = { false, UI.Hex("dim") .. L.NO_SESSION .. "|r" } end
        return out
    end, function()
        local s = V.Session()
        return s and s.id or false
    end, function(id)
        ns.ui.mine = id or nil
        ns.Panel.Refresh()
    end)
    session:SetPoint("TOPLEFT", 72, -29)
    session.tip = { L.TAB_SESSION, { L.MINE_PICK_TIP } }
    f.session = session

    -- ligne 3 : mes SR dans cette session, puis leur etat
    local label = UI.Text(f, "GameFontNormal")
    label:SetPoint("TOPLEFT", 2, -64)
    label:SetPoint("TOPRIGHT", f, "TOPLEFT", 70, -64)
    label:SetHeight(16)
    label:SetText(L.MY_SR)

    f.slots = {}
    for s = 1, MAX_SLOTS do
        local b = UI.Button(f, "", 150)
        b:SetHeight(26)
        b:SetPoint("TOPLEFT", 72 + (s - 1) * 154, SLOTS_Y)
        b.icon = UI.Icon(b, 18)
        b.icon:SetPoint("LEFT", 4, 0)
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", 26, 0)
        b.label:SetPoint("RIGHT", -4, 0)
        b.label:SetJustifyH("LEFT")
        b:SetScript("OnClick", function(self)
            if self.item then V.Change(self.item, -1) end
        end)
        f.slots[s] = b
    end

    -- etat de la session : sa ligne, sous les cases
    local state = UI.Text(f, "GameFontNormalSmall")
    state:SetHeight(16)
    f.state = state

    local list = UI.List(f, 22, buildRow, updateRow)
    f.list = list
    f:SetScript("OnSizeChanged", function(self)
        if self.nSlots then layoutSlots(self, self.nSlots) end
    end)
    return f
end

-- Une case par SR permis, dans la largeur qui reste : au moins 120 px par
-- case, sinon une rangee de plus (rangees equilibrees) ; la ligne d etat et
-- la liste descendent d autant.
function layoutSlots(f, n)
    f.nSlots = n
    local W = f:GetWidth() or 0
    if W <= 0 then W = 624 end
    local key = n .. ":" .. math.floor(W)
    if f.slotsLaid == key then return end
    f.slotsLaid = key
    local fit = math.max(1, math.floor((W - 72 + 4) / 124))
    local rows = math.max(1, math.ceil(n / fit))
    local perRow = math.max(1, math.ceil(n / rows))
    local w = math.floor(math.min(150, (W - 72 - 4 * (perRow - 1)) / perRow))
    for s, b in ipairs(f.slots) do
        local row, col = math.floor((s - 1) / perRow), (s - 1) % perRow
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 72 + col * (w + 4), SLOTS_Y - row * 30)
    end
    local y = SLOTS_Y - rows * 30 - 1
    f.state:ClearAllPoints()
    f.state:SetPoint("TOPLEFT", 72, y)
    f.state:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, y)
    f.list:ClearAllPoints()
    f.list:SetPoint("TOPLEFT", 0, y - 18)
    f.list:SetPoint("BOTTOMRIGHT", 0, 0)
end

local function refresh(f)
    f.group:Update()
    f.session:Update()
    local st, session = ns.State(), V.Session()
    local locked = session and J.Locked(st, session)
    local my = mine(st, session)
    local nsr = session and J.MaxSR(st, session) or 0
    if not ns.InGuild() then
        f.state:SetText(UI.Hex("bad") .. L.MINE_NOT_GUILD .. "|r")
    elseif not session then
        f.state:SetText(UI.Hex("dim") .. L.MINE_NO_SESSION .. "|r")
    elseif locked then
        f.state:SetText(L.MINE_S_LOCKED:format(ns.Date(locked)))
    else
        f.state:SetText(L.MINE_S_OPEN:format(#my, nsr))
    end
    for _, b in ipairs(f.slots) do b:Hide() end
    layoutSlots(f, math.min(nsr, MAX_SLOTS))
    for s = 1, math.min(nsr, MAX_SLOTS) do
        local b = f.slots[s]
        local item = my[s]
        b.item = (not locked) and item or nil
        if item then
            b.icon:SetItem(item)
            b.icon:Show()
            -- objet deja gagne cette semaine : le SR est consomme
            if J.SRWon(st, session, ns.Me(), item, ns.Week()) then
                b:SetLabel(UI.Hex("good") .. (ns.Item(item) or ("#" .. item)) .. "|r")
                b.tip = { L.SLOT_FULL, { L.SLOT_WON }, item = item }
            else
                b:SetLabel(ns.ItemText(item))
                b.tip = { L.SLOT_FULL, { { locked and L.MINE_S_FROZEN or L.SLOT_CLICK, 0.6, 0.6, 0.6 } }, item = item }
            end
        else
            b.icon:Hide()
            b:SetLabel(UI.Hex("dim") .. L.SLOT_EMPTY:format(s) .. "|r")
            b.tip = { L.SLOT_EMPTY:format(s), { L.TIP_CLICK } }
        end
        b:Show()
    end

    -- objets : ceux des groupes, plus ceux deja reserves (les miens, et
    -- ceux des autres une fois verrouille)
    local counts = {}
    for _, i in ipairs(my) do counts[i] = (counts[i] or 0) + 1 end
    local who = locked and guildSR(st, session) or {}
    local seen, rows = {}, {}
    local gk, gb = splitGroup(V.group)
    local function add(item, g, order)
        if seen[item] then return end
        seen[item] = true
        if gk ~= "*" and (not g or g.key ~= gk) then return end
        local boss = ns.BossOf(item)
        if gb and boss ~= gb then return end
        local name = ns.Item(item) or ""
        if V.query ~= "" and not name:lower():find(V.query, 1, true)
            and not (boss and boss:lower():find(V.query, 1, true)) then return end
        rows[#rows + 1] = {
            item = item, group = g, boss = boss, order = order, mine = counts[item] or 0,
            pts = J.Points(st, ns.Me(), item), locked = locked ~= nil, who = who[item],
        }
    end
    local order = 0
    for _, i in ipairs(my) do
        order = order + 1
        add(i, groupOf(st, i), order)
    end
    for _, r in ipairs(groups()) do
        for _, i in ipairs(r.list) do
            order = order + 1
            add(i, r, order)
        end
    end
    for i in pairs(who) do
        order = order + 1
        add(i, groupOf(st, i), order)
    end
    table.sort(rows, function(a, b)
        if (a.mine > 0) ~= (b.mine > 0) then return a.mine > 0 end
        if a.pts ~= b.pts then return a.pts > b.pts end
        return a.order < b.order
    end)
    f.list.emptyText:SetText(L.MINE_NO_ITEMS)
    f.list:SetData(rows, true)
end

ns.RegisterView({
    key = "mine", order = 1,
    label = function() return L.TAB_MINE end,
    build = build, refresh = refresh,
})
ns.MineView = V
