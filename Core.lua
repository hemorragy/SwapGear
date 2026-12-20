-- ============================================================================
--  SwapGear - MOTEUR
--  Pas besoin de toucher à ce fichier pour ajouter des objets : voir Config.lua
-- ============================================================================
local ADDON, SG = ...   -- "..." = (nom de l'addon, table privée partagée entre les fichiers)

-- API : le moteur moderne range tout dans C_Item / C_Container, on garde un
-- fallback sur les anciennes fonctions globales au cas où.
local EquipItemByName   = (C_Item and C_Item.EquipItemByName)   or _G.EquipItemByName
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
local GetItemInfo       = (C_Item and C_Item.GetItemInfo)       or _G.GetItemInfo
local GetItemIcon       = (C_Item and C_Item.GetItemIconByID)   or _G.GetItemIcon
local GetItemNameByID   = (C_Item and C_Item.GetItemNameByID)
local NUM_BAGS          = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4

-- Type d'équipement -> slots possibles (armes volontairement exclues : main
-- droite/gauche/2 mains ont des interactions qui compliqueraient tout).
local SLOTS_BY_EQUIPLOC = {
    INVTYPE_HEAD = { 1 },  INVTYPE_NECK = { 2 },    INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },    INVTYPE_WAIST = { 6 },
    INVTYPE_LEGS = { 7 },  INVTYPE_FEET = { 8 },    INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
}
local SLOT_NAMES = {
    [1] = "Tête", [2] = "Cou", [3] = "Épaules", [5] = "Torse", [6] = "Taille",
    [7] = "Jambes", [8] = "Pieds", [9] = "Poignets", [10] = "Mains",
    [11] = "Anneau 1", [12] = "Anneau 2", [13] = "Bijou 1", [14] = "Bijou 2", [15] = "Dos",
}

local function Print(...) print("|cff33ff99SwapGear|r:", ...) end

-- ----------------------------------------------------------------------------
--  Helpers publics (utilisables depuis Config.lua)
-- ----------------------------------------------------------------------------

-- Remonte la hiérarchie des cartes jusqu'au niveau "zone" (ignore sous-cartes,
-- micro-donjons...). Renvoie uiMapID, nom.
function SG.CurrentZone()
    local id = C_Map.GetBestMapForUnit("player")
    local info = id and C_Map.GetMapInfo(id)
    while info and info.mapType and info.mapType > Enum.UIMapType.Zone
          and info.parentMapID and info.parentMapID > 0 do
        local parent = C_Map.GetMapInfo(info.parentMapID)
        if not parent or parent.mapType < Enum.UIMapType.Zone then break end
        id, info = info.parentMapID, parent
    end
    return id, info and info.name
end

-- list : mélange de uiMapID (nombres) et de noms de zone (chaînes)
-- Instance courante : renvoie instanceID (identique quelle que soit la langue)
-- ou nil si on est dans le monde extérieur.
function SG.CurrentInstance()
    if not IsInInstance() then return nil end
    local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    return instanceID, name
end

-- list : mélange de
--   nombres           -> uiMapID d'une zone extérieure (/sg zone)
--   { instance = N }  -> donjon / raid / champ de bataille (instanceID, /sg zone)
--   chaînes           -> nom de zone ou de sous-zone tel qu'affiché par le client
-- ----------------------------------------------------------------------------
--  Boss tués dans l'instance actuelle (sauvegarde de raid + kills de la session)
--  Sert aux entrées de zone { sub = "...", after = "Boss" } / { ..., before = "Boss" }
--  pour une sous-zone qui a plusieurs boss (ex : Shimmering Cavern, Chillhowl
--  puis Amethrax).
-- ----------------------------------------------------------------------------
local killedSaved, killedNow, killedInst = {}, {}, nil
local function IsSecretV(v) return issecretvalue and issecretvalue(v) or false end

local function UpdateKilled()
    local instName, _, _, _, _, _, _, instID = GetInstanceInfo()
    if instID ~= killedInst then wipe(killedNow); killedInst = instID end
    wipe(killedSaved)
    if not SG.CurrentInstance() or IsSecretV(instName) then return end
    local n = GetNumSavedInstances and GetNumSavedInstances() or 0
    for i = 1, n do
        local name, _, _, _, locked, _, _, _, _, _, numEnc = GetSavedInstanceInfo(i)
        if name == instName and locked and type(numEnc) == "number" then
            for j = 1, numEnc do
                local boss, _, isKilled = GetSavedInstanceEncounterInfo(i, j)
                if boss and isKilled then killedSaved[boss] = true end
            end
        end
    end
end

function SG.BossKilled(name)
    return (killedSaved[name] or killedNow[name]) and true or false
end

local bossFrame = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_INSTANCE_INFO", "ENCOUNTER_END" }) do
    pcall(bossFrame.RegisterEvent, bossFrame, e)
end
bossFrame:SetScript("OnEvent", function(_, event, id, name, _, _, success)
    if event == "ENCOUNTER_END" then
        if success == 1 and name and not IsSecretV(name) then
            killedNow[name] = true
            if SG.OnBossKilled then pcall(SG.OnBossKilled, name) end
        end
        C_Timer.After(2, function() if RequestRaidInfo then RequestRaidInfo() end end)
    elseif event == "PLAYER_ENTERING_WORLD" then
        UpdateKilled()
        if RequestRaidInfo then RequestRaidInfo() end
    else
        UpdateKilled()
    end
end)

