--[[--------------------------------------------------------------------------
    CorpSR - « !SR » en MP : un joueur sans CorpSR pose ses SR

    Demande du 16/10, precisee le 17/10 : c est surtout pour les pickups
    (PU, hors guilde), pour ne pas les obliger a installer l addon ; un
    membre de la guilde sans l addon peut aussi s en servir. Le joueur
    chuchote a un officier (un membre qui a le droit « session ») :
        !SR [objet1] [objet2]
    avec des liens d objets, colles ou separes, ou leurs numeros. Le CorpSR
    de l officier inscrit ces SR pour lui (ecriture « sr » avec p = le
    joueur, cle tiree de son GUID ; pn = son nom s il est hors guilde, pour
    que toute la guilde l affiche), avec les regles de la session : nombre
    de SR, double SR, verrouillage. Les PU suivent exactement les memes
    regles que la guilde. « !SR » seul : la reponse redonne ses SR.
    Plusieurs sessions prennent des SR (02/01) : « !SR1 [objet] » pour la
    premiere, « !SR2 [objet] » pour la deuxieme ; sans numero, la reponse
    en donne la liste.
    Le jeu interdit a un addon d envoyer un MP : une petite fenetre montre
    le resultat et un bouton securise « Repondre » prepare la reponse
    (le clic de l officier l envoie). Le texte d un MP peut etre secret en
    instance : alors rien n est lu.
----------------------------------------------------------------------------]]

local _, ns = ...
local L = ns.L
local UI = ns.UI
local J = ns.Journal

local X = {}
ns.WhisperSR = X

local reply = ns.NewSecureMacro("CorpSRReplyButton")
local win
X.queue = {}   -- demandes a qui repondre : { name, target, text, line }

