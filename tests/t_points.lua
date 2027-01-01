-- Points SR (regles du 16/10/2026) : 2 SR par semaine au total, sur
-- n importe quels objets ; on joue avec les points d avant ; une fois
-- l objet joue, ceux qui l ont SR, etaient dans le raid (cr) et ne l ont pas
-- eu gagnent les points de leurs SR ; credit une seule fois par drop ; le
-- gagnant par SR repasse a 0 ; reserve gardee quand on change d objet.

local ns = Engine()
local J, R = ns.Journal, ns.Rules
local X, Y, Z = 17076, 18814, 16921
local RANKS = { GM = 0, Off = 1, A = 5, B = 5, C = 5 }

-- une soiree : ouverte, verrouillee, des drops { item, cr, award }, fermee
local function evening(b, w, drops, keepOpen)
    local _, sid = b:E("GM", w, "open", {})
    b:E("GM", w, "lock", { s = sid, pr = {} })
    for x, d in ipairs(drops or {}) do
        local f = { s = sid, i = d.item, c = d.c or "ms", p = d.p or "C", r = d.r or 50, cr = d.cr, dr = d.dr or (sid .. "#" .. x) }
        if d.c == "bank" or d.c == "de" then f.p = nil end
        if d.pt then f.pt = d.pt end
        b:E("GM", w, "award", f)
    end
    if not keepOpen then b:E("GM", w, "close", { s = sid }) end
    return sid
end

Test("exemple : 4 drops perdus = 80 points, puis 40 au jet = 120, il gagne", function()
    local b = NewBook(ns, RANKS)
    -- quatre semaines : X tombe, A (double SR, present) ne l a pas : +20
    -- apres chaque jet ; l objet part a un autre
    for w = 1, 4 do
        b:SR("A", w, { X, X })
        evening(b, w, { { item = X, cr = { "A" }, p = "C", c = "ms" } })
    end
    Eq(J.Points(b:State(), "A", X), 80, "80 points apres quatre drops perdus")
    b:SR("A", 5, { X, X })
    b:SR("B", 5, { X })
    local sid = evening(b, 5, {}, true)
    local st = b:State()
    -- semaine 5 : X tombe, A et B presents ; on joue avec les points d avant
    local a = R.NewAttribution({ item = X, count = 1, settings = st.cfg, info = function(p)
        local info = J.Info(st, sid, p, X)
        info.guild, info.present = true, true
        return info
    end })
    local ca = a:Roll("A", 40, 1, 110)
    local cb = a:Roll("B", 105, 1, 110)
    Eq(ca.pts, 80, "80 points de A au moment du jet")
    Eq(ca.total, 120, "total de A")
    Eq(cb.pts, 0, "B : premier drop, pas encore de points")
    Eq(cb.total, 105, "total de B")
    Eq(a:Result().winners[1].p, "A", "A gagne")
    b:E("GM", 5, "award", { s = sid, i = X, p = "A", c = "sr", r = 40, pt = 80, cr = { "A", "B" }, dr = "d5" })
    st = b:State()
    Eq(J.Points(st, "A", X), 0, "A repart de 0")
    Eq(J.Points(st, "B", X), 10, "B ne l a pas eu : +10 apres le jet")
end)

Test("les points viennent apres le jet : pas au SR pose, pas au gagnant", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X })
    b:SR("B", 1, { X, X })
    local sid = evening(b, 1, {}, true)
    local st = b:State()
    Eq(J.Points(st, "A", X), 0, "SR pose, verrouille : 0 point")
    Eq(J.Info(st, sid, "B", X).pts, 0, "le jet de B se fait avec 0")
    -- B gagne en SR : A seul est credite
    b:E("GM", 1, "award", { s = sid, i = X, p = "B", c = "sr", r = 99, pt = 0, cr = { "A", "B" }, dr = "d1" })
    st = b:State()
    Eq(J.Points(st, "A", X), 10, "A perd : +10")
    Eq(J.Points(st, "B", X), 0, "B gagne : rien")
    -- deux exemplaires : le second gagnant (ecriture suivante) rend son credit
    b:SR("A", 2, { Y })
    b:SR("B", 2, { Y })
    b:SR("C", 2, { Y })
    local s2 = evening(b, 2, {}, true)
    b:E("GM", 2, "award", { s = s2, i = Y, p = "A", c = "sr", r = 90, pt = 0, cr = { "A", "B", "C" }, dr = "two" })
    st = b:State()
    Eq(J.Points(st, "B", Y), 10, "apres le 1er gagnant : B credite")
    b:E("GM", 2, "award", { s = s2, i = Y, p = "B", c = "ms", r = 80, cr = { "A", "B", "C" }, dr = "two" })
    st = b:State()
    Eq(J.Points(st, "A", Y), 0, "A gagne le 1er")
    Eq(J.Points(st, "B", Y), 0, "B gagne le 2e (en +1) : credit repris")
    Eq(J.Points(st, "C", Y), 10, "C n en a pas : +10")
