-- « !SR » en MP (16/10, precise le 17/10 : surtout pour les pickups) : un
-- joueur sans CorpSR, de la guilde ou PU, chuchote ses SR a un officier ;
-- liens colles ou separes, numeros ; memes regles pour tous ; reponse
-- preparee sur un bouton securise ; droits.

local SYLVA = "4620-000000BB"

local function officer(rank)
    local FS, ns = Game({ roster = {
        { "Ilona Ställer", rank == 0 and "Maître de guilde" or "Novice", rank or 0, "PRIEST", "Player-4620-00D54EFC" },
        { "Sylva Brumeval", "Novice", 4, "DRUID", "Player-4620-000000BB" },
    } })
    ns.Panel.CloseIntro()
    return FS, ns
end

local function link(id, name)
    return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r"
end

local function whisper(FS, text, from, guid)
    FS.Fire("CHAT_MSG_WHISPER", text, from or "Sylva-Brumeval", "", "", "", "", 0, 0, "", 0, 1, guid or "Player-4620-000000BB")
end

Test("lecture : liens colles ou separes, numeros, pas une commande", function()
    local FS, ns = officer(0)
    local P = ns.WhisperSR.Parse
    local a, b = link(16800, "Bottes"), link(16805, "Gants")
    Eq(table.concat(P("!SR " .. a .. a), ","), "16800,16800", "colles (double SR)")
    Eq(table.concat(P("!sr " .. a .. " " .. b), ","), "16800,16805", "separes, minuscules")
    Eq(table.concat(P("!SR 16800 16805"), ","), "16800,16805", "numeros")
    Eq(#P("!SR"), 0, "seul")
    Eq(P("salut !SR " .. a), nil, "pas en tete")
    Eq(P("!SRX " .. a), nil, "autre commande")
    -- le numero de la session, colle ou non ; un numero d objet n en est pas un
    local function P2(t)
        local items, nth = P(t)
        return table.concat(items, ",") .. "/" .. tostring(nth)
    end
    Eq(P2("!SR2 " .. a), "16800/2", "session 2")
    Eq(P2("!SR2" .. a .. b), "16800,16805/2", "colle au lien")
    Eq(P2("!sr 1 16800 16805"), "16800,16805/1", "separe, numeros")
    Eq(P2("!SR12"), "/12", "session seule")
    Eq(P2("!SR 16800"), "16800/nil", "numero d objet")
end)

Test("un officier recoit !SR : SR inscrits pour le joueur, reponse prete", function()
    local FS, ns = officer(0)
    local J = ns.Journal
    -- pas de session : rien a inscrire, la reponse le dit
    whisper(FS, "!SR 16800")
    Ok(CorpSRReplyButton:GetAttribute("macrotext"):find("aucune session ouverte", 1, true), "pas de session")
    ns.WhisperSR.Next()
    ns.SessionActions.Open()
    whisper(FS, "!SR " .. link(16800, "Bottes") .. link(16805, "Gants"))
    local sr = J.SR(ns.State(), ns.Distrib.LiveSession(), SYLVA)
    Ok(sr and sr[1] == 16800 and sr[2] == 16805, "SR de Sylva inscrits")
    local rec
    for _, r in ipairs(ns.State().log) do
        if r.e.k == "sr" then rec = r end
    end
    Eq(rec.e.p, SYLVA, "pour Sylva")
    Eq(rec.e.a, ns.Me(), "par l officier")
    Ok(ns.Describe(rec):find("(MP)", 1, true), "historique : par MP")
    Ok(ns.State().raids.MISC and ns.State().raids.MISC.items[16800], "objets ajoutes aux objets connus")
    -- la fenetre et la reponse preparee
    Ok(CorpSRWhisperWindow and CorpSRWhisperWindow:IsShown(), "fenetre")
    local btn = CorpSRReplyButton
    local macro = btn and btn:GetAttribute("macrotext")
    Ok(macro and macro:find("^/w Sylva%-Brumeval ") and macro:find("SR enregistrés", 1, true), "reponse : " .. tostring(macro))
    btn:GetScript("PostClick")(btn)
    Ok(not CorpSRWhisperWindow:IsShown(), "fermee apres la reponse")
    -- trop de SR : refuse, reponse prete
    whisper(FS, "!SR 16800 16805 17076")
    Ok(CorpSRReplyButton:GetAttribute("macrotext"):find("refusés", 1, true), "trois : refuse")
    Eq(#J.SR(ns.State(), ns.Distrib.LiveSession(), SYLVA), 2, "les deux d avant restent")
    ns.WhisperSR.Next()
    -- « !SR » seul : ses SR de la semaine
    whisper(FS, "!SR")
    Ok(CorpSRReplyButton:GetAttribute("macrotext"):find("Tes SR", 1, true), "rappel de ses SR")
    ns.WhisperSR.Next()
    -- un pickup (PU) : memes regles, son nom inscrit pour toute la guilde
    whisper(FS, "!SR 16800", "Pickup-Royaume", "Player-1-ABC")
    Ok(CorpSRReplyButton:GetAttribute("macrotext"):find("SR enregistrés", 1, true), "PU : SR enregistres")
    Ok(CorpSRReplyButton:GetAttribute("macrotext"):find("^/w Pickup%-Royaume "), "reponse au PU")
    Eq(J.SR(ns.State(), ns.Distrib.LiveSession(), "1-ABC")[1], 16800, "SR du PU")
    Eq(ns.Name("1-ABC"), "Pickup Royaume", "nom du PU")
    ns.WhisperSR.Next()
    whisper(FS, "!SR 16800 16805 17076", "Pickup-Royaume", "Player-1-ABC")
    Ok(CorpSRReplyButton:GetAttribute("macrotext"):find("refusés", 1, true), "PU : trois SR refuses aussi")
    ns.WhisperSR.Next()
    -- session verrouillee
    ns.SessionActions.Lock(ns.Distrib.LiveSession(), true)
    whisper(FS, "!SR 17076")
    Ok(CorpSRReplyButton:GetAttribute("macrotext"):find("refusés", 1, true), "verrouille : refuse")
    Eq(J.SR(ns.State(), ns.Distrib.LiveSession(), SYLVA)[1], 16800, "SR inchanges")
    ns.WhisperSR.Next()
    whisper(FS, "!SR")
    Ok(CorpSRReplyButton:GetAttribute("macrotext"):find("SR verrouillés pour", 1, true), "verrouille : ses SR, en lecture")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("plusieurs sessions : !SR1, !SR2 ; sans numero, la reponse les liste", function()
    local FS, ns = officer(0)
    local J, D = ns.Journal, ns.Distrib
    ns.SessionActions.Open({ sr = 2, nm = "Mardi" })
    ns.SessionActions.Open({ sr = 0, nm = "Sans rien" })
    FS.time = FS.time + 60
    ns.SessionActions.Open({ sr = 1, nm = "Jeudi" })
    local function reply()
        local t = CorpSRReplyButton:GetAttribute("macrotext")
        ns.WhisperSR.Next()
        return t
    end
    local function his(x) return table.concat(J.SR(ns.State(), D.SRSessions()[x], SYLVA) or {}, ",") end
    whisper(FS, "!SR 16800")
    local t = reply()
    Ok(t:find("!SR1 = Mardi (2 SR)", 1, true) and t:find("!SR2 = Jeudi (1 SR)", 1, true), "liste : " .. t)
    Ok(#t <= 255, "tient dans un message")
    Eq(his(1) .. "/" .. his(2), "/", "rien d inscrit")
    whisper(FS, "!SR1 16800 16805")
    Ok(reply():find("pour Mardi", 1, true), "enregistres pour Mardi")
    whisper(FS, "!SR2 " .. link(17076, "Lame"))
    Ok(reply():find("pour Jeudi", 1, true), "enregistre pour Jeudi")
    Eq(his(1) .. "/" .. his(2), "16800,16805/17076", "chacune les siens")
    whisper(FS, "!SR2 16800 16805")
    Ok(reply():find("1 SR au plus", 1, true), "trop pour Jeudi")
    whisper(FS, "!SR2")
    Ok(reply():find("Tes SR pour Jeudi", 1, true), "ses SR de Jeudi")
    whisper(FS, "!SR3 16800")
    Ok(reply():find("!SR1 = Mardi", 1, true), "numero inconnu : la liste")
    -- Mardi verrouillee : il n en reste qu une, plus besoin de numero
    ns.SessionActions.Lock(D.SRSessions()[1], true)
    whisper(FS, "!SR 16805")
    Ok(reply():find("pour Jeudi", 1, true), "la seule qui reste")
    Eq(his(1), "16805", "Jeudi change")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("un membre sans le droit Session : rien ; le journal refuse un SR pour autrui sans droit", function()
    local FS, ns = officer(4)
    whisper(FS, "!SR 16800")
    Ok(not ns.Journal.SR(ns.State(), Old(ns.Week()), SYLVA), "rien d inscrit")
    Eq(#ns.WhisperSR.queue, 0, "pas de reponse a faire")
    -- meme ecrit a la main, un SR pour autrui sans le droit est refuse au rejeu
    local e = ns.Write("sr", { i = { 16800 }, p = SYLVA })
    Eq(ns.State().byId[ns.Journal.Id(e)].why, "right", "refuse : droit")
    Eq(#FS.errors, 0, "erreurs")
end)

Test("un PU pose son SR par MP, joue SR en raid et gagne des points comme la guilde", function()
    local FS, ns = officer(0)
    local J, D = ns.Journal, ns.Distrib
    local PU = "1-0000PU01"
    FS.raid = { { "Ilona Ställer", "Player-4620-00D54EFC" }, { "Sylva Brumeval", "Player-4620-000000BB" },
        { "Brann Pugvif", "Player-" .. PU } }
    ns.Write("raid", { r = "MC", nm = "MC", inst = 409, add = { 16800 } })
    ns.SessionActions.Open()
    whisper(FS, "!SR 16800", "Brann-Pugvif", "Player-" .. PU)
    Eq(J.SR(ns.State(), ns.Distrib.LiveSession(), PU)[1], 16800, "SR du PU inscrit")
    Eq(ns.Name(PU), "Brann Pugvif", "nom pris dans le groupe")
    ns.WhisperSR.Next()
    ns.WriteSR(D.LiveSession(), { 16800 }, SYLVA)
    D.Start(16800, 1)
    Ok(table.concat(D.cur.cr, ","):find(PU, 1, true), "le PU compte pour les points du drop")
    FS.Fire("CHAT_MSG_SYSTEM", "Brann Pugvif obtient un 30 (1-110).")
    FS.Fire("CHAT_MSG_SYSTEM", "Sylva Brumeval obtient un 90 (1-110).")
    local c = D.cur.attr.seen[PU]
    Eq(c and c.cat, "sr", "jet SR du PU accepte")
    D.Validate()
    local st = ns.State()
    Eq(st.awards[#st.awards].p, SYLVA, "Sylva gagne")
    Eq(J.Points(st, PU, 16800), 10, "le PU n a pas eu l objet : +10, comme la guilde")
    Eq(#FS.errors, 0, "erreurs")
end)
