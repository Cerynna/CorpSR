--[[--------------------------------------------------------------------------
    CorpSR - journal d ecritures et rejeu (Lua pur : aucune API du jeu)

    Toutes les donnees de la guilde sont un journal. On y ajoute des
    ecritures, on n en efface jamais : une erreur se corrige par une
    ecriture d annulation. Points, SR, sessions et historique se
    recalculent en rejouant le journal dans un ordre fixe (heure du
    serveur, puis auteur, puis compteur). Chaque membre obtient donc le
    meme resultat, quel que soit l ordre d arrivee des ecritures et meme
    s il en recoit une deux fois.

    Une ecriture (cles courtes : elles voyagent dans les messages d addon) :
      a  auteur (cle de joueur : GUID sans « Player- »)
      t  heure du serveur (secondes)     n  compteur de l auteur dans la seconde
      rk grade de l auteur quand il a ecrit (0 = GM)
      w  semaine (index calcule par l auteur, voir J.Week)
      k  type, puis ses champs :
        cfg    c                      reglages complets (GM seulement)
        raid   r, nm, inst, add, del, drop
                                      groupe d objets r (un raid, appris en tombant) :
                                      ajouter est ouvert a tous, retirer demande le droit
        sr     s, i, (p)              SR de l AUTEUR dans la session s (i = itemIDs,
                                      n importe lesquels, n importe quel raid) ;
                                      sans s (avant 0.4.37) : pour la semaine w ;
                                      p : SR d un autre joueur (sans CorpSR, par
                                      « !SR » en MP), inscrit par un membre qui a
                                      le droit « session »
        open   (r), sr, (nm)          ouvre une soiree (plusieurs raids possibles) ;
                                      son id = celui de l ecriture ; sr = nombre de
                                      SR par joueur, 0 = sans SR (sans sr, avant
                                      0.4.37 : les SR de la semaine) ; nm = son nom
        lock   s, pr                  verrouille les SR de la session (avant 0.4.37 :
                                      ceux de toute la semaine)
        pres   s, p, on               presence (information seulement)
        close  s                      ferme la soiree
        reopen s                      rouvre une soiree fermee
        sname  s, nm                  renomme la soiree (nm : 40 caracteres au plus)
        sdel   s                      supprime la soiree : elle et tout ce qui s y
                                      rattache (verrou, attributions et leurs
                                      points) sont annules ; avec des attributions,
                                      il faut aussi le droit « undo ». Annuler la
                                      suppression retablit tout.
        award  s, i, p, c, r, pt, q, dr, cr
                                      objet i a p : categorie c, jet r, points pt,
                                      q = classement { {p, c, r}... } (transparence),
                                      dr = drop (attribution), cr = presents qui l ont
                                      SR : credites au drop (une fois par drop) ;
                                      m = true : gagnant choisi par le
                                      distributeur (a la place du classement)
        fix    p, i, d, y             correction de d points, raison y obligatoire
        undo   ref, y                 annule l ecriture ref, raison y obligatoire
        reset                         reinitialisation complete (GM seulement) :
                                      tout ce qui la precede est efface chez
                                      chaque membre, puis refuse (voir le magasin)

    Rejeu, en trois passes :
      1. droits : reglages en vigueur au moment de chaque ecriture, grade
         de son auteur (rk) ;
      2. annulations, de la derniere a la premiere (annuler une annulation
         retablit l ecriture) ; les reglages ne s annulent pas, le GM en
         publie de nouveaux ;
      3. effets, dans l ordre : SR, soirees, attributions (credits au drop)...
    Regles du 16/10/2026 : des SR sur n importe quels objets ; on gagne les
    points d un SR quand l objet tombe et qu on est dans le raid ; le
    gagnant par SR repasse a 0 sur l objet.
    Regles du 02/01/2027 : les SR se posent session par session. Chaque
    session dit a sa creation combien de SR chacun y pose (0 : sans SR,
    donc ni jet SR ni points), et son verrou ne fige que les siens :
    plusieurs sessions peuvent etre ouvertes dans la semaine.
    Une ecriture refusee reste dans le journal, avec sa raison.
----------------------------------------------------------------------------]]

local _, ns = ...

local R = ns.Rules
local floor, format, sort = math.floor, string.format, table.sort
local isInt, copy = R.IsInt, R.Copy

local J = {}
ns.Journal = J

J.WEEK = 7 * 24 * 3600