--- Les objets d un message « !SR ... » (liens, ou numeros) et le numero de la
-- session (« !SR2 », un ou deux chiffres, ou nil) ; nil si ce n est pas une
-- commande « !SR ».
function X.Parse(msg)
    if type(msg) ~= "string" or ns.issecret(msg) then return nil end
    local cmd, rest = msg:match("^%s*(!%a+)(.*)$")
    if not cmd or cmd:lower() ~= "!sr" then return nil end
    local nth = rest:match("^%s*(%d%d?)%s*$") or rest:match("^%s*(%d%d?)%D")
    if nth then rest = rest:gsub("^%s*%d+", "", 1) end
    local items = {}
    for id in rest:gmatch("item:(%d+)") do items[#items + 1] = tonumber(id) end
    if #items == 0 then
        for n in rest:gmatch("%d+") do
            local id = tonumber(n)
            if id and id >= 1 and id <= 10000000 then items[#items + 1] = id end
        end
    end
    while #items > 10 do table.remove(items) end
    return items, tonumber(nth)
end

local function itemList(items)
    local out = {}
    for _, i in ipairs(items or {}) do
        local name, link = ns.Item(i)
        out[#out + 1] = link or name or ("#" .. i)
    end
    return (#out > 0) and table.concat(out, ", ") or L.WSR_NONE
end

local function short(text, cmd)
    local macro = cmd .. text
    if #macro > 255 then macro = (cmd .. text:gsub("|c%x+|H.-|h(.-)|h|r", "%1")):sub(1, 255) end
    return macro
end

------------------------------------------------------------------------------
-- Fenetre : la derniere demande, et le bouton « Repondre »
------------------------------------------------------------------------------

local function build()
    win = CreateFrame("Frame", "CorpSRWhisperWindow", UIParent)
    win:SetSize(360, 96)
    win:SetPoint("TOP", 0, -220)
    win:SetFrameStrata("DIALOG")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(self) self:StartMoving() end)
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI.Skin(win, "bg", 0.97)
    local title = UI.Title(win, "|cffd65cffCorp|r|cffffd100SR|r  ·  " .. L.WSR_TITLE, 13)
    title:SetPoint("TOPLEFT", 8, -6)
    title:SetPoint("TOPRIGHT", -30, -6)
    title:SetHeight(16)
    local close = UI.Button(win, "×", 20, function() X.Next() end)
    close:SetPoint("TOPRIGHT", -4, -4)
    local line = UI.Text(win, "GameFontHighlightSmall")
    line:SetPoint("TOPLEFT", 8, -28)
    line:SetPoint("TOPRIGHT", -8, -28)
    line:SetHeight(32)
    line:SetWordWrap(true)
    win.line = line
    local anchor = CreateFrame("Frame", nil, win)
    anchor:SetSize(200, 22)
    anchor:SetPoint("BOTTOMLEFT", 8, 8)
    win.anchor = anchor
    local count = UI.Text(win, "GameFontDisableSmall", "RIGHT")
    count:SetPoint("BOTTOMRIGHT", -8, 12)
    count:SetPoint("LEFT", anchor, "RIGHT", 6, 0)
    count:SetHeight(14)
    win.count = count
    -- le bouton « Repondre » suit son repere tout seul (Announce.lua)
    win:SetScript("OnHide", function() reply.Hide() end)
    win:Hide()
end

local function show()
    local q = X.queue[1]
    if not q then
        if win then win:Hide() end
        return
    end
    if not win then build() end
    win.line:SetText(q.line)
    win.count:SetText(#X.queue > 1 and L.WSR_MORE:format(#X.queue - 1) or "")
    win:Show()
    local cmd = "/w " .. q.target .. " "
    reply.Show(win.anchor, short(q.text, cmd), L.WSR_REPLY:format((q.name:match("^(%S+)")) or q.name),
        { L.WSR_REPLY:format(q.name), { q.text, { L.DV_TIP_MP, 0.6, 0.6, 0.6 } } },
        function() X.Next() end)
end

--- Passe a la demande suivante (apres la reponse, ou a la croix).
function X.Next()
    table.remove(X.queue, 1)
    show()
end

------------------------------------------------------------------------------
-- Le MP recu
------------------------------------------------------------------------------

--- Traite un MP (texte, nom de l expediteur, son GUID). Rend la reponse
-- preparee, ou nil si ce n etait pas pour nous.
function X.OnWhisper(msg, sender, guid)
    local items, nth = X.Parse(msg)
    if not items or ns.demo or not ns.Can("session") then return nil end
    if type(sender) ~= "string" or ns.issecret(sender) then return nil end
    local roster = ns.GuildRoster()
    local key = ns.KeyOf(guid)
    local m = (key and roster.byKey[key]) or roster.byName[sender] or roster.byName[(sender:gsub("%-.*$", ""))]
    -- pickup (PU) : sa cle vient de son GUID, son nom du groupe (sinon du MP)
    local pug = not m
    if pug then
        if not key then return nil end
        local g = ns.Raid.Members().byKey[key]
        m = { key = key, name = (g and g.name) or (sender:gsub("%-", " ", 1)) }
    end
    local name = m.name
    local text, line
    -- la session : celle de son numero, ou la seule ou l on pose des SR
    local free, locked = ns.Distrib.SRSessions()
    local s = free[nth or (#free == 1 and 1) or 0]
    local function his(x) return J.SR(ns.State(), x, m.key, ns.Week()) end
    local function refuse(reason)
        text = L.WSR_NO:format(reason)
        line = L.WSR_LINE_NO:format(name, reason)
    end
    if not s and #free > 0 then
        -- plusieurs sessions : leurs numeros, et ses SR dans chacune
        local all = {}
        for i, x in ipairs(free) do
            all[i] = "!SR" .. i .. " = " .. ns.SessionName(x) .. " (" .. ns.SRText(x) .. ") : " .. itemList(his(x))
        end
        text = L.WSR_CHOOSE:format(table.concat(all, " ; "))
        line = L.WSR_LINE_CHOOSE:format(name)
    elseif #items == 0 then
        local x = s or locked[#locked]
        if x then
            text = (s and L.WSR_S_INFO or L.WSR_S_FROZEN):format(ns.SessionName(x), itemList(his(x)))
            line = L.WSR_LINE_INFO:format(name, itemList(his(x)))
        else
            refuse(L.WSR_NO_SESSION)
        end
    elseif not s then
        refuse(#locked > 0 and L.WHY_locked or L.WSR_NO_SESSION)
    else
        local e = ns.WriteSR(s, items, m.key, pug and tostring(name):sub(1, 48) or nil)
        local rec = e and ns.State().byId[J.Id(e)]
        if rec and rec.st == "ok" then
            -- les objets inconnus rejoignent les objets connus
            for _, id in ipairs(items) do ns.Raid.AddItem(id) end
            text = L.WSR_S_OK:format(ns.SessionName(s), itemList(items))
            line = L.WSR_LINE_OK:format(name, itemList(items)) .. " · " .. ns.SessionName(s)
            ns.Say(L.WSR_SAY:format(name, itemList(items)))
        else
            local why = rec and rec.why or "?"
            refuse((why == "nsr" and L.WSR_NSR:format(J.MaxSR(ns.State(), s))) or L["WHY_" .. tostring(why)])
        end
    end
    X.queue[#X.queue + 1] = { name = name, target = sender:gsub(" ", "-"), text = text, line = line }
    show()
    return text
end

ns.Event("CHAT_MSG_WHISPER", function(msg, sender, _, _, _, _, _, _, _, _, _, guid)
    X.OnWhisper(msg, sender, guid)
end)
