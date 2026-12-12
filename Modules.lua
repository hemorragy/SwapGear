-- ============================================================================
--  SwapGear - MODULES
--  Chargé en premier. Gère l'activation de chaque module (SwapGear, MarkTrack,
--  LootClickFix, Writs) et les réglages partagés. Les options du jeu
--  (Échap > Options > AddOns > SwapGear) ou /sg options permettent de les
--  activer / désactiver.
-- ============================================================================
local ADDON, NS = ...

NS.MT = NS.MT or {}          -- espace de MarkTrack (rempli par MarkTrack_Config.lua)

-- Modules et leur état par défaut
NS.ModuleList = {
    { key = "swapgear",  label = "SwapGear",     desc = "Bouton d'équipement situationnel (monture, zones...)" },
    { key = "marktrack", label = "MarkTrack",    desc = "Pistage automatique à l'entrée des instances (chasseur)" },
    { key = "lootfix",   label = "LootClickFix", desc = "Le conteneur des jets Besoin/Cupidité ne bloque plus les clics" },
    { key = "writs",     label = "Writs",        desc = "Scan des Craftsman's Writs à l'hôtel des ventes" },
    { key = "datalog",   label = "DataLog",      desc = "Enregistre les données de raid/donjon pour améliorer l'addon (/sglog)" },
}

local function DefaultEnabled(key)
    if key == "marktrack" then
        local _, class = UnitClass("player")
        return class == "HUNTER"           -- inutile pour les autres classes
    end
    if key == "lootfix" then return false end
    if key == "datalog" then return false end      -- à activer à la main (/sglog on)
    return true
end

-- Réglages partagés (compte) : à n'appeler qu'à l'exécution, jamais au
-- chargement des fichiers (les SavedVariables ne sont pas encore chargées).
function NS.Settings()
    SwapGearDB = SwapGearDB or {}
    SwapGearDB.modules = SwapGearDB.modules or {}
    return SwapGearDB
end

-- L'activation est mémorisée par personnage (un chasseur et un mage n'ont
-- pas les mêmes besoins), dans SwapGearCharDB.
function NS.IsEnabled(key)
    SwapGearCharDB = SwapGearCharDB or {}
    SwapGearCharDB.modules = SwapGearCharDB.modules or {}
    local v = SwapGearCharDB.modules[key]
    if v == nil then return DefaultEnabled(key) end
    return v
end

local listeners = {}
-- un module peut réagir quand on l'active / désactive
function NS.OnToggle(key, fn) listeners[key] = fn end

function NS.SetEnabled(key, on)
    SwapGearCharDB = SwapGearCharDB or {}
    SwapGearCharDB.modules = SwapGearCharDB.modules or {}
    SwapGearCharDB.modules[key] = on and true or false
    if listeners[key] then pcall(listeners[key], on) end
end

function NS.Print(module, ...)
    print("|cff33ff99" .. (module or "SwapGear") .. "|r:", ...)
end

-- ----------------------------------------------------------------------------
--  Anciens addons séparés encore installés ? (ils feraient tout en double)
-- ----------------------------------------------------------------------------
local OLD_ADDONS = { MarkTrack = "marktrack", LootClickFix = "lootfix" }

function NS.OldAddonLoaded(name)
    local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return f and f(name) and true or false
end

-- ----------------------------------------------------------------------------
--  Action bloquée par le jeu : on note laquelle (et dans quel contexte) pour
--  pouvoir corriger. Visible avec /sg bloque ; gardé dans SwapGearDB.blocked.
-- ----------------------------------------------------------------------------
local blockFrame = CreateFrame("Frame")
blockFrame:RegisterEvent("ADDON_ACTION_BLOCKED")
blockFrame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
local encounter
blockFrame:RegisterEvent("ENCOUNTER_START")
blockFrame:RegisterEvent("ENCOUNTER_END")
blockFrame:SetScript("OnEvent", function(_, event, addon, func)
    if event == "ENCOUNTER_START" then encounter = func return end      -- (id, nom)
    if event == "ENCOUNTER_END" then encounter = nil return end
    if addon ~= ADDON then return end
    local db = NS.Settings()
    db.blocked = db.blocked or {}
    local _, itype = IsInInstance()
    local entry = ("%s %s %s | combat=%s instance=%s rencontre=%s mort=%s"):format(
        date("%Y-%m-%d %H:%M:%S"), event == "ADDON_ACTION_FORBIDDEN" and "INTERDIT" or "BLOQUÉ",
        tostring(func), tostring(InCombatLockdown()), tostring(itype), tostring(encounter),
        tostring(UnitIsDeadOrGhost("player")))
    table.insert(db.blocked, entry)
    while #db.blocked > 30 do table.remove(db.blocked, 1) end
    if SwapGearLogDB and SwapGearLogDB.sessions and #SwapGearLogDB.sessions > 0 then
        local s = SwapGearLogDB.sessions[#SwapGearLogDB.sessions]
        if s.lines then s.lines[#s.lines + 1] = "BLOCKED " .. entry end
    end
    NS.Print("SwapGear", "|cffff9933action bloquée par le jeu :|r " .. tostring(func)
        .. " (notée, /sg bloque pour la liste)")
end)

function NS.BlockedReport()
    local db = NS.Settings()
    if not db.blocked or #db.blocked == 0 then NS.Print("SwapGear", "aucune action bloquée notée.") return end
    for _, l in ipairs(db.blocked) do NS.Print("SwapGear", l) end
end

local warnFrame = CreateFrame("Frame")
warnFrame:RegisterEvent("PLAYER_LOGIN")
warnFrame:SetScript("OnEvent", function()
    for name in pairs(OLD_ADDONS) do
        if NS.OldAddonLoaded(name) then
            NS.Print("SwapGear", ("|cffff4444l'ancien addon %s est encore installé|r : il fait doublon avec le module "
                .. "de SwapGear (le module est mis en pause). Supprime le dossier Interface/AddOns/%s."):format(name, name))
        end
    end
end)