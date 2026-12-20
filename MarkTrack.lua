-- ============================================================================
--  MarkTrack - MOTEUR
--  À l'entrée d'une instance (et à la résurrection dedans), lance le pistage
--  défini pour cette instance dans MarkTrack_Config.lua. Pendant l'instance, il ne
--  touche plus à rien : si tu changes de pistage, il ne le rechange pas tant
--  que tu ne ressors/rentres pas.
--  Réglages : MarkTrack_Config.lua. Module activable dans /sg options.
-- ============================================================================
local ADDON, NS = ...
local MT = NS.MT          -- réglages de Config : MarkTrack_Config.lua

local function Print(...) print("|cffabd473MarkTrack|r:", ...) end
local function D(...) if MarkTrackDB and MarkTrackDB.debug then print("|cff888888MarkTrack dbg|r:", ...) end end
-- trace dans le journal DataLog (s'il enregistre) : pour savoir après coup ce
-- que MarkTrack a décidé, et le distinguer d'un changement fait à la main
local function L(fmt, ...) if NS.DataLogLine then pcall(NS.DataLogLine, "MT " .. fmt, ...) end end

-- En instance, le moteur moderne peut rendre certaines valeurs "secrètes"
-- (illisibles pour un addon) : on le détecte au lieu de planter en silence.
local function Secret(v) return issecretvalue and issecretvalue(v) or false end

local GetSpellName = (C_Spell and C_Spell.GetSpellName) or function(id) return (GetSpellInfo(id)) end

-- ----------------------------------------------------------------------------
--  Types de créature et sorts de pistage
-- ----------------------------------------------------------------------------
local TYPES = {   -- mot de MarkTrack_Config.lua -> { sort de pistage, libellé }
    bete        = { spell = 1494,  label = "bêtes" },
    draconien   = { spell = 19879, label = "draconiens" },
    demon       = { spell = 19878, label = "démons" },
    elementaire = { spell = 19880, label = "élémentaires" },
    geant       = { spell = 19882, label = "géants" },
    mortvivant  = { spell = 19884, label = "morts-vivants" },
    humanoide   = { spell = 19883, label = "humanoïdes" },
}
local ALIASES = {
    betes = "bete", beast = "bete",
    draconiens = "draconien", dragon = "draconien", dragonkin = "draconien",
    demons = "demon",
    elementaires = "elementaire", elemental = "elementaire", elem = "elementaire",
    geants = "geant", giant = "geant",
    ["mort-vivant"] = "mortvivant", ["morts-vivants"] = "mortvivant", mortsvivants = "mortvivant",
    undead = "mortvivant", mv = "mortvivant",
    humanoides = "humanoide", humanoid = "humanoide", huma = "humanoide",
    none = "aucun", off = "aucun",
}

-- "Humanoïde" -> "humanoide" (Lua lit l'UTF-8 octet par octet : accents un par un)
-- anciens réglages (version précédente) enregistrés en numéros de type
local OLD_TYPE_IDS = { [0] = "aucun", "bete", "draconien", "demon", "elementaire", "geant", "mortvivant", "humanoide" }

local function Normalize(word)
    if word == nil then return nil end
    if type(word) == "number" then return OLD_TYPE_IDS[word] end
    word = tostring(word):lower()
    for _, p in ipairs({ { "é", "e" }, { "è", "e" }, { "ê", "e" }, { "ë", "e" }, { "ï", "i" }, { "É", "e" } }) do
        word = word:gsub(p[1], p[2])
    end
    word = word:gsub("%s", "")
    return ALIASES[word] or word
end

local function CurrentInstance()
    local inInstance, instanceType = IsInInstance()
    if not inInstance then return nil end
    local name, _, _, _, _, _, _, id = GetInstanceInfo()
    return id, name, instanceType
end

-- Choix pour une instance : /mtrack ici > MarkTrack_Config.lua > défaut champ de bataille
local function ChoiceFor(id, instanceType)
    local choice = MarkTrackDB.overrides[id]
    local source = "/mtrack ici"
    if choice == nil then choice, source = MT.Instances and MT.Instances[id], "MarkTrack_Config.lua" end
    if choice == nil and instanceType == "pvp" then choice, source = MT.DefaultPvP, "défaut PvP" end
    return Normalize(choice), source
end

-- ----------------------------------------------------------------------------
--  Type de créature « ici » : sous-zone d'abord, puis instance entière.
--  En raid les créatures sont illisibles (valeurs secrètes) mais la sous-zone
--  l'est : on associe à la main chaque sous-zone à un type (MT.Subzones et
--  /mtrack ici). Utilisé par MarkTrack (pistage) ET SwapGear (conditions
--  "mob:bete"...), pour toutes les classes.
-- ----------------------------------------------------------------------------
local function SubText()
    local sub = GetSubZoneText and GetSubZoneText() or ""
    if Secret(sub) or sub == "" then sub = GetRealZoneText and GetRealZoneText() or "" end
    if Secret(sub) then sub = "" end
    return sub
end

-- clés possibles d'un bloc de sous-zones : identifiant d'instance, ou nom de zone (extérieur)
local function PlaceKeys()
    local keys = {}
    local id = CurrentInstance()
    if id then keys[#keys + 1] = id end
    local zone = GetRealZoneText and GetRealZoneText()
    if zone and zone ~= "" and not Secret(zone) then keys[#keys + 1] = zone end
    return keys
end

local function SubzoneChoice(sub)
    if sub == "" then return nil end
    local saved = MarkTrackDB and MarkTrackDB.subzones
    for _, k in ipairs(PlaceKeys()) do
        local v = saved and saved[k] and saved[k][sub]
        if v then return Normalize(v), "/mtrack ici (sous-zone)" end
    end
end

-- Listes SG.Zones.mob_<type> de Config.lua : zones, sous-zones, { instance = N }.
-- who = "mt" (MarkTrack, défaut) ou "sg" : les entrées { ..., only = "mt" } ne
-- comptent que pour MarkTrack, { ..., only = "sg" } que pour SwapGear.
-- Renvoie le type de la liste qui correspond le mieux (sous-zone > instance/zone > carte).
local function ZoneListChoice(who)
    if not (NS.Zones and NS.ZoneMatch) then return nil, 0 end
    who = who or "mt"
    local best, bestLvl, bestKey = nil, 0, nil
    for key, list in pairs(NS.Zones) do
        local t = type(key) == "string" and key:match("^mob_(.+)$")
        t = t and Normalize(t)
        -- MarkTrack ignore les sous-types sans sort de pistage (plante, troll,
        -- aquatique...) : ils ne servent qu'aux règles de SwapGear
        if t and who == "mt" and not TYPES[t] and t ~= "aucun" then t = nil end
        if t then
            local lvl = NS.ZoneMatch(list, who)
            if lvl > bestLvl or (lvl == bestLvl and lvl > 0 and key < bestKey) then
                best, bestLvl, bestKey = t, lvl, key
            end
        end
    end
    return best, bestLvl, bestKey
end

-- Pour SwapGear : TOUS les types des listes les plus précises qui correspondent
-- ici (un endroit peut être à la fois mortvivant et plante). { [type] = true }
local function MobTypesSG()
    local out, bestLvl = {}, 0
    if not (NS.Zones and NS.ZoneMatch) then return out end
    for key, list in pairs(NS.Zones) do
        local t = type(key) == "string" and key:match("^mob_(.+)$")
        if t then
            local lvl = NS.ZoneMatch(list, "sg")
            if lvl > bestLvl then out, bestLvl = {}, lvl end
            if lvl > 0 and lvl == bestLvl then out[Normalize(t)] = true end
        end
    end
    return out
end
NS.MobTypesSG = MobTypesSG
NS.MobIs = function(want) return MobTypesSG()[want] == true end

-- renvoie type, source, sous-zone. Priorité, du plus précis au plus large :
--   /mtrack ici (sous-zone) > SG.Zones.mob_* par sous-zone > /mtrack ici (instance)
--   > SG.Zones.mob_* par instance/zone > MT.Instances > SG.Zones.mob_* par carte
local function MobHere()
    local sub = SubText()
    local choice, source = SubzoneChoice(sub)
    if choice then return choice, source, sub end
    local lc, lvl, key = ZoneListChoice()
    if lc and lvl >= 3 then return lc, "Config.lua SG.Zones." .. key, sub end
    local id, _, instanceType = CurrentInstance()
    if id and MarkTrackDB and MarkTrackDB.overrides[id] then
        return Normalize(MarkTrackDB.overrides[id]), "/mtrack ici (instance)", sub
    end
    if lc and lvl >= 2 then return lc, "Config.lua SG.Zones." .. key, sub end
    if id and MarkTrackDB then
        choice, source = ChoiceFor(id, instanceType)
        if choice then return choice, source, sub end
    end
    if lc then return lc, "Config.lua SG.Zones." .. key, sub end
    return nil, nil, sub
end
NS.MobHere = MobHere
-- pour SwapGear : UNIQUEMENT les listes SG.Zones.mob_* (pas MT.Instances ni /mtrack ici)
NS.MobFromZones = function() return (ZoneListChoice("sg")) end
NS.MobNormalize = Normalize

-- ----------------------------------------------------------------------------
--  Pistage via la minicarte
-- ----------------------------------------------------------------------------
local function TrackingInfo(i)
    local a, b, c, d, e, f = C_Minimap.GetTrackingInfo(i)
    if type(a) == "table" then return a.name, a.active, a.spellID end
    return a, c, f        -- ancienne forme : name, texture, active, type, subType, spellID
end

local function FindTracking(spellID)
    local wanted = GetSpellName(spellID)
    for i = 1, C_Minimap.GetNumTrackingTypes() do
        local name, active, sid = TrackingInfo(i)
        if Secret(sid) then sid = nil end
        if Secret(name) then name = nil end
        if Secret(active) then active = false end
        if (sid and sid == spellID) or (wanted and name and name == wanted) then return i, active, name end
    end
end

-- Temps de recharge restant d'un sort (gère l'API moderne et l'ancienne)
local function Remaining(spellID)
    local start, duration
    if C_Spell and C_Spell.GetSpellCooldown then
        local cd = C_Spell.GetSpellCooldown(spellID)
        if cd then start, duration = cd.startTime, cd.duration end
    elseif GetSpellCooldown then
        start, duration = GetSpellCooldown(spellID)
    end
    -- en instance (champ de bataille, raid) le temps de recharge peut être
    -- « secret » : illisible, on n'attend pas (le contrôle 0,5 s après réessaie)
    if Secret(start) or Secret(duration) then return 0 end
    if not start or start == 0 or not duration then return 0 end
    return math.max(start + duration - GetTime(), 0)
end

-- ----------------------------------------------------------------------------
--  Bouton sécurisé « MarkTrackCast » : lance le pistage prévu ici, MÊME EN
--  COMBAT (un addon n'a pas le droit de le faire seul en combat, mais un
--  bouton cliqué par le joueur, oui). Utile après un rez en combat.
--  Utilisation : macro « /click MarkTrackCast » (/mtrack macro la crée).
--  Le sort du bouton ne peut être changé que hors combat : on le règle dès
--  qu'on connaît le type de l'endroit.
-- ----------------------------------------------------------------------------
local castBtn = CreateFrame("Button", "MarkTrackCast", UIParent, "SecureActionButtonTemplate")
castBtn:RegisterForClicks("AnyUp", "AnyDown")
castBtn:SetAttribute("type", "spell")
castBtn:Hide()
local castWant          -- sort à mettre sur le bouton dès la sortie du combat
local function SetCastSpell(spellID)
    if not spellID then return end
    if InCombatLockdown() then castWant = spellID return end
    castWant = nil
    castBtn:SetAttribute("spell", GetSpellName(spellID) or spellID)
end

local MAX_TRIES = 8
local pending          -- pistage à appliquer à la sortie du combat
local trackingAttempt  -- dernier pistage demandé (si le jeu le bloque)
local blockedInCombat = false

local function Apply(spellID, tries)
    tries = tries or 0
    local index, active = FindTracking(spellID)
    D(("Apply %s essai %d : index=%s actif=%s"):format(
        tostring(GetSpellName(spellID)), tries, tostring(index), tostring(active)))
    if not index then
        -- juste après un écran de chargement ou une résurrection, la liste des
        -- pistages du jeu peut être encore vide : on réessaie avant de prévenir
        if tries < MAX_TRIES then
            C_Timer.After(1, function() Apply(spellID, tries + 1) end)
        else
            Print("pistage introuvable :", GetSpellName(spellID) or spellID, "(sort pas encore appris ?)")
        end
        return
    end
    if active or tries >= MAX_TRIES then return end
    -- jamais en combat (le jeu peut le bloquer et afficher sa fenêtre
    -- « SwapGear a été bloqué ») : on le fera à la sortie du combat
    if InCombatLockdown() then
        if pending ~= spellID then L("en combat : %s attendra la fin du combat", tostring(GetSpellName(spellID))) end
        pending = spellID; return
    end
    -- on attend la fin d'un éventuel temps de recharge global
    local wait = Remaining(spellID)
    if wait > 0.02 then
        C_Timer.After(wait + 0.05, function() Apply(spellID, tries + 1) end)
        return
    end
    trackingAttempt = spellID
    local ok, err = pcall(C_Minimap.SetTracking, index, true)
    D("SetTracking :", ok and "ok" or ("ERREUR " .. tostring(err)))
    L("SetTracking %s %s", tostring(GetSpellName(spellID)), ok and "ok" or ("ERREUR " .. tostring(err)))
    -- vérification : si le serveur l'a refusé (lag, chargement...), on réessaie
    C_Timer.After(0.5, function()
        trackingAttempt = nil
        local _, isOn = FindTracking(spellID)
        if not isOn then Apply(spellID, tries + 1) end
    end)
end

-- Lance le pistage prévu pour l'instance courante
local warned = {}
local lastApply = { id = nil, t = 0 }
local lastChoice           -- dernier type appliqué automatiquement (sous-zone ou instance)
local CheckResurrect       -- défini plus bas
local function ApplyForInstance(reason)
    local id, name, instanceType = CurrentInstance()
    if not id then
        -- hors instance : seulement si la sous-zone est réglée
        local c, _, sub = MobHere()
        if c and c ~= "aucun" and TYPES[c] and c ~= lastChoice then
            lastChoice = c
            SetCastSpell(TYPES[c].spell)
            Print(("%s : pistage des %s."):format(sub, TYPES[c].label))
            Apply(TYPES[c].spell)
        end
        return
    end
    -- le jeu signale parfois deux fois la même entrée : on ignore la 2e
    if reason == "entrée" and lastApply.id == id and GetTime() - lastApply.t < 10 then
        D("déjà appliqué il y a moins de 10 s pour", tostring(name))
        return
    end
    lastApply.id, lastApply.t = id, GetTime()
    MarkTrackDB.names = MarkTrackDB.names or {}
    MarkTrackDB.names[id] = name                 -- pour les commentaires de l'export
    local choice, source, sub = MobHere()
    D(("%s : %s / %s (id %s, %s) -> %s [%s]"):format(reason, tostring(name), tostring(sub), tostring(id),
        tostring(instanceType), tostring(choice), tostring(source)))
    lastChoice = choice
    L("%s : %s / %s -> %s [%s]", tostring(reason), tostring(name), tostring(sub), tostring(choice), tostring(source))
    if choice == "aucun" then return end
    local t = choice and TYPES[choice]
    if t then
        SetCastSpell(t.spell)
        local where = (source and source:find("sous%-zone") and sub ~= name) and (name .. " / " .. sub) or name
        Print(("%s : pistage des %s."):format(where, t.label))
        Apply(t.spell)
    elseif choice then
        Print(("type inconnu \"%s\" pour %s (%s)."):format(choice, name, source))
    elseif not warned[id] then
        warned[id] = true
        Print(("aucun pistage défini pour %s (id %d). |cffffd100/mtrack ici humanoide|r "
            .. "(ou bete, mortvivant, demon, elementaire, geant, draconien, aucun)"
            .. (instanceType == "raid" and " — en raid, réglé par sous-zone" or "")):format(name, id))
    end
end

-- ----------------------------------------------------------------------------
--  Alerte en instance : Improved Tracking pris mais aucun pistage de créature
-- ----------------------------------------------------------------------------
-- Identifiant wowhead : 24293. Chaque rang a son propre ID (souvent consécutifs) :
-- on teste la plage, puis le nom en secours.
local TALENT_IDS = { 24293, 24294, 24295, 24296, 24297 }
local TALENT_NAMES = { "Improved Tracking", "Pistage amélioré" }

-- Vrai/faux si on sait, nil si le talent est introuvable
local function HasTalent()
    local known = false        -- le talent existe-t-il dans les données du jeu ?
    for _, id in ipairs(TALENT_IDS) do
        if IsPlayerSpell(id) then return true, id end
        if GetSpellName(id) then known = true end
    end
    -- le talent existe mais aucun rang n'est appris : pas pris
    if known then return false end
    for _, name in ipairs(TALENT_NAMES) do
        local id
        if C_Spell and C_Spell.GetSpellInfo then
            local info = C_Spell.GetSpellInfo(name)
            id = info and info.spellID
        elseif GetSpellInfo then
            id = select(7, GetSpellInfo(name))
        end
        if id then return IsPlayerSpell(id), id end
    end
    return nil
end

local function CreatureTrackingActive()
    for i = 1, C_Minimap.GetNumTrackingTypes() do
        local _, active, sid = TrackingInfo(i)
        if Secret(active) or Secret(sid) then return nil end    -- illisible : on ne sait pas
        if active then
            for _, t in pairs(TYPES) do
                if sid == t.spell then return true end
            end
        end
    end
    return false
end

local alert = CreateFrame("Frame", "MarkTrackAlert", UIParent)
alert:SetSize(400, 50)
alert:SetPoint("TOP", UIParent, "TOP", 0, -140)
alert:SetFrameStrata("HIGH")
alert:Hide()
alert.text = alert:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
alert.text:SetPoint("CENTER")
alert.text:SetTextColor(1, 0.25, 0.25)
alert.text:SetText("Aucun pistage actif !")
alert.sub = alert:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
alert.sub:SetPoint("TOP", alert.text, "BOTTOM", 0, -4)
alert.sub:SetText("Improved Tracking : +5 % de dégâts perdus")
local ag = alert:CreateAnimationGroup()
ag:SetLooping("BOUNCE")
local fade = ag:CreateAnimation("Alpha")
fade:SetFromAlpha(1); fade:SetToAlpha(0.35); fade:SetDuration(0.8)
alert:SetScript("OnShow", function() ag:Play() end)
alert:SetScript("OnHide", function() ag:Stop() end)

local function UpdateAlert()
    if not NS.IsEnabled("marktrack") or select(2, UnitClass("player")) ~= "HUNTER" then alert:Hide() return end
    if MT.Alert == false or MarkTrackDB.alert == false then alert:Hide() return end
    local show = IsInInstance() and not UnitIsDeadOrGhost("player")
    if show then
        show = (HasTalent() ~= false)          -- introuvable (nil) : on alerte quand même
            and CreatureTrackingActive() == false
    end
    if show then
        alert.sub:SetText(InCombatLockdown()
            and "En combat : clique ta macro |cffffd100/click MarkTrackCast|r (/mtrack macro)"
            or "Improved Tracking : +5 % de dégâts perdus")
        alert:Show()
    else
        alert:Hide()
    end
end

-- ----------------------------------------------------------------------------
--  Fenêtre d'export (lignes à copier dans MarkTrack_Config.lua)
-- ----------------------------------------------------------------------------
local exportFrame
-- CreateFrame avec un modèle d'interface, ou sans si ce modèle n'existe pas
local function SafeFrame(kind, name, parent, template)
    if template then
        local ok, fr = pcall(CreateFrame, kind, name, parent, template)
        if ok and fr then return fr, true end
        D("modèle indisponible :", template)
    end
    return CreateFrame(kind, name, parent), false
end

local function BuildExport()
    local fr, hasBackdrop = SafeFrame("Frame", "MarkTrackExport", UIParent, "BackdropTemplate")
    fr:SetSize(520, 320)
    fr:SetPoint("CENTER")
    fr:SetFrameStrata("DIALOG")
    fr:EnableMouse(true)
    if hasBackdrop and fr.SetBackdrop then
        fr:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 8, right = 8, top = 8, bottom = 8 },
        })
    else
        local bg = fr:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.85)
    end
    fr.title = fr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fr.title:SetPoint("TOP", 0, -16)
    fr.title:SetText("MarkTrack : Ctrl+A puis Ctrl+C, à coller dans MT.Instances")

    local close = SafeFrame("Button", nil, fr, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetSize(24, 24)
    close:SetScript("OnClick", function() fr:Hide() end)

    local scroll = SafeFrame("ScrollFrame", "MarkTrackExportScroll", fr, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, -40)
    scroll:SetPoint("BOTTOMRIGHT", -36, 18)

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetFontObject(ChatFontNormal or GameFontHighlight)
    edit:SetWidth(450)
    edit:SetHeight(260)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEscapePressed", function() fr:Hide() end)
    scroll:SetScrollChild(edit)
    fr.edit = edit

    if UISpecialFrames then table.insert(UISpecialFrames, "MarkTrackExport") end  -- Échap ferme
    return fr
end

local function ShowExport(text)
    if not exportFrame then exportFrame = BuildExport() end
    exportFrame.edit:SetText(text)
    exportFrame:Show()
    exportFrame.edit:SetFocus()
    exportFrame.edit:HighlightText()
end

local function ConfigLine(id, choice, name)
    return ('    [%d] = "%s",%s-- %s'):format(id, choice, string.rep(" ", math.max(1, 14 - #choice)), name or "?")
end

-- ----------------------------------------------------------------------------
--  Événements
-- ----------------------------------------------------------------------------
local f = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
                     "PLAYER_DEAD", "PLAYER_REGEN_ENABLED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN",
                     "MINIMAP_UPDATE_TRACKING", "SPELLS_CHANGED", "ZONE_CHANGED_NEW_AREA",
                     "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "UPDATE_INSTANCE_INFO" }) do
    pcall(f.RegisterEvent, f, e)
end

local lastInstance          -- instance dans laquelle on a déjà lancé le pistage
local wasDead = false

-- Résurrection : on relance le pistage dès qu'on est vraiment vivant et hors
-- combat (en combat le jeu refuse ; on attend la fin du combat). Appelé à
-- plusieurs moments après la résurrection, à la sortie de combat et toutes les
-- secondes tant qu'on attend : une résurrection immédiate ne peut plus être ratée.
CheckResurrect = function()
    if MT.OnResurrect == false then wasDead = false return end
    if not wasDead then return end
    if not (NS.IsEnabled("marktrack") and NS.MarkTrackEligible and NS.MarkTrackEligible()) then return end
    if not CurrentInstance() then wasDead = false return end      -- ressuscité dehors
    if UnitIsDeadOrGhost("player") then return end
    if InCombatLockdown() then
        if wasDead ~= "combat" then
            wasDead = "combat"
            L("résurrection en combat : relance à la fin du combat (ou /click MarkTrackCast)")
        end
        return
    end
    wasDead = false
    D("résurrection détectée : relance du pistage")
    ApplyForInstance("résurrection")
end
C_Timer.NewTicker(1, function()
    if UnitIsDeadOrGhost("player") then
        if CurrentInstance() then wasDead = true end       -- au cas où PLAYER_DEAD serait raté
    elseif wasDead then
        pcall(CheckResurrect)
    end
end)

local function OnEvent(_, event, a1, a2)
    if event == "ADDON_LOADED" then
        if a1 ~= ADDON then return end
        MarkTrackDB = MarkTrackDB or {}
        MarkTrackDB.overrides = MarkTrackDB.overrides or MarkTrackDB.byInstance or {}
        MarkTrackDB.byInstance = nil          -- ancien nom
        MarkTrackDB.subzones = MarkTrackDB.subzones or {}   -- [instance ou zone][sous-zone] = type
        -- conversion des anciens réglages (numéros) en mots
        for id, v in pairs(MarkTrackDB.overrides) do
            if type(v) ~= "string" then MarkTrackDB.overrides[id] = Normalize(v) end
        end
        C_Timer.NewTicker(2, function() pcall(UpdateAlert) end)
        return
    end

    if event == "PLAYER_ENTERING_WORLD" then
        local isLogin, isReload = a1, a2
        local id = CurrentInstance()
        if not id then
            lastInstance = nil
            lastChoice = nil
            lastApply.id = nil            -- sortie : la prochaine entrée compte
        elseif isReload then
            lastInstance = id                 -- un /reload n'est pas une entrée
        elseif id ~= lastInstance or isLogin then
            lastInstance = id
            C_Timer.After(1.5, function() ApplyForInstance("entrée") end)
        end
    elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED_NEW_AREA" then
        -- changement de sous-zone : nouveau type ? (petit délai : les limites
        -- de sous-zone « clignotent » quand on marche dessus)
        local sub = SubText()
        C_Timer.After(1.5, function()
            if SubText() ~= sub or UnitIsDeadOrGhost("player") then return end
            local c = MobHere()
            if c and c ~= lastChoice then ApplyForInstance("sous-zone") end
        end)
    elseif event == "UPDATE_INSTANCE_INFO" then
        -- un boss vient d'être tué : le type d'ici peut changer (ex : Shimmering
        -- Cavern, Chillhowl puis Amethrax). En combat, Apply attend la fin.
        if UnitIsDeadOrGhost("player") then return end
        local c = MobHere()
        if c and c ~= lastChoice then ApplyForInstance("boss tué") end
    elseif event == "PLAYER_DEAD" then
        wasDead = true
    elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        -- PLAYER_ALIVE arrive aussi quand on libère l'esprit (fantôme), et
        -- juste après une résurrection le jeu peut encore nous dire « mort »
        -- un court instant : on vérifie plusieurs fois (voir CheckResurrect)
        for _, d in ipairs({ 0.5, 1.5, 3, 6 }) do C_Timer.After(d, CheckResurrect) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if castWant then SetCastSpell(castWant) end
        if pending then local s = pending; pending = nil; Apply(s) end
        CheckResurrect()
    elseif (event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN") and a1 == ADDON and trackingAttempt then
        -- (le module Writs partage le même nom d'addon : on ne réagit que si
        -- MarkTrack vient lui-même de demander un changement de pistage)
        if InCombatLockdown() then
            blockedInCombat = true
            pending = trackingAttempt
            Print("pistage bloqué en combat : il sera appliqué à la sortie du combat.")
        else
            Print("|cffff4444le jeu bloque le changement de pistage par un addon.|r")
        end
    end
    C_Timer.After(0.2, UpdateAlert)
end

-- MarkTrack n'agit que pour un chasseur qui a Improved Tracking, même coché.
-- (talent introuvable par l'addon = on le suppose pris, cf. /mtrack talent)
local function Eligible()
    local _, class = UnitClass("player")
    return class == "HUNTER" and HasTalent() ~= false
end
NS.MarkTrackEligible = Eligible

local seenErrors = {}
f:SetScript("OnEvent", function(self, event, ...)
    if event ~= "ADDON_LOADED" and NS.OldAddonLoaded("MarkTrack") then return end   -- l'ancien addon s'en charge
    if event ~= "ADDON_LOADED" and not (NS.IsEnabled("marktrack") and Eligible()) then
        alert:Hide()
        return
    end
    local ok, err = pcall(OnEvent, self, event, ...)
    if not ok and not seenErrors[tostring(err)] then
        seenErrors[tostring(err)] = true
        Print("|cffff4444ERREUR|r", tostring(err))
    end
end)

-- ----------------------------------------------------------------------------
--  /mtrack
-- ----------------------------------------------------------------------------
SLASH_MARKTRACK1 = "/mtrack"
SLASH_MARKTRACK2 = "/marktrack"
local SlashHandler
SlashCmdList.MARKTRACK = function(msg)
    local ok, err = pcall(SlashHandler, msg)
    if not ok then Print("|cffff4444ERREUR|r", tostring(err)) end
end
SlashHandler = function(msg)
    msg = (msg or ""):match("^%s*(.-)%s*$")
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    local isHunter = select(2, UnitClass("player")) == "HUNTER"
    -- les réglages de sous-zone servent aussi aux conditions de SwapGear : toutes classes
    local forAll = { ici = true, here = true, sz = true, zone = true, instance = true, export = true,
                     reset = true, status = true, [""] = true, help = true }
    if not isHunter and not forAll[cmd] then
        Print("réservé aux chasseurs.") return
    end
    if not forAll[cmd] and not NS.IsEnabled("marktrack") then
        Print("module désactivé (/sg options pour l'activer).") return
    end

    -- /mtrack ici : en raid (ou dehors) -> la sous-zone ; en donjon -> l'instance
    if cmd == "ici" or cmd == "here" then
        local id, _, instanceType = CurrentInstance()
        cmd = (id and instanceType ~= "raid") and "instance" or "sz"
    end

    if cmd == "sz" or cmd == "zone" then
        local sub = SubText()
        local keys = PlaceKeys()
        local key = keys[1]
        if not key or sub == "" then Print("sous-zone illisible ici.") return end
        local id, iname = CurrentInstance()
        local word = Normalize(arg ~= "" and arg or nil)
        MarkTrackDB.subzones[key] = MarkTrackDB.subzones[key] or {}
        if word == "defaut" or word == "default" then
            MarkTrackDB.subzones[key][sub] = nil
            Print(("%s : réglage de sous-zone retiré."):format(sub))
        elseif word == "aucun" or (word and TYPES[word]) then
            MarkTrackDB.subzones[key][sub] = word
            if id then MarkTrackDB.names = MarkTrackDB.names or {}; MarkTrackDB.names[id] = iname end
            Print(("%s%s : %s."):format(id and (iname .. " / ") or "", sub,
                word == "aucun" and "pas de type (rien)" or ("créatures « " .. TYPES[word].label .. " »")))
            Print("|cff888888(/mtrack export pour les lignes à coller dans Config.lua, listes SG.Zones.mob_...)|r")
            if word ~= "aucun" and isHunter and NS.IsEnabled("marktrack") then
                lastChoice = word
                Apply(TYPES[word].spell)
            end
        elseif word then
            Print("type inconnu. Possibles : bete, humanoide, mortvivant, demon, elementaire, geant, draconien, aucun, defaut")
        else
            local c, source = MobHere()
            Print(("%s : %s [%s]"):format(sub,
                c and (TYPES[c] and TYPES[c].label or c) or "rien de défini", tostring(source or "-")))
        end
        return
    end

    if cmd == "instance" then
        local id, name, instanceType = CurrentInstance()
        if not id then Print("à utiliser dans une instance.") return end
        local word = Normalize(arg ~= "" and arg or nil)
        if word == "defaut" or word == "default" then
            MarkTrackDB.overrides[id] = nil
            local c = ChoiceFor(id, instanceType)
            Print(("%s : réglage en jeu retiré, retour à MarkTrack_Config.lua (%s)."):format(name, tostring(c or "rien")))
        elseif word == "aucun" or (word and TYPES[word]) then
            MarkTrackDB.overrides[id] = word
            MarkTrackDB.names = MarkTrackDB.names or {}
            MarkTrackDB.names[id] = name
            Print(("%s : %s."):format(name, word == "aucun" and "pas de pistage automatique"
                or ("pistage des " .. TYPES[word].label)))
            Print("ligne pour MarkTrack_Config.lua : |cffffd100" .. ConfigLine(id, word, name):gsub("^%s+", "") .. "|r")
            if word ~= "aucun" and isHunter then lastChoice = word; Apply(TYPES[word].spell) end
        elseif word then
            Print("type inconnu. Possibles : bete, humanoide, mortvivant, demon, elementaire, geant, draconien, aucun, defaut")
        else
            local c, source = ChoiceFor(id, instanceType)
            Print(("%s (id %d) : %s [%s]"):format(name, id,
                c and (TYPES[c] and ("pistage des " .. TYPES[c].label) or c) or "rien de défini", source))
        end
    elseif cmd == "export" then
        local lines, n = {}, 0
        for id, choice in pairs(MarkTrackDB.overrides) do
            local name = MarkTrackDB.names and MarkTrackDB.names[id]
            lines[#lines + 1] = ConfigLine(id, choice, name)
            n = n + 1
        end
        table.sort(lines)
        if n > 0 then table.insert(lines, 1, "-- à mettre dans MT.Instances = { ... }") end
        -- sous-zones -> listes SG.Zones.mob_<type> de Config.lua
        local byType = {}
        for key, subs in pairs(MarkTrackDB.subzones or {}) do
            local where = type(key) == "number" and (MarkTrackDB.names and MarkTrackDB.names[key] or tostring(key)) or key
            for sub, choice in pairs(subs) do
                if choice ~= "aucun" then
                    byType[choice] = byType[choice] or {}
                    table.insert(byType[choice], ("%q,   -- %s"):format(sub, where))
                    n = n + 1
                end
            end
        end
        local types = {}
        for t in pairs(byType) do types[#types + 1] = t end
        table.sort(types)
        if #types > 0 then
            if #lines > 0 then lines[#lines + 1] = "" end
            lines[#lines + 1] = "-- à ajouter dans Config.lua, dans les listes SG.Zones (fusionner si elles existent déjà)"
            for _, t in ipairs(types) do
                table.sort(byType[t])
                lines[#lines + 1] = ("    mob_%s = {"):format(t)
                for _, l in ipairs(byType[t]) do lines[#lines + 1] = "        " .. l end
                lines[#lines + 1] = "    },"
            end
        end
        if n == 0 then Print("aucun réglage fait avec /mtrack ici.") return end
        local text = table.concat(lines, "\n") ..
            "\n\n-- Une fois collé (MarkTrack_Config.lua / Config.lua) : /mtrack reset pour vider les réglages en jeu."
        -- on laisse la ligne de chat se fermer avant d'ouvrir la fenêtre
        C_Timer.After(0.05, function()
            local ok, err = pcall(ShowExport, text)
            if not ok then
                Print("|cffff4444la fenêtre d'export a échoué :|r", tostring(err))
                Print("lignes à copier (dans le chat) :")
                for _, l in ipairs(lines) do print(l) end
            end
        end)
    elseif cmd == "reset" then
        wipe(MarkTrackDB.overrides)
        wipe(MarkTrackDB.subzones)
        Print("réglages faits avec /mtrack ici effacés : seul MarkTrack_Config.lua compte maintenant.")
    elseif cmd == "macro" then
        if InCombatLockdown() then Print("pas en combat.") return end
        local body = "/click MarkTrackCast"
        local idx = GetMacroIndexByName and GetMacroIndexByName("MarkTrack") or 0
        local ok, err
        if idx and idx > 0 then
            ok, err = pcall(EditMacro, idx, "MarkTrack", 132328, body)
        else
            ok, err = pcall(CreateMacro, "MarkTrack", 132328, body, nil)
        end
        if ok then
            Print("macro « MarkTrack » prête (macros générales, /m) : glisse-la dans une barre. "
                .. "Elle lance le pistage prévu ici, même en combat (ex. après un rez en combat).")
        else
            Print("création impossible (" .. tostring(err) .. "). Crée une macro avec : " .. body)
        end
    elseif cmd == "go" then
        if HasTalent() == false then Print("Improved Tracking n'est pas pris : rien à faire.") return end
        ApplyForInstance("manuel")
    elseif cmd == "alerte" or cmd == "alert" then
        MarkTrackDB.alert = (MarkTrackDB.alert == false)
        Print("alerte « aucun pistage » en instance :", MarkTrackDB.alert and "activée" or "désactivée")
        UpdateAlert()
    elseif cmd == "talent" then
        local has, id = HasTalent()
        if has == nil then
            Print("talent Improved Tracking introuvable : l'alerte reste active par sécurité.")
        else
            Print(("Improved Tracking : %s (sort %s) | pistage de créature actif : %s"):format(
                has and "|cff00ff00pris|r" or "|cffff4444non pris|r", tostring(id), tostring(CreatureTrackingActive())))
        end
    elseif cmd == "test" then
        alert:Show(); C_Timer.After(4, UpdateAlert)
        Print("alerte affichée 4 secondes (aperçu).")
    elseif cmd == "debug" then
        MarkTrackDB.debug = not MarkTrackDB.debug
        Print("mode debug", MarkTrackDB.debug and "activé (/mtrack debug pour arrêter)" or "désactivé")
    elseif cmd == "status" then
        local id, name, instanceType = CurrentInstance()
        if id then
            local c, source = ChoiceFor(id, instanceType)
            Print(("instance : %s (id %d, %s) -> %s [%s]"):format(name, id, instanceType, tostring(c), source))
        else
            Print("hors instance.")
        end
        local mc, ms, sub = MobHere()
        Print(("ici (%s) : %s [%s]"):format(sub, tostring(mc or "rien"), tostring(ms or "-")))
        if not isHunter then return end
        for i = 1, C_Minimap.GetNumTrackingTypes() do
            local tname, active, sid = TrackingInfo(i)
            Print(("  %d. %s%s (sort %s)"):format(i, tostring(tname), active and " |cff00ff00[actif]|r" or "", tostring(sid)))
        end
    else
        Print("commandes :")
        print("  |cffffd100/mtrack ici <type>|r - type de créature ici : la SOUS-ZONE en raid (et dehors), l'instance en donjon")
        print("  |cffffd100/mtrack sz <type>|r / |cffffd100/mtrack instance <type>|r - forcer sous-zone / instance entière")
        print("  |cffffd100/mtrack ici|r - voir le réglage d'ici (type « defaut » pour retirer un réglage)")
        print("  |cffffd100/mtrack export|r - toutes les lignes à coller dans MarkTrack_Config.lua")
        print("  |cffffd100/mtrack reset|r - effacer les réglages faits en jeu")
        print("  |cffffd100/mtrack go|r - relancer le pistage de l'instance maintenant")
        print("  |cffffd100/mtrack macro|r - crée la macro qui lance le bon pistage, même en combat")
        print("  |cffffd100/mtrack alerte|r | |cffffd100talent|r | |cffffd100test|r | |cffffd100status|r | |cffffd100debug|r")
    end
end

NS.OnToggle("marktrack", function(on) if not on then alert:Hide() else C_Timer.After(0.2, UpdateAlert) end end)