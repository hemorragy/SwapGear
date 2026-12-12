local _, SG = ...

-- ----------------------------------------------------------------------------
--  REGLES
--  L'ORDRE = LA PRIORITE. La premiere regle de la liste gagne.
--  Exemple : 2 slots de bijou, 3 bijoux "actifs" -> on equipe les 2 premiers.
--
--  item  : ID de l'objet (celui de l'URL wowhead : .../item=11122/...)
--  name  : (optionnel) juste pour l'affichage si le jeu n'a pas encore le nom
--  when  : liste de conditions qui doivent TOUTES etre vraies (ET logique).
--          - une chaine  -> nom d'une condition definie plus bas ("mounted")
--          - "!nom"      -> negation ("!indoors")
--          - une fonction -> condition sur mesure, inline
--
--  Le slot (bijou, gants, bottes...) est deduit automatiquement de l'objet.
-- ----------------------------------------------------------------------------
SG.Rules = {

    -- ===== Vitesse (monture / nage) ====================
    { item = 274648, name = "The Desert Rose",    when = { "mounted", "desert" } },   -- +7% monture en désert
    { item = 11122 , name = "Carrot on a Stick",  when = { "mounted" } },             -- +3% monture
    { item = 260308, name = "Hyjal Postal Clasp", when = { "swimming" } },            -- +5% nage

    -- ===== Aube d'argent ============================
    { item = 13209 , name = "Seal of the Dawn",       when = { "argent" } },   -- ap
    { item = 19812 , name = "Rune of the Dawn",       when = { "argent" } },   -- sp
    { item = 12846 , name = "Argent Dawn Commission", when = { "argent" } },   -- base

    -- ===== Tout le reste, par ilvl décroissant ===============================

    -- ----- ilvl 62 ----------------------------------------------------------
    { item = 18472 , name = "Royal Seal of Eldre'Thalas (Paladin)", when = { "haunted" } },   -- hanté : mana (paladin)
    { item = 18470 , name = "Royal Seal of Eldre'Thalas (Druid)", when = { "forest" } },   -- forêt : esprit (druide)
    { item = 18469 , name = "Royal Seal of Eldre'Thalas (Priest)", when = { "underground" } },   -- souterrain : esprit (prêtre)

    -- ----- ilvl 61 ----------------------------------------------------------
    { item = 13209 , name = "Seal of the Dawn", when = { "mob:mortvivant" } },   -- ap undead
    { item = 19812 , name = "Rune of the Dawn", when = { "mob:mortvivant" } },   -- sp undead
    { item = 280071, name = "Flamebreak Talisman", when = { "mob:elementaire" } },  -- ap elem
    { item = 22314 , name = "Huntsman's Harpoon", when = { "mob:bete" } },  -- ap bete

    -- ----- ilvl 60 ----------------------------------------------------------
    { item = 287043, name = "Predaceous Band", when = { "!mounted", "!instance", "forest" } },   -- forêt : vitesse à pied (anneau)
    { item = 12930 , name = "Briarwood Reed", when = { "swamp" } },   -- marais : sp x2

    -- ----- ilvl 59 ----------------------------------------------------------
    { item = 11819 , name = "Second Wind", when = { "mountain" } },   -- montagneux : mana x2

    -- ----- ilvl 57 ----------------------------------------------------------
    { item = 279891, name = "Guidance of Ursoc", when = { "!mounted", "!instance", "forest" } },   -- forêt : vitesse à pied (cape)
    { item = 281598, name = "Rusthowl's Worn Collar", when = { "!mounted", "!instance", "zoneHyjal" } },   -- Hyjal : vitesse à pied (collier)
    { item = 279892, name = "Wisdom of Ursol", when = { "forest" } },   -- forêt : mana/5s (cape)

    -- ----- ilvl 55 ----------------------------------------------------------
    { item = 249470, name = "Molten Heart of the Mountain", when = { "volcanic" } },   -- volcanique : ap x2 (aucune zone confirmée)
    { item = 249469, name = "Frozen Heart of the Mountain", when = { "snowy" } },   -- enneigé : sp givre/ombre x2
    { item = 19024 , name = "Arena Grand Master", when = { "zoneArena" } },   -- arène : dégâts subis réduits
    { item = 274760, name = "Everlook Delivery Bot", when = { "snowy" } },   -- enneigé : déclenchement 2x plus rapide

    -- ----- ilvl 53 ----------------------------------------------------------
    { item = 271903, name = "Enriched Seal", when = { "forest" } },   -- forêt : mana/5s
    { item = 272061, name = "Darkspear Voodoo Seal", when = { "forest" } },   -- forêt : mana/5s
    { item = 286556, name = "Winds of Tanaris", when = { "desert" } },   -- désert : ralentissement renforcé
    { item = 271906, name = "Volunteer's Lucky Seal", when = { "forest" } },   -- forêt : résistances
    { item = 272060, name = "Relentless Raider's Seal", when = { "forest" } },   -- forêt : résistances

    -- ----- ilvl 52 ----------------------------------------------------------
    { item = 11302 , name = "Uther's Strength", when = { "hauntedOrWasteland" } },   -- hanté/désolé : bouclier sacré x2 (mêlée)
    { item = 20512 , name = "Sanctified Orb", when = { "hauntedOrWasteland" } },   -- hanté/désolé : mana x2 (paladin)

    -- ----- ilvl 51 ----------------------------------------------------------
    { item = 19120 , name = "Rune of the Guard Captain", when = { "forest" } },   -- forêt : ap x3
    { item = 270275, name = "Cleansed Vilebranch Medallion", when = { "forest" } },   -- forêt : ap x3
    { item = 270225, name = "Jewel of the Guard Captain", when = { "forest" } },   -- forêt : sp x3
    { item = 270276, name = "Cleansed Vilebranch Icon", when = { "forest" } },   -- forêt : sp x3

    -- ----- ilvl 50 ----------------------------------------------------------
    { item = 270226, name = "Golden Banana", when = { "forest" } },   -- forêt : effet et durée x2 (à utiliser)

    -- ----- ilvl 45 ----------------------------------------------------------
    { item = 21565 , name = "Rune of Perfection", when = { "forest" } },   -- forêt : pénétration des sorts
    { item = 21567 , name = "Rune of Duty", when = { "forest" } },   -- forêt : résistances

    -- ----- ilvl 43 ----------------------------------------------------------
    { item = 279863, name = "Black Horn Necklace", when = { "city" } },   -- cité : soins/dégâts magiques x2 (collier)

    -- ----- ilvl 40 ----------------------------------------------------------
    { item = 18706 , name = "Arena Master", when = { "zoneArena" } },   -- arène : dégâts subis réduits
    { item = 277950, name = "Wastewanderer Rations", when = { "wasteland" } },   -- désolé : buffs de nourriture prolongés
    { item = 277910, name = "Mysticbloom Seed", when = { "forest" } },   -- forêt : + endurance (à utiliser)
    { item = 277844, name = "Mirage Mirror", when = { "desert" } },   -- désert : vitesse + invisibilité hors combat

    -- ----- ilvl 39 ----------------------------------------------------------
    { item = 285089, name = "Swamp Roamer's Band", when = { "!mounted", "!instance", "zoneSwampRoamer" } },   -- Âprefange/Chagrins : vitesse à pied (anneau)

    -- ----- ilvl 38 ----------------------------------------------------------
    { item = 271905, name = "Enriched Seal", when = { "forest" } },   -- forêt : mana/5s
    { item = 272059, name = "Darkspear Voodoo Seal", when = { "forest" } },   -- forêt : mana/5s
    { item = 271904, name = "Volunteer's Lucky Seal", when = { "forest" } },   -- forêt : résistances
    { item = 272062, name = "Relentless Raider's Seal", when = { "forest" } },   -- forêt : résistances

    -- ----- ilvl 35 ----------------------------------------------------------
    { item = 6693  , name = "Agamaggan's Clutch", when = { "!mounted", "zoneAgamaggan" } },   -- Tarides/Mille pointes/Tranchebauge : vitesse à pied (anneau)

    -- ----- ilvl 26 ----------------------------------------------------------
    { item = 6321  , name = "Silverlaine's Family Seal", when = { "!mounted", "zoneSilverlaine" } },   -- Tirisfal/Pins-Argentés/Ombrecroc : vitesse à pied (anneau)

    -- ----- ilvl 25 ----------------------------------------------------------
    { item = 21566 , name = "Rune of Perfection", when = { "forest" } },   -- forêt : pénétration des sorts
    { item = 21568 , name = "Rune of Duty", when = { "forest" } },   -- forêt : résistances

    
    -- Exemples (decommente / adapte) :
    -- { item = 12345, name = "Gants Joug-d'hiver", when = { "mounted", function()
    --       return SG.InZone({ "Joug-d'hiver", "Wintergrasp" })
    --   end } },
}