end)

Test("pas de drop, pas de points (meme present a la soiree)", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X, Y })
    evening(b, 1, { { item = Z, cr = {} } })
    local st = b:State()
    Eq(J.Points(st, "A", X), 0, "X n est pas tombe")
    Eq(J.Points(st, "A", Y), 0, "Y non plus")
end)

Test("absent au drop : aucun point ; present et pas gagne : +10, double SR : +20", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X, X })
    b:SR("B", 1, { X })
    b:SR("C", 1, { Y })
    evening(b, 1, { { item = X, cr = { "A", "C" } } })     -- B absent ; C present mais SR sur Y
    local st = b:State()
    Eq(J.Points(st, "A", X), 20, "double SR present")
    Eq(J.Points(st, "B", X), 0, "absent")
    Eq(J.Points(st, "C", X), 0, "present sans SR sur X")
end)

Test("un drop credite une seule fois (deux exemplaires, reste)", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X })
    evening(b, 1, {
        { item = X, cr = { "A" }, p = "C", c = "ms", dr = "d1" },
        { item = X, cr = { "A" }, c = "bank", dr = "d1" },
    })
    Eq(J.Points(b:State(), "A", X), 10, "une fois")
    -- un autre drop du meme objet la meme semaine : encore
    evening(b, 1, { { item = X, cr = { "A" }, p = "C", c = "ms", dr = "d2" } })
    Eq(J.Points(b:State(), "A", X), 20, "deuxieme drop")
end)

Test("2 SR par semaine au total, sur n importe quels objets", function()
    local b = NewBook(ns, RANKS)
    local ok = b:SR("A", 1, { X, Z })          -- deux raids differents
    local bad = b:SR("A", 1, { X, Y, Z })
    local st = b:State()
    Eq(st.byId[J.Id(ok)].st, "ok", "deux objets de raids differents")
    Eq(st.byId[J.Id(bad)].why, "nsr", "trois : refuse")
    Eq(table.concat(J.SR(st, Old(1), "A"), ","), X .. "," .. Z, "SR gardes")
end)

Test("SR a reposer chaque semaine", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X })
    evening(b, 1, {})
    Eq(J.SR(b:State(), Old(2), "A"), nil, "rien la semaine suivante")
    evening(b, 2, { { item = X, cr = { "A" } } })
    Eq(J.Points(b:State(), "A", X), 0, "pas de SR cette semaine : pas de points")
end)

Test("changement d objet : les points de l ancien restent en reserve", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X })
    evening(b, 1, { { item = X, cr = { "A" } } })
    b:SR("A", 2, { Y })
    evening(b, 2, { { item = Y, cr = { "A" } } })
    local st = b:State()
    Eq(J.Points(st, "A", X), 10, "reserve X")
    Eq(J.Points(st, "A", Y), 10, "Y")
    b:SR("A", 3, { X })
    evening(b, 3, { { item = X, cr = { "A" } } })
    Eq(J.Points(b:State(), "A", X), 20, "X reprend ou il en etait")
end)

Test("double SR interdit par le GM : refuse", function()
    local b = NewBook(ns, RANKS)
    b:E("GM", 1, "cfg", { c = { dbl = false } })
    local e = b:SR("A", 1, { X, X })
    Eq(b:State().byId[J.Id(e)].why, "dbl", "raison")
end)

Test("SR apres le verrouillage de la semaine : refuse", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X })
    evening(b, 1, {}, true)
    local late = b:SR("A", 1, { Y })
    local st = b:State()
    Eq(st.byId[J.Id(late)].why, "locked", "raison")
    Eq(J.SR(st, Old(1), "A")[1], X, "SR fige")
    -- une deuxieme soiree de la semaine ne rouvre rien
    local again = b:SR("A", 1, { Z })
    Eq(b:State().byId[J.Id(again)].why, "locked", "toujours fige")
end)

