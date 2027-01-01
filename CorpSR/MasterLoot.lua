--[[--------------------------------------------------------------------------
    CorpSR - maitre du butin automatique (demande du 01/01)

    Pour le distributeur (droit « award »), chaque automatisme a sa case
    dans l onglet « A remettre » (CorpSRDB.ml, toutes cochees au depart) :

    1. « ML auto » : en raid, chef de raid, le mode de butin passe tout
       seul en « Maitre du butin », a lui (C_PartyInfo.SetLootMethod), une
       fois par groupe : un changement fait ensuite a la main n est pas
       defait. Hors combat et hors rencontre (C_RestrictedActions), sinon
       on attend. SetLootMethod est marquee HasRestrictions sur ce client :
       si le jeu la refuse a CorpSR (ADDON_ACTION_BLOCKED ou FORBIDDEN
       pendant l appel), on n essaie plus jusqu a la prochaine version de
       CorpSR, et un message dit comment le faire a la main.
    2. « Tout ramasser » : maitre du butin, a l ouverture du butin
       (LOOT_OPENED), tout part dans ses sacs : GiveMasterLoot a lui pour
       les objets du maitre du butin, LootSlot pour le reste (argent,
       objets sous le seuil). Candidats pas encore connus : nouvel essai
       toutes les 0,3 s, six fois.
    3. « Verts au DE » : les objets verts (qualite 2) vont au
       desenchanteur de la session (Deliver.DE), s il est dans la liste
       des candidats ; sinon (trop loin) dans nos sacs, et dans « A
       remettre » pour lui (categorie « de »).
    4. « Personne → DE » : avec un desenchanteur, « Personne » (vue Jets)
       lui donne l objet aussitot (ViewAward.lua : le clic l annonce).
    Maj enfoncee en ouvrant le butin : rien d automatique (a la main).
    GiveMasterLoot refusee par le jeu : plus de ramassage automatique
    (meme regle que SetLootMethod). Rien en mode demo.
----------------------------------------------------------------------------]]

local addonName, ns = ...
local L = ns.L
local issecret = ns.issecret

local M = {}
ns.MasterLoot = M

M.OPTS = { "auto", "collect", "greens", "nobody" }
M.GREEN = 2        -- qualite « inhabituelle » (verte)
M.TRIES = 6        -- candidats pas encore connus : six essais, 0,3 s d ecart
M.DELAY = 0.3

local function db()
    local d = ns.db
    if type(d) ~= "table" then return nil end
    if type(d.ml) ~= "table" then d.ml = {} end
    return d.ml
end

--- Case cochee ? (toutes cochees tant qu on n y a pas touche)
function M.Opt(k)
    local o = db()
    return not (o and o[k] == false)
end

function M.SetOpt(k, on)
    local o = db()
    if not o then return end
    o[k] = on and true or false
    ns.Fire("deliver")
end

------------------------------------------------------------------------------
-- Fonctions refusees par le jeu
------------------------------------------------------------------------------

local WATCH = { "SetLootMethod", "GiveMasterLoot", "SetLootThreshold", "LootSlot" }
local SAY = { SetLootMethod = "ML_MANUAL", GiveMasterLoot = "ML_NO_GIVE" }
local calling, refused

--- Refusee a cette version de CorpSR ?
function M.Blocked(name)
    local o = db()
    return o ~= nil and type(o.blocked) == "table" and o.blocked[name] == ns.VERSION
end

local function block(name)
    local o = db()
    if not o then return end
    if type(o.blocked) ~= "table" then o.blocked = {} end
    local first = o.blocked[name] ~= ns.VERSION
    o.blocked[name] = ns.VERSION
    if first then ns.Say(SAY[name] and L[SAY[name]] or L.ML_BLOCKED:format(name)) end
end

local function onRefused(addon, fn)
    if type(fn) ~= "string" or issecret(fn) then return end
    if calling and fn:find(calling, 1, true) then refused = true end
    if issecret(addon) or addon ~= addonName then return end
    for _, name in ipairs(WATCH) do
        if fn:find(name, 1, true) then
            if calling == name then refused = true end
            block(name)
            return
        end
    end
end
ns.Event("ADDON_ACTION_BLOCKED", onRefused)
ns.Event("ADDON_ACTION_FORBIDDEN", onRefused)

-- appel surveille : false, "blocked" si le jeu l a refuse pendant l appel
local function guarded(name, fn, ...)
    if type(fn) ~= "function" then return false, "missing" end
    calling, refused = name, nil
    local ok, res = pcall(fn, ...)
    local no = refused
    calling, refused = nil, nil
    if no then
        block(name)
        return false, "blocked"
    end
    if not ok then return false, "error" end
    return true, res
