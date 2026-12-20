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
    -- (à ilvl égal : PA, puis dégâts des sorts, puis mana, autres, résistances)
    -- Les lignes « -- { ... } » sont désactivées (bonus d'ensemble seul, ou désactivé par toi) :
    -- retire le « -- » du début pour les activer.

    -- ----- ilvl 75 --------------------------------------------------------
    { item = 278504, name = "Gharalis' Nightmare", when = { "mob:mortvivant" } },   -- mortvivant : +51 PA + autre effet (cou)
    { item = 18715 , name = "Lok'delar, Stave of the Ancient Keepers", when = { "mob:demon" } },   -- demon : +45 PA (deux mains)

    -- ----- ilvl 72 --------------------------------------------------------
    { item = 278655, name = "Felclaw Gauntlets", when = { "mob:humanoide" } },   -- humanoide : +45 PA (mains)
    { item = 278980, name = "Hunter's Trophy", when = { "mob:humanoide" } },   -- humanoide : +33 PA (cou)
    { item = 278925, name = "Skullforged Pauldrons", when = { "mob:demon" } },   -- demon : +33 PA (épaules)
    { item = 278473, name = "Sky-Shorn Bracers", when = { "mob:draconien" } },   -- draconien : +39 PA (poignets)
    { item = 278973, name = "Warhide Vest", when = { "mob:demon" } },   -- demon : +33 PA (torse)
    { item = 278487, name = "Wild God's Favor", when = { "mob:bete" } },   -- bete : +90 PA (bijou)
    { item = 278395, name = "Band of the Bound Wyrm", when = { "mob:demon" } },   -- demon : +28 dégâts des sorts (anneau)
    { item = 278476, name = "Bark of the Scale", when = { "mob:draconien" } },   -- draconien : +33 dégâts des sorts (bijou)
    { item = 278976, name = "Footpads of Final Judgment", when = { "mob:humanoide" } },   -- humanoide : +30 dégâts des sorts (pieds)
    { item = 291869, name = "Wild God's Blessing", when = { "mob:bete" } },   -- bete : +53 dégâts des sorts (bijou)
    { item = 278990, name = "Left Tusk of Umbrinoth", when = { "mob:demon" } },   -- demon : effet spécial (proc) (bijou)
    { item = 280573, name = "Right Tusk of Umbrinoth", when = { "mob:demon" } },   -- demon : effet spécial (proc) (bijou)

    -- ----- ilvl 70 --------------------------------------------------------
    { item = 278678, name = "Drazhuul, Harvester of Empires", when = { "mob:demon" } },   -- demon : +75 PA (deux mains)
    { item = 278227, name = "Dreadmire Hatchet", when = { "mob:elementaire" } },   -- elementaire : +42 PA (une main)
    { item = 278670, name = "Edge of Obsession", when = { "mob:demon" } },   -- demon : +33 PA (une main)
    { item = 278937, name = "Flickerstep Treads", when = { "mob:elementaire" } },   -- elementaire : +33 PA (pieds)
    { item = 278390, name = "Godhunter Grips", when = { "mob:bete" } },   -- bete : +24 PA (mains)
    { item = 276786, name = "Quel'Shalla, the Perfect Darkness", when = { "mob:demon" } },   -- demon : effet spécial (proc) (une main)
    { item = 278410, name = "Spaulders of the King's Hunt", when = { "mob:bete" } },   -- bete : +30 PA (épaules)
    { item = 278614, name = "Strataspike", when = { "mob:geant" } },   -- geant : +42 PA (deux mains)
    { item = 278478, name = "Temerabor, Greatsword of Reckoning", when = { "mob:humanoide" } },   -- humanoide : +60 PA (deux mains)
    { item = 278449, name = "Tunic of the Restless", when = { "mob:mortvivant" } },   -- mortvivant : +39 PA (torse)
    { item = 278260, name = "Wraithfang Knives", when = { "mob:mortvivant" } },   -- mortvivant : +9 PA (jeté)
    { item = 278217, name = "Wyr'raendor, the Rotcleaver", when = { "mob:elementaire" } },   -- elementaire : +30 PA + autre effet (deux mains)
    { item = 278217, name = "Wyr'raendor, the Rotcleaver", when = { "mob:mortvivant" } },   -- mortvivant : +30 PA + autre effet (deux mains)
    { item = 278217, name = "Wyr'raendor, the Rotcleaver", when = { "mob:plante" } },   -- plante : +30 PA + autre effet (deux mains)
    { item = 278454, name = "Astralthorn Dagger", when = { "mob:elementaire" } },   -- elementaire : +28 dégâts des sorts (main droite)
    { item = 278209, name = "Bandalar's Grasp", when = { "mob:demon" } },   -- demon : +26 dégâts des sorts (une main)
    { item = 278964, name = "Darlissa's Embrace", when = { "mob:demon" } },   -- demon : +35 dégâts des sorts (torse)
    { item = 278221, name = "Eventide Blade", when = { "mob:mortvivant" } },   -- mortvivant : +26 dégâts des sorts (main droite)
    { item = 278668, name = "The Tangleclaw", when = { "mob:bete" } },   -- bete : +19 dégâts des sorts (main droite)
    { item = 278461, name = "Secare'alas, Edge of Shattering Skies", when = { "mob:aile" } },   -- aile : effet spécial (proc) (une main)
    { item = 278461, name = "Secare'alas, Edge of Shattering Skies", when = { "mob:draconien" } },   -- draconien : effet spécial (proc) (une main)
    { item = 278229, name = "Soulrip Staff", when = { "mob:mortvivant" } },   -- mortvivant : effet spécial (proc) (deux mains)

    -- ----- ilvl 68 --------------------------------------------------------
    { item = 278435, name = "Bands of the Abyss", when = { "mob:mortvivant" } },   -- mortvivant : +39 PA (poignets)
    { item = 18205 , name = "Eskhandar's Collar", when = { "mob:humanoide" } },   -- humanoide : +27 PA (cou)
    { item = 278266, name = "Legionstriders", when = { "mob:demon" } },   -- demon : +36 PA (pieds)
    { item = 278553, name = "Prestor's Stride", when = { "mob:humanoide" } },   -- humanoide : +30 PA (jambes)
    { item = 278264, name = "Vaelorian's Clutches", when = { "mob:demon" } },   -- demon : +33 PA (mains)
    { item = 278544, name = "Wildfang Chainmail", when = { "mob:bete" } },   -- bete : +45 PA (torse)
    { item = 278254, name = "Footwraps of the Fallen Watch", when = { "mob:mortvivant" } },   -- mortvivant : +19 dégâts des sorts (pieds)
    { item = 17064 , name = "Shard of the Scale", when = { "mob:draconien" } },   -- draconien : +33 dégâts des sorts (bijou)
    { item = 278541, name = "Vest of Unshackled Beasts", when = { "mob:humanoide" } },   -- humanoide : +21 dégâts des sorts (torse)
    { item = 278659, name = "Webwoven Sash", when = { "mob:bete" } },   -- bete : +28 dégâts des sorts (taille)

    -- ----- ilvl 65 --------------------------------------------------------
    { item = 18204 , name = "Eskhandar's Pelt", when = { "mob:humanoide" } },   -- humanoide : +15 PA (dos)
    { item = 278918, name = "Gemcutter's Grips", when = { "mob:elementaire" } },   -- elementaire : +33 PA (mains)
    { item = 278511, name = "Kaldorei Resistance Leggings", when = { "mob:demon" } },   -- demon : +45 PA (jambes)
    { item = 278524, name = "Moon Guard Warhelm", when = { "mob:demon" } },   -- demon : +63 PA (tête)
    { item = 278919, name = "Pulsewalker Boots", when = { "mob:elementaire" } },   -- elementaire : +39 PA (pieds)
    { item = 278421, name = "Spaulders of Lost Paths", when = { "mob:elementaire" } },   -- elementaire : +36 PA (épaules)
    { item = 278251, name = "Blightbark Hauberk", when = { "mob:elementaire" } },   -- elementaire : +16 dégâts des sorts (torse)
    { item = 278419, name = "Old Gloomlurker Eye", when = { "mob:elementaire" } },   -- elementaire : +35 dégâts des sorts (bijou)
    { item = 19289 , name = "Darkmoon Card: Maelstrom", when = { "mob:aquatique" } },   -- aquatique : effet spécial (proc) (bijou)
    { item = 278304, name = "Prism of Duality", when = { "mob:elfe" } },   -- elfe : effet spécial (proc) (bijou)

    -- ----- ilvl 63 --------------------------------------------------------
    { item = 18520 , name = "Barbarous Blade", when = { "mob:humanoide" } },   -- humanoide : +33 PA (deux mains)
    { item = 23082 , name = "Handguards of Undead Slaying", when = { "mob:mortvivant" } },   -- mortvivant : +30 PA (mains)
    { item = 23081 , name = "Handwraps of Undead Slaying", when = { "mob:mortvivant" } },   -- mortvivant : +30 PA (mains)
    -- { item = 12709 , name = "Pip's Skinner", when = { "mob:bete" } },   -- bete : +30 PA (main droite)
    { item = 23084 , name = "Gloves of Undead Cleansing", when = { "mob:mortvivant" } },   -- mortvivant : +18 dégâts des sorts (mains)
    { item = 13965 , name = "Blackhand's Breadth", when = { "mob:ogre" } },   -- ogre : effet à utiliser (bijou)
    { item = 13965 , name = "Blackhand's Breadth", when = { "mob:orc" } },   -- orc : effet à utiliser (bijou)
    { item = 280032, name = "Bolt's Charged Eyeball", when = { "mob:dinosaure" } },   -- dinosaure : effet spécial (proc) (bijou)
    { item = 18538 , name = "Treant's Bane", when = { "mob:plante" } },   -- plante : effet spécial (proc) (deux mains)

    -- ----- ilvl 62 --------------------------------------------------------
    { item = 13246 , name = "Argent Avenger", when = { "mob:mortvivant" } },   -- mortvivant : +12 PA + autre effet (une main)
    { item = 279910, name = "Beastslayer's Trident", when = { "mob:bete" } },   -- bete : +33 PA (deux mains)
    { item = 18737 , name = "Bone Slicing Hatchet", when = { "mob:mortvivant" } },   -- mortvivant : +9 PA (une main)
    { item = 18394 , name = "Demon Howl Wristguards", when = { "mob:demon" } },   -- demon : +12 PA (poignets)
    { item = 282085, name = "Dragonblood Greatsword", when = { "mob:draconien" } },   -- draconien : +42 PA (deux mains)
    { item = 286613, name = "King Mosh's Tooth", when = { "mob:bete" } },   -- bete : +15 PA (une main)
    { item = 18502 , name = "Monstrous Glaive", when = { "mob:humanoide" } },   -- humanoide : +36 PA (deux mains)
    { item = 18473 , name = "Royal Seal of Eldre'Thalas", when = { "mob:demon" } },   -- demon : +45 PA (bijou)
    { item = 18694 , name = "Shadowy Mail Greaves", when = { "mob:humanoide" } },   -- humanoide : +18 PA (pieds)
    { item = 18758 , name = "Specter's Blade", when = { "mob:mortvivant" } },   -- mortvivant : +21 PA (une main)
    { item = 13249 , name = "Argent Crusader", when = { "mob:mortvivant" } },   -- mortvivant : +11 dégâts des sorts (deux mains)
    { item = 13954 , name = "Verdant Footpads", when = { "mob:mortvivant" } },   -- mortvivant : +21 dégâts des sorts (pieds)
    { item = 18470 , name = "Royal Seal of Eldre'Thalas (Druid)", when = { "forest" } },   -- forêt : esprit (druide)
    { item = 18472 , name = "Royal Seal of Eldre'Thalas (Paladin)", when = { "haunted" } },   -- hanté : mana (paladin)
    { item = 18469 , name = "Royal Seal of Eldre'Thalas (Priest)", when = { "underground" } },   -- souterrain : esprit (prêtre)
    { item = 18388 , name = "Stoneshatter", when = { "mob:golem" } },   -- golem : effet spécial (proc) (distance)
    { item = 18388 , name = "Stoneshatter", when = { "mob:terre" } },   -- terre : effet spécial (proc) (distance)
    { item = 18388 , name = "Stoneshatter", when = { "mob:titan" } },   -- titan : effet spécial (proc) (distance)

    -- ----- ilvl 61 --------------------------------------------------------
    { item = 18484 , name = "Cho'Rush's Blade", when = { "mob:humanoide" } },   -- humanoide : +30 PA (une main)
    { item = 280071, name = "Flamebreak Talisman", when = { "mob:elementaire" } },  -- ap elem
    { item = 13957 , name = "Gargoyle Slashers", when = { "mob:mortvivant" } },   -- mortvivant : +18 PA (mains)
    { item = 22314 , name = "Huntsman's Harpoon", when = { "mob:bete" } },   -- bete : +36 PA (deux mains)
    { item = 13209 , name = "Seal of the Dawn", when = { "mob:mortvivant" } },   -- mortvivant : +78 PA (bijou)
    { item = 19812 , name = "Rune of the Dawn", when = { "mob:mortvivant" } },   -- mortvivant : +46 dégâts des sorts (bijou)
    { item = 13382 , name = "Cannonball Runner", when = { "mob:mortvivant" } },   -- mortvivant : effet à utiliser (bijou)
    { item = 22321 , name = "Heart of Wyrmthalak", when = { "mob:orc" } },   -- orc : effet spécial (proc) (bijou)

    -- ----- ilvl 60 --------------------------------------------------------
    { item = 15783 , name = "Beasthunter Dagger", when = { "mob:bete" } },   -- bete : +15 PA (une main)
    { item = 15782 , name = "Beaststalker Blade", when = { "mob:bete" } },   -- bete : +15 PA (une main)
    { item = 12061 , name = "Blade of Reckoning", when = { "mob:draconien" } },   -- draconien : +12 PA (une main)
    { item = 10697 , name = "Enchanted Azsharite Felbane Dagger", when = { "mob:demon" } },   -- demon : +15 PA (une main)
    { item = 10698 , name = "Enchanted Azsharite Felbane Staff", when = { "mob:demon" } },   -- demon : +39 PA (deux mains)
    { item = 10696 , name = "Enchanted Azsharite Felbane Sword", when = { "mob:demon" } },   -- demon : +15 PA (main droite)
    { item = 287043, name = "Predaceous Band", when = { "mob:bete" } },   -- bete : +18 PA (anneau)
    { item = 12930 , name = "Briarwood Reed", when = { "swamp" } },   -- marais : sp x2
    { item = 287037, name = "Shaper's Robe", when = { "mob:bete" } },   -- bete : +26 dégâts des sorts (torse)
    { item = 18346 , name = "Threadbare Trousers", when = { "mob:mortvivant" } },   -- mortvivant : +23 dégâts des sorts (jambes)
    { item = 10455 , name = "Chained Essence of Eranikus", when = { "mob:troll" } },   -- troll : effet à utiliser (bijou)
    { item = 287043, name = "Predaceous Band", when = { "!mounted", "!instance", "forest" } },   -- forêt : vitesse à pied (anneau)

    -- ----- ilvl 59 --------------------------------------------------------
    { item = 275742, name = "Demonbane Blade", when = { "mob:demon" } },   -- demon : +45 PA (deux mains)
    { item = 287077, name = "Demonbane Knife", when = { "mob:demon" } },   -- demon : +16 PA (jeté)
    { item = 18310 , name = "Fiendish Machete", when = { "mob:elementaire" } },   -- elementaire : +18 PA (une main)
    { item = 287035, name = "Demon Worshipper's Necklace", when = { "mob:demon" } },   -- demon : +11 dégâts des sorts (cou)
    { item = 11819 , name = "Second Wind", when = { "mountain" } },   -- montagneux : mana x2

    -- ----- ilvl 58 --------------------------------------------------------
    { item = 275296, name = "Deadwood Boomstick", when = { "mob:bete" } },   -- bete : +6 PA (distance)
    { item = 18323 , name = "Satyr's Bow", when = { "mob:elementaire" } },   -- elementaire : +6 PA (distance)
    { item = 12082 , name = "Wyrmhide Spaulders", when = { "mob:draconien" } },   -- draconien : +18 PA (épaules)
    { item = 11815 , name = "Hand of Justice", when = { "mob:nain" } },   -- nain : effet spécial (proc) (bijou)
    { item = 269741, name = "Scented Runewood Brooch", when = { "mob:furbolg" } },   -- furbolg : effet spécial (proc) (bijou)
    { item = 18324 , name = "Waveslicer", when = { "mob:aquatique" } },   -- aquatique : effet spécial (proc) (deux mains)

    -- ----- ilvl 57 --------------------------------------------------------
    { item = 276338, name = "Claw of Shalla'kal", when = { "mob:bete" } },   -- bete : +24 PA (une main)
    { item = 13044 , name = "Demonslayer", when = { "mob:demon" } },   -- demon : +48 PA (deux mains)
    { item = 279893, name = "Nama's Cherished Necklace", when = { "mob:humanoide" } },   -- humanoide : +19 PA (cou)
    { item = 10659 , name = "Shard of the Splithooves", when = { "mob:demon" } },   -- demon : +21 PA (bijou)
    { item = 279892, name = "Wisdom of Ursol", when = { "forest" } },   -- forêt : mana/5s (cape)
    { item = 274265, name = "Brush Cutter", when = { "mob:plante" } },   -- plante : effet spécial (proc) (une main)
    { item = 274271, name = "Deadhead Blade", when = { "mob:plante" } },   -- plante : effet spécial (proc) (une main)
    { item = 279891, name = "Guidance of Ursoc", when = { "!mounted", "!instance", "forest" } },   -- forêt : vitesse à pied (cape)
    { item = 281598, name = "Rusthowl's Worn Collar", when = { "!mounted", "!instance", "zoneHyjal" } },   -- Hyjal : vitesse à pied (collier)
    { item = 274270, name = "Weed Whacker", when = { "mob:plante" } },   -- plante : effet spécial (proc) (deux mains)

    -- ----- ilvl 55 --------------------------------------------------------
    { item = 11907 , name = "Beastslayer", when = { "mob:bete" } },   -- bete : +36 PA (deux mains)
    { item = 12000 , name = "Limb Cleaver", when = { "mob:humanoide" } },   -- humanoide : +9 PA (deux mains)
    { item = 249470, name = "Molten Heart of the Mountain", when = { "volcanic" } },   -- volcanique : ap x2 (aucune zone confirmée)
    { item = 279833, name = "Courier's Clasp", when = { "mob:humanoide" } },   -- humanoide : +10 dégâts des sorts (cou)
    { item = 249469, name = "Frozen Heart of the Mountain", when = { "snowy" } },   -- enneigé : sp givre/ombre x2
    { item = 19024 , name = "Arena Grand Master", when = { "zoneArena" } },   -- arène : dégâts subis réduits
    { item = 274760, name = "Everlook Delivery Bot", when = { "snowy" } },   -- enneigé : déclenchement 2x plus rapide
    { item = 260205, name = "Highborne Research Tablet", when = { "mob:naga" } },   -- naga : effet spécial (proc) (bijou)
    { item = 260205, name = "Highborne Research Tablet", when = { "mob:satyre" } },   -- satyre : effet spécial (proc) (bijou)

    -- ----- ilvl 54 --------------------------------------------------------
    { item = 10805 , name = "Eater of the Dead", when = { "mob:mortvivant" } },   -- mortvivant : +15 PA + autre effet (main droite)
    { item = 276738, name = "Katerina's Shanker", when = { "mob:humanoide" } },   -- humanoide : +21 PA (une main)
    { item = 10796 , name = "Drakestone", when = { "mob:draconien" } },   -- draconien : +11 dégâts des sorts (tenu main gauche)

    -- ----- ilvl 53 --------------------------------------------------------
    { item = 11628 , name = "Houndmaster's Bow", when = { "mob:bete" } },   -- bete : +12 PA (distance)
    { item = 11629 , name = "Houndmaster's Rifle", when = { "mob:bete" } },   -- bete : +12 PA (distance)
    { item = 272061, name = "Darkspear Voodoo Seal", when = { "forest" } },   -- forêt : mana/5s
    { item = 271903, name = "Enriched Seal", when = { "forest" } },   -- forêt : mana/5s
    { item = 11750 , name = "Kindling Stave", when = { "mob:plante" } },   -- plante : effet spécial (proc) (deux mains)
    { item = 286556, name = "Winds of Tanaris", when = { "desert" } },   -- désert : ralentissement renforcé
    { item = 272060, name = "Relentless Raider's Seal", when = { "forest" } },   -- forêt : résistances
    { item = 271906, name = "Volunteer's Lucky Seal", when = { "forest" } },   -- forêt : résistances

    -- ----- ilvl 52 --------------------------------------------------------
    { item = 10787 , name = "Atal'ai Gloves", when = { "mob:humanoide" } },   -- humanoide : +14 dégâts des sorts (mains)
    { item = 20512 , name = "Sanctified Orb", when = { "hauntedOrWasteland" } },   -- hanté/désolé : mana x2 (paladin)
    { item = 19991 , name = "Devilsaur Eye", when = { "mob:bete" } },   -- bete : effet à utiliser (bijou)
    { item = 11302 , name = "Uther's Strength", when = { "hauntedOrWasteland" } },   -- hanté/désolé : bouclier sacré x2 (mêlée)

    -- ----- ilvl 51 --------------------------------------------------------
    { item = 270275, name = "Cleansed Vilebranch Medallion", when = { "forest" } },   -- forêt : ap x3
    { item = 284199, name = "Death Howl's Guise", when = { "mob:bete" } },   -- bete : +37 PA (tête)
    { item = 19120 , name = "Rune of the Guard Captain", when = { "forest" } },   -- forêt : ap x3
    { item = 270276, name = "Cleansed Vilebranch Icon", when = { "forest" } },   -- forêt : sp x3
    { item = 270225, name = "Jewel of the Guard Captain", when = { "forest" } },   -- forêt : sp x3

    -- ----- ilvl 50 --------------------------------------------------------
    { item = 286641, name = "Cannibal's Cleaver", when = { "mob:humanoide" } },   -- humanoide : +25 PA (deux mains)
    { item = 270226, name = "Golden Banana", when = { "forest" } },   -- forêt : effet et durée x2 (à utiliser)

    -- ----- ilvl 48 --------------------------------------------------------
    { item = 286552, name = "Sandcaster's Mantle", when = { "mob:elementaire" } },   -- elementaire : +14 dégâts des sorts (épaules)
    { item = 9467  , name = "Gahz'rilla Fang", when = { "mob:aquatique" } },   -- aquatique : effet spécial (proc) (une main)

    -- ----- ilvl 47 --------------------------------------------------------
    { item = 275008, name = "Mugg's Crosser", when = { "mob:bete" } },   -- bete : +18 PA (une main)
    { item = 275007, name = "Mugg's Jabber", when = { "mob:humanoide" } },   -- humanoide : +18 PA (une main)

    -- ----- ilvl 46 --------------------------------------------------------
    { item = 282778, name = "Mark of the Red Flight", when = { "mob:draconien" } },   -- draconien : +12 PA (bijou)

    -- ----- ilvl 45 --------------------------------------------------------
    { item = 286568, name = "Blisterpaw Bones", when = { "mob:bete" } },   -- bete : +20 PA (cou)
    { item = 286568, name = "Blisterpaw Bones", when = { "mob:humanoide" } },   -- humanoide : +20 PA (cou)
    { item = 275040, name = "Head-Harvest Crossbow", when = { "mob:humanoide" } },   -- humanoide : +6 PA (distance)
    { item = 21565 , name = "Rune of Perfection", when = { "forest" } },   -- forêt : pénétration des sorts
    { item = 21567 , name = "Rune of Duty", when = { "forest" } },   -- forêt : résistances

    -- ----- ilvl 44 --------------------------------------------------------
    { item = 744   , name = "Thunderbrew's Boot Flask", when = { "mob:plante" } },   -- plante : effet à utiliser (bijou)

    -- ----- ilvl 43 --------------------------------------------------------
    { item = 279863, name = "Black Horn Necklace", when = { "city" } },   -- cité : soins/dégâts magiques x2 (collier)

    -- ----- ilvl 42 --------------------------------------------------------
    { item = 274385, name = "Abomination Chain", when = { "mob:humanoide" } },   -- humanoide : +6 PA (cou)
    { item = 287072, name = "Bladewhisper's Namesake", when = { "mob:humanoide" } },   -- humanoide : +8 PA (jeté)
    { item = 284708, name = "Demonstrike Emblem", when = { "mob:demon" } },   -- demon : +12 PA (cou)
    { item = 279880, name = "Ancient Voodoo Pouch", when = { "mob:mortvivant" } },   -- mortvivant : +12 dégâts des sorts (tenu main gauche)
    { item = 867   , name = "Gloves of Holy Might", when = { "mob:mortvivant" } },   -- mortvivant : effet spécial (proc) (mains)
    { item = 274963, name = "Rot-Covered Harpoon", when = { "mob:aquatique" } },   -- aquatique : effet spécial (proc) (deux mains)
    { item = 274609, name = "Serpentbane Crown", when = { "mob:bete" } },   -- bete : effet à utiliser (tête)
    { item = 274609, name = "Serpentbane Crown", when = { "mob:serpent" } },   -- serpent : effet à utiliser (tête)

    -- ----- ilvl 41 --------------------------------------------------------
    { item = 287071, name = "Goblin Switchblade", when = { "mob:bete" } },   -- bete : +10 PA (jeté)

    -- ----- ilvl 40 --------------------------------------------------------
    { item = 13017 , name = "Hellslayer Battle Axe", when = { "mob:mortvivant" } },   -- mortvivant : +33 PA (deux mains)
    { item = 285100, name = "Serrated Raptor Teeth", when = { "mob:bete" } },   -- bete : +6 PA (jeté)
    { item = 279888, name = "Tidesoaked Leggings", when = { "mob:mortvivant" } },   -- mortvivant : +14 PA (jambes)
    { item = 285095, name = "Twitching Eye", when = { "mob:humanoide" } },   -- humanoide : +18 PA (cou)
    { item = 286658, name = "Umbral Scaled Belt", when = { "mob:elementaire" } },   -- elementaire : +17 PA (taille)
    { item = 287006, name = "Resurged Axe", when = { "mob:humanoide" } },   -- humanoide : +7 dégâts des sorts (une main)
    { item = 18706 , name = "Arena Master", when = { "zoneArena" } },   -- arène : dégâts subis réduits
    { item = 277844, name = "Mirage Mirror", when = { "desert" } },   -- désert : vitesse + invisibilité hors combat
    { item = 277910, name = "Mysticbloom Seed", when = { "forest" } },   -- forêt : + endurance (à utiliser)
    { item = 277950, name = "Wastewanderer Rations", when = { "wasteland" } },   -- désolé : buffs de nourriture prolongés

    -- ----- ilvl 39 --------------------------------------------------------
    { item = 10570 , name = "Manslayer", when = { "mob:humanoide" } },   -- humanoide : +27 PA (deux mains)
    { item = 287000, name = "Skin-Flayed Footguards", when = { "mob:mortvivant" } },   -- mortvivant : +13 PA (pieds)
    { item = 285089, name = "Swamp Roamer's Band", when = { "!mounted", "!instance", "zoneSwampRoamer" } },   -- Âprefange/Chagrins : vitesse à pied (anneau)

    -- ----- ilvl 38 --------------------------------------------------------
    { item = 1465  , name = "Tigerbane", when = { "mob:bete" } },   -- bete : +9 PA (une main)
    { item = 272059, name = "Darkspear Voodoo Seal", when = { "forest" } },   -- forêt : mana/5s
    { item = 271905, name = "Enriched Seal", when = { "forest" } },   -- forêt : mana/5s
    { item = 272062, name = "Relentless Raider's Seal", when = { "forest" } },   -- forêt : résistances
    { item = 271904, name = "Volunteer's Lucky Seal", when = { "forest" } },   -- forêt : résistances

    -- ----- ilvl 37 --------------------------------------------------------
    { item = 10573 , name = "Boneslasher", when = { "mob:mortvivant" } },   -- mortvivant : +15 PA (deux mains)

    -- ----- ilvl 36 --------------------------------------------------------
    { item = 7756  , name = "Dog Training Gloves", when = { "mob:bete" } },   -- bete : +21 PA (mains)
    { item = 274292, name = "Houndmaster Boomerang", when = { "mob:bete" } },   -- bete : +9 PA (jeté)
    { item = 279836, name = "Thorn Protecting Girdle", when = { "mob:elementaire" } },   -- elementaire : +9 PA (taille)
    { item = 279835, name = "Vine Pruner's Cloak", when = { "mob:elementaire" } },   -- elementaire : +5 dégâts des sorts (dos)

    -- ----- ilvl 35 --------------------------------------------------------
    { item = 7731  , name = "Ghostshard Talisman", when = { "mob:mortvivant" } },   -- mortvivant : +12 PA (cou)
    { item = 6693  , name = "Agamaggan's Clutch", when = { "!mounted", "zoneAgamaggan" } },   -- Tarides/Mille pointes/Tranchebauge : vitesse à pied (anneau)

    -- ----- ilvl 34 --------------------------------------------------------
    { item = 7683  , name = "Bloody Brass Knuckles", when = { "mob:humanoide" } },   -- humanoide : +15 PA (une main)
    { item = 6695  , name = "Stygian Bone Amulet", when = { "mob:mortvivant" } },   -- mortvivant : +12 dégâts des sorts (cou)

    -- ----- ilvl 33 --------------------------------------------------------
    { item = 284573, name = "Ursol'lok's Paws", when = { "mob:bete" } },   -- bete : +18 PA (mains)

    -- ----- ilvl 32 --------------------------------------------------------
    { item = 13019 , name = "Harpyclaw Short Bow", when = { "mob:humanoide" } },   -- humanoide : +12 PA (distance)
    { item = 16658 , name = "Wildhunter Cloak", when = { "mob:bete" } },   -- bete : +9 PA (dos)

    -- ----- ilvl 31 --------------------------------------------------------
    { item = 273033, name = "Gravespike Repeater", when = { "mob:humanoide" } },   -- humanoide : +9 PA (distance)

    -- ----- ilvl 30 --------------------------------------------------------
    { item = 273809, name = "Hamhock's Cleaver", when = { "mob:humanoide" } },   -- humanoide : +9 PA (main droite)

    -- ----- ilvl 29 --------------------------------------------------------
    { item = 3566  , name = "Raptorbane Armor", when = { "mob:bete" } },   -- bete : +15 PA (torse)

    -- ----- ilvl 28 --------------------------------------------------------
    { item = 285328, name = "Taurenbane's Family Cleaver", when = { "mob:humanoide" } },   -- humanoide : +32 PA (deux mains)

    -- ----- ilvl 27 --------------------------------------------------------
    { item = 6314  , name = "Wolfmaster Cape", when = { "mob:bete" } },   -- bete : +9 PA (dos)

    -- ----- ilvl 26 --------------------------------------------------------
    { item = 286534, name = "Silithid Piercer", when = { "mob:bete" } },   -- bete : +5 PA (une main)
    { item = 6321  , name = "Silverlaine's Family Seal", when = { "!mounted", "zoneSilverlaine" } },   -- Tirisfal/Pins-Argentés/Ombrecroc : vitesse à pied (anneau)

    -- ----- ilvl 25 --------------------------------------------------------
    { item = 284702, name = "Slimy Sword", when = { "mob:humanoide" } },   -- humanoide : +5 PA (une main)
    { item = 21566 , name = "Rune of Perfection", when = { "forest" } },   -- forêt : pénétration des sorts
    { item = 21568 , name = "Rune of Duty", when = { "forest" } },   -- forêt : résistances

    -- ----- ilvl 23 --------------------------------------------------------
    { item = 287064, name = "Beastculler's Knife", when = { "mob:bete" } },   -- bete : +4 PA (jeté)
    { item = 279864, name = "Monstrous Cleaver", when = { "mob:mortvivant" } },   -- mortvivant : +6 PA (deux mains)

    -- ----- ilvl 22 --------------------------------------------------------
    { item = 273456, name = "Cell Keeper's Claws", when = { "mob:humanoide" } },   -- humanoide : +6 PA (main droite)
    { item = 5444  , name = "Miner's Cape", when = { "mob:elementaire" } },   -- elementaire : +6 PA (dos)

    -- ----- ilvl 21 --------------------------------------------------------
    { item = 2169  , name = "Buzzer Blade", when = { "mob:elementaire" } },   -- elementaire : +9 dégâts des sorts (main droite)

    -- ----- ilvl 18 --------------------------------------------------------
    { item = 272998, name = "Bone Knuckles", when = { "mob:bete" } },   -- bete : +6 PA (main droite)

    -- ----- ilvl 17 --------------------------------------------------------
    { item = 279899, name = "Catacomb Cloak", when = { "mob:humanoide" } },   -- humanoide : +4 PA (dos)
    { item = 4771  , name = "Harvest Cloak", when = { "mob:bete" } },   -- bete : +4 dégâts des sorts (dos)

    -- ----- ilvl 11 --------------------------------------------------------
    { item = 8180  , name = "Hunting Bow", when = { "mob:bete" } },   -- bete : +3 PA (distance)
    { item = 287060, name = "Rezlak's Spare Knife", when = { "mob:bete" } },   -- bete : +3 PA (jeté)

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
        I(2981),  -- Hyjal Summit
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
        I(2981),  -- Hyjal Summit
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

    -- Type
    mob_mortvivant = {
        I(289),  -- Scholomance
        I(329),  -- Stratholme
        "The Undergrove",       -- Gharalis the Abyssal / Kathris the Haunted (Hyjal Summit)
    },
    mob_bete = {
        I(3001),                                                  -- The Shaper's Terrace
        "Silken Hollow",                                          -- Khalith (The Barrow Deeps)
        { sub = "Shimmering Cavern", before = "Chillhowl" },      -- Chillhowl (The Barrow Deeps), tant qu'il est vivant
    },
    mob_geant = {
        { sub = "Shimmering Cavern", after = "Chillhowl" },       -- Amethrax (The Barrow Deeps), une fois Chillhowl tue
    },
    mob_humanoide = {
        I(209),  -- Zul'Farrak
        "Southern Peaks",       -- Anara Chillwind/Elder Minderel/Tracker Stillwind (Hyjal Summit)
        "Lair of the Seer",     -- Elder Tangleclaw (The Barrow Deeps)
        "Seat of the Raven",    -- Sonya Darkhallow (The Barrow Deeps)
        "Enfeeblement Chamber", -- Del'lynar Songwood (The Barrow Deeps)
        { zone = "Hyjal Summit", before = "Bandalar, Summit Guardian", only = "mt" },   -- Bandalar, Summit Guardian (Hyjal Summit)
        { sub = "The Rootspire", only = "mt" },                                         -- Bandalar, Summit Guardian (Hyjal Summit)
        { sub = "Verdant Labyrinth", after = "Ancient of Decay", only = "mt" },         -- Time-Lost Battalion/Sylvestris (Hyjal Summit)
        { sub = "Emerald Antechamber", before = "Council of Thorns", only = "mt" },     -- Council of Thorns (Hyjal Summit)
        { sub = "Emerald Antechamber", after = "Nythus the Dreambound", only = "mt" },  -- The Wild King (Hyjal Summit)
    },
    mob_elementaire = {
        "Fungi Forest",         -- Well of Sorrow (The Barrow Deeps)
        { zone = "Hyjal Summit", after = "Bandalar, Summit Guardian", before = "Old Gloomlurker" },      -- Old Gloomlurker (Hyjal Summit)
        { sub = "Verdant Labyrinth", before = "Ancient of Decay" },  -- Ancient of Decay (Hyjal Summit)
    },
    mob_draconien = {
        I(249),  -- Repaire d'Onyxia
        { sub = "Emerald Antechamber", after = "Council of Thorns", before = "Nythus the Dreambound" },       -- Nythus the Dreambound (Hyjal Summit)
    },
    mob_demon = {
        "Prison of Desire",     -- Torment of the Sayaad (The Barrow Deeps)
    },

    -- Sous-type
    mob_plante = {
        { sub = "Verdant Labyrinth", before = "Ancient of Decay" },  -- Ancient of Decay (Hyjal Summit)
    },
    mob_aquatic = {
        "Fungi Forest",         -- Well of Sorrow (The Barrow Deeps)
    },
    mob_troll = {
        I(209),  -- Zul'Farrak
    },
    mob_aile = {
        I(249),  -- Repaire d'Onyxia
    },
    -- mob_terre mob_golem mob_titan mob_orc mob_ogre mob_nain mob_elfe mob_naga mob_satyre
    -- mob_gnome mob_murloc mob_furbolg mob_loup mob_worgen mob_porc mob_serpent mob_silithide mob_dinosaure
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
