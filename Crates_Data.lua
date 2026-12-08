-- ============================================================================
--  SwapGear - Waylaid Crates : DONNÉES
--  Une caisse étiquetée se remplit avec UN SEUL lot de sa liste ; elle devient
--  alors une caisse scellée (liée, invendable) à rendre pour du Merchant's Favor.
--  Sources : wowhandbook.com (les 30 caisses et leurs lots),
--  outof.games (Favor par caisse, identifiants d'objets).
--
--  favor : Récoltées (Herbs, Ore, Textiles, Curiosities) 5 / 10 / 15 / 20
--          Fabriquées (Fabrics, Ingots, Parts)            10 / 20 / 30 / 40
--          Valeurs confirmées par la page wowhead du Merchant's Favor.
--  lots  : { identifiant de l'objet, quantité, "nom anglais" }
-- ============================================================================
local _, NS = ...

NS.CrateData = {
    -- ===== Récoltées =====
    { label = "Apprentice Herbs", favor = 5, bundles = {
        { 2447, 20, "Peacebloom" }, { 765, 20, "Silverleaf" }, { 2449, 10, "Earthroot" },
        { 785, 10, "Mageroyal" }, { 2450, 10, "Briarthorn" } } },
    { label = "Journeyman Herbs", favor = 10, bundles = {
        { 3820, 10, "Stranglekelp" }, { 2453, 10, "Bruiseweed" }, { 3355, 10, "Wild Steelbloom" },
        { 3369, 10, "Grave Moss" }, { 3356, 10, "Kingsblood" } } },
    { label = "Earthly Expert Herbs", favor = 15, bundles = {
        { 3357, 20, "Liferoot" }, { 3818, 10, "Fadeleaf" }, { 3821, 10, "Goldthorn" },
        { 3358, 10, "Khadgar's Whisker" } } },
    { label = "Flowering Expert Herbs", favor = 15, bundles = {
        { 3819, 10, "Wintersbite" }, { 4625, 10, "Firebloom" }, { 8831, 20, "Purple Lotus" },
        { 8836, 10, "Arthas' Tears" } } },
    { label = "Earthly Artisan Herbs", favor = 20, bundles = {
        { 13464, 10, "Golden Sansam" }, { 8838, 20, "Sungrass" }, { 8839, 10, "Blindweed" },
        { 8845, 10, "Ghost Mushroom" }, { 8846, 10, "Gromsblood" } } },
    { label = "Flowering Artisan Herbs", favor = 20, bundles = {
        { 13463, 20, "Dreamfoil" }, { 13465, 20, "Mountain Silversage" }, { 13466, 20, "Plaguebloom" },
        { 13467, 20, "Icecap" } } },

    { label = "Apprentice Ore", favor = 5, bundles = {
        { 2770, 20, "Copper Ore" }, { 2771, 20, "Tin Ore" } } },
    { label = "Journeyman Ore", favor = 10, bundles = {
        { 2775, 10, "Silver Ore" }, { 2772, 20, "Iron Ore" } } },
    { label = "Expert Ore", favor = 15, bundles = {
        { 2776, 10, "Gold Ore" }, { 3858, 20, "Mithril Ore" } } },
    { label = "Artisan Ore", favor = 20, bundles = {
        { 7911, 10, "Truesilver Ore" }, { 10620, 20, "Thorium Ore" }, { 11370, 20, "Dark Iron Ore" } } },

    { label = "Apprentice Textiles", favor = 5, bundles = {
        { 2589, 40, "Linen Cloth" }, { 2318, 20, "Light Leather" } } },
    { label = "Journeyman Textiles", favor = 10, bundles = {
        { 2592, 20, "Wool Cloth" }, { 4306, 40, "Silk Cloth" }, { 2319, 20, "Medium Leather" } } },
    { label = "Expert Textiles", favor = 15, bundles = {
        { 4338, 40, "Mageweave Cloth" }, { 4234, 20, "Heavy Leather" } } },
    { label = "Artisan Textiles", favor = 20, bundles = {
        { 14047, 40, "Runecloth" }, { 4304, 20, "Thick Leather" }, { 8170, 20, "Rugged Leather" } } },

    { label = "Apprentice Curiosities", favor = 5, bundles = {
        { 10940, 20, "Strange Dust" }, { 10939, 4, "Greater Magic Essence" },
        { 10978, 6, "Small Glimmering Shard" }, { 11084, 2, "Large Glimmering Shard" } } },
    { label = "Journeyman Curiosities", favor = 10, bundles = {
        { 11083, 20, "Soul Dust" }, { 11082, 4, "Greater Astral Essence" },
        { 11138, 6, "Small Glowing Shard" }, { 11139, 2, "Large Glowing Shard" } } },
    { label = "Expert Curiosities", favor = 15, bundles = {
        { 11137, 20, "Vision Dust" }, { 11135, 4, "Greater Mystic Essence" },
        { 11177, 6, "Small Radiant Shard" }, { 11178, 2, "Large Radiant Shard" } } },
    { label = "Artisan Curiosities", favor = 20, bundles = {
        { 11176, 20, "Dream Dust" }, { 11175, 4, "Greater Nether Essence" },
        { 14343, 6, "Small Brilliant Shard" }, { 14344, 2, "Large Brilliant Shard" } } },

    -- ===== Fabriquées =====
    { label = "Apprentice Fabrics", favor = 10, bundles = {
        { 4231, 2, "Cured Light Hide" }, { 2996, 20, "Bolt of Linen Cloth" } } },
    { label = "Journeyman Fabrics", favor = 20, bundles = {
        { 2997, 6, "Bolt of Woolen Cloth" }, { 4305, 10, "Bolt of Silk Cloth" }, { 4233, 2, "Cured Medium Hide" } } },
    { label = "Expert Fabrics", favor = 30, bundles = {
        { 4339, 8, "Bolt of Mageweave" }, { 4236, 2, "Cured Heavy Hide" } } },
    { label = "Artisan Fabrics", favor = 40, bundles = {
        { 14048, 8, "Bolt of Runecloth" }, { 8172, 2, "Cured Thick Hide" } } },

    { label = "Apprentice Ingots", favor = 10, bundles = {
        { 2840, 20, "Copper Bar" }, { 3576, 20, "Tin Bar" }, { 2841, 10, "Bronze Bar" } } },
    { label = "Journeyman Ingots", favor = 20, bundles = {
        { 2842, 10, "Silver Bar" }, { 3575, 20, "Iron Bar" } } },
    { label = "Expert Ingots", favor = 30, bundles = {
        { 3860, 20, "Mithril Bar" }, { 3859, 15, "Steel Bar" }, { 3577, 10, "Gold Bar" } } },
    { label = "Artisan Ingots", favor = 40, bundles = {
        { 11371, 2, "Dark Iron Bar" }, { 6037, 10, "Truesilver Bar" }, { 12359, 20, "Thorium Bar" } } },

    { label = "Apprentice Parts", favor = 10, bundles = {
        { 4359, 16, "Handful of Copper Bolts" }, { 4361, 16, "Copper Tube" }, { 4363, 4, "Copper Modulator" } } },
    { label = "Journeyman Parts", favor = 20, bundles = {
        { 4371, 8, "Bronze Tube" }, { 4375, 7, "Whirring Bronze Gizmo" }, { 4382, 4, "Bronze Framework" },
        { 4389, 45, "Gold Power Core" } } },
    { label = "Expert Parts", favor = 30, bundles = {
        { 4387, 8, "Iron Strut" }, { 10559, 5, "Mithril Tube" }, { 10560, 12, "Unstable Trigger" },
        { 10561, 5, "Mithril Casing" } } },
    { label = "Artisan Parts", favor = 40, bundles = {
        { 15994, 5, "Thorium Widget" }, { 18631, 5, "Truesilver Transformer" }, { 16000, 2, "Thorium Tube" } } },
}