Test("anciennes ecritures avec un raid : le dernier SR de la semaine compte", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X }, "MC")
    b:SR("A", 1, { Z }, "ONY")
    Eq(table.concat(J.SR(b:State(), Old(1), "A"), ","), tostring(Z), "le dernier")
end)

Test("points par SR regles par le GM", function()
    local b = NewBook(ns, RANKS)
    b:E("GM", 1, "cfg", { c = { pts = 15 } })
    b:SR("A", 1, { X, X })
    evening(b, 1, { { item = X, cr = { "A" } } })
    Eq(J.Points(b:State(), "A", X), 30, "2 x 15")
end)

Test("objet de plusieurs boss : gagne une fois, plus de jet SR ni de points cette semaine", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X, X })
    b:SR("B", 1, { X })
    local sid = evening(b, 1, {}, true)
    -- 1er boss : X tombe, A le gagne en SR
    b:E("GM", 1, "award", { s = sid, i = X, p = "A", c = "sr", r = 90, pt = 20, cr = { "A", "B" }, dr = "boss1" })
    local st = b:State()
    Eq(J.Points(st, "A", X), 0, "A repart de 0")
    Eq(J.Points(st, "B", X), 10, "B credite")
    Ok(J.SRWon(st, Old(1), "A", X), "A a gagne X cette semaine")
    Eq(J.SRCount(st, Old(1), "A", X), 0, "ses deux SR sont consommes")
    Eq(J.SRCount(st, Old(1), "B", X), 1, "B garde le sien")
    -- 2e boss : X retombe ; A n a plus de jet SR, B si
    local info = function(p)
        local inf = J.Info(st, sid, p, X, true)
        inf.guild, inf.present = true, true
        return inf
    end
    local ia = info("A")
    Eq(ia.sr, 0, "A : plus de SR valable")
    Ok(ia.srwon, "A : SR deja gagne")
    Eq(ia.pts, 0, "A : pas de credit a venir")
    local a = R.NewAttribution({ item = X, count = 1, settings = st.cfg, info = info })
    local c, why = a:Roll("A", 108, 1, 110)
    Eq(c, nil, "jet SR de A refuse")
    Eq(why, "srwon", "raison : deja gagne")
    Ok(a:Roll("A", 70, 1, 100), "A peut encore jouer +1")
    Eq(select(2, a:Manual("A", "sr", 100)), "srwon", "saisie a la main en SR refusee")
    local cb = a:Roll("B", 50, 1, 110)
    Eq(cb and cb.cat, "sr", "B joue en SR")
    Eq(cb.total, 60, "B : 10 points (1er boss perdu) + 50")
    b:E("GM", 1, "award", { s = sid, i = X, p = "B", c = "sr", r = 50, pt = 20, cr = { "A", "B" }, dr = "boss2" })
    st = b:State()
    Eq(J.Points(st, "A", X), 0, "A : rien credite au 2e drop")
    Eq(J.Points(st, "B", X), 0, "B gagne et repart de 0")
    -- la semaine suivante, A peut le reposer et le rejouer
    b:SR("A", 2, { X })
    evening(b, 2, { { item = X, cr = { "A" }, p = "C", c = "ms" } })
    Eq(J.Points(b:State(), "A", X), 10, "semaine 2 : A credite de nouveau")
end)

Test("objet gagne en +1, en banque ou au desenchantement : le SR suit le gagnant seulement", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X })
    b:SR("B", 1, { X })
    local sid = evening(b, 1, { { item = X, cr = { "A", "B" }, p = "A", c = "ms" } }, true)
    local st = b:State()
    Eq(J.SRCount(st, Old(1), "A", X), 0, "gagne en +1 : SR de A consomme")
    Eq(J.SRCount(st, Old(1), "B", X), 1, "B garde le sien")
    b:E("GM", 1, "award", { s = sid, i = X, c = "de", cr = { "A", "B" }, dr = "boss2" })
    st = b:State()
    Eq(J.SRCount(st, Old(1), "B", X), 1, "desenchante : B garde son SR")
    Eq(J.Points(st, "B", X), 20, "B credite aux deux drops")
    Eq(J.Points(st, "A", X), 0, "A l a gagne : pas de points")
    -- annuler le gain de A rend son SR
    local id
    for _, r in ipairs(st.log) do
        if r.e.k == "award" and r.e.p == "A" then id = r.id end
    end
    b:E("GM", 1, "undo", { ref = id, y = "erreur" })
    Eq(J.SRCount(b:State(), Old(1), "A", X), 1, "gain annule : SR de A rendu")
