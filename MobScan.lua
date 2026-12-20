-- ============================================================================
--  SwapGear - MobScan : trouve dans le jeu TOUS les objets plus forts contre
--  un type de créature (« +36 Attack Power against Beasts », « damage to
--  Undead »...) et écrit les règles SwapGear prêtes à coller, triées par ilvl.
--
--  /sg mobscan          lance le scan (ou affiche l'avancement)
--  /sg mobscan stop     l'arrête (il reprendra où il en était)
--  /sg mobscan liste    rouvre la fenêtre des règles (objets utilisables par ce perso)
--  /sg mobscan tout     idem, sans filtrer par classe / type d'armure
--  /sg mobscan reset    efface les résultats et recommence de zéro
--
--  Fonctionnement : pour chaque numéro d'objet possible, le jeu dit s'il existe
--  et où il s'équipe (sans rien demander au serveur). Seuls les objets
--  équipables sont chargés, puis leur infobulle est lue. En pause pendant les
--  combats. Résultats gardés dans SwapGearDB.mobScan (commun à tous les persos).
-- ============================================================================
local ADDON, NS = ...

-- sur ce client les fonctions d'objet sont dans C_Item (les anciennes globales n'existent plus)
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
local GetItemInfo        = (C_Item and C_Item.GetItemInfo)        or _G.GetItemInfo

local RANGES = { { 1, 26000 }, { 240000, 300000 } }   -- objets classiques, puis ceux de Forever
local CHECK_PER_TICK = 1500        -- numéros vérifiés par passage (sans requête serveur)
local MAX_INFLIGHT = 30            -- objets en cours de chargement en même temps
local LOAD_TIMEOUT = 6

local function Print(...) NS.Print("MobScan", ...) end

-- mot de l'infobulle -> type pour "mob:<type>" (anglais et français)
local KINDS = {
    beast = "bete", beasts = "bete", ["bête"] = "bete", ["bêtes"] = "bete",
    undead = "mortvivant", ["mort-vivant"] = "mortvivant", ["morts-vivants"] = "mortvivant",
    demon = "demon", demons = "demon", ["démon"] = "demon", ["démons"] = "demon",
    elemental = "elementaire", elementals = "elementaire", ["élémentaire"] = "elementaire", ["élémentaires"] = "elementaire",
    giant = "geant", giants = "geant", ["géant"] = "geant", ["géants"] = "geant",
    dragonkin = "draconien", dragon = "draconien", dragons = "draconien", draconien = "draconien", draconiens = "draconien",
    humanoid = "humanoide", humanoids = "humanoide", ["humanoïde"] = "humanoide", ["humanoïdes"] = "humanoide",
    mechanical = "mecanique", mechanicals = "mecanique", ["mécanique"] = "mecanique", ["mécaniques"] = "mecanique",
    troll = "troll", trolls = "troll",
    dwarf = "nain", dwarves = "nain", nain = "nain", nains = "nain",
    orc = "orc", orcs = "orc",
    ogre = "ogre", ogres = "ogre",
    gnome = "gnome", gnomes = "gnome",
    elf = "elfe", elves = "elfe", elfe = "elfe", elfes = "elfe",
    murloc = "murloc", murlocs = "murloc",
    naga = "naga", nagas = "naga",
    furbolg = "furbolg", furbolgs = "furbolg",
    wolf = "loup", wolves = "loup", loup = "loup", loups = "loup",
    plant = "plante", plants = "plante", plante = "plante", plantes = "plante",
    satyr = "satyre", satyrs = "satyre",
    worgen = "worgen",
    golem = "golem", golems = "golem",
    ["titan-forged"] = "titan",
    swine = "porc",
    serpent = "serpent", serpents = "serpent", serpentine = "serpent",
    winged = "aile",
    silithid = "silithide", silithids = "silithide",
    aquatic = "aquatique",
    dinosaur = "dinosaure", dinosaurs = "dinosaure",
    elemterre = "terre",          -- « Earth Elementals » (voir ParseLines)
}
-- une ligne n'est retenue que si elle contient un de ces mots (évite les noms d'objets)
local TRIGGERS = { "against", "damage to", "done to", "dealt to", "fighting", "versus", " vs", "killing", "contre", "infligés aux", "aux " }
-- lignes d'effet
local EFFECT_PREFIX = { "^Equip:", "^Chance on hit:", "^Use:", "^%(%d%) Set:", "^Équipé", "^Chances quand vous touchez", "^Utiliser", "^%(%d%) Ensemble" }