-- droit demande par chaque type d ecriture (sr : chacun pour lui-meme)
local RIGHT = {
    raid = "raids", open = "session", lock = "session", close = "session",
    pres = "session", award = "award", fix = "fix", undo = "undo",
    reopen = "session", sname = "session", sdel = "session",
}
J.RIGHT = RIGHT

local function num(v) return format("%.0f", v) end

function J.Id(e) return e.a .. "." .. num(e.t) .. "." .. num(e.n) end

--- L inverse : { a, t, n } d un identifiant (pour l ordre), ou nil.
function J.FromId(id)
    if type(id) ~= "string" then return nil end
    local a, t, n = id:match("^(.+)%.(%d+)%.(%d+)$")
    if not a then return nil end
    return { a = a, t = tonumber(t), n = tonumber(n) }
end

--- Semaine d une heure du serveur. anchor = heure d une reinitialisation
-- hebdomadaire (n importe laquelle : seul son reste modulo 7 jours sert).
function J.Week(t, anchor)
    return floor((t - (anchor % J.WEEK)) / J.WEEK)
end

------------------------------------------------------------------------------
-- Forme des ecritures
------------------------------------------------------------------------------

local function isStr(v, max) return type(v) == "string" and #v > 0 and #v <= max end
local function isList(v, max, check)
    if type(v) ~= "table" or #v > max then return false end
    local n = 0
    for _ in pairs(v) do n = n + 1 end
    if n ~= #v then return false end
    for _, x in ipairs(v) do
        if not check(x) then return false end
    end
    return true
end
local function isItem(v) return isInt(v, 1, 10000000) end
local function isKey(v) return isStr(v, 48) end
-- noms des pickups (hors guilde) : { [cle] = nom }, pour que toute la guilde
-- les affiche (17/10)
local function isNames(v)
    if type(v) ~= "table" then return false end
    local n = 0
    for k, x in pairs(v) do
        n = n + 1
        if n > 40 or not (isKey(k) and isStr(x, 48)) then return false end
    end
    return true
end

-- boss des objets d un raid : { [itemID] = nom du boss } (import depuis
-- Dungeon Journal, 10/12)
local function isBosses(v)
    if type(v) ~= "table" then return false end
    local n = 0
    for k, x in pairs(v) do
        n = n + 1
        if n > 400 or not (isItem(k) and isStr(x, 64)) then return false end
    end
    return true
end

local FORM = {
    cfg = function(e) return type(e.c) == "table" end,
    raid = function(e)
        return isStr(e.r, 32) and (e.nm == nil or isStr(e.nm, 64))
            and (e.inst == nil or isInt(e.inst, 0, 10000000))
            and (e.add == nil or isList(e.add, 300, isItem))
            and (e.del == nil or isList(e.del, 300, isItem))
            and (e.drop == nil or type(e.drop) == "boolean")
            and (e.bo == nil or isBosses(e.bo))
    end,
    sr = function(e)
        return (e.r == nil or isStr(e.r, 32)) and (e.p == nil or isKey(e.p)) and isList(e.i, 10, isItem)
            and (e.pn == nil or isStr(e.pn, 48)) and (e.s == nil or isKey(e.s))
    end,
    open = function(e)
        return (e.r == nil or isStr(e.r, 32)) and (e.sr == nil or isInt(e.sr, 0, 10))
            and (e.nm == nil or isStr(e.nm, 40))
    end,
    lock = function(e) return isKey(e.s) and isList(e.pr, 80, isKey) end,
    pres = function(e) return isKey(e.s) and isKey(e.p) and type(e.on) == "boolean" end,
    close = function(e) return isKey(e.s) end,
    reopen = function(e) return isKey(e.s) end,
    sname = function(e) return isKey(e.s) and isStr(e.nm, 40) end,
    sdel = function(e) return isKey(e.s) end,
    award = function(e)
        if not (isKey(e.s) and isItem(e.i)) then return false end
        if not (R.PRIO[e.c] or R.LEFTOVER[e.c]) then return false end
        if e.c ~= "bank" and e.c ~= "de" and not isKey(e.p) then return false end
        if e.p ~= nil and not isKey(e.p) then return false end
        if e.r ~= nil and not isInt(e.r, 0, 100000) then return false end
        if e.pt ~= nil and not isInt(e.pt, 0, 1000000) then return false end
        if e.dr ~= nil and not isStr(e.dr, 80) then return false end
        if e.cr ~= nil and not isList(e.cr, 40, isKey) then return false end
        if e.m ~= nil and e.m ~= true then return false end
        if e.nms ~= nil and not isNames(e.nms) then return false end
        return e.q == nil or isList(e.q, 80, function(x)
            return type(x) == "table" and isKey(x[1]) and type(x[2]) == "string" and isInt(x[3], 0, 100000)
        end)
    end,
    fix = function(e)
        return isKey(e.p) and isItem(e.i) and isInt(e.d, -100000, 100000) and e.d ~= 0
            and isStr(e.y, 200)
    end,
    undo = function(e) return isKey(e.ref) and isStr(e.y, 200) end,
    -- seul le GM reinitialise : une autre est mal formee, refusee partout
    reset = function(e) return e.rk == 0 end,
}

