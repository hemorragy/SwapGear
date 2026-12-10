-- ============================================================================
--  SwapGear - Writs
--  À l'hôtel des ventes : cherche toutes les Craftsman's Writs et l'objet que
--  chacune demande, et liste celles dont (prix du Writ + prix de l'objet) est
--  sous ton seuil (un seuil par niveau : Journeyman / Expert / Artisan).
--  Achat : un bouton par ligne. Le jeu exige un clic par achat, et l'enchère
--  doit être trouvée juste avant : 1er clic = recherche, 2e clic = achat.
--  Seuils : /sg options. Commande : /writs
-- ============================================================================
local ADDON, NS = ...

local function Print(...) NS.Print("Writs", ...) end

-- Le moteur moderne range ces fonctions dans C_Item : on prend la version
-- moderne si elle existe, l'ancienne sinon.
local GetItemInfo  = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemCount = (C_Item and C_Item.GetItemCount) or _G.GetItemCount

local MAX_ROWS = 170      -- Writs + en-têtes de continent

-- Groupes affichés, dans cet ordre (un voyage par continent)
local CONTINENTS = {
    { key = "EK",  label = "Royaumes de l'Est" },
    { key = "KAL", label = "Kalimdor" },
    { key = "UNK", label = "Zone de remise inconnue" },
}
local CONT_ORDER = { EK = 1, KAL = 2, UNK = 3 }
local TIER_LETTER = { journeyman = "J", expert = "E", artisan = "A" }
local TIER_COLOR = { journeyman = "|cff1eff00", expert = "|cff0070dd", artisan = "|cffa335ee" }

-- ----------------------------------------------------------------------------
--  Réglages (seuils en pièces d'or ; nil ou 0 = niveau ignoré)
-- ----------------------------------------------------------------------------
local function S()
    local db = NS.Settings()
    db.writs = db.writs or {}
    local w = db.writs
    -- anciens réglages par défaut (3 po / 6 po / fenêtre auto) jamais modifiés :
    -- on passe aux nouveaux
    if w.defaultsV == nil then
        if w.expert == 3 then w.expert = nil end
        if w.artisan == 6 then w.artisan = nil end
        if w.autoShow == true then w.autoShow = nil end
        w.defaultsV = 2
    end
    -- patch 1.60.1 : Writs à usage unique, mieux payées -> nouveaux seuils
    -- (seulement si les anciens seuils par défaut n'avaient pas été changés)
    if w.defaultsV == 2 then
        if w.journeyman == nil or w.journeyman == 0 then w.journeyman = nil end
        if w.expert == 1.2 then w.expert = nil end
        if w.artisan == 2.2 then w.artisan = nil end
        w.defaultsV = 3
    end
    if w.journeyman == nil then w.journeyman = 1 end
    if w.expert == nil then w.expert = 2.5 end
    if w.artisan == nil then w.artisan = 6 end
    if w.skipDone == nil then w.skipDone = true end   -- ignorer les Writs déjà rendues par ce perso
    w.questIDs = w.questIDs or {}     -- quête de chaque Writ (identifiant d'objet -> identifiant de quête)
    if w.autoShow == nil then w.autoShow = false end
    if w.atrMaxAge == nil then w.atrMaxAge = 1 end   -- prix Auctionator acceptés jusqu'à N jours
    if w.useAuctionator == nil then w.useAuctionator = true end   -- afficher les objets dans Auctionator
    w.itemIDs = w.itemIDs or {}       -- objet demandé par Writ, appris pendant les scans
    w.far = w.far or {}               -- Writs marquées « loin d'un point de vol » (clic droit)
    return w
end
NS.WritSettings = S

local function Threshold(tier)
    local g = S()[tier]
    if not g or g <= 0 then return nil end
    return math.floor(g * 10000 + 0.5)      -- en cuivre
end

local function Money(copper)
    if not copper then return "?" end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    if g > 0 then return ("%dpo %02dpa"):format(g, s) end
    if s > 0 then return ("%dpa %02dpc"):format(s, copper % 100) end
    return ("%dpc"):format(copper % 100)
end

-- ----------------------------------------------------------------------------
--  Noms (localisés si le client les connaît, sinon anglais)
-- ----------------------------------------------------------------------------
local writById = {}
for _, d in ipairs(NS.WritData) do writById[d.writ] = d end

-- Writ marquée « loin d'un point de vol » : ton marquage (clic droit) d'abord,
-- sinon "far = true" dans Writs_Data.lua
local function IsFar(d)
    local mine = S().far[d.writ]
    if mine ~= nil then return mine end
    return d.far == true
end

local function ItemName(id)
    if C_Item and C_Item.GetItemNameByID then
        local n = C_Item.GetItemNameByID(id)
        if n then return n end
    end
    return GetItemInfo and (GetItemInfo(id)) or nil
end

local function RequestNames()
    for _, d in ipairs(NS.WritData) do
        if C_Item and C_Item.RequestLoadItemDataByID then
            pcall(C_Item.RequestLoadItemDataByID, d.writ)
        elseif GetItemInfo then
            GetItemInfo(d.writ)
        end
    end
end

local function WritName(d)
    return ItemName(d.writ) or ("Craftsman's Writ: " .. d.item)
end

-- l'objet demandé = ce qui suit ":" dans le nom du Writ (localisé)
local function RequiredItemName(d)
    local n = ItemName(d.writ)
    return n and n:match("^[^:]+:%s*(.+)$") or d.item
end

-- texte de recherche commun à tous les Writs ("Craftsman's Writ")
local function WritPrefix()
    for _, d in ipairs(NS.WritData) do
        local n = ItemName(d.writ)
        if n and n:find(":") then return n:match("^([^:]+):") end
    end
    return "Craftsman's Writ"
end

-- ----------------------------------------------------------------------------
--  Writs déjà rendues (patch 1.60.1 : chaque Writ ne se fait qu'une fois)
--  Chaque Writ est une quête « Craftsman's Writ: X » ; le jeu sait si ce
--  personnage l'a terminée (C_QuestLog.IsQuestFlaggedCompleted). On retrouve
--  l'identifiant de quête de chaque Writ en demandant au jeu le titre des
--  quêtes de la plage utilisée par les Writs (94212, 94359, ...).
-- ----------------------------------------------------------------------------
local QUEST_FROM, QUEST_TO = 94000, 94800
local questPending, questProbed, byTitle = {}, false, nil

local function Norm(t) return (t or ""):lower():gsub("[^%w]", "") end

local function CharDone()
    SwapGearCharDB = SwapGearCharDB or {}
    SwapGearCharDB.writsDone = SwapGearCharDB.writsDone or {}
    return SwapGearCharDB.writsDone
end

local function BuildTitleIndex()
    byTitle = {}
    for _, d in ipairs(NS.WritData) do
        byTitle[Norm(WritName(d))] = d
        byTitle[Norm("Craftsman's Writ: " .. d.item)] = d
    end
end

local function GetQuestTitle(qid)
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then return C_QuestLog.GetTitleForQuestID(qid) end
    return nil
end

-- renvoie la Writ correspondant à cette quête (et retient l'identifiant)
local function LearnQuest(qid)
    local title = GetQuestTitle(qid)
    if not title then return nil, false end
    if not byTitle then BuildTitleIndex() end
    local d = byTitle[Norm(title)]
    if d then S().questIDs[d.writ] = qid end
    return d, true
end

local function ProbeQuests()
    if questProbed then return end
    local q = S().questIDs
    local missing = 0
    for _, d in ipairs(NS.WritData) do if not q[d.writ] then missing = missing + 1 end end
    if missing == 0 then return end
    questProbed = true
    BuildTitleIndex()          -- les noms des Writs sont chargés depuis la connexion
    for qid = QUEST_FROM, QUEST_TO do
        local _, known = LearnQuest(qid)
        if not known and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
            questPending[qid] = true
            pcall(C_QuestLog.RequestLoadQuestByID, qid)
        end
    end
end

local function WritDone(d)
    if CharDone()[d.writ] then return true end
    local qid = S().questIDs[d.writ]
    if qid and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(qid) and true or false
    end
    return false
end

-- Writ à ignorer pour ce personnage ?
local function SkipWrit(d)
    return S().skipDone and WritDone(d)
end

local function CountDone()
    local n, known = 0, 0
    for _, d in ipairs(NS.WritData) do
        if WritDone(d) then n = n + 1 end
        if S().questIDs[d.writ] then known = known + 1 end
    end
    return n, known
end
NS.WritsDoneInfo = CountDone

-- ----------------------------------------------------------------------------
--  Accès à l'hôtel des ventes (API Classic : QueryAuctionItems)
-- ----------------------------------------------------------------------------
local function ApiKind()
    if C_AuctionHouse and C_AuctionHouse.SendBrowseQuery then return "modern" end
    if QueryAuctionItems and GetAuctionItemInfo and GetNumAuctionItems then return "classic" end
    return nil
end

local function D(...) if S().debug then print("|cff888888Writs dbg|r:", ...) end end

local ahOpen = false
local pending          -- requête en attente de résultats
local prepared         -- enchère repérée pour le prochain clic "Acheter"

local function ReadList()
    local batch, total = GetNumAuctionItems("list")
    local me = UnitName("player")
    local res = {}
    for i = 1, batch or 0 do
        local name, _, count, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, itemId =
            GetAuctionItemInfo("list", i)
        if name and buyout and buyout > 0 and owner ~= me then
            res[#res + 1] = { index = i, name = name, count = count or 1, buyout = buyout, itemId = itemId }
        end
    end
    return res, total or 0
end

-- Une page de résultats. cb(liste, total) ou cb(nil, raison)
local function QueryPage(text, page, exact, cb)
    prepared = nil                          -- une nouvelle requête remplace la liste
    local tries = 0
    local function try()
        if not ahOpen then cb(nil, "hôtel des ventes fermé") return end
        if not CanSendAuctionQuery() then
            tries = tries + 1
            if tries > 150 then cb(nil, "l'hôtel des ventes ne répond pas") return end
            C_Timer.After(0.1, try)
            return
        end
        local token = {}
        pending = { cb = cb, token = token }
        QueryAuctionItems(text, nil, nil, page, false, nil, false, exact, nil)
        C_Timer.After(8, function()
            if pending and pending.token == token then
                pending = nil
                cb(nil, "pas de réponse de l'hôtel des ventes")
            end
        end)
    end
    try()
end

-- Toutes les pages (jusqu'à maxPages). cb(liste complète) ou cb(nil, raison)
local function QueryAll(text, exact, maxPages, cb)
    local all, page = {}, 0
    local function step()
        QueryPage(text, page, exact, function(list, total)
            if not list then cb(nil, total) return end
            for _, a in ipairs(list) do all[#all + 1] = a end
            page = page + 1
            if page * 50 < total and page < maxPages then step() else cb(all, total) end
        end)
    end
    step()
end


-- ----------------------------------------------------------------------------
--  Accès à l'hôtel des ventes (API moderne : C_AuctionHouse)
--  Les requêtes répondent par des événements : on attend l'événement voulu.
-- ----------------------------------------------------------------------------
local waiters = {}     -- événement -> { cb, token }

-- Une erreur dans une étape asynchrone (callback d'événement ou de délai)
-- est invisible par défaut : on l'affiche et on arrête le scan proprement.
local OnScanError       -- défini avec le scan
local function Guard(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            Print("|cffff4444ERREUR|r", tostring(err))
            if OnScanError then OnScanError(err) end
        end
    end
end

local function WaitEvent(event, timeout, cb)
    cb = Guard(cb)
    local token = {}
    waiters[event] = { cb = cb, token = token }
    D("attente de", event)
    C_Timer.After(timeout, function()
        local w = waiters[event]
        if w and w.token == token then
            waiters[event] = nil
            D("délai dépassé pour", event)
            cb(false)
        end
    end)
end

-- attend le premier qui arrive parmi plusieurs événements : cb(true, événement, ...)
local function WaitAny(events, timeout, cb)
    cb = Guard(cb)
    local token = {}
    local entry
    local function clear()
        for _, e in ipairs(events) do if waiters[e] == entry then waiters[e] = nil end end
    end
    entry = { token = token, cb = function(_, event, ...) clear(); cb(true, event, ...) end, any = true }
    for _, e in ipairs(events) do waiters[e] = entry end
    D("attente de", table.concat(events, " / "))
    C_Timer.After(timeout, function()
        if waiters[events[1]] == entry then clear(); cb(false) end
    end)
end

local function OnModernEvent(event, ...)
    local w = waiters[event]
    if w then
        if w.any then w.cb(true, event, ...) return end
        waiters[event] = nil
        w.cb(true, ...)
    end
end

-- attend que l'hôtel des ventes accepte une nouvelle requête
local function WhenReady(fn)
    fn = Guard(fn)
    local n = 0
    local function t()
        if not ahOpen then fn(false) return end
        local ready = not C_AuctionHouse.IsThrottledMessageSystemReady
            or C_AuctionHouse.IsThrottledMessageSystemReady()
        if ready then fn(true) return end
        n = n + 1
        if n > 150 then D("l'HV refuse les requêtes depuis 15 s") fn(false) else C_Timer.After(0.1, t) end
    end
    t()
end

local function SortByPrice()
    local order = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
    return { { sortOrder = order, reverseSort = false } }
end

local function KeyName(key)
    if C_AuctionHouse.GetItemKeyInfo then
        local info = C_AuctionHouse.GetItemKeyInfo(key)
        if info and info.itemName then return info.itemName end
    end
    return ItemName(key.itemID)
end

local function MakeKey(itemID)
    if C_AuctionHouse.MakeItemKey then return C_AuctionHouse.MakeItemKey(itemID) end
    return { itemID = itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
end

-- Recherche "navigateur" : un résultat par objet, avec son prix minimum.
-- cb(liste de { itemKey, minPrice, totalQuantity, containsOwnerItem }) ou cb(nil, raison)
local function ModernBrowse(text, cb)
    prepared = nil
    WhenReady(function(ok)
        if not ok then cb(nil, "l'hôtel des ventes ne répond pas") return end
        local loops = 0
        local function collect()
            local res = C_AuctionHouse.GetBrowseResults() or {}
            loops = loops + 1
            if (C_AuctionHouse.HasFullBrowseResults and C_AuctionHouse.HasFullBrowseResults())
               or loops > 10 or not C_AuctionHouse.RequestMoreBrowseResults then
                D(("recherche \"%s\" : %d résultat(s)"):format(text, #res))
                cb(res)
                return
            end
            WaitEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", 6, function() collect() end)
            C_AuctionHouse.RequestMoreBrowseResults()
        end
        WaitEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", 8, function(got)
            if not got then cb(nil, "pas de réponse de l'hôtel des ventes") return end
            C_Timer.After(0.1, Guard(collect))
        end)
        D("recherche envoyée :", text)
        C_AuctionHouse.SendBrowseQuery({
            searchString = text, sorts = SortByPrice(), filters = {}, itemClassFilters = {},
        })
    end)
end

-- Les noms d'objets arrivent parfois après les résultats : on attend un peu
-- ceux qui manquent avant de comparer.
local function WithNames(results, cb)
    local missing = false
    for _, r in ipairs(results) do
        if not KeyName(r.itemKey) then
            missing = true
            if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, r.itemKey.itemID) end
        end
    end
    if missing then C_Timer.After(0.8, Guard(cb)) else cb() end
end

-- Marchandise (objet empilable) ou objet normal ? On ne le demande pas au jeu
-- (sur Forever, cette fonction n'accepte qu'un objet de tes sacs) : la
-- recherche répond par un événement différent selon le cas.


-- ----------------------------------------------------------------------------
--  Scan
-- ----------------------------------------------------------------------------
local scan = { running = false, results = {}, status = "" }
local UpdateUI      -- défini plus bas

local function SetStatus(text)
    scan.status = text
    scan.lastProgress = GetTime()
    if UpdateUI then UpdateUI() end
end

local function Owned(d)
    local id = S().itemIDs[d.writ]
    return id and GetItemCount and (GetItemCount(id) or 0) > 0 or false
end

local function Finish(err)
    scan.running = false
    scan.run = nil              -- les étapes encore en attente de ce scan s'arrêteront
    -- par continent, puis par zone (pour enchaîner les remises), puis par prix
    table.sort(scan.results, function(a, b)
        local ca, cb = CONT_ORDER[a.data.cont] or 3, CONT_ORDER[b.data.cont] or 3
        if ca ~= cb then return ca < cb end
        if (a.data.zone or "") ~= (b.data.zone or "") then return (a.data.zone or "") < (b.data.zone or "") end
        return a.total < b.total
    end)
    if err then
        SetStatus("|cffff4444Arrêt : " .. tostring(err) .. "|r")
    else
        local done = S().skipDone and CountDone() or 0
        SetStatus(("%d bonne(s) affaire(s) trouvée(s)%s.%s"):format(#scan.results,
            scan.quick and " (scan rapide, prix vérifiés en direct)" or "",
            done > 0 and (" |cff888888%d Writ(s) déjà faite(s) ignorée(s).|r"):format(done) or ""))
    end
end

local function WritOwned(d)
    return GetItemCount and (GetItemCount(d.writ) or 0) > 0 or false
end

local function AddResult(c)
    local th = Threshold(c.data.tier)
    c.owned = Owned(c.data)
    c.writOwned = WritOwned(c.data)
    local writCost = c.writOwned and 0 or (c.writPrice or 0)
    c.total = nil
    if c.owned then c.total = writCost
    elseif c.itemPrice then c.total = writCost + c.itemPrice end
    if c.total and c.total <= th then scan.results[#scan.results + 1] = c end
    if UpdateUI then UpdateUI() end
end

local function Candidates(minWrit)
    local cands = {}
    for _, d in ipairs(NS.WritData) do
        local th, wp = Threshold(d.tier), minWrit[d.writ]
        if SkipWrit(d) then
            th = nil
        end
        if th and WritOwned(d) then
            -- Writ déjà dans les sacs : elle ne coûte rien, même si l'HV n'en a plus
            cands[#cands + 1] = { data = d, writPrice = wp or 0, writOwned = true }
        elseif th and wp and wp <= th then
            cands[#cands + 1] = { data = d, writPrice = wp }
        end
    end
    return cands
end

-- Prix réel le plus bas d'un objet, par la recherche détaillée (celle du clic),
-- sans tes propres enchères. cb(prix) ou cb(nil) si rien en vente.
local function DetailedPrice(itemID, key, cb)
    WhenReady(function(ok)
        if not ok then cb(nil) return end
        WaitAny({ "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_UPDATED" }, 8, function(got, event)
            if not got then cb(nil) return end
            if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
                local n = C_AuctionHouse.GetNumCommoditySearchResults and C_AuctionHouse.GetNumCommoditySearchResults(itemID) or 0
                local best
                for i = 1, n do
                    local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
                    if r and r.unitPrice then
                        local own = r.numOwnerItems or ((r.containsOwnerItem and r.quantity) or 0)
                        if (r.quantity or 0) - own > 0 and (not best or r.unitPrice < best) then best = r.unitPrice end
                    end
                end
                cb(best)
            else
                local best
                local n = C_AuctionHouse.GetNumItemSearchResults(key) or 0
                for i = 1, n do
                    local r = C_AuctionHouse.GetItemSearchResultInfo(key, i)
                    if r and r.buyoutAmount and r.buyoutAmount > 0 and not r.containsOwnerItem
                       and (not best or r.buyoutAmount < best) then
                        best = r.buyoutAmount
                    end
                end
                cb(best)
            end
        end)
        C_AuctionHouse.SendSearchQuery(key, SortByPrice(), true)
    end)
end

-- Dernière étape des scans (API moderne) : chaque objet retenu est revérifié
-- par la recherche détaillée. La recherche rapide « navigateur » peut compter
-- tes propres enchères ou des données pas encore rafraîchies.
local function VerifyThenFinish(alive)
    local list = scan.results
    scan.results = {}
    local i = 0
    local function step()
        if not alive() then return end
        i = i + 1
        local c = list[i]
        if not c then Finish() return end
        if c.owned or c.verified then AddResult(c); step(); return end
        local itemID = S().itemIDs[c.data.writ]
        if not itemID then AddResult(c); step(); return end
        SetStatus(("Vérification des prix : %d / %d (%s)"):format(i, #list, RequiredItemName(c.data)))
        local before = c.itemPrice
        DetailedPrice(itemID, c.itemKey or MakeKey(itemID), function(price)
            if not alive() then return end
            D(("vérif %s : navigateur %s -> réel %s"):format(RequiredItemName(c.data), Money(before), price and Money(price) or "aucun en vente"))
            c.itemPrice = price
            if price then AddResult(c) else UpdateUI() end
            step()
        end)
    end
    step()
end

local function StartScanModern()
    local w = S()
    local run = scan.run
    local function alive() return scan.running and scan.run == run end
    SetStatus("Recherche des Writs…")
    ModernBrowse(WritPrefix(), function(res, err)
        if not alive() then return end
        if not res then Finish(err) return end
        local minWrit, keys = {}, {}
        for _, r in ipairs(res) do
            local id = r.itemKey and r.itemKey.itemID
            if id and writById[id] and r.minPrice and (not minWrit[id] or r.minPrice < minWrit[id]) then
                minWrit[id], keys[id] = r.minPrice, r.itemKey
            end
        end
        local cands = Candidates(minWrit)
        D(("%d Writ(s) en vente, %d sous le seuil"):format((function() local n = 0 for _ in pairs(minWrit) do n = n + 1 end return n end)(), #cands))
        if #cands == 0 then Finish() return end
        local i = 0
        local function nextItem()
            if not alive() then return end
            i = i + 1
            local c = cands[i]
            if not c then VerifyThenFinish(alive) return end
            c.writKey = keys[c.data.writ]
            local iname = RequiredItemName(c.data)
            SetStatus(("Objets : %d / %d (%s)"):format(i, #cands, iname))
            -- objet déjà connu (scan précédent) ou déjà en sac : une seule
            -- recherche, la détaillée, qui est exacte -> pas de vérification ensuite
            local knownID = w.itemIDs[c.data.writ]
            if Owned(c.data) then
                c.verified = true
                AddResult(c)
                nextItem()
                return
            elseif knownID then
                DetailedPrice(knownID, MakeKey(knownID), function(price)
                    if not alive() then return end
                    c.itemPrice, c.itemKey, c.verified = price, MakeKey(knownID), true
                    D(("%s : %s (recherche détaillée)"):format(iname, price and Money(price) or "aucun en vente"))
                    AddResult(c)
                    nextItem()
                end)
                return
            end
            ModernBrowse(iname, function(items)
                if not alive() then return end
                items = items or {}
                WithNames(items, function()
                    if not alive() then return end
                    for _, r in ipairs(items) do
                        local n = KeyName(r.itemKey)
                        if n and n:lower() == iname:lower() and r.minPrice
                           and (not c.itemPrice or r.minPrice < c.itemPrice) then
                            c.itemPrice, c.itemKey = r.minPrice, r.itemKey
                            w.itemIDs[c.data.writ] = r.itemKey.itemID
                        end
                    end
                    D(("%s : %s"):format(iname, c.itemPrice and Money(c.itemPrice) or "introuvable"))
                    AddResult(c)
                    nextItem()
                end)
            end)
        end
        nextItem()
    end)
end


-- ----------------------------------------------------------------------------
--  Scan rapide : prix d'Auctionator quand ils sont récents, recherche en
--  direct seulement pour les objets sans prix (ou dont on ne connaît pas
--  encore le numéro : il est appris pendant les scans complets).
-- ----------------------------------------------------------------------------
local CALLER = "SwapGear"

local function AuctionatorAPI()
    return Auctionator and Auctionator.API and Auctionator.API.v1
end
NS.HasAuctionator = function() return AuctionatorAPI() ~= nil end

-- prix (cuivre) si Auctionator en a un assez récent, sinon nil
local function AtrPrice(itemID)
    local api = AuctionatorAPI()
    if not api or not itemID or not api.GetAuctionPriceByItemID then return nil end
    local ok, price = pcall(api.GetAuctionPriceByItemID, CALLER, itemID)
    if not ok or not price or price <= 0 then return nil end
    if api.GetAuctionAgeByItemID then
        local ok2, age = pcall(api.GetAuctionAgeByItemID, CALLER, itemID)
        if ok2 and age and age > (S().atrMaxAge or 1) then return nil end
    end
    return price
end

-- recherche en direct d'un seul objet, selon l'API de l'hôtel des ventes
local function LookupItem(c, kind, alive, done)
    local iname = RequiredItemName(c.data)
    local w = S()
    local knownID = w.itemIDs[c.data.writ]
    if kind == "modern" and knownID then
        DetailedPrice(knownID, MakeKey(knownID), function(price)
            if not alive() then return end
            c.itemPrice, c.itemKey, c.verified = price, MakeKey(knownID), true
            done()
        end)
        return
    end
    if kind == "modern" then
        ModernBrowse(iname, function(items)
            if not alive() then return end
            items = items or {}
            WithNames(items, function()
                if not alive() then return end
                for _, r in ipairs(items) do
                    local n = KeyName(r.itemKey)
                    if n and n:lower() == iname:lower() and r.minPrice
                       and (not c.itemPrice or r.minPrice < c.itemPrice) then
                        c.itemPrice, c.itemKey = r.minPrice, r.itemKey
                        w.itemIDs[c.data.writ] = r.itemKey.itemID
                    end
                end
                done()
            end)
        end)
    else
        QueryAll(iname, true, 3, function(items)
            if not alive() then return end
            for _, a in ipairs(items or {}) do
                if a.name and a.name:lower() == iname:lower() then
                    w.itemIDs[c.data.writ] = a.itemId
                    if not c.itemPrice or a.buyout < c.itemPrice then c.itemPrice = a.buyout end
                end
            end
            done()
        end)
    end
end

-- prix actuels de toutes les Writs, en direct (une seule recherche)
local function FetchWritPrices(kind, alive, cb)
    local minWrit, keys = {}, {}
    if kind == "modern" then
        ModernBrowse(WritPrefix(), function(res, err)
            if not alive() then return end
            if not res then cb(nil, err) return end
            for _, r in ipairs(res) do
                local id = r.itemKey and r.itemKey.itemID
                if id and writById[id] and r.minPrice and (not minWrit[id] or r.minPrice < minWrit[id]) then
                    minWrit[id], keys[id] = r.minPrice, r.itemKey
                end
            end
            cb(minWrit, keys)
        end)
    else
        QueryAll(WritPrefix(), false, 20, function(list, err)
            if not alive() then return end
            if not list then cb(nil, err) return end
            for _, a in ipairs(list) do
                if a.itemId and writById[a.itemId] and (not minWrit[a.itemId] or a.buyout < minWrit[a.itemId]) then
                    minWrit[a.itemId] = a.buyout
                end
            end
            cb(minWrit, keys)
        end)
    end
end

-- Scan rapide :
--  1. prix des Writs en direct (1 recherche pour toutes) ;
--  2. Auctionator sert seulement à ÉCARTER les objets nettement trop chers ;
--  3. la liste restante est revérifiée en direct, objet par objet (Auctionator
--     garde le dernier prix vu, même quand l'objet n'est plus en vente).
local function StartQuickScan(kind)
    local w = S()
    local run = scan.run
    local function alive() return scan.running and scan.run == run end
    if not AuctionatorAPI() then Finish("Auctionator n'est pas chargé.") return end
    SetStatus("Recherche des Writs…")
    FetchWritPrices(kind, alive, function(minWrit, keys)
        if not minWrit then Finish(keys) return end
        local check, skipped = {}, 0
        for _, c in ipairs(Candidates(minWrit)) do
            c.writKey = keys[c.data.writ]
            local id = w.itemIDs[c.data.writ]
            local atr = id and AtrPrice(id)
            if Owned(c.data) then
                AddResult(c)                                  -- objet déjà en sac
            elseif atr and (c.writOwned and 0 or c.writPrice) + atr > Threshold(c.data.tier) then
                skipped = skipped + 1                         -- trop cher d'après Auctionator
            else
                check[#check + 1] = c                         -- à vérifier en direct
            end
        end
        D(("rapide : %d écartée(s) grâce à Auctionator, %d à vérifier en direct"):format(skipped, #check))
        local i = 0
        local function nextCheck()
            if not alive() then return end
            i = i + 1
            local c = check[i]
            if not c then VerifyThenFinish(alive) return end
            SetStatus(("Vérification en direct : %d / %d (%s) — %d écartée(s) via Auctionator")
                :format(i, #check, RequiredItemName(c.data), skipped))
            c.itemPrice, c.verified = nil, nil                -- seul le prix actuel compte
            LookupItem(c, kind, alive, function() AddResult(c); nextCheck() end)
        end
        nextCheck()
    end)
end

OnScanError = function(err)
    if scan.running then Finish(err) end
end

local function StartScan(quick)
    if scan.running then return end
    local kind = ApiKind()
    if not kind then
        SetStatus("|cffff4444Hôtel des ventes introuvable.|r")
        return
    end
    if not (Threshold("journeyman") or Threshold("expert") or Threshold("artisan")) then
        SetStatus("Aucun seuil défini (/sg options).")
        return
    end
    scan.running, scan.results = true, {}
    scan.lastProgress = GetTime()
    local run = {}
    scan.run = run
    -- surveillance : si plus rien ne bouge pendant 20 s, on arrête et on le dit
    local function watch()
        if not scan.running or scan.run ~= run then return end
        if GetTime() - (scan.lastProgress or 0) > 20 then
            Finish("bloqué à l'étape « " .. tostring(scan.status) .. " » (/writs debug pour en savoir plus)")
            return
        end
        C_Timer.After(2, watch)
    end
    C_Timer.After(2, watch)
    scan.quick = quick and true or false
    if quick then StartQuickScan(kind) return end
    if kind == "modern" then StartScanModern() return end
    local w = S()
    SetStatus("Recherche des Writs…")

    local run = scan.run
    local function alive() return scan.running and scan.run == run end
    QueryAll(WritPrefix(), false, 20, function(list, err)
        if not alive() then return end
        if not list then Finish(err) return end
        -- prix minimum de chaque Writ
        local minWrit = {}
        for _, a in ipairs(list) do
            if a.itemId and writById[a.itemId] and (not minWrit[a.itemId] or a.buyout < minWrit[a.itemId]) then
                minWrit[a.itemId] = a.buyout
            end
        end
        -- candidats : Writ en vente, déjà sous le seuil à lui seul
        local cands = {}
        for _, d in ipairs(NS.WritData) do
            local th, wp = Threshold(d.tier), minWrit[d.writ]
            if th and wp and wp <= th and not SkipWrit(d) then cands[#cands + 1] = { data = d, writPrice = wp } end
        end
        if #cands == 0 then Finish() return end

        local i = 0
        local function nextItem()
            if not alive() then return end
            i = i + 1
            local c = cands[i]
            if not c then Finish() return end
            local iname = RequiredItemName(c.data)
            SetStatus(("Objets : %d / %d (%s)"):format(i, #cands, iname))
            QueryAll(iname, true, 3, function(items)
                if not alive() then return end
                for _, a in ipairs(items or {}) do
                    if a.name and a.name:lower() == iname:lower() then
                        w.itemIDs[c.data.writ] = a.itemId
                        if not c.itemPrice or a.buyout < c.itemPrice then c.itemPrice = a.buyout end
                    end
                end
                c.owned = Owned(c.data)
                local th = Threshold(c.data.tier)
                if c.owned then
                    c.total = c.writPrice
                elseif c.itemPrice then
                    c.total = c.writPrice + c.itemPrice
                end
                if c.total and c.total <= th then scan.results[#scan.results + 1] = c end
                if UpdateUI then UpdateUI() end
                nextItem()
            end)
        end
        nextItem()
    end)
end

-- ----------------------------------------------------------------------------
--  Achat : 1er clic = trouver l'enchère la moins chère, 2e clic = acheter
-- ----------------------------------------------------------------------------
-- Sur Forever, un addon n'a pas le droit d'acheter une enchère (PlaceBid est
-- bloqué). Pour un objet normal, on lance donc la recherche dans l'interface
-- de l'HV du jeu : tu cliques sur la ligne puis sur son bouton d'achat.
local lastHandoff        -- { c, kind, t } : dernier objet confié à l'interface du jeu

local function ShowInBlizzardAH(name)
    local ah = AuctionHouseFrame
    local bar = type(ah) == "table" and rawget(ah, "SearchBar") or (type(ah) == "table" and ah.SearchBar)
    if type(bar) ~= "table" then return false end
    local box = bar.SearchBox
    if type(box) ~= "table" or not box.SetText then return false end
    box:SetText('"' .. name .. '"')          -- guillemets = nom exact
    if bar.SearchButton and bar.SearchButton.Click then
        bar.SearchButton:Click()
    elseif bar.StartSearch then
        bar:StartSearch()
    else
        return false
    end
    return true
end

-- Recherche dans l'onglet Shopping d'Auctionator (noms exacts si possible)
local function ShowInAuctionator(names)
    if not S().useAuctionator then return false end
    local api = AuctionatorAPI()
    if not api then return false end
    local fn = api.MultiSearchExact or api.MultiSearch
    if not fn then return false end
    local ok, err = pcall(fn, CALLER, names)
    if not ok then D("recherche Auctionator impossible :", tostring(err)) end
    return ok
end

local function HandOff(c, kind, name)
    if ShowInAuctionator({ name }) then
        c[kind .. "Handoff"] = GetTime()
        lastHandoff = { c = c, kind = kind, t = GetTime() }
        SetStatus(("|cffffd100%s|r affiché dans Auctionator (Shopping) : achète-le depuis sa liste."):format(name))
        UpdateUI()
        return
    end
    if ShowInBlizzardAH(name) then
        c[kind .. "Handoff"] = GetTime()
        lastHandoff = { c = c, kind = kind, t = GetTime() }
        SetStatus(("|cffffd100%s|r affiché dans l'HV à gauche : clique sa ligne, puis achète (pour une potion, choisis la quantité 1)."):format(name))
    else
        SetStatus(("%s : cherche-le dans l'HV à gauche (l'addon n'a pas le droit de l'acheter)."):format(name))
    end
    UpdateUI()
end

local function PrepareModern(c, kind)
    -- Forever interdit aux addons d'acheter à l'HV (enchères comme marchandises) :
    -- on affiche l'objet dans l'interface du jeu, tu achètes avec ses boutons.
    local name = (kind == "writ") and WritName(c.data) or RequiredItemName(c.data)
    prepared = nil
    HandOff(c, kind, name)
end

local function BuyModern()
    local p = prepared
    prepared = nil
    if GetTime() - p.t > 60 then
        Print("offre trop ancienne, nouvelle recherche…")
        PrepareModern(p.c, p.kind)
        return
    end
    if GetMoney() < p.buyout then Print("pas assez d'or.") return end
    local name = (p.kind == "writ") and WritName(p.c.data) or RequiredItemName(p.c.data)
    p.c[p.kind .. "Pending"] = true
    SetStatus(name .. " : achat envoyé, attente de la confirmation du serveur…")
    -- on attend la réponse du serveur avant d'afficher « Acheté »
    local okEvents = p.commodity
        and { "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED", "UI_ERROR_MESSAGE", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }
        or { "AUCTION_HOUSE_PURCHASE_COMPLETED", "BID_ADDED", "UI_ERROR_MESSAGE", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }
    WaitAny(okEvents, 6, function(got, event, a1, a2)
        p.c[p.kind .. "Pending"] = nil
        if got and (event == "COMMODITY_PURCHASE_SUCCEEDED" or event == "AUCTION_HOUSE_PURCHASE_COMPLETED" or event == "BID_ADDED") then
            p.c[p.kind .. "Bought"] = true
            SetStatus("Acheté : " .. name .. " pour " .. Money(p.buyout))
        elseif got and (event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN") then
            -- le jeu interdit cet achat à un addon : il faudra passer par l'interface de l'HV
            Print(("|cffff4444le jeu a bloqué l'achat par l'addon|r (%s : %s). Dis-le à Claude :)")
                :format(tostring(event), tostring(a2 or a1)))
            SetStatus("|cffff4444Achat bloqué par le jeu (voir le chat).|r")
        elseif got then
            -- refus du serveur (« objet non trouvé » = l'enchère n'existe plus)
            local msg = (event == "UI_ERROR_MESSAGE") and tostring(a2 or a1) or "achat refusé"
            D("refus :", event, tostring(a1), tostring(a2), "enchère", tostring(p.auctionID))
            Print(("|cffff4444%s : %s|r (non acheté). Nouvelle recherche : re-clique pour acheter l'offre suivante."):format(name, msg))
            SetStatus(("|cffff4444%s : %s.|r Nouvelle recherche, re-clique pour acheter."):format(name, msg))
            PrepareModern(p.c, p.kind)
        else
            -- pas de réponse claire : on ne prétend pas que c'est acheté
            SetStatus(name .. " : achat non confirmé. Vérifie ta boîte aux lettres avant de racheter.")
        end
        UpdateUI()
    end)
    D("achat :", name, p.commodity and "marchandise" or ("enchère " .. tostring(p.auctionID)), Money(p.buyout))
    local ok, err
    if p.commodity then
        ok, err = pcall(C_AuctionHouse.ConfirmCommoditiesPurchase, p.itemID, 1)
    else
        ok, err = pcall(C_AuctionHouse.PlaceBid, p.auctionID, p.buyout)
    end
    D("appel d'achat :", ok and "envoyé" or ("ERREUR " .. tostring(err)))
    if not ok then
        Print("|cffff4444l'achat a échoué :|r", tostring(err))
    end
    UpdateUI()
end

local function Prepare(c, kind)
    if scan.running then return end
    if ApiKind() == "modern" then PrepareModern(c, kind) return end
    local name = (kind == "writ") and WritName(c.data) or RequiredItemName(c.data)
    local wantId = (kind == "writ") and c.data.writ or S().itemIDs[c.data.writ]
    SetStatus("Recherche : " .. name .. "…")
    QueryPage(name, 0, true, function(list, total)
        if not list then SetStatus("|cffff4444" .. tostring(total) .. "|r") return end
        local best
        for _, a in ipairs(list) do
            local ok = (wantId and a.itemId == wantId) or (not wantId and a.name:lower() == name:lower())
            if ok and (not best or a.buyout < best.buyout) then best = a end
        end
        if not best then
            SetStatus(name .. " : plus en vente.")
            c[kind .. "Gone"] = true
        else
            prepared = { c = c, kind = kind, index = best.index, buyout = best.buyout, itemId = best.itemId }
            SetStatus(("%s : %s. Clique « Acheter » pour confirmer."):format(name, Money(best.buyout)))
        end
        if UpdateUI then UpdateUI() end
    end)
end

local function Buy()
    local p = prepared
    if not p then return end
    if ApiKind() == "modern" then BuyModern() return end
    local _, _, _, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemId = GetAuctionItemInfo("list", p.index)
    if itemId ~= p.itemId or buyout ~= p.buyout then
        prepared = nil
        Print("l'offre a changé, nouvelle recherche…")
        Prepare(p.c, p.kind)
        return
    end
    if GetMoney() < p.buyout then Print("pas assez d'or.") return end
    PlaceAuctionBid("list", p.index, p.buyout)
    p.c[p.kind .. "Bought"] = true
    prepared = nil
    SetStatus("Acheté : " .. Money(p.buyout))
end

local function OnBuyClick(c, kind)
    if prepared and prepared.c == c and prepared.kind == kind then Buy() else Prepare(c, kind) end
end

-- ----------------------------------------------------------------------------
--  Fenêtre
-- ----------------------------------------------------------------------------
local frame, rows = nil, {}

local function SafeFrame(kind, name, parent, template)
    if template then
        local ok, fr = pcall(CreateFrame, kind, name, parent, template)
        if ok and fr then return fr, true end
    end
    return CreateFrame(kind, name, parent), false
end

local function MakeButton(parent, w, h, text)
    local b = SafeFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, h)
    b:SetText(text or "")
    if not b:GetFontString() then
        local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("CENTER")
        b:SetFontString(fs)
        b:SetText(text or "")
    end
    return b
end

local function Build()
    local fr, hasBackdrop = SafeFrame("Frame", "SwapGearWrits", UIParent, "BackdropTemplate")
    fr:SetSize(520, 440)
    fr:SetFrameStrata("HIGH")
    fr:EnableMouse(true)
    fr:SetMovable(true)
    fr:RegisterForDrag("LeftButton")
    fr:SetScript("OnDragStart", fr.StartMoving)
    fr:SetScript("OnDragStop", fr.StopMovingOrSizing)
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

    fr.title = fr:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fr.title:SetPoint("TOPLEFT", 18, -16)
    fr.title:SetText("Craftsman's Writs")

    local close = SafeFrame("Button", nil, fr, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetSize(24, 24)
    close:SetScript("OnClick", function() fr:Hide() end)

    fr.scanBtn = MakeButton(fr, 90, 22, "Scanner")
    fr.scanBtn:SetPoint("TOPRIGHT", -34, -14)
    fr.scanBtn:SetScript("OnClick", function() StartScan(false) end)
    fr.scanBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Scan complet en direct")
        GameTooltip:AddLine("Cherche toutes les Writs puis chaque objet à l'hôtel des ventes (1 à 2 min).", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    fr.scanBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    fr.quickBtn = MakeButton(fr, 80, 22, "Rapide")
    fr.quickBtn:SetPoint("RIGHT", fr.scanBtn, "LEFT", -6, 0)
    fr.quickBtn:SetScript("OnClick", function() StartScan(true) end)
    fr.quickBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Scan rapide (Auctionator)")
        GameTooltip:AddLine(("Prix des Writs relus en direct (1 recherche). Les prix d'Auctionator (moins de %d jour(s)) écartent les objets trop chers ; les autres sont revérifiés en direct.")
            :format(S().atrMaxAge or 1), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    fr.quickBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    fr.thresholds = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fr.thresholds:SetPoint("TOPLEFT", 18, -40)

    fr.status = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fr.status:SetPoint("TOPLEFT", 18, -56)
    fr.status:SetWidth(480)
    fr.status:SetJustifyH("LEFT")

    local head = fr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    head:SetPoint("TOPLEFT", 18, -76)
    head:SetText("Niv.  Objet demandé                                   Total          Writ                Objet")

    local scroll = SafeFrame("ScrollFrame", "SwapGearWritsScroll", fr, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -92)
    scroll:SetPoint("BOTTOMRIGHT", -34, 14)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(470, MAX_ROWS * 24)
    scroll:SetScrollChild(content)
    if not scroll.ScrollBar then scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, d)
            local v = math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - d * 48))
            self:SetVerticalScroll(v)
        end)
    end

    for i = 1, MAX_ROWS do
        local r = CreateFrame("Frame", nil, content)
        r:SetSize(470, 22)
        r:SetPoint("TOPLEFT", 4, -(i - 1) * 24)
        r.tier = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.tier:SetPoint("LEFT", 2, 0)
        r.tier:SetWidth(16)
        r.warn = r:CreateTexture(nil, "OVERLAY")
        r.warn:SetSize(14, 14)
        r.warn:SetPoint("LEFT", 196, 0)
        r.warn:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
        r.warn:Hide()
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.name:SetPoint("LEFT", 22, 0)
        r.name:SetWidth(172)
        r.name:SetJustifyH("LEFT")
        if r.name.SetWordWrap then r.name:SetWordWrap(false) end
        if r.name.SetMaxLines then r.name:SetMaxLines(1) end
        r.nameBtn = CreateFrame("Button", nil, r)
        r.nameBtn:SetPoint("LEFT", 20, 0)
        r.nameBtn:SetSize(192, 20)
        if r.nameBtn.RegisterForClicks then r.nameBtn:RegisterForClicks("RightButtonUp") end
        r.total = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.total:SetPoint("LEFT", 214, 0)
        r.total:SetWidth(72)
        r.total:SetJustifyH("LEFT")
        r.writBtn = MakeButton(r, 88, 20, "")
        r.writBtn:SetPoint("LEFT", 288, 0)
        r.itemBtn = MakeButton(r, 88, 20, "")
        r.allBtn = MakeButton(r, 120, 20, "Tout dans Auctionator")
        r.allBtn:SetPoint("RIGHT", r, "RIGHT", -2, 0)
        r.allBtn:Hide()
        r.itemBtn:SetPoint("LEFT", 378, 0)
        r:Hide()
        rows[i] = r
    end
    -- d'autres modules (onglet Caisses) peuvent s'accrocher à la fenêtre
    if NS.OnWritsFrameBuilt then NS.OnWritsFrameBuilt(fr) end
    return fr
end

local function ButtonState(btn, c, kind, price)
    local isPrepared = prepared and prepared.c == c and prepared.kind == kind
    if c[kind .. "Bought"] then
        btn:SetText("|cff00ff00Acheté|r"); btn:Disable()
    elseif c[kind .. "Pending"] then
        btn:SetText("…"); btn:Disable()
    elseif c[kind .. "Handoff"] then
        btn:SetText("|cffffd100Dans l'HV|r"); btn:Enable()
    elseif (kind == "item" and c.owned) or (kind == "writ" and c.writOwned) then
        btn:SetText("En sac"); btn:Disable()
    elseif c[kind .. "Gone"] then
        btn:SetText("|cff888888Parti|r"); btn:Disable()
    elseif isPrepared then
        btn:SetText("|cffffd100Acheter|r"); btn:Enable()
    else
        btn:SetText(Money(price)); btn:Enable()
    end
    btn:SetScript("OnClick", function() OnBuyClick(c, kind) end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(kind == "writ" and WritName(c.data) or RequiredItemName(c.data))
        GameTooltip:AddLine(isPrepared and ("Clic : acheter pour " .. Money(prepared.buyout))
            or (c[kind .. "Handoff"] and "Affiché dans l'HV à gauche : clique la ligne puis le bouton d'achat du jeu. Clic ici : le réafficher.")
            or "Clic : afficher cet objet dans Auctionator (ou l'HV du jeu) pour l'acheter", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

UpdateUI = function()
    if not frame or not frame:IsShown() then return end
    local w = S()
    local function th(t) local v = w[t]; return (v and v > 0) and (v .. "po") or "—" end
    frame.thresholds:SetText(("Seuils (Writ + objet) : Journeyman %s · Expert %s · Artisan %s   (/sg options)")
        :format(th("journeyman"), th("expert"), th("artisan")))
    frame.status:SetText(scan.status or "")
    frame.scanBtn:SetEnabled(not scan.running)
    frame.quickBtn:SetEnabled(not scan.running and AuctionatorAPI() ~= nil)
    -- liste affichée : un en-tête par continent, puis ses Writs
    local display = {}
    for _, cont in ipairs(CONTINENTS) do
        local items, sum, left = {}, 0, 0
        for _, c in ipairs(scan.results) do
            if (c.data.cont or "UNK") == cont.key then
                items[#items + 1] = c
                -- reste à payer : ce qui n'est pas encore acheté
                local writDone = c.writBought or c.writOwned
                local itemDone = c.itemBought or c.owned
                if not writDone then sum = sum + (c.writPrice or 0) end
                if not itemDone then sum = sum + (c.itemPrice or 0) end
                if not (writDone and itemDone) then left = left + 1 end
            end
        end
        if #items > 0 then
            display[#display + 1] = { header = ("%s — %d Writ(s), reste %d à acheter pour %s")
                :format(cont.label, #items, left, Money(sum)), items = items }
            for _, c in ipairs(items) do display[#display + 1] = c end
        end
    end
    for i, r in ipairs(rows) do
        local c = display[i]
        if c and c.header then
            r.warn:Hide(); r.nameBtn:Hide()
            r.tier:SetText("")
            local atr = S().useAuctionator and AuctionatorAPI() ~= nil
            r.name:SetWidth(atr and 336 or 460)
            r.name:SetText("|cffffd100" .. c.header .. "|r")
            r.total:SetText("")
            r.writBtn:Hide(); r.itemBtn:Hide()
            if atr then
                local group = c.items
                r.allBtn:SetScript("OnClick", function()
                    -- tout ce qui reste à acheter pour ce voyage, en une recherche
                    local names, seen = {}, {}
                    local function add(n) if n and not seen[n] then seen[n] = true; names[#names + 1] = n end end
                    for _, x in ipairs(group) do
                        if not (x.writBought or x.writOwned) then add(WritName(x.data)) end
                        if not (x.itemBought or x.owned) then add(RequiredItemName(x.data)) end
                    end
                    if #names == 0 then SetStatus("Tout est déjà acheté pour ce voyage.") return end
                    if ShowInAuctionator(names) then
                        SetStatus(("%d objet(s) envoyé(s) dans Auctionator (Shopping)."):format(#names))
                    else
                        SetStatus("|cffff4444Auctionator n'a pas accepté la recherche.|r")
                    end
                end)
                r.allBtn:Show()
            else
                r.allBtn:Hide()
            end
            r:Show()
        elseif c then
            r.allBtn:Hide()
            r.name:SetWidth(172)
            r.writBtn:Show(); r.itemBtn:Show()
            r.nameBtn:Show()
            if IsFar(c.data) then r.warn:Show() else r.warn:Hide() end
            r.nameBtn:SetScript("OnClick", function()
                S().far[c.data.writ] = not IsFar(c.data)
                UpdateUI()
            end)
            r.nameBtn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(WritName(c.data))
                GameTooltip:AddLine("À rendre : " .. (c.data.zone or "zone inconnue"), 1, 1, 1)
                if IsFar(c.data) then
                    GameTooltip:AddLine("|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:14|t Loin d'un point de vol", 1, 0.6, 0.2)
                end
                GameTooltip:AddLine("Clic droit : marquer / démarquer « loin d'un point de vol »", 0.6, 0.6, 0.6, true)
                GameTooltip:Show()
            end)
            r.nameBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            r.tier:SetText(TIER_COLOR[c.data.tier] .. TIER_LETTER[c.data.tier] .. "|r")
            r.name:SetText(RequiredItemName(c.data) .. "  |cff888888" .. (c.data.zone or "?") .. "|r")
            r.total:SetText(Money(c.total))
            ButtonState(r.writBtn, c, "writ", c.writPrice)
            ButtonState(r.itemBtn, c, "item", c.itemPrice)
            r:Show()
        else
            r:Hide()
        end
    end
end

local function ShowFrame()
    if not frame then frame = Build() end
    frame:ClearAllPoints()
    local ah = (AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame)
        or (AuctionFrame and AuctionFrame:IsShown() and AuctionFrame)
    if ah then
        frame:SetPoint("TOPLEFT", ah, "TOPRIGHT", 4, 0)
    else
        frame:SetPoint("CENTER")
    end
    frame:Show()
    UpdateUI()
end

-- ----------------------------------------------------------------------------
--  Événements
-- ----------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_ITEM_LIST_UPDATE",
                     "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
                     "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_UPDATED",
                     "COMMODITY_PRICE_UPDATED", "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED",
                     "AUCTION_HOUSE_PURCHASE_COMPLETED", "BID_ADDED", "UI_ERROR_MESSAGE",
                     "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN",
                     "QUEST_DATA_LOAD_RESULT", "QUEST_TURNED_IN" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, ...)
    if waiters[event] then OnModernEvent(event, ...) return end
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then return end
    if (event == "AUCTION_HOUSE_PURCHASE_COMPLETED" or event == "BID_ADDED" or event == "COMMODITY_PURCHASE_SUCCEEDED")
       and lastHandoff
       and GetTime() - lastHandoff.t < 300 then
        local h = lastHandoff
        lastHandoff = nil
        h.c[h.kind .. "Bought"] = true
        h.c[h.kind .. "Handoff"] = nil
        SetStatus("Acheté via l'interface du jeu.")
        UpdateUI()
        return
    end
    if event == "UI_ERROR_MESSAGE" or event == "BID_ADDED" or event == "AUCTION_HOUSE_PURCHASE_COMPLETED"
       or event == "COMMODITY_PURCHASE_SUCCEEDED" or event == "COMMODITY_PURCHASE_FAILED" then
        return            -- seulement utiles pendant un achat (voir BuyModern)
    end
    if event == "QUEST_DATA_LOAD_RESULT" then
        local qid = ...
        if qid and questPending[qid] then
            questPending[qid] = nil
            LearnQuest(qid)
        end
        return
    elseif event == "QUEST_TURNED_IN" then
        local qid = ...
        local d = qid and LearnQuest(qid)
        if d then
            CharDone()[d.writ] = true
            if UpdateUI then UpdateUI() end
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        RequestNames()
        -- une fois les noms des Writs chargés : retrouver la quête de chaque Writ
        C_Timer.After(10, ProbeQuests)
    elseif event == "AUCTION_HOUSE_SHOW" then
        ahOpen = true
        if NS.IsEnabled("writs") and S().autoShow then ShowFrame() end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ahOpen = false
        prepared = nil
        wipe(waiters)
        if scan.running then
            scan.running = false
            scan.run = nil
            scan.status = "Scan interrompu (hôtel des ventes fermé)."
        end
        if frame then frame:Hide() end
    elseif event == "AUCTION_ITEM_LIST_UPDATE" then
        -- l'événement arrive plusieurs fois : on lit les résultats une seule
        -- fois, un instant après, quand les infos sont remplies
        local p = pending
        if p and not p.scheduled then
            p.scheduled = true
            C_Timer.After(0.3, function()
                if pending ~= p then return end
                pending = nil
                local list, total = ReadList()
                p.cb(list, total)
            end)
        end
    end
end)

NS.OnToggle("writs", function(on) if not on and frame then frame:Hide() end end)
NS.WritsUpdateUI = function() if UpdateUI then UpdateUI() end end
-- outils partagés avec l'onglet Caisses
NS.WritsAPI = {
    Money = Money,
    SafeFrame = SafeFrame,
    MakeButton = MakeButton,
    AuctionatorAPI = AuctionatorAPI,
    ShowInAuctionator = ShowInAuctionator,
    ShowInBlizzardAH = ShowInBlizzardAH,
    Settings = S,
    D = D,
}

SLASH_SWAPGEARWRITS1 = "/writs"
SlashCmdList.SWAPGEARWRITS = function(msg)
    if not NS.IsEnabled("writs") then Print("module désactivé (/sg options).") return end
    if msg and msg:lower():match("debug") then
        S().debug = not S().debug
        Print("debug", S().debug and "activé" or "désactivé", "| API de l'HV :", tostring(ApiKind()))
        return
    end
    if msg and msg:lower():match("fait") then
        local n, known = CountDone()
        Print(("%d Writ(s) déjà rendue(s) par ce personnage. Quête connue pour %d / %d Writs.%s")
            :format(n, known, #NS.WritData, S().skipDone and "" or " (option « ignorer » désactivée)"))
        local names = {}
        for _, d in ipairs(NS.WritData) do if WritDone(d) then names[#names + 1] = d.item end end
        if #names > 0 then Print(table.concat(names, ", ")) end
        local miss = {}
        for _, d in ipairs(NS.WritData) do
            if not S().questIDs[d.writ] then miss[#miss + 1] = ("%s (%s, objet %d)"):format(WritName(d), d.tier, d.writ) end
        end
        if #miss > 0 then Print("|cffff9933Quête introuvable pour :|r " .. table.concat(miss, ", ")) end
        return
    end
    if msg and (msg:lower():match("caisse") or msg:lower():match("crate")) then
        ShowFrame()
        if NS.ShowCratesTab then NS.ShowCratesTab() end
        return
    end
    if frame and frame:IsShown() then frame:Hide() else ShowFrame() end
    if msg and msg:lower():match("scan") then StartScan() end
end