local SLOT_LABEL = {
    INVTYPE_HEAD = "Tête", INVTYPE_NECK = "Cou", INVTYPE_SHOULDER = "Épaules", INVTYPE_CLOAK = "Dos",
    INVTYPE_CHEST = "Torse", INVTYPE_ROBE = "Torse", INVTYPE_WRIST = "Poignets", INVTYPE_HAND = "Mains",
    INVTYPE_WAIST = "Taille", INVTYPE_LEGS = "Jambes", INVTYPE_FEET = "Pieds", INVTYPE_FINGER = "Anneau",
    INVTYPE_TRINKET = "Bijou", INVTYPE_WEAPON = "Une main", INVTYPE_2HWEAPON = "Deux mains",
    INVTYPE_WEAPONMAINHAND = "Main droite", INVTYPE_WEAPONOFFHAND = "Main gauche", INVTYPE_SHIELD = "Bouclier",
    INVTYPE_HOLDABLE = "Tenu main gauche", INVTYPE_RANGED = "Distance", INVTYPE_RANGEDRIGHT = "Distance",
    INVTYPE_THROWN = "Jeté", INVTYPE_RELIC = "Relique",
}

local function DB()
    SwapGearDB = SwapGearDB or {}
    SwapGearDB.mobScan = SwapGearDB.mobScan or { items = {}, range = 1, next = RANGES[1][1] }
    return SwapGearDB.mobScan
end