--- Une ecriture bien formee ?
function J.Check(e)
    if type(e) ~= "table" then return false end
    if not (isKey(e.a) and isInt(e.t, 1, 4000000000) and isInt(e.n, 1, 100000)
        and isInt(e.rk, 0, 9) and isInt(e.w, -100000, 100000)) then
        return false
    end
    local f = FORM[e.k]
    return f ~= nil and f(e) == true
end

------------------------------------------------------------------------------
-- Encodage deterministe (messages d addon, empreintes, comparaisons)
--   s<long>:<texte>  i<entier>;  f<reel>;  T  F  { cle valeur ... }
-- Les cles d une table sont triees : meme contenu = meme texte.
------------------------------------------------------------------------------

local function keyLess(x, y)
    local tx, ty = type(x), type(y)
    if tx ~= ty then return tx == "number" end
    return x < y
end

local function encode(v, out)
    local tv = type(v)
    if tv == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif tv == "number" then
        if v == floor(v) and v > -2 ^ 53 and v < 2 ^ 53 then
            out[#out + 1] = "i" .. num(v) .. ";"
        else
            out[#out + 1] = "f" .. format("%.17g", v) .. ";"
        end
    elseif tv == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif tv == "table" then
        out[#out + 1] = "{"
        local keys = {}
        for k in pairs(v) do
            local tk = type(k)
            if tk == "string" or tk == "number" then keys[#keys + 1] = k end
        end
        sort(keys, keyLess)
        for _, k in ipairs(keys) do
            encode(k, out)
            encode(v[k], out)
        end
        out[#out + 1] = "}"
    else
        error("encode: " .. tv)
    end
end

function J.Encode(v)
    local out = {}
    encode(v, out)
    return table.concat(out)
end

local function decode(s, pos, depth)
    if depth > 12 then error("depth") end
    local c = s:sub(pos, pos)
    if c == "s" then
        local colon = s:find(":", pos, true)
        local len = tonumber(s:sub(pos + 1, colon - 1))
        if not len or colon + len > #s then error("len") end
        return s:sub(colon + 1, colon + len), colon + len + 1
    elseif c == "i" or c == "f" then
        local semi = s:find(";", pos, true)
        local v = tonumber(s:sub(pos + 1, semi - 1))
        if not v then error("num") end
        return v, semi + 1
    elseif c == "T" then
        return true, pos + 1
    elseif c == "F" then
        return false, pos + 1
    elseif c == "{" then
        local t = {}
        pos = pos + 1
        while s:sub(pos, pos) ~= "}" do
            if pos > #s then error("open") end
            local k, v
            k, pos = decode(s, pos, depth + 1)
            v, pos = decode(s, pos, depth + 1)
            t[k] = v
        end
        return t, pos + 1
    end
    error("tag")
end

--- Rend la valeur, ou nil si le texte est abime.
function J.Decode(s)
    if type(s) ~= "string" or s == "" then return nil end
    local ok, v, pos = pcall(decode, s, 1, 0)
    if ok and pos == #s + 1 then return v end
    return nil
end

--- Empreinte 32 bits d un texte (arithmetique simple : Lua 5.1 et 5.3).
function J.Hash(s, h)
    h = h or 5381
    for i = 1, #s do
        h = (h * 33 + s:byte(i)) % 4294967296
    end
    return h
end

------------------------------------------------------------------------------
-- Rejeu
------------------------------------------------------------------------------

local function before(x, y)
    if x.t ~= y.t then return x.t < y.t end
    if x.a ~= y.a then return x.a < y.a end
    return x.n < y.n
end
J.Before = before


local function getPts(st, p, i)
    local t = st.pts[p]
    return (t and t[i]) or 0
end

local function setPts(st, p, i, v)
    local t = st.pts[p]
    if not t then
        t = {}
        st.pts[p] = t
    end
    if v == 0 then t[i] = nil else t[i] = v end
end

-- SR d un joueur pour une semaine (liste d itemIDs) ou nil : ceux des
-- ecritures sans session (avant 0.4.37)
local function srOf(st, w, p)
    local t = st.sr[w]
    return t and t[p]
end

local function count(list, item)
    local n = 0
    for _, i in ipairs(list or {}) do
        if i == item then n = n + 1 end
    end
    return n
end

-- semaine d une session : celle ou elle s est jouee (verrou ou premiere
-- attribution) ; prevue d avance et pas commencee : now, la semaine en cours
local function weekOf(s, now)
    if s.nsr and not s.started and now then return now end
    return s.w
end

-- SR poses pour la semaine par un membre pas encore en 0.4.37 : ils valent
-- dans chaque session ou il n a rien pose (les premiers, s il en a trop)
local function weekSR(st, s, p, w)
    if s.nsr == 0 or st.locks[w] then return nil end
    local list = srOf(st, w, p)
    if not list then return nil end
    local out = {}
    for x = 1, math.min(#list, s.nsr) do out[x] = list[x] end
    return out
end

-- SR d un joueur dans une session (liste d itemIDs, vide s il les a tous
-- retires) ou nil ; une ancienne session (sans nsr) a ceux de sa semaine
local function sessionSR(st, s, p, now)
    if not s.nsr then return srOf(st, s.w, p) end
    if s.srs[p] then return s.srs[p] end
    if s.locked then return nil end
    return weekSR(st, s, p, weekOf(s, now))
end

-- l objet a-t-il deja ete gagne par ce joueur cette semaine ? (regle du
-- 16/10 : un objet de plusieurs boss qui retombe ne se rejoue plus en SR)
local function srWon(st, w, p, item)
    local t = st.won[w]
    t = t and t[p]
    return (t and t[item]) == true
end

-- SR encore valables sur l objet : ceux de la session, sauf s il est deja
-- gagne cette semaine
local function srLive(st, s, p, item, now)
    if srWon(st, weekOf(s, now), p, item) then return 0 end
    return count(sessionSR(st, s, p, now), item)
end

local function uniqueSorted(list)
    local seen, out = {}, {}
    for _, x in ipairs(list or {}) do
        if not seen[x] then
            seen[x] = true
            out[#out + 1] = x
        end
    end
    sort(out)
    return out
end

local APPLY = {}

function APPLY.cfg() return true end
function APPLY.reset() return true end   -- rien avant elle : l etat part de zero
function APPLY.undo() return true end

function APPLY.raid(st, e)
    local r = st.raids[e.r]
    if e.drop then
        if not r or r.gone then return false, "raid" end
        r.gone = true
        return true
    end
    if not r then
        r = { key = e.r, items = {}, list = {} }
        st.raids[e.r] = r
        st.raidOrder[#st.raidOrder + 1] = e.r
    end
    r.gone = nil
    if e.nm and (e.del or not r.nm) then r.nm = e.nm end
    if e.inst then r.inst = e.inst end
    for _, i in ipairs(e.add or {}) do
        if r.removed then r.removed[i] = nil end
        if not r.items[i] then
            r.items[i] = true
            r.list[#r.list + 1] = i
        end
    end
    if e.bo then
        r.boss = r.boss or {}
        for i, name in pairs(e.bo) do r.boss[i] = name end
    end
    for _, i in ipairs(e.del or {}) do
        -- retire a la main : l import de Dungeon Journal ne le remet pas
        r.removed = r.removed or {}
        r.removed[i] = true
        if r.items[i] then
            r.items[i] = nil
            if r.boss then r.boss[i] = nil end
            for x = #r.list, 1, -1 do
                if r.list[x] == i then table.remove(r.list, x) end
            end
        end
    end
    return true
end

-- SR d une session : autant que la session en permet, sur n importe quels
-- objets. Sans session (avant 0.4.37) : pour toute la semaine ; le raid
-- d une ancienne ecriture (champ r) ne compte plus
function APPLY.sr(st, e, cfg)
    local s
    if e.s then
        s = st.sessions[e.s]
        if not s or not s.nsr then return false, "session" end
        if s.closed then return false, "closed" end
        if s.nsr == 0 then return false, "nosr" end
    end
    if (s and s.locked) or (not s and st.locks[e.w]) then return false, "locked" end
    if #e.i > (s and s.nsr or cfg.nsr) then return false, "nsr" end
    if not cfg.dbl then
        local seen = {}
        for _, i in ipairs(e.i) do
            if seen[i] then return false, "dbl" end
            seen[i] = true
        end
    end
    if s then
        s.srs[e.p or e.a] = copy(e.i)   -- vide : il n en veut plus ici
    else
        local t = st.sr[e.w]
        if not t then
            t = {}
            st.sr[e.w] = t
        end
        t[e.p or e.a] = (#e.i > 0) and copy(e.i) or nil
    end
    if e.p and e.pn then st.names[e.p] = e.pn end
    return true
end

function APPLY.open(st, e, cfg, rec, id) -- luacheck: ignore cfg rec
    st.sessions[id] = { id = id, r = e.r, w = e.w, t = e.t, by = e.a, present = {},
        nm = e.nm, nsr = e.sr, srs = e.sr and {} or nil }
    st.order[#st.order + 1] = id
    return true
end

local function liveSession(st, sid)
    local s = st.sessions[sid]
    if not s then return nil, "session" end
    if s.closed then return nil, "closed" end
    return s
end

-- la session commence (verrou ou premiere attribution) : prevue d avance,
-- elle compte pour la semaine ou elle se joue
local function start(s, e)
    if s.started then return end
    s.started = e.t
    if s.nsr then s.w = e.w end
end

-- verrouillage : fige les SR de la session (ancienne session : ceux de
-- toute la semaine, le premier verrou de la semaine compte)
function APPLY.lock(st, e)
    local s, why = liveSession(st, e.s)
    if not s then return false, why end
    if s.locked then return false, "already" end
    start(s, e)
    if s.nsr then
        -- ceux poses pour la semaine par un membre pas a jour sont figes aussi
        for p in pairs(st.sr[s.w] or {}) do s.srs[p] = s.srs[p] or weekSR(st, s, p, s.w) end
    elseif not st.locks[s.w] then
        st.locks[s.w] = e.t
    end
    s.locked = e.t
    for _, p in ipairs(e.pr) do s.present[p] = true end
    return true
end

-- presence : simple information (les points ne dependent plus de la soiree)
function APPLY.pres(st, e)
    local s, why = liveSession(st, e.s)
    if not s then return false, why end
    s.present[e.p] = e.on or nil
    return true
end

function APPLY.reopen(st, e)
    local s = st.sessions[e.s]
    if not s then return false, "session" end
    if not s.closed then return false, "notclosed" end
    s.closed = nil
    return true
end

function APPLY.sname(st, e)
    local s = st.sessions[e.s]
    if not s then return false, "session" end
    s.nm = e.nm
    return true
end

function APPLY.sdel() return true end   -- la soiree et ses ecritures sont annulees (passe 2)

function APPLY.close(st, e)
    local s, why = liveSession(st, e.s)
    if not s then return false, why end
    s.closed = e.t
    return true
end

-- Attribution. Regle du 16/10 (au soir) : on joue avec les points d avant ;
-- une fois l objet joue, ceux qui l ont SR, etaient dans le raid et ne l ont
-- pas eu gagnent les points de leurs SR dessus (cr : liste du distributeur,
-- sans ceux qui ont passe). Un drop (dr : identifiant de l attribution,
-- sinon l ecriture elle-meme) credite une seule fois, meme s il y a
-- plusieurs exemplaires ou un reste : chaque gagnant du drop en est retire,
-- y compris celui d une ecriture suivante (son credit est repris). Un gain
-- par SR remet le gagnant a 0 sur l objet.
function APPLY.award(st, e, cfg, rec, id)
    local s, why = liveSession(st, e.s)
    if not s then return false, why end
    start(s, e)
    rec.fx = {}
    for k, n in pairs(e.nms or {}) do st.names[k] = n end
    local drop = e.dr or id
    local d = st.drops[drop]
    if not d then
        d = { won = {}, got = {} }
        st.drops[drop] = d
    end
    if e.p and R.PRIO[e.c] then
        d.won[e.p] = true
        local back = d.got[e.p]
        if back then
            d.got[e.p] = nil
            setPts(st, e.p, e.i, math.max(0, getPts(st, e.p, e.i) - back))
            rec.fx[#rec.fx + 1] = { p = e.p, i = e.i, d = -back }
        end
    end
    if not d.credited then
        d.credited = true
        for _, p in ipairs(uniqueSorted(e.cr)) do
            local n = (not d.won[p]) and srLive(st, s, p, e.i) or 0
            if n > 0 then
                local v = n * cfg.pts
                setPts(st, p, e.i, getPts(st, p, e.i) + v)
                d.got[p] = v
                rec.fx[#rec.fx + 1] = { p = p, i = e.i, d = v }
            end
        end
    end
    if e.c == "sr" then
        local b = getPts(st, e.p, e.i)
        setPts(st, e.p, e.i, 0)
        rec.fx[#rec.fx + 1] = { p = e.p, i = e.i, d = -b }
    end
    -- gagne par un joueur (pas banque ni desenchantement) : ses SR dessus
    -- sont consommes pour la semaine, double SR compris
    if R.PRIO[e.c] then
        local t = st.won[s.w]
        if not t then
            t = {}
            st.won[s.w] = t
        end
        local m = t[e.p]
        if not m then
            m = {}
            t[e.p] = m
        end
        m[e.i] = true
    end
    if R.LOOTS[e.c] then
        local l = st.looted[e.p]
        if not l then
            l = { s = {}, w = {} }
            st.looted[e.p] = l
        end
        l.s[s.id] = true
        l.w[s.w] = true
    end
    st.awards[#st.awards + 1] = { id = id, s = s.id, r = s.r, w = s.w, i = e.i, p = e.p, c = e.c, roll = e.r, pt = e.pt, t = e.t, dr = drop }
    return true
end

function APPLY.fix(st, e, _, rec)
    local b = getPts(st, e.p, e.i)
    local v = b + e.d
    if v < 0 then v = 0 end
    setPts(st, e.p, e.i, v)
    rec.fx = { { p = e.p, i = e.i, d = v - b } }
    return true
end

local function newState()
    return {
        cfg = R.Settings(nil),
        raids = {}, raidOrder = {},
        sessions = {}, order = {},
        sr = {},        -- [semaine][joueur] = { itemID, itemID } (sans session, avant 0.4.37)
        locks = {},     -- [semaine] = heure du premier verrouillage (idem)
        drops = {},     -- [identifiant du drop] = { won, got, credited } : gagnants, points donnes
        pts = {},       -- [joueur][itemID] = points (en cours et en reserve)
        looted = {},    -- [joueur] = { s = { [session] = true }, w = { [semaine] = true } }
        won = {},       -- [semaine][joueur][itemID] = true : objet gagne (SR consommes)
        names = {},     -- [cle] = nom des pickups (champs pn et nms des ecritures)
        awards = {},
        log = {},       -- une ligne par ecriture, dans l ordre : { id, e, st, why, by, fx }
        byId = {},
    }
end

-- droit demande par une ecriture : ajouter des objets est ouvert a tous
local function rightOf(e)
    if e.k == "raid" and not e.del and not e.drop then return nil end
    -- ses propres SR : aucun droit ; ceux d un autre : le droit « session »
    if e.k == "sr" then return (e.p and e.p ~= e.a) and "session" or nil end
    return RIGHT[e.k]
end

--- Rejoue une liste d ecritures (deja controlees par J.Check).
function J.Replay(list)
    local sorted = {}
    for i, e in ipairs(list) do sorted[i] = e end
    sort(sorted, before)

    local ids, index = {}, {}
    for i, e in ipairs(sorted) do
        ids[i] = J.Id(e)
        index[ids[i]] = i
    end

    -- 1. droits, avec les reglages en vigueur
    local cfg = R.Settings(nil)
    local valid, why, cfgAt = {}, {}, {}
    for i, e in ipairs(sorted) do
        local right = rightOf(e)
        if e.k == "sdel" then cfgAt[i] = cfg end
        if e.k == "cfg" then
            if e.rk == 0 then
                cfg = R.Settings(e.c)
                valid[i] = true
            else
                why[i] = "right"
            end
        elseif not right or R.Can(cfg, e.rk, right) then
            valid[i] = true
        else
            why[i] = "right"
        end
    end

    -- 2. annulations, de la derniere a la premiere
    local undone = {}
    for i = #sorted, 1, -1 do
        local e = sorted[i]
        if e.k == "undo" and valid[i] and not undone[i] then
            local j = index[e.ref]
            if j and j < i and sorted[j].k ~= "cfg" and sorted[j].k ~= "reset" then
                undone[j] = i
            else
                valid[i] = nil
                why[i] = "target"
            end
        elseif e.k == "sdel" and valid[i] and not undone[i] then
            -- supprimer une soiree : elle et ce qui s y rattache sont annules
            local j0 = index[e.s]
            local awards = false
            if j0 then
                for j = j0 + 1, i - 1 do
                    if sorted[j].s == e.s and sorted[j].k == "award" and not undone[j] then awards = true end
                end
            end
            if not j0 or j0 >= i or sorted[j0].k ~= "open" then
                valid[i], why[i] = nil, "target"
            elseif awards and not R.Can(cfgAt[i], e.rk, "undo") then
                valid[i], why[i] = nil, "right"
            else
                undone[j0] = undone[j0] or i
                for j = j0 + 1, i - 1 do
                    if sorted[j].s == e.s and not undone[j] then undone[j] = i end
                end
            end
        end
    end

    -- 3. effets
    local st = newState()
    cfg = R.Settings(nil)
    for i, e in ipairs(sorted) do
        local rec = { id = ids[i], e = e }
        if not valid[i] then
            rec.st, rec.why = "refused", why[i]
        elseif undone[i] then
            rec.st, rec.by = "undone", ids[undone[i]]
        else
            if e.k == "cfg" then cfg = R.Settings(e.c) end
            local ok, w = APPLY[e.k](st, e, cfg, rec, ids[i])
            if ok then
                rec.st = "ok"
            else
                rec.st, rec.why, rec.fx = "refused", w, nil
            end
        end
        st.log[i] = rec
        st.byId[rec.id] = rec
    end
    st.cfg = cfg
    return st
end

------------------------------------------------------------------------------
-- Lecture de l etat rejoue
------------------------------------------------------------------------------

J.Points = getPts

-- Dans ce qui suit, s est une session (st.sessions[id]) et now la semaine en
-- cours : elle ne sert que pour une session prevue d avance, pas commencee.

--- SR d un joueur dans une session (liste d itemIDs) ou nil.
function J.SR(st, s, p, now)
    local list = sessionSR(st, s, p, now)
    return list and #list > 0 and list or nil
end

--- SR de tout le monde dans une session : [joueur] = { itemIDs }.
function J.SRs(st, s, now)
    local out = {}
    for p in pairs(s.srs or {}) do out[p] = J.SR(st, s, p, now) end
    if not (s.nsr and s.locked) then
        for p in pairs(st.sr[weekOf(s, now)] or {}) do out[p] = J.SR(st, s, p, now) end
    end
    return out
end

--- Nombre de SR encore valables d un joueur sur un objet, dans une session :
-- 0 s il l a deja gagne cette semaine (ses SR sont consommes).
function J.SRCount(st, s, p, item, now) return srLive(st, s, p, item, now) end

--- Le joueur a-t-il deja gagne l objet, la semaine de cette session ?
function J.SRWon(st, s, p, item, now) return srWon(st, weekOf(s, now), p, item) end

--- Heure du verrouillage des SR d une session, ou nil.
function J.Locked(st, s)
    if s.nsr then return s.locked end
    return st.locks[s.w]
end

--- Nombre de SR par joueur dans une session (0 : sans SR).
function J.MaxSR(st, s) return s.nsr or st.cfg.nsr end

--- Le joueur a-t-il deja loot (+1 DL) ? Portee selon les reglages : la
-- soiree, ou toute la semaine, tous raids confondus (choix du 15/10/2026).
function J.Looted(st, p, s, now)
    local l = st.looted[p]
    if not (l and s) then return false end
    if st.cfg.dl == "session" then return l.s[s.id] == true end
    return l.w[weekOf(s, now)] == true
end

--- Ce que l attribution d un objet doit savoir d un joueur, dans une session.
-- Rend { sr = nombre de SR encore valables sur l objet, srwon (SR pose mais
-- objet deja gagne cette semaine), pts, looted }. Le jet se fait avec les
-- points d avant : ceux du drop ne viennent qu apres, a ceux qui ne l ont
-- pas eu (16/10). guild et present viennent du jeu.
function J.Info(st, sid, p, item, now)
    local s = st.sessions[sid]
    local info = { sr = 0, pts = getPts(st, p, item), looted = J.Looted(st, p, s, now) }
    if s then
        info.sr = srLive(st, s, p, item, now)
        -- SR pose mais objet deja gagne : le jet SR est refuse
        info.srwon = count(sessionSR(st, s, p, now), item) > 0 and J.SRWon(st, s, p, item, now) or nil
    end
    return info
end

--- Le drop dr a-t-il deja credite ses points ?
function J.Dropped(st, dr)
    local d = st.drops[dr]
    return (d and d.credited) == true
end

------------------------------------------------------------------------------
-- Magasin : la liste sauvegardee, sans doublon, et son rejeu en cache
------------------------------------------------------------------------------

local S = {}
S.__index = S

-- garde dans la liste (sur place) les ecritures qui passent keep(e)
local function filter(list, keep)
    local out = {}
    for _, e in ipairs(list) do
        if keep(e) then out[#out + 1] = e end
    end
    for i = #list, 1, -1 do list[i] = nil end
    for i, e in ipairs(out) do list[i] = e end
end

--- list : la table sauvegardee (CorpSRDB) ; elle est nettoyee sur place
-- (ecritures abimees, doublons et ecritures d avant la derniere
-- reinitialisation retires) puis gardee telle quelle.
-- self.reset : la derniere reinitialisation du GM (ecriture « reset »).
function J.NewStore(list)
    local st = setmetatable({ list = list or {}, byId = {}, dirty = true }, S)
    filter(st.list, function(e)
        if not J.Check(e) or st.byId[J.Id(e)] then return false end
        st.byId[J.Id(e)] = e
        if e.k == "reset" and (not st.reset or before(st.reset, e)) then st.reset = e end
        return true
    end)
    if st.reset then st:purge(st.reset) end
    return st
end

--- Reinitialisation : tout ce qui precede r est efface (sur place : la
-- sauvegarde maigrit d autant) ; les caches repartent de zero.
function S:purge(r)
    self.reset = r
    filter(self.list, function(e)
        if before(e, r) then
            self.byId[J.Id(e)] = nil
            return false
        end
        return true
    end)
    self.dirty, self.sumCache, self.idsCache = true, nil, nil
end

--- Ajoute une ecriture. Rend "new", "reset" (une reinitialisation plus
-- recente : tout ce qui la precede vient d etre efface), "dup" (deja la),
-- "old" (d avant la derniere reinitialisation : refusee) ou "bad" (mal formee).
function S:Add(e)
    if not J.Check(e) then return "bad" end
    local id = J.Id(e)
    if self.byId[id] then return "dup" end
    if self.reset and before(e, self.reset) then return "old" end
    self.byId[id] = e
    self.list[#self.list + 1] = e
    self.dirty = true
    self.sumCache = nil
    if self.idsCache then self.idsCache[e.w] = nil end
    if e.k == "reset" then
        self:purge(e)
        return "reset"
    end
    return "new"
end

function S:Get(id) return self.byId[id] end
function S:Count() return #self.list end

--- Prochain compteur libre pour un auteur dans une seconde donnee.
function S:NextN(a, t)
    local n = 1
    while self.byId[J.Id({ a = a, t = t, n = n })] do n = n + 1 end
    return n
end

--- Etat rejoue (recalcule seulement apres un ajout).
function S:State()
    if self.dirty or not self.state then
        self.state = J.Replay(self.list)
        self.dirty = false
    end
    return self.state
end

--- Identifiants d une semaine, tries (gardes en cache jusqu au prochain
-- ajout dans cette semaine : ne pas modifier la liste rendue).
function S:Ids(w)
    self.idsCache = self.idsCache or {}
    local ids = self.idsCache[w]
    if ids then return ids end
    ids = {}
    for _, e in ipairs(self.list) do
        if e.w == w then ids[#ids + 1] = J.Id(e) end
    end
    sort(ids)
    self.idsCache[w] = ids
    return ids
end

--- Resume par semaine : [semaine] = { n = nombre, h = empreinte des ids }.
-- Deux membres qui ont le meme resume ont les memes ecritures.
function S:Summary()
    if self.sumCache then return self.sumCache end
    local byWeek = {}
    for _, e in ipairs(self.list) do
        local t = byWeek[e.w]
        if not t then
            t = {}
            byWeek[e.w] = t
        end
        t[#t + 1] = J.Id(e)
    end
    local sum = {}
    for w, ids in pairs(byWeek) do
        sort(ids)
        local h = 5381
        for _, id in ipairs(ids) do h = J.Hash(id .. ";", h) end
        sum[w] = { n = #ids, h = h }
    end
    self.sumCache = sum
    return sum
end

--- Parmi des ids, ceux qui manquent ici.
function S:Missing(ids)
    local out = {}
    for _, id in ipairs(ids) do
        if not self.byId[id] then out[#out + 1] = id end
    end
    return out
end
