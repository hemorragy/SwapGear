-- ============================================================================
--  MarkTrack - CONFIGURATION (module de SwapGear, activable dans /sg options)
--  Pistage lancé automatiquement à l'entrée de chaque instance (et à la
--  résurrection dedans). Après modification : /reload.
-- ============================================================================
local _, NS = ...
local MT = NS.MT

-- Types possibles :
--   "bete", "draconien", "demon", "elementaire", "geant", "mortvivant",
--   "humanoide", ou "aucun" (ne rien changer dans cette instance)
--
-- La clé est l'identifiant d'instance (indépendant de la langue).
-- En jeu : /mtrack ici <type> règle l'instance où tu es ET t'affiche la ligne
-- à coller ici. /mtrack export te donne toutes ces lignes d'un coup.
-- Un réglage fait avec /mtrack ici est prioritaire sur ce fichier.
MT.Instances = {
    -- ===== Donjons =====
    [389] = "humanoide",    -- Gouffre de Ragefeu / Ragefire Chasm
    [36]  = "humanoide",    -- Les Mortemines / The Deadmines
    [43]  = "bete",         -- Cavernes des Lamentations (beaucoup de bêtes déviantes)
    [33]  = "humanoide",    -- Donjon d'Ombrecroc (worgens + morts-vivants : à vérifier)
    [48]  = "humanoide",    -- Profondeurs de Brassenoire (nagas, murlocs)
    [34]  = "humanoide",    -- La Prison / The Stockade
    [90]  = "humanoide",    -- Gnomeregan (troggs ; les machines n'ont pas de pistage)
    [47]  = "humanoide",    -- Kraal de Tranchebauge (huranes)
    [189] = "humanoide",    -- Monastère écarlate
    [129] = "humanoide",    -- Souilles de Tranchebauge (huranes + morts-vivants : à vérifier)
    [70]  = "humanoide",    -- Uldaman (troggs, nains)
    [209] = "humanoide",    -- Zul'Farrak (trolls)
    [349] = "humanoide",    -- Maraudon (centaures / élémentaires / bêtes : à vérifier)
    [109] = "humanoide",    -- Temple d'Atal'Hakkar (trolls + dragons : à vérifier)
    [230] = "humanoide",    -- Profondeurs de Rochenoire
    [229] = "humanoide",    -- Pic Rochenoire (orcs ; dragons en haut : à vérifier)
    [429] = "humanoide",    -- Hache-Tripes (ogres / satyres / elfes : à vérifier)
    [289] = "mortvivant",   -- Scholomance
    [329] = "mortvivant",   -- Stratholme
    [2974] = "humanoide",   -- Blackmaw hold
    [3001] = "bete",        -- The Shaper's Terrace

    -- ===== Raids =====
    [409] = "elementaire",  -- Cœur du Magma
    [249] = "draconien",    -- Repaire d'Onyxia
    [469] = "draconien",    -- Repaire de l'Aile noire
    [309] = "humanoide",    -- Zul'Gurub
    [533] = "mortvivant",   -- Naxxramas
    -- [509] = "",          -- Ruines d'Ahn'Qiraj (type des silithides à vérifier)
    -- [531] = "",          -- Temple d'Ahn'Qiraj
}

-- Champs de bataille absents de la liste ci-dessus : on traque les joueurs
MT.DefaultPvP = "humanoide"

-- Relancer le pistage de l'instance quand tu ressuscites dedans
-- (le pistage est perdu à la mort)
MT.OnResurrect = true

-- Alerte en instance si Improved Tracking est pris mais aucun pistage actif
MT.Alert = true