-- ----------------------------------------------------------------------------
--  Lecture d'une infobulle
-- ----------------------------------------------------------------------------
local function TooltipLines(id)
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
        if ok and data and data.lines then
            local out = {}
            for _, l in ipairs(data.lines) do
                if l.leftText and not (issecretvalue and issecretvalue(l.leftText)) then out[#out + 1] = l.leftText end
            end
            return out
        end
    end
    return nil
end

local function IsEffectLine(text)
    for _, p in ipairs(EFFECT_PREFIX) do if text:find(p) then return true end end
    return false
end

-- renvoie { types... }, texte de l'effet ; ou nil
local function ParseLines(lines)
    local kinds, seen, effects = {}, {}, {}
    for _, text in ipairs(lines) do
        if IsEffectLine(text) then
            local low = text:lower()
            local trig = false
            for _, t in ipairs(TRIGGERS) do if low:find(t, 1, true) then trig = true break end end
            if trig then
                local found = false
                -- sous-types en plusieurs mots : « Earth Elementals » = terre (pas tous
                -- les élémentaires)
                low = low:gsub("earth elementals?", "elemterre"):gsub("élémentaires? de terre", "elemterre")
                for word in low:gmatch("[%a\128-\255%-]+") do
                    local k = KINDS[word]
                    if k then
                        found = true
                        if not seen[k] then seen[k] = true; kinds[#kinds + 1] = k end
                    end
                end
                if found then effects[#effects + 1] = text end
            end
        end
    end
    if #kinds == 0 then return nil end
    return kinds, table.concat(effects, " / ")
end
NS.MobScanParse = ParseLines   -- (tests)

-- ----------------------------------------------------------------------------
--  Le scan
-- ----------------------------------------------------------------------------
local running, ticker = false, nil
local inflight, nInflight = {}, 0
local queue = {}                -- équipables à charger
local lastPct = -1

local function Exists(id)
    if C_Item and C_Item.DoesItemExistByID then
        local ok, r = pcall(C_Item.DoesItemExistByID, id)
        return ok and r
    end
    return true
end

local function EquipLoc(id)
    local _, _, _, loc = GetItemInfoInstant(id)
    if loc and loc ~= "" and SLOT_LABEL[loc] then return loc end
    return nil
end

-- Le texte d'un effet (« Chance on hit: Deal 120 to 170 Nature damage... »)
-- vient des données du SORT, chargées à part de l'objet : à la première
-- lecture il peut manquer ou être incomplet. Tout objet qui a une ligne
-- d'effet est donc relu quelques secondes plus tard, et on fusionne.
local recheck = {}       -- [id] = { moment de la prochaine lecture, n° de relecture }
local RECHECK_DELAYS = { 4, 20, 60 }   -- relectures après la 1re (le serveur peut être lent)

local function HasEffectLine(lines)
    for _, text in ipairs(lines) do if IsEffectLine(text) then return true end end
    return false
end

local function Record(id, pass)
    pass = pass or 0
    local lines = TooltipLines(id)
    if not lines then return end
    local nextDelay = RECHECK_DELAYS[pass + 1]
    if nextDelay and HasEffectLine(lines) then
        recheck[id] = { GetTime() + nextDelay - (RECHECK_DELAYS[pass] or 0), pass + 1 }
    end
    if pass == 0 and HasEffectLine(lines) then
        -- demande au jeu de charger le sort de l'objet (si on le connaît)
        if C_Item and C_Item.GetItemSpell and C_Spell and C_Spell.RequestLoadSpellData then
            local ok, _, spellID = pcall(C_Item.GetItemSpell, id)
            if ok and spellID then pcall(C_Spell.RequestLoadSpellData, spellID) end
        end
    end
    local kinds, effect = ParseLines(lines)
    if not kinds then return end
    local old = DB().items[id]
    if old and old.kinds then        -- 2e lecture : on garde tout ce qu'on a vu
        local seen = {}
        for _, k in ipairs(kinds) do seen[k] = true end
        for _, k in ipairs(old.kinds) do if not seen[k] then kinds[#kinds + 1] = k end end
        if old.effect and #old.effect > #(effect or "") then effect = old.effect end
    end
    local name, _, quality, ilvl = GetItemInfo(id)
    if C_Item and C_Item.GetDetailedItemLevelInfo then
        local ok, eff = pcall(C_Item.GetDetailedItemLevelInfo, id)
        if ok and eff then ilvl = eff end
    end
    DB().items[id] = {
        name = name or (lines[1]), ilvl = ilvl or 0, quality = quality, loc = EquipLoc(id),
        kinds = kinds, effect = effect and effect:sub(1, 160),
    }
end

local function TotalIDs()
    local n = 0
    for _, r in ipairs(RANGES) do n = n + (r[2] - r[1] + 1) end
    return n
end

local function DoneIDs()
    local db, n = DB(), 0
    for i = 1, (db.range or 1) - 1 do n = n + (RANGES[i][2] - RANGES[i][1] + 1) end
    local r = RANGES[db.range or 1]
    if r then n = n + math.max(0, (db.next or r[1]) - r[1]) end
    return n
end

local function CountFound()
    local n = 0
    for _ in pairs(DB().items) do n = n + 1 end
    return n
end

local Finish

local function Tick()
    if not running then return end
    if InCombatLockdown() then return end             -- en pause pendant les combats
    local db = DB()
    local now = GetTime()
    -- 1) objets chargés (ou trop longs : on lit quand même ce qu'on a)
    for id, t in pairs(inflight) do
        local loaded = C_Item and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(id)
        if loaded or now - t > LOAD_TIMEOUT then
            inflight[id] = nil; nInflight = nInflight - 1
            pcall(Record, id)
        end
    end
    -- 1b) deuxièmes lectures (texte des effets chargé entre-temps)
    for id, r in pairs(recheck) do
        if now >= r[1] then recheck[id] = nil; pcall(Record, id, r[2]) end
    end
    -- 2) nouvelles demandes
    while nInflight < MAX_INFLIGHT and #queue > 0 do
        local id = table.remove(queue)
        inflight[id] = now; nInflight = nInflight + 1
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    end
    -- 3) parcourir les numéros (vérification locale, pas de requête serveur)
    if #queue < 200 then
        local checked = 0
        while checked < CHECK_PER_TICK do
            local r = RANGES[db.range]
            if not r then break end
            local id = db.next or r[1]
            if id > r[2] then
                db.range = db.range + 1
                db.next = RANGES[db.range] and RANGES[db.range][1] or nil
            else
                if Exists(id) and EquipLoc(id) then queue[#queue + 1] = id end
                db.next = id + 1
                checked = checked + 1
            end
        end
    end
    -- avancement
    local pct = math.floor(DoneIDs() / TotalIDs() * 100)
    if pct >= lastPct + 10 then
        lastPct = pct - pct % 10
        Print(("scan %d %% — %d objet(s) trouvé(s)."):format(pct, CountFound()))
    end
    if not RANGES[db.range] and #queue == 0 and nInflight == 0 and next(recheck) == nil then Finish() end
end

local function Start()
    if running then
        Print(("en cours : %d %% — %d objet(s) trouvé(s). (/sg mobscan stop pour arrêter)")
            :format(math.floor(DoneIDs() / TotalIDs() * 100), CountFound()))
        return
    end
    local db = DB()
    if not RANGES[db.range or 1] then
        Print("scan déjà terminé : /sg mobscan liste pour les règles, /sg mobscan reset pour recommencer.")
        return
    end
    running, lastPct = true, -1
    wipe(queue); wipe(inflight); wipe(recheck); nInflight = 0
    db.build = select(4, GetBuildInfo())
    Print("scan lancé : quelques minutes, en arrière-plan, en pause pendant les combats.")
    ticker = C_Timer.NewTicker(0.1, function()
        local ok, err = pcall(Tick)
        if not ok then running = false; if ticker then ticker:Cancel() end; Print("erreur : " .. tostring(err)) end
    end)
end

local function Stop(msg)
    running = false
    if ticker then ticker:Cancel(); ticker = nil end
    -- les objets en cours seront revus à la reprise
    local db = DB()
    local back = math.huge
    for id in pairs(inflight) do back = math.min(back, id) end
    for _, id in ipairs(queue) do back = math.min(back, id) end
    if back < math.huge then
        for i, r in ipairs(RANGES) do
            if back >= r[1] and back <= r[2] then db.range, db.next = i, back break end
        end
    end
    wipe(queue); wipe(inflight); wipe(recheck); nInflight = 0
    if msg then Print(msg) end
end

-- ----------------------------------------------------------------------------
--  Règles à coller
-- ----------------------------------------------------------------------------
local function CanUse(id)
    if C_PlayerInfo and C_PlayerInfo.CanUseItem then
        local ok, r = pcall(C_PlayerInfo.CanUseItem, id)
        if ok and r ~= nil then return r end
    end
    return true
end

local function BuildRules(all)
    local list = {}
    for id, it in pairs(DB().items) do
        if all or CanUse(id) then list[#list + 1] = { id = id, it = it } end
    end
    table.sort(list, function(a, b)
        if (a.it.ilvl or 0) ~= (b.it.ilvl or 0) then return (a.it.ilvl or 0) > (b.it.ilvl or 0) end
        return (a.it.name or "") < (b.it.name or "")
    end)
    local out = {
        "-- Objets plus forts contre un type de créature, trouvés dans le jeu par /sg mobscan",
        ("-- %d objet(s)%s, triés par ilvl. Un objet à plusieurs types = une règle par type."):format(
            #list, all and "" or " utilisables par ce personnage"),
        "-- Les types (mob:...) se règlent avec les listes SG.Zones.mob_<type> de Config.lua.",
        "-- Armes (main droite/gauche, distance, relique) : rappel à l'écran, pas de swap auto.",
        "",
    }
    for _, e in ipairs(list) do
        local it = e.it
        for _, k in ipairs(it.kinds) do
            local name = (it.name or ("item " .. e.id)):gsub('"', '\\"')
            out[#out + 1] = ('    { item = %d, name = "%s", when = { "mob:%s" } },   -- ilvl %d · %s · %s'):format(
                e.id, name, k, it.ilvl or 0, SLOT_LABEL[it.loc] or "?", (it.effect or ""):gsub("\n", " "))
        end
    end
    if #list == 0 then out[#out + 1] = "-- (rien trouvé" .. (all and "" or " d'utilisable : essaie /sg mobscan tout") .. ")" end
    return table.concat(out, "\n")
end

-- fenêtre de texte à copier
local win
local function ShowText(title, text)
    if not win then
        win = CreateFrame("Frame", "SwapGearMobScanWindow", UIParent, "BackdropTemplate")
        win:SetSize(760, 440)
        win:SetPoint("CENTER")
        win:SetFrameStrata("DIALOG")
        win:EnableMouse(true)
        win:SetMovable(true)
        win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart", win.StartMoving)
        win:SetScript("OnDragStop", win.StopMovingOrSizing)
        if win.SetBackdrop then
            win:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true, tileSize = 32, edgeSize = 32,
                insets = { left = 8, right = 8, top = 8, bottom = 8 },
            })
        end
        win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        win.title:SetPoint("TOP", 0, -16)
        local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        local scroll = CreateFrame("ScrollFrame", "SwapGearMobScanScroll", win, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 18, -40)
        scroll:SetPoint("BOTTOMRIGHT", -36, 18)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetFontObject(ChatFontNormal or GameFontHighlight)
        edit:SetWidth(690)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function() win:Hide() end)
        scroll:SetScrollChild(edit)
        win.edit = edit
    end
    win.title:SetText(title)
    win.edit:SetText(text)
    win:Show()
    win.edit:SetFocus()
    win.edit:HighlightText()
end

Finish = function()
    Stop()
    local db = DB()
    db.done = date and date("%Y-%m-%d %H:%M") or true
    Print(("scan terminé : %d objet(s) trouvé(s). Règles dans la fenêtre (/sg mobscan liste pour la rouvrir).")
        :format(CountFound()))
    ShowText("SwapGear : règles par type de créature — Ctrl+A, Ctrl+C, à coller dans SG.Rules", BuildRules(false))
end

-- /sg mobscan id <numéro ou lien> : lit UN objet et dit ce que le scan y voit
local function CheckOne(id)
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    local inRange = false
    for _, r in ipairs(RANGES) do if id >= r[1] and id <= r[2] then inRange = true end end
    local done = false
    local function report(final)
        if done then return end
        local lines = TooltipLines(id)
        if not lines or #lines == 0 then
            if final then Print(("objet %d : infobulle vide (objet inconnu du jeu ?)."):format(id)) end
            return
        end
        Record(id, #RECHECK_DELAYS)          -- dernière lecture : pas de relecture programmée
        local e = DB().items[id]
        if e then
            done = true
            Print(("%s (%d) : |cff00ff00trouvé|r -> mob:%s · %s"):format(e.name or "?", id, table.concat(e.kinds, ", mob:"),
                tostring(EquipLoc(id) or "pas équipable ?")))
        elseif final then
            Print(("%s (%d) : |cffff4444rien trouvé|r. Lignes d'effet lues :"):format(lines[1] or "?", id))
            local any = false
            for _, t in ipairs(lines) do if IsEffectLine(t) then any = true; print("   " .. t) end end
            if not any then print("   (aucune ligne « Equip: / Chance on hit: / Use: » : texte pas encore chargé ?)") end
        end
        if final then
            if not inRange then Print("cet objet est HORS de la plage scannée : le scan complet ne le voyait pas.") end
            if not EquipLoc(id) then Print("emplacement d'équipement inconnu : le scan complet l'ignorait.") end
        end
    end
    C_Timer.After(1, function() report(false) end)
    C_Timer.After(6, function() report(true) end)
    Print(("lecture de l'objet %d…"):format(id))
end

function NS.MobScanCommand(arg)
    local raw = arg or ""
    arg = raw:lower()
    local one = raw:match("item:(%d+)") or arg:match("^id%s+(%d+)")
    if one then CheckOne(tonumber(one)) return end
    if arg == "stop" then
        if running then Stop(("arrêté à %d %% (relance : /sg mobscan)."):format(math.floor(DoneIDs() / TotalIDs() * 100)))
        else Print("pas de scan en cours.") end
    elseif arg == "reset" then
        Stop()
        SwapGearDB.mobScan = nil
        Print("résultats effacés.")
        Start()
    elseif arg == "liste" or arg == "list" or arg == "tout" or arg == "all" then
        local all = (arg == "tout" or arg == "all")
        if CountFound() == 0 then Print("aucun résultat : lance d'abord /sg mobscan.") return end
        if running then Print("scan pas terminé : la liste est partielle.") end
        ShowText("SwapGear : règles par type de créature — Ctrl+A, Ctrl+C, à coller dans SG.Rules", BuildRules(all))
    else
        Start()
    end
end

-- reprise après un /reload pendant un scan : non automatique (on ne lance rien sans demande)