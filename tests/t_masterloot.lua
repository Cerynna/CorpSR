-- Maitre du butin automatique (01/01) : chez le distributeur chef de raid,
-- le mode de butin passe en maitre du butin (a lui), le butin part dans ses
-- sacs, les verts au desenchanteur, « Personne » au desenchanteur.

local ME, GARMOR = "Player-4620-00D54EFC", "Player-4620-000000AA"
local GARMOR_KEY = "4620-000000AA"
local RAID = { { "Ilona Ställer", ME }, { "Garmor Hautcœur", GARMOR } }

local function printed(FS) return table.concat(FS.printed, "\n") end

local function game(opts)
    opts = opts or {}
    local FS, ns = Game({ roster = {
        { "Ilona Ställer", "Maître de guilde", 0, "PRIEST", ME },
        { "Garmor Hautcœur", "Officier", 1, "WARRIOR", GARMOR },
        { "Sylva Brumeval", "Novice", 4, "DRUID", "Player-4620-000000BB" },
    } })
    ns.Panel.CloseIntro()
    FS.raid = RAID
    FS.leader = opts.leader ~= false
    -- mode de butin : 0 butin de groupe, 2 maitre du butin (raid1 = nous)
    FS.method, FS.setCalls = opts.method or 0, {}
    _G.Enum.LootMethod = { Masterlooter = 2 }
    _G.C_PartyInfo = {
        GetLootMethod = function()
            if FS.method == 2 then return 2, nil, 1 end
            return FS.method
        end,
        SetLootMethod = function(m, who)
            FS.setCalls[#FS.setCalls + 1] = { m, who }
            if FS.refuseSet then
                FS.Fire("ADDON_ACTION_FORBIDDEN", "CorpSR", "C_PartyInfo.SetLootMethod()")
                return
            end
            FS.method = m
            FS.Fire("PARTY_LOOT_METHOD_CHANGED")
            return true
        end,
    }
    -- des jetons d unite seulement (un nom n en est pas un, comme au pire sur Forever)
    local function guid(u)
        if u == "player" then return ME end
        local i = FS.raid and tonumber(tostring(u):match("^raid(%d+)$"))
        return i and FS.raid[i] and FS.raid[i][2]
    end
    _G.UnitIsUnit = function(a, b) return guid(a) ~= nil and guid(a) == guid(b) end
    _G.RegionalUniqueNamesEnabled = function() return true end
    _G.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } }
    _G.InCombatLockdown = function() return FS.combat == true end
    return FS, ns
end

local function roster(FS)
    FS.Fire("GROUP_ROSTER_UPDATE")
    FS.RunTimers()
end

