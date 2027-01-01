-- Interface dans le faux jeu : fenetre /csr, accueil, mode demo, chaque
-- vue, poser et retirer ses SR, grades simules, onglet de la fenetre de
-- guilde (apparition, ancre, ouverture, fermeture sur clic Blizzard).

local function open()
    local FS, ns = Game()
    local P = ns.Panel
    return FS, ns, P
end

local function tab(P, key) return P.tabs[key] end

local function visibleRows(frame)
    local n = 0
    for _, r in ipairs(frame.list.rows) do
        if r:IsShown() then n = n + 1 end
    end
    return n
end

Test("accueil -> demo : bandeau, onglets, toutes les vues", function()
    local FS, ns, P = open()
    Ok(P.intro:IsShown(), "accueil")
    -- bouton « Decouvrir la demo » : le premier bouton de l accueil
    local go
    for _, c in ipairs(P.intro._children) do
        if c._kind == "Button" and not go then go = c end
    end
    go:Click()
    Ok(not P.intro:IsShown(), "accueil ferme")
    Ok(CorpSRDB.intro, "accueil vu")
    Ok(ns.demo, "mode demo")
    Ok(P.band:IsShown() and not P.demoBtn:IsShown(), "bandeau demo")
    FS.Layout()
    for _, key in ipairs({ "mine", "points", "session", "award", "history", "settings" }) do
        Ok(tab(P, key) and tab(P, key):IsShown(), "onglet " .. key .. " (GM)")
        tab(P, key):Click()
        FS.Layout()
        if key == "award" then
            -- l attribution a sa propre fenetre : l onglet l ouvre
            Ok(ns.AwardWindow.IsShown(), "fenetre d attribution ouverte")
            Eq(P.current, "session", "la vue du panneau ne change pas")
        else
            Eq(P.current, key, "vue choisie")
            Ok(P.frames[key]:IsShown(), "vue " .. key .. " affichee")
        end
    end
    Eq(#FS.errors, 0, "erreurs")
end)

Test("Mes SR : poser, double SR, plein, retirer, case vide", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(3)
    FS.Layout()
    tab(P, "mine"):Click()
    FS.Layout()
    local f = P.frames.mine
    Ok(visibleRows(f) > 3, "objets listes")
    local first = f.list.rows[1]
    local item = first.d.item
    first:Click("LeftButton")
    -- mes SR dans la session choisie en haut
    local function my() return ns.Journal.SR(ns.State(), ns.MineView.Session(), ns.me, ns.Week()) end
    Eq(my()[1], item, "SR pose")
    -- le meme objet remonte en tete : second clic = double SR
    f.list.rows[1]:Click("LeftButton")
    Eq(#my(), 2, "double SR")
    f.list.rows[3]:Click("LeftButton")
    Ok(P.foot:GetText():find("2", 1, true), "plein : message")
    Eq(#my(), 2, "toujours 2")
    -- clic droit : en retire un ; clic sur une case : la vide
    f.list.rows[1]:Click("RightButton")
    Eq(#my(), 1, "un retire")
    f.slots[1]:Click()
    Ok(my() == nil, "case videe")
    Ok(FS.Texts(f):find("SR 1 : libre", 1, true), "case libre affichee")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("Mes SR : on choisit la session ; deux sessions, chacune ses SR ; la verrouillee se consulte", function()
    local FS, ns, P, J = open()
    J = ns.Journal
    P.CloseIntro()
    ns.StartDemo(0)
    tab(P, "mine"):Click()
    FS.Layout()
    local f, V, D = P.frames.mine, ns.MineView, ns.Distrib
    local free = D.SRSessions()
    Eq(#free, 2, "deux sessions prennent des SR")
    Eq(V.Session().id, free[1].id, "par defaut : la premiere")
    Ok(f.session.label:GetText():find("2 SR", 1, true), "son nom et ses SR : " .. tostring(f.session.label:GetText()))
    local function my(s) return J.SR(ns.State(), ns.State().sessions[s.id], ns.me, ns.Week()) or {} end
    f.list.rows[1]:Click("LeftButton")
    f.list.rows[1]:Click("LeftButton")
    Eq(#my(free[1]), 2, "deux SR dans la premiere")
    -- la deuxieme : ses propres cases (1 SR)
    f.session:Click()
    local row
    for _, r in ipairs(ns.UI.Menu().rows) do
        if r:IsShown() and r.value == free[2].id then row = r end
    end
    row:Click()
    FS.Layout()
    Eq(V.Session().id, free[2].id, "deuxieme choisie")
    Ok(f.slots[1]:IsShown() and not f.slots[2]:IsShown(), "une seule case")
    Ok(f.state:GetText():find("0/1", 1, true), "rien pose dans celle-ci")
    f.list.rows[3]:Click("LeftButton")
    Eq(#my(free[2]), 1, "un SR dans la deuxieme")
    f.list.rows[4]:Click("LeftButton")
    Eq(#my(free[2]), 1, "pas plus")
    Eq(#my(free[1]), 2, "la premiere ne bouge pas")
    -- verrouiller la premiere : la deuxieme reste ouverte
    ns.SessionActions.Lock(free[1], true)
    FS.Layout()
    Eq(V.Session().id, free[2].id, "toujours la deuxieme")
    f.list.rows[1]:Click("RightButton")
    Eq(#my(free[2]), 0, "encore modifiable")
    f.session:Choose(free[1].id)
    FS.Layout()
    Ok(f.state:GetText():find("verrouillés", 1, true), "la premiere : verrouillee")
    Ok(f.session.label:GetText():find("verrouillée", 1, true), "dit dans la liste")
    f.list.rows[1]:Click("RightButton")
    Eq(#my(free[1]), 2, "plus modifiable")
    Ok(P.foot:GetText():find("verrouillés", 1, true), "message")
    -- une session sans SR n est pas proposee
    ns.SessionActions.Open({ sr = 0, nm = "Sans rien" })
    local a, b = D.SRSessions()
    Eq(#a + #b, 2, "sans SR : pas dans la liste")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("Mes SR : une case par SR permis (6, 10), dans la largeur, l etat sur sa ligne", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(0)
    tab(P, "mine"):Click()
    local f = P.frames.mine
    f:SetWidth(624)
    local function check(n)
        ns.SessionActions.Open({ sr = n })
        ns.ui.mine = ns.ui.session
        Eq(ns.MineView.Session().nsr, n, "session a " .. n .. " SR")
        P.Refresh()
        local shown, bottom = 0, 0
        for s, b in ipairs(f.slots) do
            if b:IsShown() then
                shown = shown + 1
                local _, x, y = b:GetPoint(1)
                Ok(x + b:GetWidth() <= 624, n .. " SR : case " .. s .. " dans la largeur")
                Ok(b:GetWidth() >= 110, n .. " SR : case " .. s .. " assez large (" .. b:GetWidth() .. ")")
                bottom = math.min(bottom, y - 26)
            end
        end
        Eq(shown, n, n .. " cases")
        Ok(FS.Texts(f):find("SR " .. n .. " : libre", 1, true), "derniere case libre")
        local _, _, sy = f.state:GetPoint(1)
        Ok(sy <= bottom, n .. " SR : l etat sous les cases (" .. sy .. " / " .. bottom .. ")")
        local _, _, ly = f.list:GetPoint(1)
        Ok(ly <= sy - 16, n .. " SR : la liste sous l etat")
        Ok(f.state:GetText():find("0/" .. n, 1, true), "etat : 0/" .. n)
    end
    check(6)
    check(10)
    check(2)
    Eq(#FS.errors, 0, "erreurs")
end)

Test("grades simules : un novice ne voit ni Session ni Attribution", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(0)
    Ok(tab(P, "session"):IsShown() and tab(P, "award"):IsShown(), "GM")
    ns.DemoRole(4)
    Ok(not tab(P, "session"):IsShown() and not tab(P, "award"):IsShown(), "novice")
    Ok(tab(P, "history"):IsShown() and tab(P, "settings"):IsShown(), "transparence")
    ns.DemoRole(2)
    Ok(tab(P, "session"):IsShown(), "veteran : presence")
    Ok(not tab(P, "award"):IsShown(), "veteran : pas d attribution")
end)

Test("Points, Historique, Reglages, Session : contenu", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(0)
    tab(P, "points"):Click()
    FS.Layout()
    Ok(visibleRows(P.frames.points) > 5, "lignes de points")
    Ok(FS.Texts(P.frames.points):find("lignes", 1, true), "compte")
    -- tri par joueur puis inverse
    tab(P, "history"):Click()
    FS.Layout()
    local h = P.frames.history
    Ok(visibleRows(h) > 5, "historique")
    -- les SR des autres de la semaine en cours (pas verrouilles) sont caches
    Ok(FS.Texts(h):find("cachés jusqu'au verrouillage", 1, true), "SR des autres caches")
    for _, r in ipairs(P.frames.points.list.rows) do
        local d = r.d
        Ok(not (d and d.current and d.p ~= ns.me), "en cours d un autre visible avant verrouillage")
    end
    -- liste deroulante : un clic l ouvre, on choisit « SR »
    h.kind:Click("LeftButton")
    local menu = ns.UI.Menu()
    Ok(menu and menu:IsShown(), "liste ouverte")
    local row
    for _, r in ipairs(menu.rows) do
        if r:IsShown() and r.value == "sr" then row = r end
    end
    row:Click()
    Ok(not menu:IsShown(), "liste fermee apres le choix")
    FS.Layout()
    for _, r in ipairs(h.list.rows) do
        if r:IsShown() then Eq(r.d.e.k, "sr", "filtre SR") end
    end
    tab(P, "settings"):Click()
    Ok(FS.Texts(P.frames.settings):find("Points par SR", 1, true), "libelle")
    Eq(P.frames.settings.values[1].ctl.value:GetText(), "10", "valeur dans le compteur")
    Eq(P.frames.settings.values[4].ctl.label:GetText(), "La semaine", "liste « deja loot »")
    Ok(FS.Texts(P.frames.settings):find("Cœur du Magma : 29 objets", 1, true), "raids")
    tab(P, "session"):Click()
    FS.Layout()
    local s = P.frames.session
    Ok(visibleRows({ list = s.left }) >= 5, "soirees")
    Ok(FS.Texts(s):find("attribué", 1, true), "detail : objets attribues")
    Ok(s.head:GetText():find("1 SR", 1, true), "nombre de SR de la session : " .. s.head:GetText())
    s.left.rows[2]:Click()
    Eq(ns.ui.session, s.left.rows[2].d.id, "autre soiree")
    tab(P, "award"):Click()
    FS.Layout()
    Eq(#FS.errors, 0, "erreurs")
end)

Test("sortie de la demo : la vraie guilde, aucun objet connu", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(0)
    ns.StopDemo()
    Ok(not ns.demo, "demo quittee")
    Ok(P.demoBtn:IsShown() and not P.band:IsShown(), "bouton demo")
    tab(P, "mine"):Click()
    Ok(FS.Texts(P.frames.mine):find("Aucun objet connu", 1, true), "aucun objet connu")
    -- n importe qui ajoute un objet (glisser ou numero) et peut le reserver
    ns.MineView.AddItem(19019)
    local st = ns.State()
    Ok(st.raids.MISC and st.raids.MISC.items[19019], "objet ajoute par un novice")
    FS.Layout()
    P.frames.mine.list.rows[1]:Click("LeftButton")
    Ok(P.foot:GetText():find("Aucune session ouverte", 1, true), "pas de session : message")
    -- le maitre de guilde cree une session : on y pose ses SR
    local t = ns.Now() - 30
    local open = { a = "4620-0000AAAA", rk = 0, t = t, n = 1, w = ns.Week(t), k = "open", sr = 1, nm = "Jeudi" }
    Eq(ns.Store():Add(open), "new", "session du GM")
    ns.Fire("data")
    FS.Layout()
    P.frames.mine.list.rows[1]:Click("LeftButton")
    Eq(ns.Journal.SR(ns.State(), ns.MineView.Session(), ns.me)[1], 19019, "et reserve")
    Ok(not tab(P, "session"):IsShown(), "novice : pas de session")
end)

Test("onglet de la fenetre de guilde : apparait, s ouvre, se ferme", function()
    local FS, ns, P = open()
    P.CloseIntro()
    local cf = FS.Communities()
    FS.loaded.Blizzard_Communities = true
    FS.Fire("ADDON_LOADED", "Blizzard_Communities")
    cf:Show()
    FS.Tick(0.3)
    local G = ns.GuildTab
    -- notre onglet : enfant de cf, sous le dernier onglet visible
    local mine
    for _, c in ipairs(cf._children) do
        if c._kind == "CheckButton" and c ~= cf.ChatTab and c ~= cf.RosterTab and c ~= cf.GuildBenefitsTab
            and c ~= cf.GuildInfoTab and c ~= cf.GuildPreferredPlaySettingsTab then mine = c end
    end
    Ok(mine and mine:IsShown(), "onglet visible")
    local _, rel = mine:GetPoint(1)
    Eq(rel, cf.GuildInfoTab, "ancre sous GuildInfoTab")
    cf.GuildPreferredPlaySettingsTab:Show()
    FS.Tick(0.3)
    _, rel = mine:GetPoint(1)
    Eq(rel, cf.GuildPreferredPlaySettingsTab, "ancre recalculee")

    -- ouverture : le panneau passe sur la fenetre de guilde, une strate au-dessus
    ns.ShowWindow()
    mine:Click()
    Ok(G.IsOpen(), "ouvert")
    Ok(not CorpSRWindow:IsShown(), "fenetre detachee fermee")
    Eq(P.frame:GetParent():GetParent(), cf, "panneau sur la fenetre de guilde")
    Eq(P.frame:GetFrameStrata(), "HIGH", "strate au-dessus de MEDIUM")

    -- clic sur un onglet de Blizzard : on rend la main
    cf.RosterTab._mouseOver = true
    FS.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    cf.RosterTab._mouseOver = false
    Ok(not G.IsOpen(), "ferme au clic sur un onglet Blizzard")
    Ok(not mine:GetChecked(), "decoche")

    -- changement de mode d affichage
    mine:Click()
    cf.displayMode = cf.MODES.CHAT
    FS.Tick(0.3)
    Ok(not G.IsOpen(), "ferme au changement de mode")

    -- autre club : les onglets de guilde disparaissent
    cf.GuildInfoTab:Hide()
    FS.Tick(0.3)
    Ok(not mine:IsShown(), "cache hors guilde")
    cf.GuildInfoTab:Show()
    FS.Tick(0.3)
    Ok(mine:IsShown(), "revient")

    -- fermeture de la fenetre de guilde
    mine:Click()
    cf:Hide()
    Ok(not G.IsOpen(), "ferme avec la fenetre")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("fenetre de guilde deja chargee avant nous", function()
    local FS, ns = Game({ noLogin = true })
    local cf = FS.Communities()
    FS.loaded.Blizzard_Communities = true
    CorpSRDB = { journal = {}, intro = true }
    FS.Fire("ADDON_LOADED", "CorpSR")
    FS.Fire("PLAYER_LOGIN")
    cf:Show()
    FS.Tick(0.3)
    local found = false
    for _, c in ipairs(cf._children) do
        if c._kind == "CheckButton" and c:IsShown() and c._points[1] and c._points[1][2] == cf.GuildInfoTab then found = true end
    end
    Ok(found, "onglet pose au login")
end)

Test("Reglages : le GM reinitialise tout (mot a taper), un novice ne voit pas le bouton", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(0)
    tab(P, "settings"):Click()
    FS.Layout()
    local f = P.frames.settings
    Ok(f.wipe:IsShown(), "bouton du GM")
    Ok(ns.Store():Count() > 50, "demo pleine")
    f.wipe:Click()
    local box = ns.PromptBox()
    Ok(box:IsShown(), "confirmation")
    box.fields[1].edit:SetText("oui")
    box.ok:Click()
    Ok(box:IsShown(), "mauvais mot : la boite reste")
    Ok(ns.Store():Count() > 50, "rien efface")
    box.fields[1].edit:SetText(" reset ")
    box.ok:Click()
    Ok(not box:IsShown(), "boite fermee")
    Eq(ns.Store():Count(), 1, "tout efface")
    local said = table.concat(FS.printed, "\n")
    Ok(said:find("tout repart de zéro", 1, true), "message dans le chat")
    tab(P, "mine"):Click()
    FS.Layout()
    Ok(FS.Texts(P.frames.mine):find("Aucun objet connu", 1, true), "plus d objets")
    tab(P, "history"):Click()
    FS.Layout()
    Ok(FS.Texts(P.frames.history):find("réinitialise tout CorpSR", 1, true), "dans l historique")
    ns.DemoRole(4)
    tab(P, "settings"):Click()
    FS.Layout()
    Ok(not f.wipe:IsShown(), "novice : pas de bouton")
    Ok(not ns.ResetAll(), "novice : refuse")
    Eq(#FS.errors, 0, "erreurs")
end)

-- (le fichier Media/CorpSR.tga, 64x64 32 bits, est controle par run.js)
Test("icone de CorpSR : la notre, partout", function()
    local FS, ns = open()
    Eq(ns.ICON, "Interface\\AddOns\\CorpSR\\Media\\CorpSR", "chemin")
    Ok(ADDON_TOC:find("## IconTexture: " .. ns.ICON, 1, true), "liste des addons")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("controles web : champ (texte indicatif, croix, Entree), liste fermee au clic ailleurs", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(0)
    tab(P, "mine"):Click()
    FS.Layout()
    local f = P.frames.mine
    -- champ du numero d objet : texte indicatif tant qu il est vide
    Ok(f.num.hint:IsShown(), "texte indicatif")
    Eq(f.num.hint:GetText(), "Numéro d'objet", "texte indicatif traduit")
    f.num:SetText("19019")
    Ok(not f.num.hint:IsShown(), "indicatif cache des qu on tape")
    f.num:GetScript("OnEnterPressed")(f.num)
    Ok(ns.State().raids.MISC and ns.State().raids.MISC.items[19019], "Entree : objet ajoute")
    Eq(f.num:GetText(), "", "champ vide apres Entree")
    -- recherche : la croix vide le champ
    local search
    for _, c in ipairs(f._children) do
        if c._kind == "EditBox" and c.clearBtn then search = c end
    end
    search:SetText("gants")
    Ok(search.clearBtn:IsShown(), "croix visible")
    search.clearBtn:Click()
    Eq(search:GetText(), "", "croix : champ vide")
    Ok(not search.clearBtn:IsShown(), "croix cachee")
    -- liste deroulante : se ferme au clic ailleurs
    f.group:Click()
    local menu = ns.UI.Menu()
    Ok(menu:IsShown(), "liste ouverte")
    FS.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    Ok(not menu:IsShown(), "fermee au clic ailleurs")
    f.group:Click()
    tab(P, "points"):Click()
    Ok(not menu:IsShown(), "fermee quand la vue change")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("Reglages : une infobulle explique chaque droit (en-tete et case)", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(0)
    tab(P, "settings"):Click()
    local said = {}
    GameTooltip.SetText = function(_, t) said[#said + 1] = t end
    GameTooltip.AddLine = function(_, t) said[#said + 1] = t end
    local f = P.frames.settings
    Eq(#f.heads, 5, "cinq en-tetes")
    for c, h in ipairs(f.heads) do
        said = {}
        h:GetScript("OnEnter")(h)
        Ok(said[2] and #said[2] > 30, "explication du droit " .. c)
    end
    said = {}
    local cell = f.grid[1][2]                 -- Officier : Attribuer
    cell:GetScript("OnEnter")(cell)
    local text = table.concat(said, "\n")
    Ok(text:find("Distribuer le butin", 1, true), "case : ce que permet le droit")
    Ok(text:find("Clique", 1, true), "case : comment le changer (GM)")
    said = {}
    cell = f.grid[0][1]                        -- GM
    cell:GetScript("OnEnter")(cell)
    Ok(table.concat(said, "\n"):find("toujours tous les droits", 1, true), "ligne du GM")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("bouton Demo et bandeau au-dessus de la zone de deplacement (sinon elle prend le clic)", function()
    local FS, ns, P = open()
    P.CloseIntro()
    Ok(P.demoBtn:GetFrameLevel() > P.grip:GetFrameLevel(), "bouton Demo au-dessus")
    Ok(P.band:GetFrameLevel() > P.grip:GetFrameLevel(), "bandeau au-dessus")
    P.demoBtn:Click()
    Ok(ns.demo, "le clic lance la demo")
end)

Test("fenetre d attribution redimensionnable : taille gardee, bornes, rangees resserrees", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(0)
    CorpSRDB.awardWin = { point = "CENTER", x = 0, y = 0, w = 300, h = 2000 }
    ns.AwardWindow.Show()
    local win = CorpSRAwardWindow
    Eq(win:GetWidth(), 460, "largeur ramenee au minimum")
    Eq(win:GetHeight(), 800, "hauteur ramenee au maximum")
    Ok(win.sizer and win.sizer:IsShown(), "poignee du coin")
    FS.Layout()
    -- les rangees tiennent dans la largeur de la vue
    local f = ns.AwardWindow.View()
    local W = f:GetWidth()
    local sum = 0
    for _, b in ipairs({ f.annAnchor, f.reroll, f.validate, f.nobody, f.cancel }) do sum = sum + b:GetWidth() + 4 end
    Ok(sum - 4 <= W, "actions : " .. sum .. " <= " .. W)
    Ok(f.pick:GetWidth() >= 100 and f.pick:GetWidth() + 92 + 66 + 80 + 90 + 16 <= W + 1, "ligne de l objet")
    local d = ns.AwardWindow.DeliverFrame()
    ns.AwardWindow.Select("deliver")
    FS.Layout()
    sum = 0
    for _, b in ipairs({ d.mpAnchor, d.trade, d.done, d.remove, d.clear }) do sum = sum + b:GetWidth() + 4 end
    Ok(sum <= d:GetWidth() + 4, "a remettre : " .. sum)
    -- la poignee lachee : taille gardee
    win:SetSize(520, 420)
    win.sizer:GetScript("OnMouseUp")(win.sizer)
    Eq(CorpSRDB.awardWin.w, 520, "largeur gardee")
    Eq(CorpSRDB.awardWin.h, 420, "hauteur gardee")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("Alt + clic gauche dans les sacs : l objet arrive dans l attribution", function()
    local FS, ns, P = open()
    P.CloseIntro()
    ns.StartDemo(0)
    local W = ns.AwardWindow
    -- un bouton de sac de CorpUI (b.bag, b.slot) puis un de Blizzard (GetBagID)
    local corpui = { bag = 0, slot = 3 }
    local blizz = FS.New("Button", nil, UIParent)
    blizz.GetBagID = function() return 1 end
    blizz.GetID = function() return 2 end
    local under = corpui
    _G.GetMouseFoci = function() return { under } end
    _G.C_Container = { GetContainerItemID = function(bag, slot)
        if bag == 0 and slot == 3 then return 17076 end
        if bag == 1 and slot == 2 then return 18814 end
    end }
    local alt = false
    _G.IsAltKeyDown = function() return alt end
    -- ni fenetre ni soiree : rien (les sessions prevues par la demo, fermees)
    for _, s in ipairs(ns.Distrib.OpenSessions()) do ns.SessionActions.Close(s) end
    FS.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    alt = true
    FS.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    Ok(not W.IsShown(), "sans fenetre ni soiree : rien")
    -- une soiree ouverte : la fenetre s ouvre, l objet est choisi
    ns.SessionActions.Open()
    FS.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    Ok(W.IsShown(), "fenetre ouverte")
    Eq(ns.AwardView.item, 17076, "objet choisi")
    local loot = ns.Raid.Loot()
    Eq(loot[#loot], 17076, "dans le butin de la fenetre")
    -- le clic du sac a pris l objet : il est repose
    local cleared = false
    _G.CursorHasItem = function() return not cleared end
    _G.GetCursorInfo = function() return "item", 17076 end
    _G.ClearCursor = function() cleared = true end
    FS.Fire("GLOBAL_MOUSE_UP", "LeftButton")
    FS.RunTimers()
    Ok(cleared, "objet repose dans le sac")
    -- sac de Blizzard, sans Alt : rien ; avec Alt : choisi
    under = blizz
    alt = false
    FS.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    Eq(ns.AwardView.item, 17076, "sans Alt : rien")
    alt = true
    FS.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    Eq(ns.AwardView.item, 18814, "sac de Blizzard")
    -- un novice : rien
    ns.DemoRole(4)
    under = corpui
    FS.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    Eq(ns.AwardView.item, 18814, "novice : rien")
    _G.GetMouseFoci, _G.IsAltKeyDown = nil, nil
    Eq(#FS.errors, 0, "erreurs")
end)