-- une entrée-table d'une liste de zones : { instance = N }, { sub = "..." },
-- { zone = "..." }, avec en option after = "Boss" (boss tué) / before = "Boss"
-- (pas encore tué). Renvoie le niveau de précision (0 = ne correspond pas).
-- who : "sg" (SwapGear) ou "mt" (MarkTrack). Une entrée { ..., only = "mt" }
-- ne sert qu'à MarkTrack, { ..., only = "sg" } qu'à SwapGear.
local function TableEntryLevel(z, instID, zone, real, sub, who)
    if z.only and z.only ~= (who or "sg") then return 0 end
    local lvl = 0
    if z.instance then
        if z.instance ~= instID then return 0 end
        lvl = 2
    end
    if z.zone then
        if z.zone ~= zone and z.zone ~= real then return 0 end
        lvl = math.max(lvl, 2)
    end
    if z.sub then
        if sub == "" or z.sub ~= sub then return 0 end
        lvl = 3
    end
    if lvl == 0 then return 0 end
    if z.after and not SG.BossKilled(z.after) then return 0 end
    if z.before and SG.BossKilled(z.before) then return 0 end
    return lvl
end

function SG.InZone(list)
    if not list then return false end
    local instID = SG.CurrentInstance()
    -- en instance, la carte "remonte" vers la zone extérieure : on l'ignore
    local id, mapName
    if not instID then id, mapName = SG.CurrentZone() end
    local zone, real, sub = GetZoneText(), GetRealZoneText(), GetSubZoneText()
    for _, z in ipairs(list) do
        local t = type(z)
        if t == "number" then
            if z == id then return true end
        elseif t == "table" then
            if TableEntryLevel(z, instID, zone, real, sub, "sg") > 0 then return true end
        elseif z == zone or z == real or z == mapName or (sub ~= "" and z == sub) then
            return true
        end
    end
    return false
end

-- Comme InZone, mais dit à quel point ça correspond (pour départager deux listes) :
-- 3 = la sous-zone est dans la liste, 2 = l'instance ou la zone, 1 = la carte, 0 = non
function SG.ZoneMatch(list, who)
    if not list then return 0 end
    local instID = SG.CurrentInstance()
    local id, mapName
    if not instID then id, mapName = SG.CurrentZone() end
    local zone, real, sub = GetZoneText(), GetRealZoneText(), GetSubZoneText()
    local best = 0
    for _, z in ipairs(list) do
        local t, lvl = type(z), 0
        if t == "number" then
            if z == id then lvl = 1 end
        elseif t == "table" then
            lvl = TableEntryLevel(z, instID, zone, real, sub, who)
        elseif sub ~= "" and z == sub and sub ~= real then
            lvl = 3
        elseif z == zone or z == real or z == mapName or (sub ~= "" and z == sub) then
            lvl = 2
        end
        if lvl > best then best = lvl end
    end
    return best
end

-- ----------------------------------------------------------------------------
--  Inventaire (cache reconstruit seulement quand les sacs changent)
-- ----------------------------------------------------------------------------
local bagItems = {}   -- [itemID] = true

local function ScanBags()
    wipe(bagItems)
    for bag = 0, NUM_BAGS do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local id = C_Container.GetContainerItemID(bag, slot)
            if id then bagItems[id] = true end
        end
    end
end

local function SlotsFor(itemID)
    local _, _, _, equipLoc = GetItemInfoInstant(itemID)
    return equipLoc and SLOTS_BY_EQUIPLOC[equipLoc]
end

local function EquippedSlot(itemID, slots)
    for _, s in ipairs(slots) do
        if GetInventoryItemID("player", s) == itemID then return s end
    end
end

local function LevelOK(itemID)
    local minLevel = select(5, GetItemInfo(itemID))   -- nil si pas encore en cache
    return not minLevel or UnitLevel("player") >= minLevel
end

local function ItemName(itemID, rule)
    return (GetItemNameByID and GetItemNameByID(itemID))
        or (GetItemInfo(itemID)) or (rule and rule.name) or ("item:" .. itemID)
end

-- ----------------------------------------------------------------------------
--  Évaluation des règles
-- ----------------------------------------------------------------------------
local function CheckCondition(c)
    if type(c) == "function" then return c() and true or false end
    local negate = c:sub(1, 1) == "!"
    local name = negate and c:sub(2) or c
    local fn = SG.Conditions and SG.Conditions[name]
    if not fn and SG.Zones and SG.Zones[name] then
        -- chaque liste de SG.Zones est utilisable directement comme condition
        fn = function() return SG.InZone(SG.Zones[name]) end
    end
    if not fn and name:match("^mob:") then
        -- "mob:mortvivant" : type de créature d'ici, d'après les listes
        -- SG.Zones.mob_<type> de Config.lua SEULEMENT (la plus précise gagne :
        -- sous-zone > instance/zone > carte). Les réglages de MarkTrack
        -- (MT.Instances, /mtrack ici) ne comptent pas pour SwapGear.
        local want = SG.MobNormalize and SG.MobNormalize(name:sub(5)) or name:sub(5)
        fn = function()
            if SG.MobIs then return SG.MobIs(want) end
            return SG.MobFromZones and SG.MobFromZones() == want
        end
    end
    if not fn then
        if not SG._warned then SG._warned = {} end
        if not SG._warned[name] then
            SG._warned[name] = true
            Print("condition inconnue '" .. name .. "' (voir Config.lua)")
        end
        return false
    end
    local ok = fn() and true or false
    if negate then return not ok end
    return ok