-- butin ouvert : { id, q (qualite), cands (noms), kind (1 objet, 2 argent), locked }
local function openLoot(FS, slots)
    FS.given, FS.looted, FS.slots = {}, {}, slots
    _G.GetNumLootItems = function() return #slots end
    _G.GetLootSlotLink = function(i)
        local s = slots[i]
        return s and s.id and ("|cff1eff00|Hitem:" .. s.id .. "::|h[Objet " .. s.id .. "]|h|r") or nil
    end
    _G.GetLootSlotInfo = function(i)
        local s = slots[i]
        if not s or s.gone then return nil end
        return "tex", "Objet", 1, nil, s.q or 1, s.locked
    end
    _G.GetLootSlotType = function(i) return slots[i] and (slots[i].kind or 1) or 0 end
    _G.GetLootThreshold = function() return FS.threshold or 2 end
    _G.GetMasterLootCandidate = function(i, c)
        local s = slots[i]
        return s and s.cands and s.cands[c]
    end
    _G.GiveMasterLoot = function(i, c)
        if FS.refuseGive then
            FS.Fire("ADDON_ACTION_BLOCKED", "CorpSR", "GiveMasterLoot()")
            return
        end
        FS.given[#FS.given + 1] = { i, slots[i].cands[c] }
    end
    _G.LootSlot = function(i) FS.looted[#FS.looted + 1] = i end
    FS.Fire("LOOT_OPENED")
end

local function gave(FS)
    local out = {}
    for _, g in ipairs(FS.given) do out[#out + 1] = g[1] .. ":" .. tostring(g[2]) end
    return table.concat(out, ",")
end

------------------------------------------------------------------------------
-- 1. Mode de butin
------------------------------------------------------------------------------

Test("chef de raid distributeur : maitre du butin, a lui, une fois par groupe", function()
    local FS, ns = game()
    roster(FS)
    Eq(#FS.setCalls, 1, "un appel")
    Eq(FS.setCalls[1][1], 2, "maitre du butin")
    Eq(FS.setCalls[1][2], "Ilona Ställer", "a nous (prenom et nom, comme le menu du portrait)")
    Ok(printed(FS):find("Maître du butin, toi", 1, true), "message : " .. printed(FS))
    -- change a la main : CorpSR n y touche plus
    FS.method = 0
    FS.Fire("PARTY_LOOT_METHOD_CHANGED")
    roster(FS)
    FS.Fire("PLAYER_REGEN_ENABLED")
    FS.RunTimers()
    Eq(#FS.setCalls, 1, "pas defait")
    -- nouveau groupe : on recommence
    FS.raid = nil
    roster(FS)
    FS.raid = RAID
    roster(FS)
    Eq(#FS.setCalls, 2, "groupe suivant")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("pas chef, deja maitre du butin, case decochee, combat : rien (puis a la sortie du combat)", function()
    local FS, ns = game({ leader = false })
    roster(FS)
    Eq(#FS.setCalls, 0, "pas chef")
    FS.leader, FS.method = true, 2
    roster(FS)
    Eq(#FS.setCalls, 0, "deja maitre du butin")
    FS.raid, FS.method = nil, 0
    roster(FS)
    FS.raid = RAID
    ns.MasterLoot.SetOpt("auto", false)
    roster(FS)
    Eq(#FS.setCalls, 0, "case decochee")
    ns.MasterLoot.SetOpt("auto", true)
    FS.combat = true
    roster(FS)
    Eq(#FS.setCalls, 0, "en combat")
    FS.combat = false
    FS.Fire("PLAYER_REGEN_ENABLED")
    FS.RunTimers()
    Eq(#FS.setCalls, 1, "a la sortie du combat")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("pas le droit de distribuer : rien", function()
    local FS, ns = game()
    _G.UnitGUID = function(u)
        if u == "player" then return "Player-4620-000000BB" end
        local i = FS.raid and tonumber(u:match("^raid(%d+)$"))
        return i and FS.raid[i] and FS.raid[i][2]
    end
    ns.me = "4620-000000BB"       -- Sylva, novice
    roster(FS)
    Eq(#FS.setCalls, 0, "novice")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("refuse par le jeu : comment faire a la main, plus d essai jusqu a la prochaine version", function()
    local FS, ns = game()
    FS.refuseSet = true
    roster(FS)
    Eq(#FS.setCalls, 1, "un essai")
    Ok(ns.MasterLoot.Blocked("SetLootMethod"), "retenu")
    local _, n = printed(FS):gsub("clic droit sur ton portrait", "")
    Eq(n, 1, "un message : " .. printed(FS))
    FS.raid = nil
    roster(FS)
    FS.raid = RAID
    roster(FS)
    Eq(#FS.setCalls, 1, "plus d essai")
    ns.VERSION = "9.9.9"
    FS.refuseSet = false
    FS.raid = nil
    roster(FS)
    FS.raid = RAID
    roster(FS)
    Eq(#FS.setCalls, 2, "nouvelle version : on reessaie")
    Eq(#FS.errors, 0, "erreurs")
end)

------------------------------------------------------------------------------
-- 2 et 3. Butin
------------------------------------------------------------------------------

local ILONA, GARM = "Ilona Ställer", "Garmor Hautcœur"

Test("maitre du butin : tout dans nos sacs, les verts au desenchanteur", function()
    local FS, ns = game({ method = 2 })
    ns.Deliver.SetDE(GARMOR_KEY, GARM)
    openLoot(FS, {
        { id = 17076, q = 4, cands = { ILONA, GARM } },
        { id = 18000, q = 2, cands = { GARM, ILONA } },
        { id = 100, q = 0 },
        { kind = 2 },
        { id = 17077, q = 4, cands = { ILONA }, locked = true },
        { id = 18001, q = 2, cands = { ILONA, "Garmor-ClassicBetaPvE2" } },
    })
    Eq(gave(FS), "1:" .. ILONA .. ",2:" .. GARM .. ",6:Garmor-ClassicBetaPvE2", "donnes")
    Eq(table.concat(FS.looted, ","), "3,4", "ramasses (sous le seuil, argent)")
    Ok(printed(FS):find("[Objet 18000]|h|r → Garmor Hautcœur (désenchanteur)", 1, true), "message : " .. printed(FS))
    local _, intro = printed(FS):gsub("CorpSR ramasse pour toi", "")
    Eq(intro, 1, "explication une fois")
    Eq(ns.Deliver.Pending(), 0, "rien a remettre")
    -- le butin suivant : plus d explication
    openLoot(FS, { { id = 17078, q = 4, cands = { GARM, ILONA } } })
    Eq(gave(FS), "1:" .. ILONA, "a nous")
    _, intro = printed(FS):gsub("CorpSR ramasse pour toi", "")
    Eq(intro, 1, "toujours une fois")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("desenchanteur trop loin : le vert dans nos sacs, et a lui remettre", function()
    local FS, ns = game({ method = 2 })
    ns.Deliver.SetDE(GARMOR_KEY, GARM)
    openLoot(FS, { { id = 18000, q = 2, cands = { ILONA } } })
    Eq(gave(FS), "1:" .. ILONA, "a nous")
    local e = ns.Deliver.List()[1]
    Ok(e and e.i == 18000 and e.p == GARMOR_KEY and e.c == "de" and e.st == "todo", "a remettre au desenchanteur")
    Ok(printed(FS):find("trop loin", 1, true), "message : " .. printed(FS))
    Eq(#FS.errors, 0, "erreurs")
end)

Test("sans desenchanteur, ou c est nous : les verts dans nos sacs", function()
    local FS, ns = game({ method = 2 })
    openLoot(FS, { { id = 18000, q = 2, cands = { GARM, ILONA } } })
    Eq(gave(FS), "1:" .. ILONA, "sans desenchanteur")
    ns.Deliver.SetDE("4620-00D54EFC", ILONA)
    openLoot(FS, { { id = 18000, q = 2, cands = { GARM, ILONA } } })
    Eq(gave(FS), "1:" .. ILONA, "desenchanteur : nous")
    Eq(ns.Deliver.Pending(), 0, "rien a remettre")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("candidats pas encore connus : nouvel essai, six fois au plus", function()
    local FS, ns = game({ method = 2 })
    local slots = { { id = 17076, q = 4 } }
    openLoot(FS, slots)
    Eq(#FS.given + #FS.looted, 0, "rien encore (pas de LootSlot sur un objet du maitre du butin)")
    slots[1].cands = { GARM, ILONA }
    FS.RunTimers()
    Eq(gave(FS), "1:" .. ILONA, "donne au second passage")
    -- jamais de candidats : on s arrete
    openLoot(FS, { { id = 17077, q = 4 } })
    FS.RunTimers()
    Eq(ns.MasterLoot.loot.tries, ns.MasterLoot.TRIES, "six essais")
    Eq(#FS.given + #FS.looted, 0, "rien")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("Maj, pas maitre du butin, cases decochees", function()
    local FS, ns = game({ method = 2 })
    ns.Deliver.SetDE(GARMOR_KEY, GARM)
    local slots = {
        { id = 17076, q = 4, cands = { ILONA, GARM } },
        { id = 18000, q = 2, cands = { GARM, ILONA } },
        { id = 100, q = 0 },
    }
    FS.shift = true
    openLoot(FS, slots)
    Eq(#FS.given + #FS.looted, 0, "Maj : a la main")
    FS.shift, FS.method = false, 0
    openLoot(FS, slots)
    Eq(#FS.given + #FS.looted, 0, "pas maitre du butin")
    FS.method = 2
    ns.MasterLoot.SetOpt("collect", false)
    openLoot(FS, slots)
    Eq(gave(FS), "2:" .. GARM, "seulement les verts")
    Eq(#FS.looted, 0, "rien ramasse")
    ns.MasterLoot.SetOpt("greens", false)
    openLoot(FS, slots)
    Eq(#FS.given + #FS.looted, 0, "tout decoche")
    ns.MasterLoot.SetOpt("collect", true)
    openLoot(FS, slots)
    Eq(gave(FS), "1:" .. ILONA .. ",2:" .. ILONA, "verts decoches : a nous")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("GiveMasterLoot refusee : on s arrete, message, plus rien ensuite", function()
    local FS, ns = game({ method = 2 })
    FS.refuseGive = true
    local calls = 0
    openLoot(FS, { { id = 17076, q = 4, cands = { ILONA } }, { id = 17077, q = 4, cands = { ILONA } } })
    local give = GiveMasterLoot
    _G.GiveMasterLoot = function(...) calls = calls + 1 return give(...) end
    Ok(ns.MasterLoot.Blocked("GiveMasterLoot"), "retenu")
    Ok(printed(FS):find("liste du maître du butin", 1, true), "message : " .. printed(FS))
    openLoot(FS, { { id = 17076, q = 4, cands = { ILONA } } })
    Eq(calls, 0, "plus d essai")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("demo : rien d automatique", function()
    local FS, ns = game({ method = 2 })
    ns.StartDemo(0)
    roster(FS)
    openLoot(FS, { { id = 17076, q = 4, cands = { ILONA } } })
    Eq(#FS.setCalls + #FS.given + #FS.looted, 0, "rien")
    Eq(#FS.errors, 0, "erreurs")
end)

------------------------------------------------------------------------------
-- 4. « Personne » -> desenchanteur
------------------------------------------------------------------------------

Test("Personne avec un desenchanteur : annonce au clic, l objet lui va", function()
    local FS, ns = game()
    _G.CheckInteractDistance = function() return false end
    local D = ns.Distrib
    ns.SessionActions.Open()
    ns.Deliver.SetDE(GARMOR_KEY, GARM)
    ns.AwardWindow.Show()
    D.Start(18814, 1, false)
    FS.Layout()
    local btn = CorpSRAnn_nobody
    Ok(btn and btn:IsShown(), "bouton securise sur Personne")
    local macro = btn:GetAttribute("macrotext")
    Ok(macro and macro:find("^/rw ") and macro:find("Garmor Hautcœur", 1, true), "annonce : " .. tostring(macro))
    btn:GetScript("PostClick")(btn)
    Ok(not D.cur and not D.leftover, "plus rien en cours")
    local a = ns.State().awards[#ns.State().awards]
    Ok(a and a.c == "de" and a.p == GARMOR_KEY and a.i == 18814, "desenchante par Garmor")
    local e = ns.Deliver.List()[1]
    Ok(e and e.i == 18814 and e.p == GARMOR_KEY and e.c == "de", "a lui remettre")
    -- un gagnant : Personne ne fait rien, donc pas d annonce
    D.Start(17076, 1, false)
    FS.Fire("CHAT_MSG_SYSTEM", "Garmor Hautcœur obtient un 64 (1-100).")
    FS.Layout()
    ns.AwardView.Tick()
    Ok(not btn:IsShown(), "pas d annonce avec un gagnant")
    D.Finish()
    Eq(#FS.errors, 0, "erreurs")
end)

Test("Personne sans desenchanteur, ou case decochee : le choix banque / DE comme avant", function()
    local FS, ns = game()
    local D = ns.Distrib
    ns.SessionActions.Open()
    ns.AwardWindow.Show()
    D.Start(18814, 1, false)
    FS.Layout()
    Ok(not (CorpSRAnn_nobody and CorpSRAnn_nobody:IsShown()), "pas de bouton securise sans desenchanteur")
    ns.AwardWindow.View().nobody:Click()
    Ok(D.leftover, "choix a faire")
    D.Leftover("bank")
    ns.Deliver.SetDE(GARMOR_KEY, GARM)
    ns.MasterLoot.SetOpt("nobody", false)
    D.Start(17076, 1, false)
    FS.Layout()
    Ok(not (CorpSRAnn_nobody and CorpSRAnn_nobody:IsShown()), "case decochee : pas d annonce")
    ns.AwardWindow.View().nobody:Click()
    Ok(D.leftover, "case decochee : choix a faire")
    Eq(#FS.errors, 0, "erreurs")
end)

------------------------------------------------------------------------------
-- Onglet « A remettre » : les cases
------------------------------------------------------------------------------

Test("onglet A remettre : quatre cases, cochees, un clic les decoche", function()
    local FS, ns = game()
    ns.AwardWindow.Show()
    ns.AwardWindow.Select("deliver")
    FS.Layout()
    local f = ns.AwardWindow.DeliverFrame()
    Ok(f.opts and #f.opts == 4, "quatre cases")
    for _, o in ipairs(f.opts) do Ok(o:IsVisible(), "visible") end
    Ok(FS.Texts(f):find("Tout ramasser", 1, true), "libelles")
    f.opts[2]:Click()
    Ok(not ns.MasterLoot.Opt("collect"), "decochee")
    Ok(ns.db.ml.collect == false, "gardee")
    f.opts[2]:Click()
    Ok(ns.MasterLoot.Opt("collect"), "recochee")
    -- la rangee tient dans la vue la plus etroite (444 : la fenetre a 460)
    f:GetScript("OnSizeChanged")(f, 444)
    local w = 0
    for _, o in ipairs(f.opts) do w = w + o:GetWidth() + 4 end
    Ok(w <= 444, "largeur " .. w)
    Eq(#FS.errors, 0, "erreurs")
end)