end

------------------------------------------------------------------------------
-- 1. Mode de butin
------------------------------------------------------------------------------

local function yes(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, ...)
    return ok and not issecret(v) and v == true
end

local function inRaid() return yes(IsInRaid) end
local function leader() return yes(UnitIsGroupLeader, "player") end

-- combat, rencontre, defi, match JcJ : on attend (la carte et le chat ne
-- touchent pas au mode de butin)
local function busy()
    if yes(InCombatLockdown) then return true end
    local R = C_RestrictedActions
    if not (R and type(R.IsAddOnRestrictionActive) == "function") then return false end
    for t = 0, 3 do
        if yes(R.IsAddOnRestrictionActive, t) then return true end
    end
    return false
end

--- Le distributeur, la ou l automatisme peut servir.
function M.Mine()
    return not ns.demo and ns.Can("award")
end

local function masterLootMethod()
    return (Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter) or 2
end

-- notre nom comme le menu du portrait le donne au jeu
-- (UnitPopupSharedUtil.GetFullPlayerName : prenom, et nom de famille
-- quand le client en a, UnitPopupUtils.lua:108)
local function lootMasterName()
    local first, last = UnitName("player")
    if type(first) ~= "string" or issecret(first) or first == "" then return nil end
    local C = Constants and Constants.CharacterNameSeparatorConsts
    local sep = C and C.CHARACTERNAME_SURNAME_SEPARATOR
    if type(last) == "string" and not issecret(last) and last ~= "" and type(sep) == "string"
        and yes(RegionalUniqueNamesEnabled) then
        return first .. sep .. last
    end
    return first
end

--- Passe en maitre du butin si tout y est (une fois par groupe).
function M.CheckMethod()
    local o = db()
    if not o then return end
    if not inRaid() then
        o.set = nil                  -- hors raid : au prochain groupe, on recommence
        return
    end
    if not leader() then return end
    if o.set == ns.me then return end
    if not (M.Opt("auto") and M.Mine()) then return end
    if ns.Auto.MasterLooter() then
        o.set = ns.me
        return
    end
    if M.Blocked("SetLootMethod") then
        o.set = ns.me
        return ns.Say(L.ML_MANUAL)
    end
    if busy() then return end        -- a la sortie du combat (PLAYER_REGEN_ENABLED)
    local name = lootMasterName()
    local set =C_PartyInfo and C_PartyInfo.SetLootMethod
    if not name or type(set) ~= "function" then return end
    o.set = ns.me
    M.asked = true
    local ok, why = guarded("SetLootMethod", set, masterLootMethod(), name)
    if not ok then
        M.asked = nil
        if why ~= "blocked" then ns.Say(L.ML_MANUAL) end
    end
end

-- seuil au-dessus du vert : les verts ne passeraient pas par le maitre du butin
local function checkThreshold()
    local o = db()
    if not o or o.thr == ns.me then return end
    if not (M.Opt("greens") and M.Mine() and leader() and ns.Auto.MasterLooter()) then return end
    local thr = ns.Api(GetLootThreshold)
    if type(thr) ~= "number" or thr <= M.GREEN or busy() then return end
    o.thr = ns.me
    guarded("SetLootThreshold", SetLootThreshold, M.GREEN)
end

function M.Check()
    M.CheckMethod()
    checkThreshold()
    local o = db()
    if o and not inRaid() then o.thr = nil end
end

local function later() ns.Later("ml-check", 1, M.Check) end
for _, ev in ipairs({ "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_REGEN_ENABLED",
    "ADDON_RESTRICTION_STATE_CHANGED", "GROUP_LEFT" }) do
    ns.Event(ev, later)
end
-- en entrant dans le jeu : le groupe est connu un peu apres
ns.Event("PLAYER_ENTERING_WORLD", function() ns.Later("ml-check", 3, M.Check) end)
ns.On("roster", later)

ns.Event("PARTY_LOOT_METHOD_CHANGED", function()
    if M.asked and ns.Auto.MasterLooter() then
        M.asked = nil
        ns.Say(L.ML_SET)
    end
    later()
end)

------------------------------------------------------------------------------
-- 2 et 3. Butin ouvert par le maitre du butin
------------------------------------------------------------------------------

local loot = { open = false, done = {}, tries = 0 }
M.loot = loot

-- present, qualite, verrouille (qualite nil si secrete)
local function slotInfo(i)
    local ok, tex, _, _, _, quality, locked = pcall(GetLootSlotInfo, i)
    if not ok then return false end
    if not issecret(tex) and tex == nil then return false end
    if issecret(quality) or type(quality) ~= "number" then quality = nil end
    if issecret(locked) then locked = nil end
    return true, quality, locked == true