end

function SG.RuleActive(rule)
    for _, c in ipairs(rule.when or {}) do
        if not CheckCondition(c) then return false end
    end
    return true
end

-- Ordre de remplacement des slots d'un groupe (ex: {13,14} -> {14,13})
local function SlotOrder(slots)
    local order, used = {}, {}
    for _, s in ipairs(SG.ReplaceFirst or {}) do
        for _, gs in ipairs(slots) do
            if gs == s and not used[s] then order[#order + 1] = s; used[s] = true end
        end
    end
    for _, s in ipairs(slots) do
        if not used[s] then order[#order + 1] = s end
    end
    return order
end

-- Calcule ce qu'il faut faire. Principe : pour chaque groupe de slots (ex :
-- les 2 bijoux) on calcule une DISPOSITION CIBLE, puis on compare avec ce qui
-- est porté.
--   * "home" d'un slot = l'objet que tu y portais avant que l'addon y touche
--   * un objet voulu qui est le "home" d'un slot y retourne toujours
--   * les autres objets voulus prennent les slots dans l'ordre SG.ReplaceFirst
--   * les slots restants reprennent leur "home"
-- Le slot sacrifié en premier dépend donc de l'emplacement d'ORIGINE de tes
-- objets, plus de l'endroit où un swap précédent a pu les laisser.
-- Renvoie :
--   equip   : liste { item=, slot=, rule=, from= }  (objets situationnels)
--   restore : liste { item=, slot=, link=, from= }  (équipement normal)
--   from = slot d'où vient l'objet s'il est déjà porté ailleurs (échange)
local swapTime = 0

function SG.ComputePlan(ignoreRules)
    local groups, ruleOf = {}, {}

    -- 1) objets voulus, par groupe de slots, dans l'ordre de priorité
    for _, rule in ipairs(SG.Rules or {}) do
        local id = rule.item
        local slots = id and SlotsFor(id)
        if slots then
            local key = table.concat(slots, ",")
            local g = groups[key]
            if not g then g = { slots = slots, items = {} }; groups[key] = g end
            local owned = bagItems[id] or EquippedSlot(id, slots)
            if not ignoreRules and #g.items < #slots and owned and not ruleOf[id] and LevelOK(id) and SG.RuleActive(rule) then
                g.items[#g.items + 1] = id
                ruleOf[id] = rule
            end
        end
    end

    local saved, ours = SwapGearCharDB.saved, SwapGearCharDB.ours
    local settling = GetTime() - swapTime < 2   -- un swap est peut-être en cours
    local equip, restore = {}, {}

    SwapGearCharDB.lastSeen = SwapGearCharDB.lastSeen or {}
    local lastSeen = SwapGearCharDB.lastSeen
    for _, g in pairs(groups) do
        local cur, home, homeLink, ready = {}, {}, {}, true
        local dropped = {}      -- origine oubliée à l'instant (changement à la main)
        -- un échange en attente du serveur ou un inventaire pas encore chargé :
        -- on ne touche ni au plan ni à la mémoire de ce groupe
        for _, s in ipairs(g.slots) do
            cur[s] = GetInventoryItemID("player", s)
            if (IsInventoryItemLocked and IsInventoryItemLocked(s))
               or (saved[s] and cur[s] == nil) then
                ready = false
            end
        end
        for _, s in ipairs(g.slots) do
            if ready and saved[s] then
                local sid = GetItemInfoInstant(saved[s])
                if cur[s] == sid then
                    if not settling then saved[s], ours[s] = nil, nil end  -- revenu à la normale
                elseif not settling and ours[s] and cur[s] ~= ours[s]
                       and not SG.IsRuleItem(cur[s]) then
                    -- changé à la main pour un objet hors règles : on oublie.
                    -- (un objet des règles au mauvais endroit = swap raté ou
                    -- interrompu, pas un choix du joueur : on garde la mémoire)
                    dropped[s] = saved[s]
                    saved[s], ours[s] = nil, nil
                end
            end
            if saved[s] then
                home[s], homeLink[s] = GetItemInfoInstant(saved[s]), saved[s]
            else
                home[s], homeLink[s] = cur[s], GetInventoryItemLink("player", s)
            end
        end

        -- Un même objet « d'origine » pour deux slots = tu as déplacé à la main
        -- un objet d'origine (ex : bijou 2 mis en slot 13 à la place du bijou 1).
        -- On prend ton choix comme nouvelle base : l'objet reste là où tu l'as
        -- mis, et l'autre slot reprend l'objet que tu as enlevé (bijou 1).
        -- Sans ça, deux slots réclament le même objet -> échanges en boucle.
        if ready and not settling then
            for _, s in ipairs(g.slots) do
                for _, t in ipairs(g.slots) do
                    if s ~= t and home[s] and home[s] == home[t] and cur[s] == home[s] and cur[t] ~= home[t] then
                        local prev = dropped[s] or lastSeen[s]
                        local pid = prev and GetItemInfoInstant(prev)
                        if pid and pid ~= home[s] then
                            saved[t], ours[t] = prev, cur[t]
                            home[t], homeLink[t] = pid, prev
                        else
                            saved[t], ours[t] = nil, nil
                            home[t], homeLink[t] = cur[t], GetInventoryItemLink("player", t)
                        end
                        saved[s], ours[s] = nil, nil
                    end
                end
            end
            for _, s in ipairs(g.slots) do lastSeen[s] = GetInventoryItemLink("player", s) end
        end

        if ready then
            local wanted, placed, target = {}, {}, {}
            for _, id in ipairs(g.items) do wanted[id] = true end
            -- a) un objet voulu retourne dans son slot d'origine
            for _, s in ipairs(g.slots) do
                local h = home[s]
                if h and wanted[h] and not placed[h] then target[s] = h; placed[h] = true end
            end
            -- b) combien de slots restent pour les objets situationnels ?
            --    Les slots rendus à leur objet d'origine sont les PLUS protégés
            --    (fin de SG.ReplaceFirst), les autres sont "sacrifiés".
            local order = SlotOrder(g.slots)
            local free, remaining = {}, {}
            for _, s in ipairs(order) do
                if not target[s] then free[#free + 1] = s end
            end
            for _, id in ipairs(g.items) do
                if not placed[id] then remaining[#remaining + 1] = id end
            end
            local sacrificed = {}
            for i = 1, math.min(#remaining, #free) do sacrificed[free[i]] = true end
            -- c) dans les slots sacrifiés, un objet situationnel déjà porté
            --    reste où il est (pas d'échange inutile entre deux bijoux
            --    situationnels déjà en place)
            for _, id in ipairs(remaining) do
                for _, s in ipairs(free) do
                    if sacrificed[s] and not target[s] and cur[s] == id then
                        target[s] = id; placed[id] = true; break
                    end
                end
            end
            -- puis les autres remplissent les slots sacrifiés restants
            for _, id in ipairs(remaining) do
                if not placed[id] then
                    for _, s in ipairs(free) do
                        if sacrificed[s] and not target[s] then
                            target[s] = id; placed[id] = true; break
                        end
                    end
                end
            end
            -- d) les slots restants reprennent leur objet d'origine
            for _, s in ipairs(g.slots) do
                if not target[s] then target[s] = home[s] end
            end

            -- actions
            for _, s in ipairs(g.slots) do
                local t = target[s]
                if t and t ~= cur[s] then
                    local from = EquippedSlot(t, g.slots)
                    if from or bagItems[t] then
                        local isHome = (t == home[s])
                        local link
                        if from then link = GetInventoryItemLink("player", from)
                        elseif isHome then link = homeLink[s] end
                        local a = { item = t, slot = s, from = from, link = link, rule = ruleOf[t] }
                        if wanted[t] and not isHome then equip[#equip + 1] = a
                        else
                            a.link = a.link or homeLink[s]
                            restore[#restore + 1] = a
                        end
                    end
                end
            end
        end
    end
    return equip, restore
end

function SG.IsRuleItem(id)
    if not id then return false end
    for _, r in ipairs(SG.Rules or {}) do
        if r.item == id then return true end
    end
    return false
end

-- ----------------------------------------------------------------------------
--  Actions
-- ----------------------------------------------------------------------------
local plan = { equip = {}, restore = {} }

-- mémorise l'objet d'origine d'un slot avant d'y toucher pour la 1re fois
local function Remember(slot, newItem)
    local saved, ours = SwapGearCharDB.saved, SwapGearCharDB.ours
    if not saved[slot] then saved[slot] = GetInventoryItemLink("player", slot) end
    ours[slot] = newItem
end

-- Vrai si un slot du plan est verrouillé (échange en attente du serveur)
local function AnyLocked()
    if CursorHasItem and CursorHasItem() then return true end
    if not IsInventoryItemLocked then return false end
    for s = 1, 19 do
        if IsInventoryItemLocked(s) then return true end
    end
    return false
end

local autoUntil, autoSteps = 0, 0

-- Exécute UNE étape du plan. Principe : on n'équipe que depuis les SACS
-- (fiable). Un objet porté dans le mauvais slot est d'abord renvoyé dans les
-- sacs (son slot reçoit sa cible), puis rééquipé au bon endroit à l'étape
-- suivante. Les étapes s'enchaînent automatiquement, chacune après la
-- confirmation du serveur (événements d'équipement), pas après un délai fixe.
function SG.DoSwap(isAuto)
    if InCombatLockdown() then Print("impossible en combat.") return end
    if AnyLocked() then return end                 -- étape précédente pas finie
    ClearCursor()
    local actions, didSomething = {}, false
    for _, a in ipairs(plan.equip) do actions[#actions + 1] = a end
    for _, a in ipairs(plan.restore) do actions[#actions + 1] = a end

    for _, a in ipairs(actions) do
        if not a.from then
            Remember(a.slot, a.item)
            EquipItemByName(a.link or a.item, a.slot)
            didSomething = true
        end
    end
    -- cas rare : uniquement des échanges entre slots portés (A en 13 voulu en
    -- 14 et B en 14 voulu en 13) -> échange direct, un seul à la fois
    if not didSomething then
        for _, a in ipairs(actions) do
            if a.from then
                Remember(a.slot, a.item)
                Remember(a.from, GetInventoryItemID("player", a.slot))
                PickupInventoryItem(a.from)
                PickupInventoryItem(a.slot)
                didSomething = true
                break
            end
        end
    end
    swapTime = GetTime()
    if didSomething then
        if not isAuto then autoSteps = 0 end
        autoSteps = autoSteps + 1
        autoUntil = GetTime() + 5
    end
end

-- appelé à chaque rafraîchissement : enchaîne l'étape suivante si besoin
local function ContinueSwap()
    if autoSteps == 0 or GetTime() > autoUntil or autoSteps >= 6 then
        autoSteps = 0; return
    end
    if AnyLocked() then return end                 -- on attend le serveur
    if (#plan.equip + #plan.restore) == 0 then autoSteps = 0; return end
    SG.DoSwap(true)
end
SG._ContinueSwap = ContinueSwap
function SG._StopAuto() autoSteps = 0 end

-- ----------------------------------------------------------------------------
--  Bouton
-- ----------------------------------------------------------------------------
local btn = CreateFrame("Button", "SwapGearButton", UIParent)
btn:SetSize(44, 44)
btn:SetFrameStrata("HIGH")
btn:SetToplevel(true)
btn:SetMovable(true)
btn:SetClampedToScreen(true)
btn:EnableMouse(true)
btn:RegisterForDrag("LeftButton")
btn:RegisterForClicks("LeftButtonUp")
btn:Hide()

btn.icon = btn:CreateTexture(nil, "ARTWORK")
btn.icon:SetAllPoints()
btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

btn.border = btn:CreateTexture(nil, "OVERLAY")
btn.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
btn.border:SetBlendMode("ADD")
btn.border:SetPoint("CENTER")
btn.border:SetSize(80, 80)

btn.count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
btn.count:SetPoint("BOTTOMRIGHT", -2, 2)

btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
btn.label:SetPoint("TOP", btn, "BOTTOM", 0, -2)

btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

-- Clic : plan normal, ou (bouton estompé) retour forcé à l'équipement de base
local forceUntil = 0
function SG.Click()
    if plan.faded then
        plan.equip, plan.restore = {}, plan.alt or {}
        forceUntil = GetTime() + 5      -- on ignore les règles le temps du retour
    end
    SG.DoSwap()
end
btn:SetScript("OnClick", function() SG.Click() end)
btn:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() then self:StartMoving() end
end)
btn:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    SwapGearDB.pos = { p, rp, x, y }
end)
btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if plan.faded then
        GameTooltip:AddLine("SwapGear : remettre l'équipement de base")
        for _, a in ipairs(plan.alt or {}) do
            GameTooltip:AddDoubleLine(a.link, SLOT_NAMES[a.slot], 1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine("Les conditions sont toujours actives : utile avant un pull.", 0.6, 0.6, 0.6, true)
    end
    if #plan.equip > 0 then
        GameTooltip:AddLine("SwapGear : équiper")
        for _, a in ipairs(plan.equip) do
            GameTooltip:AddDoubleLine(ItemName(a.item, a.rule), SLOT_NAMES[a.slot], 0, 1, 0, 1, 1, 1)
        end
    end
    if #plan.restore > 0 then
        GameTooltip:AddLine("SwapGear : remettre l'équipement")
        for _, a in ipairs(plan.restore) do
            GameTooltip:AddDoubleLine(a.link, SLOT_NAMES[a.slot], 1, 1, 1, 1, 1, 1)
        end
    end
    GameTooltip:AddLine("Shift + glisser pour déplacer", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function PlaceButton()
    btn:ClearAllPoints()
    local p = SwapGearDB.pos
    if p then btn:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else btn:SetPoint("CENTER", UIParent, "CENTER", 0, -150) end
end

-- ----------------------------------------------------------------------------
--  Rafraîchissement
-- ----------------------------------------------------------------------------
function SG.Refresh()
    if not SG.ready then return end
    pcall(SG.UpdateWeaponReminder)
    if not SG.IsEnabled("swapgear") then btn:Hide(); return end
    if InCombatLockdown() or UnitIsDeadOrGhost("player") then
        btn:Hide(); return
    end
    local forcing = GetTime() < forceUntil
    plan.equip, plan.restore = SG.ComputePlan(forcing)
    if forcing and (#plan.equip + #plan.restore) == 0 then
        -- retour forcé terminé : on reprend les règles, sans rien enchaîner
        forceUntil = 0
        SG._StopAuto()
        plan.equip, plan.restore = SG.ComputePlan()
    else
        SG._ContinueSwap()
    end

    -- rien à faire selon les règles, mais des pièces situationnelles sont
    -- portées : bouton estompé pour revenir à l'équipement de base
    plan.faded, plan.alt = false, nil
    if #plan.equip + #plan.restore == 0 and not forcing then
        local _, alt = SG.ComputePlan(true)
        if #alt > 0 then plan.faded, plan.alt = true, alt end
    end

    local isEquip = #plan.equip > 0
    local first = plan.equip[1] or plan.restore[1] or (plan.alt and plan.alt[1])
    local total = #plan.equip + #plan.restore + (plan.faded and #plan.alt or 0)
    if total == 0 then btn:Hide(); return end

    btn.icon:SetTexture(GetItemIcon(first.item))
    btn.icon:SetDesaturated(plan.faded)
    btn:SetAlpha(plan.faded and (SG.FadedAlpha or 0.45) or 1)
    btn.count:SetText(total > 1 and total or "")
    btn.label:SetText(plan.faded and "Base" or (isEquip and "Équiper" or "Remettre"))
    if plan.faded then btn.border:SetVertexColor(0.5, 0.5, 0.5)
    elseif isEquip then btn.border:SetVertexColor(0.2, 1, 0.2)
    else btn.border:SetVertexColor(1, 0.8, 0.2) end
    btn:Show()
    if GameTooltip:IsOwned(btn) then btn:GetScript("OnEnter")(btn) end
end

-- Exécute Refresh en capturant les erreurs (le client les masque par défaut).
-- Chaque erreur distincte n'est affichée qu'une fois dans le chat.
local shownErrors = {}
local function SafeRefresh()
    local ok, err = xpcall(SG.Refresh, function(e) return tostring(e) .. "\n" .. debugstack(2, 3, 0) end)
    if not ok then
        btn:Hide()
        SG.lastError = err
        local key = tostring(err):match("^[^\n]*")
        if not shownErrors[key] then
            shownErrors[key] = true
            Print("|cffff4444ERREUR|r " .. tostring(err))
        end
    end
end

-- Regroupe les rafales d'événements en un seul refresh
local pending = false
local function QueueRefresh()
    if pending then return end
    pending = true
    C_Timer.After(0.1, function() pending = false; SafeRefresh() end)
end

-- ----------------------------------------------------------------------------
--  Armes : rappel à l'écran (le moteur de swap ne gère pas les armes)
--  Une règle sur une arme (main droite, main gauche, bouclier, tenu en main,
--  arme à distance, relique) n'est pas équipée automatiquement : un rappel
--  s'affiche « Équipe X ». Clic (hors combat) = équiper. Quand la règle n'est
--  plus active, rappel pour remettre l'arme d'avant.
--  Option dans Config.lua : SG.WeaponReminder = false pour le couper.
--  Une arme à une main pour la main gauche : ajouter slot = 17 à la règle.
-- ----------------------------------------------------------------------------
local WEAPON_SLOT = {
    INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16, INVTYPE_WEAPONMAINHAND = 16,
    INVTYPE_WEAPONOFFHAND = 17, INVTYPE_SHIELD = 17, INVTYPE_HOLDABLE = 17,
    INVTYPE_RANGED = 18, INVTYPE_RANGEDRIGHT = 18, INVTYPE_THROWN = 18, INVTYPE_RELIC = 18,
}
local WEAPON_SLOT_NAME = { [16] = "main droite", [17] = "main gauche", [18] = "distance / relique" }

local function WeaponSlotOf(rule)
    local _, _, _, loc = GetItemInfoInstant(rule.item)
    local slot = loc and WEAPON_SLOT[loc]
    if not slot then return nil end
    return rule.slot or slot, loc == "INVTYPE_2HWEAPON"
end

local function IsWeaponRuleItem(id)
    for _, r in ipairs(SG.Rules or {}) do
        if r.item == id and WeaponSlotOf(r) then return true end
    end
    return false
end

-- liste des rappels : { item, slot, rule, back = true si c'est pour remettre l'arme d'avant }
function SG.WeaponTodo()
    local todo = {}
    if SG.WeaponReminder == false then return todo end
    SwapGearCharDB.weaponHome = SwapGearCharDB.weaponHome or {}
    local home = SwapGearCharDB.weaponHome
    local wanted, twoHand = {}, false
    for _, rule in ipairs(SG.Rules or {}) do
        local slot, is2H = WeaponSlotOf(rule)
        if slot and not wanted[slot] then
            local equipped = GetInventoryItemID("player", slot) == rule.item
            if (bagItems[rule.item] or equipped) and LevelOK(rule.item) and SG.RuleActive(rule) then
                wanted[slot] = rule
                if slot == 16 and is2H then twoHand = true end
            end
        end
    end
    if twoHand then wanted[17] = nil end
    for _, slot in ipairs({ 16, 17, 18 }) do
        local cur = GetInventoryItemID("player", slot)
        local rule = wanted[slot]
        if rule then
            if cur ~= rule.item then
                todo[#todo + 1] = { item = rule.item, slot = slot, rule = rule }
            end
        elseif home[slot] and (cur == nil or IsWeaponRuleItem(cur)) then
            -- plus aucune règle : remettre l'arme d'avant, si elle est dans les sacs
            -- (main gauche vide à cause d'une arme à deux mains de règle : idem,
            -- sauf si une arme à deux mains est encore voulue)
            local hid = GetItemInfoInstant(home[slot])
            if hid and hid ~= cur and bagItems[hid] and not (slot == 17 and twoHand) then
                todo[#todo + 1] = { item = hid, link = home[slot], slot = slot, back = true }
            end
        elseif home[slot] and cur and not IsWeaponRuleItem(cur) then
            home[slot] = nil      -- revenu à la normale (ou changé à la main)
        end
    end
    return todo
end

local wrTodo     -- rappel affiché
local wr = CreateFrame("Button", "SwapGearWeaponReminder", UIParent)
wr:SetSize(380, 44)
wr:SetPoint("TOP", UIParent, "TOP", 0, -200)
wr:SetFrameStrata("HIGH")
wr:RegisterForClicks("LeftButtonUp")
wr:Hide()
wr.icon = wr:CreateTexture(nil, "ARTWORK")
wr.icon:SetSize(36, 36)
wr.icon:SetPoint("LEFT", 0, 0)
wr.text = wr:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
wr.text:SetPoint("TOPLEFT", wr.icon, "TOPRIGHT", 8, -2)
wr.text:SetJustifyH("LEFT")
wr.sub = wr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
wr.sub:SetPoint("TOPLEFT", wr.text, "BOTTOMLEFT", 0, -3)
wr.sub:SetJustifyH("LEFT")

local function WhyText(rule)
    if not rule or not rule.when then return "" end
    local parts = {}
    for _, c in ipairs(rule.when) do if type(c) == "string" then parts[#parts + 1] = c end end
    return #parts > 0 and (" — " .. table.concat(parts, ", ")) or ""
end

function SG.UpdateWeaponReminder()
    if not (SG.ready and SG.IsEnabled("swapgear")) or UnitIsDeadOrGhost("player") then wr:Hide() return end
    local todo = SG.WeaponTodo()
    local t = todo[1]
    if not t then wr:Hide() wrTodo = nil return end
    wrTodo = t
    wr.icon:SetTexture(GetItemIcon(t.item))
    local name = ItemName(t.item, t.rule)
    wr.text:SetText((t.back and "Remets " or "Équipe ") .. name)
    local more = #todo > 1 and ("  |cff888888(+%d autre%s)|r"):format(#todo - 1, #todo > 2 and "s" or "") or ""
    wr.sub:SetText(("%s%s · %s%s"):format(WEAPON_SLOT_NAME[t.slot], t.back and "" or WhyText(t.rule),
        InCombatLockdown() and "|cffff6666en combat : à la main|r" or "|cff88ff88clic : équiper|r", more))
    wr:Show()
end

wr:SetScript("OnClick", function(self)
    local t = wrTodo
    if not t or InCombatLockdown() then return end
    if not t.back then
        -- on retient l'arme portée avant, pour le rappel de retour
        local cur = GetInventoryItemID("player", t.slot)
        local home = SwapGearCharDB.weaponHome
        if cur and not IsWeaponRuleItem(cur) then home[t.slot] = GetInventoryItemLink("player", t.slot) end
        -- une arme à deux mains libère la main gauche : on la retient aussi
        local _, _, _, loc = GetItemInfoInstant(t.item)
        local off = GetInventoryItemID("player", 17)
        if t.slot == 16 and loc == "INVTYPE_2HWEAPON" and off and not IsWeaponRuleItem(off) then
            home[17] = GetInventoryItemLink("player", 17)
        end
    else
        SwapGearCharDB.weaponHome[t.slot] = nil
    end
    EquipItemByName(t.link or t.item, t.slot)
end)
wr:SetScript("OnEnter", function(self)
    if not wrTodo then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetItemByID(wrTodo.item)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("SwapGear ne change pas les armes tout seul : clic pour l'équiper (hors combat).", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end)
wr:SetScript("OnLeave", function() GameTooltip:Hide() end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        SwapGearDB = SwapGearDB or {}
        SwapGearCharDB = SwapGearCharDB or {}
        SwapGearCharDB.saved = SwapGearCharDB.saved or {}
        SwapGearCharDB.ours = SwapGearCharDB.ours or {}
        PlaceButton()
        ScanBags()
        SG.ready = true
        for _, e in ipairs({
            "PLAYER_ENTERING_WORLD", "PLAYER_MOUNT_DISPLAY_CHANGED",
            "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
            "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED",
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
            "PLAYER_LEVEL_UP", "PLAYER_UNGHOST", "PLAYER_ALIVE",
        }) do pcall(self.RegisterEvent, self, e) end
        -- filet de sécurité pour les conditions perso sans événement dédié
        C_Timer.NewTicker(1, QueueRefresh)
    elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_ENTERING_WORLD"
        or event == "PLAYER_EQUIPMENT_CHANGED" then
        -- après un écran de chargement, sacs et équipement arrivent un peu après
        ScanBags()
    end
    QueueRefresh()
end)

-- ----------------------------------------------------------------------------
--  Commandes : /sg
-- ----------------------------------------------------------------------------
SG.OnToggle("swapgear", function() QueueRefresh() end)

SLASH_SWAPGEAR1, SLASH_SWAPGEAR2 = "/sg", "/swapgear"
SlashCmdList.SWAPGEAR = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "zone" then
        local instID, instName = SG.CurrentInstance()
        if instID then
            Print(("instance: %s -> |cffffd100{ instance = %s }|r | sous-zone: |cffffd100%s|r"):format(
                tostring(instName), tostring(instID), GetSubZoneText() or ""))
        else
            local id, name = SG.CurrentZone()
            Print(("zone: %s -> |cffffd100%s|r | sous-zone: %s"):format(
                tostring(name), tostring(id), GetSubZoneText() or ""))
        end
        local cats = {}
        for k, list in pairs(SG.Zones or {}) do
            if SG.InZone(list) then cats[#cats + 1] = k end
        end
        table.sort(cats)
        Print("types de zone actifs ici : " .. (#cats > 0 and table.concat(cats, ", ") or "aucun"))
        if SG.MobTypesSG then
            local l = {}
            for t in pairs(SG.MobTypesSG()) do l[#l + 1] = "|cffffd100mob:" .. t .. "|r" end
            table.sort(l)
            Print("créatures ici (SwapGear) : " .. (#l > 0 and table.concat(l, ", ")
                or "aucune liste SG.Zones.mob_… ne correspond"))
        end
        if SG.MobHere then
            local mob, src = SG.MobHere()
            if mob then Print(("pistage MarkTrack ici : %s [%s]"):format(mob, tostring(src))) end
        end
    elseif msg == "speed" then
        Print(("vitesse: %.1f%%"):format(GetUnitSpeed("player") / 7 * 100))
    elseif msg:match("^mobscan") then
        if SG.MobScanCommand then SG.MobScanCommand(msg:match("^mobscan%s*(.*)$")) end
    elseif msg == "bloque" or msg == "blocked" then
        if SG.BlockedReport then SG.BlockedReport() end
    elseif msg == "status" or msg == "debug" then
        local function yn(v) return v and "|cff00ff00oui|r" or "|cffff4444non|r" end
        local n = 0; for _ in pairs(bagItems) do n = n + 1 end
        local id, zname = SG.CurrentZone()
        Print(("chargé:%s | règles:%d | objets distincts en sac:%d | combat:%s | monté:%s | zone:%s (%s)"):format(
            yn(SG.ready), #(SG.Rules or {}), n, yn(InCombatLockdown()), yn(IsMounted()),
            tostring(zname), tostring(id)))
        for i, r in ipairs(SG.Rules or {}) do
            local _, _, _, loc = GetItemInfoInstant(r.item)
            local slots = SlotsFor(r.item)
            local conds = {}
            for _, c in ipairs(r.when or {}) do
                local okc, res = pcall(CheckCondition, c)
                conds[#conds + 1] = (type(c) == "string" and c or "fn") .. "=" ..
                    (okc and (res and "V" or "F") or ("ERR:" .. tostring(res)))
            end
            Print(("%d. %s | type:%s | en sac:%s | équipé:%s | niveau ok:%s | %s"):format(
                i, ItemName(r.item, r), tostring(loc), yn(bagItems[r.item]),
                yn(slots and EquippedSlot(r.item, slots)), yn(LevelOK(r.item)), table.concat(conds, " ")))
        end
        local ok, e, rs = pcall(SG.ComputePlan)
        if ok then
            Print(("plan: %d à équiper, %d à remettre | bouton visible:%s"):format(#e, #rs, yn(btn:IsShown())))
        else
            Print("|cffff4444ERREUR plan|r " .. tostring(e))
        end
        local mem = {}
        for s, link in pairs(SwapGearCharDB.saved or {}) do
            mem[#mem + 1] = (SLOT_NAMES[s] or s) .. " = " .. link
        end
        Print("mémorisé (objet d'origine par slot) : " .. (#mem > 0 and table.concat(mem, ", ") or "rien"))
        if SG.lastError then Print("dernière erreur: " .. SG.lastError) end
    elseif msg == "show" then
        btn.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        btn.label:SetText("test")
        btn:Show()
        Print("bouton forcé visible (Shift+glisser pour le bouger, /sg reset pour recentrer)")
    elseif msg == "swap" then
        SG.Click()
    elseif msg == "reset" then
        SwapGearDB.pos = nil; PlaceButton(); ScanBags(); QueueRefresh(); Print("position réinitialisée.")
    elseif msg == "clear" then
        wipe(SwapGearCharDB.saved); wipe(SwapGearCharDB.ours); QueueRefresh(); Print("équipement mémorisé oublié.")
    elseif msg == "options" or msg == "config" then
        if SG.OpenOptions then SG.OpenOptions() end
    elseif msg == "help" or msg == "" then
        local C = "|cffffd100"
        Print("commandes disponibles :")
        print(C .. "/sg help|r - cette aide")
        print(C .. "/sg status|r - état de chaque règle (en sac, conditions V/F, plan, erreurs)")
        print(C .. "/sg bloque|r - actions bloquées par le jeu (pour me les envoyer)")
        print(C .. "/sg mobscan|r - trouve les objets plus forts contre un type de créature (liste | tout | stop | reset)")
        print(C .. "/sg swap|r - même effet qu'un clic sur le bouton (pour macro/keybind)")
        print(C .. "/sg show|r - force l'affichage du bouton (pour le retrouver)")
        print(C .. "/sg reset|r - recentre le bouton et rescanne les sacs")
        print(C .. "/sg clear|r - oublie l'équipement normal mémorisé")
        print(C .. "/sg zone|r - identifiant de la zone/instance + types de zone actifs ici")
        print(C .. "/sg options|r - activer / désactiver les modules (SwapGear, MarkTrack, LootClickFix, Writs)")
        print(C .. "/writs|r - scan des Craftsman's Writs (à l'hôtel des ventes)")
        print(C .. "/sg speed|r - vitesse actuelle en %")
        print("Bouton : clic = équiper/remettre, Shift+glisser = déplacer. Macro : /click SwapGearButton")
        local names = {}
        for k in pairs(SG.Conditions or {}) do names[#names + 1] = k end
        table.sort(names)
        print("Conditions (Config.lua, préfixe ! pour inverser) : " .. C .. table.concat(names, ", ") .. "|r")
        local zones = {}
        for k in pairs(SG.Zones or {}) do
            if not (SG.Conditions and SG.Conditions[k]) then zones[#zones + 1] = k end
        end
        table.sort(zones)
        if #zones > 0 then
            print("Types de zone (utilisables comme conditions) : " .. C .. table.concat(zones, ", ") .. "|r")
        end
    else
        Print("commande inconnue '" .. msg .. "', tape /sg help")
    end
end