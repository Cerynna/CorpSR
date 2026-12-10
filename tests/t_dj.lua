-- Objets des raids importes de Dungeon Journal (addon d Exehn, facultatif,
-- 10/12) : un officier qui l a les ajoute a la connexion, boss par boss ;
-- toute la guilde les voit ; ni doublon, ni objet retire remis ; boss dans
-- Mes SR (liste des raids, lignes, recherche) et dans l onglet Objets.

local HYJAL = "DJ:HYJAL"

-- meme forme que ForeverDungeonJournal_NS (Systems/Raids.lua de l addon)
local function fakeDJ()
    _G.ForeverDungeonJournal_NS = {
        RAIDS = {
            { key = "HYJAL", page = "Hyjal Summit", bosses = { "Bandalar", "Old Gloomlurker" } },
            { key = "ONYXIA", page = "Onyxia's Lair", bosses = { "Onyxia" } },
        },
        DB = {
            ["Hyjal Summit"] = { raidPage = true, raidKey = "HYJAL", bosses = {
                { name = "Bandalar", loot = { { 278209, "Bandalar's Grasp", "One-Hand", 4 }, { 278205, "Longwatch Handguards", "Hands", 4 } } },
                { name = "Old Gloomlurker", loot = { { 278508, "Last Seer's Handwraps", "Hands", 4 }, { 278205, "Longwatch Handguards", "Hands", 4 },
                    { 275985, "Unsullied Owl Statuette", "Quest Item", 3 }, { 0, "Barrow Bastion", "Shield", 4 } } },
                { name = "Trash Drops", trash = true, loot = { { 279516, "Overgrowth Leggings", "Legs", 4 } } },
            } },
            ["Onyxia's Lair"] = { raidPage = true, raidKey = "ONYXIA", bosses = {
                { name = "Onyxia", loot = { { 16900, "Stormrage Cover", "Head", 4 } } },
            } },
        },
        RaidName = function(r)
            local k = type(r) == "table" and r.key or r
            return ({ HYJAL = "Sommet d'Hyjal", ONYXIA = "Repaire d'Onyxia" })[k] or k
        end,
        ContentLocales = { frFR = { bosses = { ["Old Gloomlurker"] = "Vieux Sombrerôdeur" } } },
    }
end

local function guild(rank)
    local FS, ns = Game({ roster = {
        { "Ilona Ställer", rank == 0 and "Maître de guilde" or "Novice", rank or 0, "PRIEST", "Player-4620-00D54EFC" },
        { "Sylva Brumeval", "Novice", 4, "DRUID", "Player-4620-000000BB" },
    } })
    ns.Panel.CloseIntro()
    return FS, ns
end

local function count(ns, k)
    local n = 0
    for _, r in ipairs(ns.State().log) do
        if r.e.k == k then n = n + 1 end
    end
    return n
end