-- ----------------------------------------------------------------------------
--  SLOTS A SACRIFIER EN PREMIER
--  Quand un objet situationnel doit prendre une place, on remplace d'abord ces
--  slots. 13 = bijou du haut, 14 = bijou du bas, 11/12 = anneaux.
-- ----------------------------------------------------------------------------
SG.ReplaceFirst = { 14, 12 }

-- ----------------------------------------------------------------------------
--  ZONES
--  Nombres = uiMapID (tape /sg zone en jeu pour voir celui ou tu es)
--  Chaines = nom de zone tel qu'affiche (pratique en client FR)
--  Le tooltip dit juste "Desert areas" : la liste exacte est a confirmer en
--  jeu. Astuce : equipe la Rose, monte, et compare /sg speed dans la zone.
-- ----------------------------------------------------------------------------
local function I(id) return { instance = id } end
 
SG.Zones = {
    desert = {
        1418,  -- Terres ingrates / Badlands
        1419,  -- Terres foudroyees / Blasted Lands
        1443,  -- Desolace
        1411,  -- Durotar
        1451,  -- Silithus
        1446,  -- Tanaris
        1413,  -- Les Tarides / The Barrens
        1441,  -- Mille pointes / Thousand Needles
        1454,  -- Orgrimmar
        I(509),  -- Ruines d'Ahn'Qiraj (AQ20)
        I(531),  -- Temple d'Ahn'Qiraj (AQ40)
        I(70),   -- Uldaman
        I(209),  -- Zul'Farrak
        "Portes d'Ahn'Qiraj", "Gates of Ahn'Qiraj",
    },
    forest = {
        1417,  -- Hautes-terres d'Arathi
        1440,  -- Orneval / Ashenvale
        1447,  -- Azshara
        1439,  -- Sombrivage / Darkshore
        1426,  -- Dun Morogh
        1431,  -- Bois de la Penombre / Duskwood
        1445,  -- Marecage d'Aprefange / Dustwallow Marsh
        1423,  -- Maleterres de l'Est / Eastern Plaguelands
        1429,  -- Foret d'Elwynn
        1448,  -- Gangrebois / Felwood
        1444,  -- Feralas
        1424,  -- Contreforts de Hautebrande / Hillsbrad
        1432,  -- Loch Modan
        1450,  -- Reflet-de-Lune / Moonglade
        1412,  -- Mulgore
        1433,  -- Les Carmines / Redridge
        1421,  -- Foret des Pins-Argentes / Silverpine
        1442,  -- Les Serres-Rocheuses / Stonetalon
        1434,  -- Vallee de Strangleronce / Stranglethorn
        1435,  -- Marais des Chagrins / Swamp of Sorrows
        1438,  -- Teldrassil
        1425,  -- Les Hinterlands
        1420,  -- Clairieres de Tirisfal
        1449,  -- Cratere d'Un'Goro
        1422,  -- Maleterres de l'Ouest / Western Plaguelands
        1436,  -- Marche de l'Ouest / Westfall
        1437,  -- Les Paluns / Wetlands
        1452,  -- Berceau-de-l'Hiver / Winterspring
        1457,  -- Darnassus
        1453,  -- Hurlevent / Stormwind
        2482,  -- Mount Hyjal
        2521,  -- Zephras Isle
        2548,  -- Riverdale
        I(30),   -- Vallee d'Alterac
        I(529),  -- Bassin Arathi
        I(489),  -- Goulet des Chanteguerres / Warsong Gulch
        I(429),  -- Hache-Tripes / Dire Maul
        I(33),   -- Donjon d'Ombrecroc / Shadowfang Keep
        I(309),  -- Zul'Gurub
        I(2974),  -- Blackmaw Hold
        I(3001),  -- The Shaper's Terrace
        "Darkspear Islands", "Gilneas", "Ruins of Gilneas",
        "Blackmaw Den", "Fungi Forest", "Lair of the Seer",
        "Shen'dralas", "Krol'dok Stronghold", "Excavation Site: Wetlands",
    },
    swamp = {
        1439,  -- Sombrivage / Darkshore
        1445,  -- Marecage d'Aprefange / Dustwallow Marsh
        1444,  -- Feralas
        1435,  -- Marais des Chagrins / Swamp of Sorrows
        1449,  -- Cratere d'Un'Goro
        1437,  -- Les Paluns / Wetlands
        2548,  -- Riverdale
        I(349),  -- Maraudon
        I(109),  -- Temple d'Atal'Hakkar
        I(43),   -- Cavernes des Lamentations / Wailing Caverns
        I(2970), -- The Drowned City
        I(3001),  -- The Shaper's Terrace
        "The Undergrove", "Blackmaw Den", "Fungi Forest", "Lair of the Seer",
        "Silken Hollow",
        "Excavation Site: Wetlands",
    },
    wasteland = {
        1418,  -- Terres ingrates / Badlands
        1419,  -- Terres foudroyees / Blasted Lands
        1428,  -- Steppes ardentes / Burning Steppes
        1430,  -- Defile de Deuillevent / Deadwind Pass
        1443,  -- Desolace
        1411,  -- Durotar
        1423,  -- Maleterres de l'Est
        1448,  -- Gangrebois / Felwood
        1427,  -- Gorge des Vents brulants / Searing Gorge
        1451,  -- Silithus
        1421,  -- Foret des Pins-Argentes / Silverpine
        1446,  -- Tanaris
        1413,  -- Les Tarides / The Barrens
        1420,  -- Clairieres de Tirisfal
        1422,  -- Maleterres de l'Ouest
        1436,  -- Marche de l'Ouest / Westfall
        1454,  -- Orgrimmar
        1458,  -- Fossoyeuse / Undercity
        I(129),  -- Souilles de Tranchebauge / Razorfen Downs
        I(47),   -- Kraal de Tranchebauge / Razorfen Kraul
        I(329),  -- Stratholme
        I(209),  -- Zul'Farrak
        "Vault of Chains", "Vor'danar Prison",
        "Ruins of Lordaeron", "Shen'dralas",
    },
    haunted = {
        1430,  -- Defile de Deuillevent / Deadwind Pass
        1431,  -- Bois de la Penombre / Duskwood
        1423,  -- Maleterres de l'Est
        1448,  -- Gangrebois / Felwood
        1421,  -- Foret des Pins-Argentes / Silverpine
        1435,  -- Marais des Chagrins / Swamp of Sorrows
        1420,  -- Clairieres de Tirisfal
        1422,  -- Maleterres de l'Ouest
        1458,  -- Fossoyeuse / Undercity
        I(429),  -- Hache-Tripes / Dire Maul
        I(349),  -- Maraudon
        I(533),  -- Naxxramas
        I(129),  -- Souilles de Tranchebauge / Razorfen Downs
        I(189),  -- Monastere ecarlate
        I(289),  -- Scholomance
        I(33),   -- Donjon d'Ombrecroc / Shadowfang Keep
        I(329),  -- Stratholme
        I(109),  -- Temple d'Atal'Hakkar
        I(209),  -- Zul'Farrak
        I(309),  -- Zul'Gurub
        I(2970), -- The Drowned City
        I(3052), -- The Barrow Deep
        "Ruines de Lordaeron", "Ruins of Lordaeron",
        "Shen'dralas", "Gilneas", "Ruins of Gilneas", "The Hall of Thanes",
        "The Undergrove", "Verdant Labyrinth",
    },
    mountain = {
        1416,  -- Montagnes d'Alterac
        1417,  -- Hautes-terres d'Arathi
        1447,  -- Azshara
        1418,  -- Terres ingrates / Badlands
        1428,  -- Steppes ardentes / Burning Steppes
        1430,  -- Defile de Deuillevent / Deadwind Pass
        1426,  -- Dun Morogh
        1424,  -- Contreforts de Hautebrande / Hillsbrad
        1432,  -- Loch Modan
        1412,  -- Mulgore
        1433,  -- Les Carmines / Redridge
        1427,  -- Gorge des Vents brulants / Searing Gorge
        1442,  -- Les Serres-Rocheuses / Stonetalon
        1434,  -- Vallee de Strangleronce / Stranglethorn
        1413,  -- Les Tarides / The Barrens
        1425,  -- Les Hinterlands
        1441,  -- Mille pointes / Thousand Needles
        1452,  -- Berceau-de-l'Hiver / Winterspring
        1456,  -- Les Pitons-du-Tonnerre / Thunder Bluff
        2482,  -- Mount Hyjal
        2521,  -- Zephras Isle
        I(30),   -- Vallee d'Alterac
        I(529),  -- Bassin Arathi
        I(2974),  -- Blackmaw Hold
        "Mont Rochenoire", "Blackrock Mountain",
        "Krol'dok Stronghold",
    },
    snowy = {
        1416,  -- Montagnes d'Alterac
        1426,  -- Dun Morogh
        1452,  -- Berceau-de-l'Hiver / Winterspring
        I(30),   -- Vallee d'Alterac
        "Southern Peaks", "Lucent Grotto", "Seat of the Raven", "Shimmering Cavern",
    },
    city = {
        1457,  -- Darnassus
        1455,  -- Forgefer / Ironforge
        1454,  -- Orgrimmar
        1453,  -- Hurlevent / Stormwind
        1456,  -- Les Pitons-du-Tonnerre / Thunder Bluff
        1458,  -- Fossoyeuse / Undercity
        I(509), I(531),  -- Ahn'Qiraj (AQ20, AQ40)
        I(48),   -- Profondeurs de Brassenoire / Blackfathom Deeps
        I(230),  -- Profondeurs de Rochenoire / Blackrock Depths
        I(229),  -- Pic Rochenoire / Blackrock Spire
        I(469),  -- Repaire de l'Aile noire / Blackwing Lair
        I(429),  -- Hache-Tripes / Dire Maul
        I(90),   -- Gnomeregan
        I(533),  -- Naxxramas
        I(129),  -- Souilles de Tranchebauge
        I(47),   -- Kraal de Tranchebauge
        I(189),  -- Monastere ecarlate
        I(289),  -- Scholomance
        I(33),   -- Donjon d'Ombrecroc
        I(329),  -- Stratholme
        I(36),   -- Les Mortemines / The Deadmines
        I(34),   -- La Prison / The Stockade
        I(109),  -- Temple d'Atal'Hakkar
        I(70),   -- Uldaman
        I(489),  -- Goulet des Chanteguerres
        I(209),  -- Zul'Farrak
        I(309),  -- Zul'Gurub
        I(2970), -- The Drowned City
        I(2974),  -- Blackmaw Hold
        "Baie-du-Butin", "Booty Bay", "Gadgetzan", "Long-guet", "Everlook",
        "Mont Rochenoire", "Blackrock Mountain", "Portes d'Ahn'Qiraj", "Gates of Ahn'Qiraj",
        "Dalaran", "Manor Mistmantle", "Gilneas", "Valanaar", "Ruins of Gilneas",
        "Seat of the Raven", "Vault of Chains", "Vor'danar Prison",
        "Ruins of Lordaeron", "The Hall of Thanes", "Alcaz Prison", "City of Dalaran", "Krol'dok Stronghold",
    },
    underground = {
        1455,  -- Forgefer / Ironforge
        1458,  -- Fossoyeuse / Undercity
        I(230),  -- Profondeurs de Rochenoire
        I(229),  -- Pic Rochenoire
        I(469),  -- Repaire de l'Aile noire
        I(90),   -- Gnomeregan
        I(349),  -- Maraudon
        I(409),  -- Coeur du Magma / Molten Core
        I(249),  -- Repaire d'Onyxia
        I(389),  -- Gouffre de Ragefeu / Ragefire Chasm
        I(36),   -- Les Mortemines
        I(34),   -- La Prison
        I(70),   -- Uldaman
        I(43),   -- Cavernes des Lamentations
        I(2974), -- Blackmaw Hold
        I(3052), -- The Barrow Deep
        "The Undergrove", "Seat of the Raven", "Shimmering Cavern", "Lucent Grotto",
        "Vault of Chains", "Vor'danar Prison",
        "Alcaz Prison", "The Hall of Thanes",
    },
    volcanic = {
        1428,   -- Steppes ardentes / Burning Steppes
        1427,   -- Gorge des Vents brulants / Searing Gorge
        I(409), -- Coeur du Magma / Molten Core
    },
    argent = {
        1423,  -- Maleterres de l'Est
        1422,  -- Maleterres de l'Ouest
        I(289),  -- Scholomance
        I(329),  -- Stratholme
    },
    zoneSilverlaine = {
        1420,    -- Clairières de Tirisfal
        1421,    -- Forêt des Pins-Argentés
        I(33),   -- Donjon d'Ombrecroc
    },
    zoneAgamaggan = {
        1413,    -- Les Tarides
        1441,    -- Mille pointes
        I(47),   -- Kraal de Tranchebauge
        I(129),  -- Souilles de Tranchebauge
    },
    zoneSwampRoamer = {
        1445,    -- Marécage d'Âprefange
        1435,    -- Marais des Chagrins
    },
    zoneHyjal = {
        2482,    -- Mount Hyjal
    },
    zoneArena = {
        "Battle Ring", "The Maul",
    },
    mob_mortvivant = {
        I(289),  -- Scholomance
        I(329),  -- Stratholme
    }
    mob_bete = {
        I(3001),  -- The Shaper's Terrace
        "Silken Hollow",         -- Chillhowl The Barrow Deeps
        "Shimmering Cavern"      -- Khalith The Barrow Deeps
    },
    -- mob_humanoide, mob_demon, mob_elementaire, mob_geant, mob_draconien
}


-- ----------------------------------------------------------------------------
--  CONDITIONS REUTILISABLES
--  Une condition = une fonction sans argument qui renvoie true/false.
-- ----------------------------------------------------------------------------
SG.Conditions = {
    mounted  = function() return IsMounted() end,
    swimming = function() return IsSwimming() end,
    indoors  = function() return IsIndoors() end,
    resting  = function() return IsResting() end,          -- en ville / auberge
    instance = function() return (IsInInstance()) end,     -- donjon / raid / BG
    hauntedOrWasteland = function()
        return SG.InZone(SG.Zones.haunted) or SG.InZone(SG.Zones.wasteland)
    end,
}