end

local function candidates(slot)
    local out = {}
    if type(GetMasterLootCandidate) ~= "function" then return out end
    for c = 1, 40 do
        local name = ns.Api(GetMasterLootCandidate, slot, c)
        if type(name) == "string" and name ~= "" then out[#out + 1] = { c = c, name = name } end
    end
    return out
end

-- « Prenom Nom-Royaume » -> « prenomnom » (les accents ne changent pas)
local function norm(s) return (s:gsub("%-.*$", ""):gsub("%s+", ""):lower()) end

--- Numero de candidat d un joueur du groupe (par sa cle), ou nil.
function M.Candidate(cands, key)
    local unit = key and ns.Raid.UnitOf(key)
    if not unit then return nil end
    for _, c in ipairs(cands) do
        if yes(UnitIsUnit, c.name, unit) then return c.c end
    end
    local first, last = UnitName(unit)
    if type(first) ~= "string" or issecret(first) or first == "" then return nil end
    if issecret(last) or type(last) ~= "string" then last = "" end
    local full, short = norm(first .. last), norm(first)
    for _, c in ipairs(cands) do
        if norm(c.name) == full then return c.c end
    end
    for _, c in ipairs(cands) do
        if norm(c.name) == short then return c.c end
    end
    return nil
end

--- Ramassage automatique possible a ce butin ?
function M.CanCollect()
    if not (M.Opt("collect") or M.Opt("greens")) then return false end
    if not M.Mine() or M.Blocked("GiveMasterLoot") then return false end
    if yes(IsShiftKeyDown) then return false end
    return ns.Auto.MasterLooter() == true
end

local function itemOf(slot)
    local link = ns.Api(GetLootSlotLink, slot)
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    return id, link
end

--- Un passage sur les emplacements du butin ouvert.
function M.Collect()
    if not loot.open then return end
    local all, greens = M.Opt("collect"), M.Opt("greens")
    local n = ns.Api(GetNumLootItems) or 0
    local thr = ns.Api(GetLootThreshold)
    if type(thr) ~= "number" then thr = M.GREEN end
    local de = greens and ns.Deliver and ns.Deliver.DE() or nil
    if de and de.key == ns.me then de = nil end
    local wait = false
    for i = 1, n do
        if not loot.done[i] then
            local present, q, locked = slotInfo(i)
            local kind = ns.Api(GetLootSlotType, i)
            if not present or locked or kind == 0 then
                loot.done[i] = true
            elseif kind == 2 or kind == 3 then
                -- argent, monnaie
                loot.done[i] = true
                if all then guarded("LootSlot", LootSlot, i) end
            else
                local cands = candidates(i)
                if #cands == 0 then
                    if q and q >= thr then
                        wait = true              -- objet du maitre du butin, liste pas encore la
                    else
                        loot.done[i] = true
                        if all then guarded("LootSlot", LootSlot, i) end
                    end
                else
                    local green = q == M.GREEN and greens
                    local toDE = green and de and M.Candidate(cands, de.key)
                    local to = toDE or ((all or (green and de)) and M.Candidate(cands, ns.me))
                    loot.done[i] = true
                    if to then
                        local id, link = itemOf(i)
                        local ok, why = guarded("GiveMasterLoot", GiveMasterLoot, i, to)
                        if why == "blocked" then return end
                        if ok and toDE then
                            ns.Say(L.ML_TO_DE:format(link or ns.ItemText(id or 0), de.name))
                        elseif ok and green and de and id then
                            -- le desenchanteur n est pas dans la liste (trop loin) : a lui remettre
                            ns.Deliver.Add(id, de.key, de.name, "de")
                            ns.Say(L.ML_DE_LATER:format(link or ns.ItemText(id), de.name, L.TAB_DELIVER))
                        end
                        if ok and not M.told then
                            M.told = true
                            ns.Say(L.ML_INTRO:format(L.TAB_DELIVER))
                        end
                    end
                end
            end
        end
    end
    if wait and loot.tries < M.TRIES then
        loot.tries = loot.tries + 1
        ns.Later("ml-collect", M.DELAY, M.Collect)
    end
end

ns.Event("LOOT_OPENED", function()
    loot.open, loot.done, loot.tries = true, {}, 0
    if M.CanCollect() then M.Collect() end
end)
ns.Event("LOOT_CLOSED", function() loot.open = false end)

------------------------------------------------------------------------------
-- 4. « Personne » -> desenchanteur
------------------------------------------------------------------------------

--- Le desenchanteur a qui « Personne » donne l objet tout de suite, ou nil.
function M.NobodyDE()
    if not M.Opt("nobody") or not ns.Deliver then return nil end
    return ns.Deliver.DE()
end
