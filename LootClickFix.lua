-- ============================================================================
--  LootClickFix : GroupLootContainer (le conteneur des fenêtres de jet
--  Besoin/Cupidité) capte la souris sur toute sa surface, même là où il n'y a
--  rien d'affiché. On lui retire la souris : les fenêtres de jet à
--  l'intérieur gardent leurs propres boutons cliquables.
-- ============================================================================
local _, NS = ...

local function Fix()
    if not NS.IsEnabled("lootfix") then return end
    local c = GroupLootContainer
    if not c then return end
    if InCombatLockdown() and c:IsProtected() then return end   -- jamais le cas en pratique
    c:EnableMouse(false)
    if c.SetMouseClickEnabled then c:SetMouseClickEnabled(false) end
    if c.SetMouseMotionEnabled then c:SetMouseMotionEnabled(false) end
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "START_LOOT_ROLL", "LOOT_ROLLS_COMPLETE", "CANCEL_LOOT_ROLL" }) do
    pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function()
    Fix()
    C_Timer.After(0.1, Fix)   -- après que le jeu a mis à jour le conteneur
end)

-- si le jeu réactive la souris en réaffichant le conteneur, on la recoupe
if GroupLootContainer then
    GroupLootContainer:HookScript("OnShow", Fix)
end

SLASH_LOOTCLICKFIX1 = "/lootfix"
NS.OnToggle("lootfix", function(on)
    if on then Fix()
    elseif GroupLootContainer then GroupLootContainer:EnableMouse(true) end   -- comportement d'origine
end)

SlashCmdList.LOOTCLICKFIX = function()
    Fix()
    local c = GroupLootContainer
    print("|cff33ff99LootClickFix|r: conteneur des jets",
        c and (c:IsMouseEnabled() and "|cffff4444capte encore la souris|r" or "|cff00ff00ne bloque plus les clics|r") or "introuvable")
end
