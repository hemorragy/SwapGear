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
        if sid == spellID or (wanted and name == wanted) then return i, active, name end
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
    if not start or start == 0 or not duration then return 0 end
    return math.max(start + duration - GetTime(), 0)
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
        Print("pistage introuvable :", GetSpellName(spellID) or spellID, "(sort pas encore appris ?)")
        return
    end
    if active or tries >= MAX_TRIES then return end
    if InCombatLockdown() and blockedInCombat then pending = spellID; return end
    -- on attend la fin d'un éventuel temps de recharge global
    local wait = Remaining(spellID)
    if wait > 0.02 then
        C_Timer.After(wait + 0.05, function() Apply(spellID, tries + 1) end)
        return
    end
    trackingAttempt = spellID
    local ok, err = pcall(C_Minimap.SetTracking, index, true)
    D("SetTracking :", ok and "ok" or ("ERREUR " .. tostring(err)))
    -- vérification : si le serveur l'a refusé (lag, chargement...), on réessaie
    C_Timer.After(0.5, function()
        trackingAttempt = nil
        local _, isOn = FindTracking(spellID)
        if not isOn then Apply(spellID, tries + 1) end
    end)
end

-- Lance le pistage prévu pour l'instance courante
local warned = {}
local function ApplyForInstance(reason)
    local id, name, instanceType = CurrentInstance()
    if not id then return end
    MarkTrackDB.names = MarkTrackDB.names or {}
    MarkTrackDB.names[id] = name                 -- pour les commentaires de l'export
    local choice, source = ChoiceFor(id, instanceType)
    D(("%s : %s (id %s, %s) -> %s [%s]"):format(reason, tostring(name), tostring(id),
        tostring(instanceType), tostring(choice), tostring(source)))
    if choice == "aucun" then return end
    local t = choice and TYPES[choice]
    if t then
        Print(("%s : pistage des %s."):format(name, t.label))
        Apply(t.spell)
    elseif choice then
        Print(("type inconnu \"%s\" pour %s (%s)."):format(choice, name, source))
    elseif not warned[id] then
        warned[id] = true
        Print(("aucun pistage défini pour %s (id %d). |cffffd100/mtrack ici humanoide|r "
            .. "(ou bete, mortvivant, demon, elementaire, geant, draconien, aucun)"):format(name, id))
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
    if show then alert:Show() else alert:Hide() end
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
                     "PLAYER_DEAD", "PLAYER_REGEN_ENABLED", "ADDON_ACTION_BLOCKED",
                     "MINIMAP_UPDATE_TRACKING", "SPELLS_CHANGED", "ZONE_CHANGED_NEW_AREA" }) do
    pcall(f.RegisterEvent, f, e)
end

local lastInstance          -- instance dans laquelle on a déjà lancé le pistage
local wasDead = false

local function OnEvent(_, event, a1, a2)
    if event == "ADDON_LOADED" then
        if a1 ~= ADDON then return end
        MarkTrackDB = MarkTrackDB or {}
        MarkTrackDB.overrides = MarkTrackDB.overrides or MarkTrackDB.byInstance or {}
        MarkTrackDB.byInstance = nil          -- ancien nom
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
        elseif isReload then
            lastInstance = id                 -- un /reload n'est pas une entrée
        elseif id ~= lastInstance or isLogin then
            lastInstance = id
            C_Timer.After(1.5, function() ApplyForInstance("entrée") end)
        end
    elseif event == "PLAYER_DEAD" then
        wasDead = true
    elseif (event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST") and MT.OnResurrect ~= false then
        -- PLAYER_ALIVE arrive aussi quand on libère l'esprit (fantôme) :
        -- on vérifie qu'on est vraiment vivant
        C_Timer.After(1, function()
            if wasDead and CurrentInstance() and not UnitIsDeadOrGhost("player") then
                wasDead = false
                ApplyForInstance("résurrection")
            end
        end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then local s = pending; pending = nil; Apply(s) end
    elseif event == "ADDON_ACTION_BLOCKED" and a1 == ADDON and trackingAttempt then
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
    if not NS.IsEnabled("marktrack") then
        Print("module désactivé (/sg options pour l'activer).") return
    end
    if select(2, UnitClass("player")) ~= "HUNTER" then
        Print("réservé aux chasseurs.") return
    end
    msg = (msg or ""):match("^%s*(.-)%s*$")
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "ici" or cmd == "here" then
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
            if word ~= "aucun" then Apply(TYPES[word].spell) end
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
        if n == 0 then Print("aucun réglage fait avec /mtrack ici.") return end
        local text = table.concat(lines, "\n") ..
            "\n\n-- Une fois collé dans MarkTrack_Config.lua : /mtrack reset pour vider les réglages en jeu."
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
        Print("réglages faits avec /mtrack ici effacés : seul MarkTrack_Config.lua compte maintenant.")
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
        for i = 1, C_Minimap.GetNumTrackingTypes() do
            local tname, active, sid = TrackingInfo(i)
            Print(("  %d. %s%s (sort %s)"):format(i, tostring(tname), active and " |cff00ff00[actif]|r" or "", tostring(sid)))
        end
    else
        Print("commandes :")
        print("  |cffffd100/mtrack ici <type>|r - pistage de l'instance actuelle (+ ligne pour MarkTrack_Config.lua)")
        print("  |cffffd100/mtrack ici|r - voir le réglage de l'instance actuelle")
        print("  |cffffd100/mtrack export|r - toutes les lignes à coller dans MarkTrack_Config.lua")
        print("  |cffffd100/mtrack reset|r - effacer les réglages faits en jeu")
        print("  |cffffd100/mtrack go|r - relancer le pistage de l'instance maintenant")
        print("  |cffffd100/mtrack alerte|r | |cffffd100talent|r | |cffffd100test|r | |cffffd100status|r | |cffffd100debug|r")
    end
end

NS.OnToggle("marktrack", function(on) if not on then alert:Hide() else C_Timer.After(0.2, UpdateAlert) end end)