Test("officier avec Dungeon Journal : les objets des raids arrivent seuls, boss par boss", function()
    fakeDJ()
    local FS, ns = guild(0)
    ns.Raid.DJAuto()
    local st = ns.State()
    local r = st.raids[HYJAL]
    Ok(r, "raid Hyjal cree")
    Eq(table.concat(r.list, ","), "278209,278205,278508,279516", "objets epiques dans l ordre des boss, une fois chacun")
    Eq(r.boss[278209], "Bandalar", "boss")
    Eq(r.boss[278205], "Bandalar", "objet de deux boss : le premier")
    Eq(r.boss[278508], "Vieux Sombrerôdeur", "boss dans la langue du client")
    Eq(r.boss[279516], ns.L.DJ_TRASH, "butin des trash")
    Ok(not r.items[275985] and not r.items[0], "ni objet de quete (bleu), ni numero inconnu")
    Eq(ns.RaidName(HYJAL), "Sommet d'Hyjal", "nom du raid")
    Eq(ns.BossOf(278508), "Vieux Sombrerôdeur", "boss d un objet")
    Ok(st.raids["DJ:ONYXIA"] and st.raids["DJ:ONYXIA"].items[16900], "Onyxia aussi")
    Ok(table.concat(FS.printed, "\n"):find("Dungeon Journal", 1, true), "prevenu dans le chat")
    -- deuxieme connexion : rien de nouveau, rien d ecrit
    local before = count(ns, "raid")
    ns.Raid.DJAuto()
    Eq(count(ns, "raid"), before, "pas de doublon")
    -- un membre sans Dungeon Journal voit tout, boss compris
    local list = {}
    for _, x in ipairs(ns.State().log) do list[#list + 1] = x.e end
    Eq(ns.Journal.Replay(list).raids[HYJAL].boss[278508], "Vieux Sombrerôdeur", "boss connus de toute la guilde")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("objet retire a la main ou raid retire : l import ne les remet pas", function()
    fakeDJ()
    local FS, ns = guild(0)
    ns.Raid.DJAuto()
    Ok(ns.Raid.RemoveItem(278508), "objet retire")
    Eq(select(2, ns.Raid.DJMissing()), 0, "plus rien a ajouter")
    Eq(ns.Raid.DJImport(), 0, "l import ne le remet pas")
    Ok(not ns.State().raids[HYJAL].items[278508], "toujours retire")
    -- objet deja connu ailleurs (appris en tombant) : pas en double
    _G.ForeverDungeonJournal_NS.DB["Onyxia's Lair"].bosses[1].loot[2] = { 17076, "Bonereaver's Edge", "Two-Hand", 4 }
    _G.ForeverDungeonJournal_NS = { RAIDS = _G.ForeverDungeonJournal_NS.RAIDS, DB = _G.ForeverDungeonJournal_NS.DB,
        RaidName = _G.ForeverDungeonJournal_NS.RaidName, ContentLocales = _G.ForeverDungeonJournal_NS.ContentLocales }
    ns.Write("raid", { r = "MISC", nm = "Ajout à la main", add = { 17076 } })
    Eq(select(2, ns.Raid.DJMissing()), 0, "deja connu : rien a ajouter")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("sans le droit Objets, ou sans Dungeon Journal : rien n est ecrit", function()
    fakeDJ()
    local FS, ns = guild(4)
    ns.Raid.DJAuto()
    Eq(ns.State().raids[HYJAL], nil, "novice : pas d import")
    Eq(select(2, ns.Raid.DJImport()), "right", "raison : droit")
    _G.ForeverDungeonJournal_NS = nil
    local FS2, ns2 = guild(0)
    ns2.Raid.DJAuto()
    Eq(ns2.State().raids[HYJAL], nil, "sans Dungeon Journal : rien")
    Eq(select(2, ns2.Raid.DJImport()), "nodj", "raison : pas d addon")
    Eq(#FS.errors + #FS2.errors, 0, "erreurs")
end)

Test("Mes SR et Objets : boss sous chaque raid, sur les lignes, dans la recherche", function()
    fakeDJ()
    local FS, ns = guild(0)
    ns.Raid.DJAuto()
    local P = ns.Panel
    P.tabs.mine:Click()
    local f = P.frames.mine
    -- la liste des raids donne aussi leurs boss
    f.group:Open()
    local keys = {}
    for _, o in ipairs(ns.UI.Menu().list or {}) do keys[#keys + 1] = tostring(o[1]) end
    local all = table.concat(keys, ";")
    Ok(all:find(HYJAL .. ";" .. HYJAL .. "|Bandalar;" .. HYJAL .. "|Vieux Sombrerôdeur", 1, true), "raid puis ses boss : " .. all)
    ns.UI.Menu():Hide()
    local V = ns.MineView
    f.group:Choose(HYJAL .. "|Bandalar")
    P.Refresh()
    local rows = f.list.data or {}
    Ok(#rows == 2, "filtre par boss : ses deux objets (" .. #rows .. ")")
    for _, d in ipairs(rows) do Eq(d.boss, "Bandalar", "objet de Bandalar") end
    Ok(FS.Texts(f):find("Bandalar", 1, true), "boss affiche sur la ligne")
    V.group = "*"
    V.query = "sombrer"
    P.Refresh()
    rows = f.list.data or {}
    Ok(#rows == 1 and rows[1].item == 278508, "recherche par nom de boss")
    V.query = ""
    -- onglet Objets : origine « raid · boss »
    P.tabs.raids:Click()
    FS.Layout()
    P.Refresh()
    local found
    for _, d in ipairs(P.frames.raids.list.data or {}) do
        if d.id == 278508 then found = d end
    end
    Eq(found and found.boss, "Vieux Sombrerôdeur", "onglet Objets : boss de l objet")
    Ok(FS.Texts(P.frames.raids):find("Sommet d'Hyjal · ", 1, true), "origine « raid · boss » affichee")
    Ok(not P.frames.raids.dj:IsShown(), "rien a importer : pas de bouton")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("un objet qui tombe dans le raid va dans son groupe Dungeon Journal", function()
    fakeDJ()
    local FS, ns = guild(0)
    ns.Raid.DJAuto()
    local old = _G.GetInstanceInfo
    _G.GetInstanceInfo = function() return "Sommet d'Hyjal", "raid", 9, "", 20, 0, false, 2001 end
    Eq(ns.Raid.Learn({ 280001 }), 1, "objet appris")
    local r = ns.State().raids[HYJAL]
    Ok(r.items[280001], "dans le groupe Dungeon Journal")
    Eq(r.inst, 2001, "le groupe retient l instance")
    Eq(ns.State().raids["I2001"], nil, "pas de groupe en double")
    _G.GetInstanceInfo = old
    Eq(#FS.errors, 0, "erreurs")
end)

_G.ForeverDungeonJournal_NS = nil
