-- Infobulles d objet (01/01) : partout ou une icone d objet s affiche, son
-- survol (le sien, ou celui de la ligne ou du bouton qui la porte) montre
-- l infobulle de l objet.

local function capture()
    local shown = {}
    GameTooltip.SetItemByID = function(_, id) shown.item = id end
    return shown
end

-- survole chaque icone d objet visible : rend le nombre d icones, et celles
-- dont le survol ne montre pas l objet
local function hoverAll(FS, shown)
    local n, bad = 0, {}
    for _, f in ipairs(FS.frames) do
        if f.SetItem and f.tex and f.item and f:IsVisible() then
            local h = f
            while h and not h._scripts.OnEnter do h = h:GetParent() end
            n = n + 1
            shown.item = nil
            if h then h._scripts.OnEnter(h) end
            if shown.item ~= f.item then bad[#bad + 1] = tostring(f.item) .. " -> " .. tostring(shown.item) end
        end
    end
    return n, table.concat(bad, ", ")
end

local function demoGame()
    local FS, ns = Game()
    ns.Panel.CloseIntro()
    ns.StartDemo(0)
    FS.Layout()
    return FS, ns, ns.Panel
end

Test("panneau : Mes SR (lignes et cases), Points, Objets", function()
    local FS, ns, P = demoGame()
    local shown = capture()
    local total = 0
    for _, tab in ipairs({ "mine", "points", "raids" }) do
        P.tabs[tab]:Click()
        FS.Layout()
        local n, bad = hoverAll(FS, shown)
        Ok(n > 0, tab .. " : des icones")
        Eq(bad, "", tab .. " : survol sans l objet")
        total = total + n
    end
    -- les cases de Mes SR : le bouton montre l objet reserve
    P.tabs.mine:Click()
    FS.Layout()
    local row = P.frames.mine.list.rows[1]
    Ok(row and row:IsVisible(), "une ligne")
    row._scripts.OnClick(row, "LeftButton")
    FS.Layout()
    local slot
    for _, b in ipairs(P.frames.mine.slots) do
        if b:IsShown() and b.icon:IsShown() then slot = b end
    end
    Ok(slot, "une case remplie")
    shown.item = nil
    slot._scripts.OnEnter(slot)
    Eq(shown.item, slot.icon.item, "case : infobulle de l objet")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("fenetre d attribution : butin, objet choisi, attributions, a remettre", function()
    local FS, ns = demoGame()
    local shown = capture()
    ns.SessionActions.Open()
    ns.DemoLive.Boss()
    local loot = ns.Raid.Loot()
    Ok(loot[1], "butin du boss")
    ns.AwardView.Pick(loot[1])
    FS.Layout()
    local n, bad = hoverAll(FS, shown)
    Ok(n >= 2, "butin et objet choisi : " .. n)
    Eq(bad, "", "survol sans l objet")
    local pick = ns.AwardWindow.View().pick
    shown.item = nil
    pick._scripts.OnEnter(pick)
    Eq(shown.item, loot[1], "objet choisi : son infobulle")
    -- sans objet choisi : l aide seule
    ns.AwardView.item = nil
    ns.AwardWindow.Refresh()
    shown.item = nil
    pick._scripts.OnEnter(pick)
    Eq(shown.item, nil, "rien de choisi : pas d objet")
    -- onglet A remettre
    ns.Deliver.Add(loot[1], "4620-000000AA", "Garmor Hautcœur", "ms")
    ns.AwardWindow.Select("deliver")
    FS.Layout()
    n, bad = hoverAll(FS, shown)
    Ok(n > 0, "a remettre : des icones")
    Eq(bad, "", "a remettre : survol sans l objet")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("fenetre du raideur : la grande icone montre l objet", function()
    local FS, ns = Game({ roster = {
        { "Ilona Ställer", "Maître de guilde", 0, "PRIEST", "Player-4620-00D54EFC" },
        { "Garmor Hautcœur", "Officier", 1, "WARRIOR", "Player-4620-000000AA" },
    } })
    ns.Panel.CloseIntro()
    FS.raid = { { "Ilona Ställer", "Player-4620-00D54EFC" }, { "Garmor Hautcœur", "Player-4620-000000AA" } }
    ns.Write("cfg", { c = { rights = { [1] = { award = true } } } })
    local shown = capture()
    ns.Raider.OnMessage("A", ns.Journal.Encode({ id = "g.1", i = 17076, n = 1, s = "s1", d = 20 }), "GUILD", "Garmor Hautcœur")
    local icon = CorpSRRaiderWindow.icon
    Ok(icon:IsVisible(), "fenetre ouverte")
    icon._scripts.OnEnter(icon)
    Eq(shown.item, 17076, "infobulle de l objet")
    local n, bad = hoverAll(FS, shown)
    Ok(n > 0, "icones")
    Eq(bad, "", "survol sans l objet")
    Eq(#FS.errors, 0, "erreurs")
end)
