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
}

local function DefaultEnabled(key)
    if key == "marktrack" then
        local _, class = UnitClass("player")
        return class == "HUNTER"           -- inutile pour les autres classes
    end
    if key == "lootfix" then return false end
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