end)

------------------------------------------------------------------------------
-- SR session par session (02/01/2027) : chaque session a son nombre de SR et
-- son verrou ; 0 = sans SR
------------------------------------------------------------------------------

local function open(b, w, sr, nm)
    local _, sid = b:E("GM", w, "open", { sr = sr, nm = nm })
    return sid
end
local function put(b, p, w, sid, items) return b:E(p, w, "sr", { s = sid, i = items }) end
local function why(b, e)
    local r = b:State().byId[J.Id(e)]
    return r.st == "ok" and "ok" or r.why
end
local function has(b, sid, p, now)
    local st = b:State()
    return table.concat(J.SR(st, st.sessions[sid], p, now) or {}, ",")
end

Test("deux sessions la meme semaine : chacune ses SR, son nombre et son verrou", function()
    local b = NewBook(ns, RANKS)
    local s1, s2 = open(b, 1, 2, "Mardi"), open(b, 1, 1, "Jeudi")
    Eq(b:State().sessions[s1].nm, "Mardi", "nom donne a la creation")
    Eq(why(b, put(b, "A", 1, s1, { X, Y })), "ok", "deux dans Mardi")
    Eq(why(b, put(b, "A", 1, s2, { Z })), "ok", "un dans Jeudi")
    Eq(why(b, put(b, "A", 1, s2, { X, Z })), "nsr", "pas deux dans Jeudi")
    Eq(has(b, s1, "A") .. "/" .. has(b, s2, "A"), X .. "," .. Y .. "/" .. Z, "separes")
    -- Mardi verrouillee : Jeudi reste ouverte
    b:E("GM", 1, "lock", { s = s1, pr = { "A", "B" } })
    Eq(why(b, put(b, "A", 1, s1, { Z })), "locked", "Mardi figee")
    Eq(why(b, put(b, "A", 1, s2, { X })), "ok", "Jeudi encore libre")
    local st = b:State()
    Ok(J.Locked(st, st.sessions[s1]) and not J.Locked(st, st.sessions[s2]), "un verrou chacune")
    Ok(not st.locks[1], "la semaine n est pas verrouillee")
    -- les points : ceux de la session ou l objet tombe
    b:E("GM", 1, "award", { s = s1, i = Y, c = "bank", dr = "d1", cr = { "A" } })
    Eq(J.Points(b:State(), "A", Y), 10, "Y reserve mardi, tombe mardi")
    b:E("GM", 1, "award", { s = s2, i = Y, c = "bank", dr = "d2", cr = { "A" } })
    Eq(J.Points(b:State(), "A", Y), 10, "pas reserve jeudi : rien de plus")
    b:E("GM", 1, "close", { s = s2 })
    Eq(why(b, put(b, "A", 1, s2, { Z })), "closed", "fermee")
end)

Test("session sans SR : ni SR, ni jet SR, ni points", function()
    local b = NewBook(ns, RANKS)
    b:SR("B", 1, { X })                       -- SR de la semaine d une ancienne version
    local sid = open(b, 1, 0)
    Eq(why(b, put(b, "A", 1, sid, { X })), "nosr", "SR refuse")
    b:E("GM", 1, "award", { s = sid, i = X, c = "bank", dr = "d1", cr = { "A", "B" } })
    local st = b:State()
    Eq(J.Points(st, "A", X) + J.Points(st, "B", X), 0, "aucun point")
    Eq(J.Info(st, sid, "B", X).sr, 0, "pas de jet SR")
    Eq(next(J.SRs(st, st.sessions[sid])), nil, "personne n a de SR")
end)

Test("session prevue d avance : elle compte pour la semaine ou elle se joue", function()
    local b = NewBook(ns, RANKS)
    local s1, s2 = open(b, 1, 2), open(b, 1, 2)
    put(b, "A", 1, s1, { X })
    put(b, "A", 1, s2, { X })
    b:E("GM", 1, "lock", { s = s1, pr = {} })
    b:E("GM", 1, "award", { s = s1, i = X, p = "A", c = "ms", r = 90, dr = "d1", cr = { "A" } })
    -- la semaine 1 : X deja gagne, son SR de la deuxieme est consomme...
    local st = b:State()
    Eq(J.Info(st, s2, "A", X, 1).sr, 0, "semaine 1 : SR consomme")
    Ok(J.Info(st, s2, "A", X, 1).looted, "semaine 1 : deja loot")
    -- ... la semaine 2, il vaut de nouveau
    Eq(J.Info(st, s2, "A", X, 2).sr, 1, "semaine 2 : SR valable")
    Ok(not J.Info(st, s2, "A", X, 2).looted, "semaine 2 : plus deja loot")
    b:E("GM", 2, "lock", { s = s2, pr = {} })
    st = b:State()
    Eq(st.sessions[s2].w, 2, "jouee en semaine 2")
    Eq(J.Info(st, s2, "A", X, 3).sr, 1, "et elle y reste")
    b:E("GM", 2, "award", { s = s2, i = X, p = "B", c = "ms", r = 90, dr = "d2", cr = { "A" } })
    Eq(J.Points(b:State(), "A", X), 10, "credite")
end)

Test("membre pas a jour : ses SR de la semaine valent dans les sessions, dans leur limite", function()
    local b = NewBook(ns, RANKS)
    b:SR("A", 1, { X, Y })
    b:SR("B", 1, { X, Y })
    local s1, s2 = open(b, 1, 1), open(b, 1, 2)
    Eq(has(b, s1, "A"), tostring(X), "1 SR : le premier")
    Eq(has(b, s2, "A"), X .. "," .. Y, "2 SR : les deux")
    -- il pose dans une session : ceux-la comptent ; il les retire : plus rien
    put(b, "A", 1, s2, { Z })
    Eq(has(b, s2, "A") .. "/" .. has(b, s1, "A"), Z .. "/" .. X, "ceux de la session d abord")
    put(b, "A", 1, s2, {})
    Eq(has(b, s2, "A"), "", "tous retires")
    -- figes au verrou, meme s il change ceux de la semaine ensuite
    b:E("GM", 1, "lock", { s = s1, pr = {} })
    Eq(why(b, b:SR("B", 1, { Z })), "ok", "ceux de la semaine bougent encore")
    Eq(has(b, s1, "B") .. "/" .. has(b, s2, "B"), X .. "/" .. Z, "session verrouillee figee")
    Eq(has(b, s2, "B", 2), "", "la semaine suivante : a reposer")
end)

Test("anciennes sessions : le verrou vaut toujours pour la semaine ; annuler un verrou rend les SR", function()
    local b = NewBook(ns, RANKS)
    local _, old = b:E("GM", 1, "open", {})
    Eq(why(b, put(b, "A", 1, old, { X })), "session", "pas de SR a son nom")
    b:SR("A", 1, { X })
    b:E("GM", 1, "lock", { s = old, pr = {} })
    Eq(why(b, b:SR("A", 1, { Y })), "locked", "semaine verrouillee")
    Eq(has(b, old, "A"), tostring(X), "SR de la semaine")
    -- une nouvelle session la meme semaine : a elle, ses SR
    local sid = open(b, 1, 2)
    Eq(has(b, sid, "A"), "", "ceux d une semaine deja jouee ne reviennent pas")
    Eq(why(b, put(b, "A", 1, sid, { Y })), "ok", "on y pose les siens")
    local _, lock = b:E("GM", 1, "lock", { s = sid, pr = {} })
    Eq(why(b, put(b, "A", 1, sid, { Z })), "locked", "verrouillee")
    b:E("GM", 1, "undo", { ref = lock, y = "trop tot" })
    Eq(why(b, put(b, "A", 1, sid, { Z })), "ok", "verrou annule : ouverte")
    -- supprimer la session emporte ses SR
    b:E("GM", 1, "sdel", { s = sid })
    Eq(b:State().sessions[sid], nil, "supprimee")
end)

Test("ecritures mal formees : nombre de SR et session", function()
    local b = NewBook(ns, RANKS)
    local function bad(f)
        local e = { a = "GM", rk = 0, t = 5000000, n = 1, w = 1 }
        for k, v in pairs(f) do e[k] = v end
        return J.NewStore({}):Add(e)
    end
    Eq(bad({ k = "open", sr = 2, nm = "Mardi" }), "new", "bonne")
    Eq(bad({ k = "open", sr = 11 }), "bad", "11 SR")
    Eq(bad({ k = "open", sr = -1 }), "bad", "negatif")
    Eq(bad({ k = "open", sr = 1.5 }), "bad", "pas entier")
    Eq(bad({ k = "open", nm = ("x"):rep(41) }), "bad", "nom trop long")
    Eq(bad({ k = "sr", i = { X }, s = 12 }), "bad", "session pas un texte")
end)
