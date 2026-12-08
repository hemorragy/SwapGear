-- ============================================================================
--  SwapGear - Waylaid Crates (onglet « Caisses » de la fenêtre des Writs)
--  Pour chaque caisse : le lot le moins cher pour la remplir (prix Auctionator)
--  et son coût par Merchant's Favor. Une coche indique les caisses étiquetées
--  présentes dans tes sacs. Clic sur une ligne : chercher le lot à l'HV.
-- ============================================================================
local ADDON, NS = ...

local CALLER = "SwapGear"
local MAX_ROWS = 34

local GetItemNameByID = C_Item and C_Item.GetItemNameByID
local NUM_BAGS = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4

local function W() return NS.WritsAPI end

-- ----------------------------------------------------------------------------
--  Prix Auctionator (cuivre par unité), sans limite d'âge : les matériaux
--  bougent peu et un prix vu il y a quelques jours reste une bonne indication.
-- ----------------------------------------------------------------------------
local function UnitPrice(itemID)
    local api = W() and W().AuctionatorAPI()
    if not api or not itemID or not api.GetAuctionPriceByItemID then return nil end
    local ok, p = pcall(api.GetAuctionPriceByItemID, CALLER, itemID)
    if ok and p and p > 0 then return p end
    return nil
end

local function PriceAge(itemID)
    local api = W() and W().AuctionatorAPI()
    if not api or not api.GetAuctionAgeByItemID then return nil end
    local ok, a = pcall(api.GetAuctionAgeByItemID, CALLER, itemID)
    return ok and a or nil
end

local function ItemName(id, fallback)
    return (GetItemNameByID and GetItemNameByID(id)) or fallback
end

-- ----------------------------------------------------------------------------
--  Caisses dans les sacs
--  "Waylaid Crate: Apprentice Herbs" -> étiquetée ; "Waylaid Crate" -> pas encore
--  ouverte ; "Sealed ..." -> remplie, à rendre.
-- ----------------------------------------------------------------------------
local bags = { labeled = {}, unlabeled = 0, sealed = 0 }

local function ScanBags()
    local w = W().Settings()
    w.crateIDs = w.crateIDs or {}
    wipe(bags.labeled)
    bags.unlabeled, bags.sealed = 0, 0
    for bag = 0, NUM_BAGS do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID or C_Container.GetContainerItemID(bag, slot)
            if id then
                local name = ItemName(id) or (info and info.hyperlink and info.hyperlink:match("%[(.-)%]"))
                local count = (info and info.stackCount) or 1
                if name then
                    local label = name:match("^Waylaid Crate:%s*(.+)$")
                    if label then
                        bags.labeled[label] = (bags.labeled[label] or 0) + count
                        w.crateIDs[label] = id                    -- appris pour le prix de la caisse
                    elseif name == "Waylaid Crate" then
                        bags.unlabeled = bags.unlabeled + count
                    elseif name:match("^Sealed") and name:match("Crate") then
                        bags.sealed = bags.sealed + count
                    end
                end
            end
        end
    end
end

-- ----------------------------------------------------------------------------
--  Identifiants des caisses étiquetées (pour leur prix à l'HV)
--  Quelques-uns sont connus ; les autres sont trouvés en interrogeant le jeu
--  sur une plage d'identifiants autour de la « Waylaid Crate » (248549),
--  et appris dans tes sacs.
-- ----------------------------------------------------------------------------
local KNOWN_IDS = {
    ["Apprentice Curiosities"] = 248685,
    ["Journeyman Curiosities"] = 248689,
    ["Expert Textiles"]        = 248693,
    ["Apprentice Ingots"]      = 248703,
}
local PROBE_FROM, PROBE_TO = 248540, 248780
local validLabel, pending, probed = nil, {}, false

local function LearnByName(id)
    local n = GetItemNameByID and GetItemNameByID(id)
    if not n then return false end
    local label = n:match("^Waylaid Crate:%s*(.+)$")
    if label and validLabel[label] then W().Settings().crateIDs[label] = id end
    return true
end

local function MissingIDs()
    local w, n = W().Settings(), 0
    for _, c in ipairs(NS.CrateData) do if not w.crateIDs[c.label] then n = n + 1 end end
    return n
end

local function ProbeCrateIDs()
    local w = W().Settings()
    w.crateIDs = w.crateIDs or {}
    if not validLabel then
        validLabel = {}
        for _, c in ipairs(NS.CrateData) do validLabel[c.label] = true end
    end
    for label, id in pairs(KNOWN_IDS) do if not w.crateIDs[label] then w.crateIDs[label] = id end end
    if probed or MissingIDs() == 0 then return end
    probed = true
    local exists = C_Item and C_Item.DoesItemExistByID
    for id = PROBE_FROM, PROBE_TO do
        if not exists or exists(id) then
            if not LearnByName(id) and C_Item and C_Item.RequestLoadItemDataByID then
                pending[id] = true
                pcall(C_Item.RequestLoadItemDataByID, id)
            end
        end
    end
end

-- ----------------------------------------------------------------------------
--  Calcul
-- ----------------------------------------------------------------------------
local results = {}

local function Compute()
    local w = W().Settings()
    w.crateIDs = w.crateIDs or {}
    wipe(results)
    for _, crate in ipairs(NS.CrateData) do
        local r = { crate = crate, options = {} }
        for _, b in ipairs(crate.bundles) do
            local id, qty, ename = b[1], b[2], b[3]
            local p = UnitPrice(id)
            local opt = { id = id, qty = qty, name = ItemName(id, ename), unit = p, cost = p and p * qty, age = p and PriceAge(id) }
            r.options[#r.options + 1] = opt
            if opt.cost and (not r.best or opt.cost < r.best.cost) then r.best = opt end
        end
        table.sort(r.options, function(a, b)
            if a.cost and b.cost then return a.cost < b.cost end
            return a.cost ~= nil
        end)
        if r.best then r.perFavor = r.best.cost / crate.favor end
        local crateID = w.crateIDs[crate.label]
        r.cratePrice = crateID and UnitPrice(crateID)
        if r.best and r.cratePrice then r.buyPerFavor = (r.best.cost + r.cratePrice) / crate.favor end
        r.owned = bags.labeled[crate.label] or 0
        results[#results + 1] = r
    end
    -- les moins chères par Favor d'abord ; sans prix à la fin.
    -- w.crateSort = "fill" (remplir une caisse que tu as) ou "buy" (l'acheter puis la remplir)
    local key = (w.crateSort == "buy") and "buyPerFavor" or "perFavor"
    table.sort(results, function(a, b)
        local x, y = a[key], b[key]
        if x and y then return x < y end
        if x or y then return x ~= nil end
        if a.perFavor and b.perFavor then return a.perFavor < b.perFavor end
        if a.perFavor or b.perFavor then return a.perFavor ~= nil end
        return a.crate.label < b.crate.label
    end)
end

-- ----------------------------------------------------------------------------
--  Interface : panneau au-dessus de la liste des Writs + onglets sous la fenêtre
-- ----------------------------------------------------------------------------
local pane, rows, writsFrame = nil, {}, nil
local activeTab = "writs"
local baseWidth          -- largeur normale de la fenêtre (élargie sur l'onglet Caisses)

local function Money(c) return W().Money(c) end

local function UpdatePane()
    if not pane or not pane:IsShown() then return end
    if not W().AuctionatorAPI() then
        pane.summary:SetText("|cffff4444Auctionator n'est pas chargé : il fournit les prix des matériaux.|r")
    else
        local parts = {}
        local n = 0
        for _, c in pairs(bags.labeled) do n = n + c end
        parts[#parts + 1] = ("|cff00ff00%d|r caisse(s) étiquetée(s) en sac"):format(n)
        if bags.unlabeled > 0 then parts[#parts + 1] = ("%d pas encore ouverte(s)"):format(bags.unlabeled) end
        if bags.sealed > 0 then parts[#parts + 1] = ("|cffffd100%d scellée(s) à rendre|r"):format(bags.sealed) end
        local miss = MissingIDs()
        if miss > 0 then parts[#parts + 1] = ("|cff888888prix inconnu pour %d caisse(s)|r"):format(miss) end
        pane.summary:SetText(table.concat(parts, " · "))
    end
    for i, row in ipairs(rows) do
        local r = results[i]
        if r then
            -- coche = icône « prêt » de l'appel (la police du jeu n'a pas le caractère ✓)
            row.check:SetText(r.owned > 0
                and ("|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t" .. (r.owned > 1 and ("|cff00ff00" .. r.owned .. "|r") or ""))
                or "")
            row.name:SetText((r.owned > 0 and "|cffffffff" or "|cffbbbbbb") .. r.crate.label .. "|r")
            row.favor:SetText(r.crate.favor .. (r.crate.estimated and "*" or ""))
            if r.best then
                row.bundle:SetText(("%d %s"):format(r.best.qty, r.best.name))
                row.cost:SetText(Money(r.best.cost))
                row.per:SetText("|cffffd100" .. Money(math.floor(r.perFavor + 0.5)) .. "|r")
            else
                row.bundle:SetText("|cff888888pas de prix|r")
                row.cost:SetText("")
                row.per:SetText("")
            end
            row.crate:SetText(r.cratePrice and Money(r.cratePrice) or "|cff888888-|r")
            row.buy:SetText(r.buyPerFavor and ("|cffff9933" .. Money(math.floor(r.buyPerFavor + 0.5)) .. "|r") or "")
            row.r = r
            row:Show()
        else
            row:Hide()
        end
    end
end

local function Refresh()
    ProbeCrateIDs()
    ScanBags()
    Compute()
    if pane and pane.sortFill then
        local buy = (W().Settings().crateSort == "buy")
        pane.sortFill.label:SetText(buy and "/Favor" or "|cffffffff[/Favor]|r")
        pane.sortBuy.label:SetText(buy and "|cffffffff[Achat/Fav]|r" or "Achat/Fav")
    end
    UpdatePane()
end
NS.CratesRefresh = Refresh

local function RowTooltip(self)
    local r = self.r
    if not r then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Waylaid Crate: " .. r.crate.label)
    GameTooltip:AddLine(("Merchant's Favor : %d%s"):format(r.crate.favor,
        r.crate.estimated and " (estimation, non confirmé)" or ""), 1, 1, 1)
    if r.owned > 0 then GameTooltip:AddLine(("Dans tes sacs : %d"):format(r.owned), 0, 1, 0) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Lots possibles (un seul suffit) :")
    for _, o in ipairs(r.options) do
        local right = o.cost and (Money(o.cost) .. "  |cff888888(" .. Money(math.floor(o.cost / r.crate.favor + 0.5)) .. "/Favor)|r") or "|cff888888pas de prix|r"
        local age = (o.age and o.age > 0) and (" |cff888888[" .. o.age .. " j]|r") or ""
        GameTooltip:AddDoubleLine(("%d %s%s"):format(o.qty, o.name, age), right, 1, 1, 1, 1, 1, 1)
    end
    if r.cratePrice then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("Caisse étiquetée à l'HV", Money(r.cratePrice), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine("Acheter + remplir, par Favor", Money(math.floor(r.buyPerFavor + 0.5)), 1, 1, 1, 1, 0.82, 0)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Clic : chercher le lot le moins cher à l'HV", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Maj+clic : chercher la caisse à l'HV", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function RowClick(self)
    local r = self.r
    if not r then return end
    local name
    if IsShiftKeyDown and IsShiftKeyDown() then
        name = "Waylaid Crate: " .. r.crate.label
    elseif r.best then
        name = r.best.name
    else
        return
    end
    if not W().ShowInAuctionator({ name }) then W().ShowInBlizzardAH(name) end
end

local function BuildPane(fr)
    local SafeFrame = W().SafeFrame
    pane = CreateFrame("Frame", "SwapGearCratesPane", fr)
    pane:SetPoint("TOPLEFT", fr, "TOPLEFT", 10, -36)
    pane:SetPoint("BOTTOMRIGHT", fr, "BOTTOMRIGHT", -10, 10)
    local lvl = fr.GetFrameLevel and fr:GetFrameLevel()
    if type(lvl) == "number" then pane:SetFrameLevel(lvl + 20) end   -- au-dessus de la liste des Writs
    pane:EnableMouse(true)
    local bg = pane:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.97)
    pane:Hide()

    pane.title = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pane.title:SetPoint("TOPLEFT", 8, -4)
    pane.title:SetText("Waylaid Crates : coût par Merchant's Favor")

    pane.refresh = W().MakeButton(pane, 90, 20, "Recalculer")
    pane.refresh:SetPoint("TOPRIGHT", -6, -2)
    pane.refresh:SetScript("OnClick", Refresh)

    pane.summary = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pane.summary:SetPoint("TOPLEFT", 8, -24)
    pane.summary:SetWidth(600)
    pane.summary:SetJustifyH("LEFT")

    -- en-têtes alignés sur les colonnes des lignes (ligne à x = 4 + 2 dans le panneau)
    local function headText(x, w, text, justify)
        local f = pane:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        f:SetPoint("TOPLEFT", 6 + x, -42)
        f:SetWidth(w)
        f:SetJustifyH(justify or "LEFT")
        f:SetText(text)
        return f
    end
    local function headSort(x, w, text, key, tip)
        local b = CreateFrame("Button", nil, pane)
        b:SetPoint("TOPLEFT", 6 + x, -40)
        b:SetSize(w, 14)
        b.label = headText(x, w, text, "RIGHT")
        b:SetScript("OnClick", function()
            W().Settings().crateSort = key
            Refresh()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:AddLine("Clic : trier sur cette colonne", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end
    headText(24, 150, "Caisse")
    headText(176, 34, "Favor", "RIGHT")
    headText(218, 130, "Lot le moins cher")
    headText(350, 60, "Coût", "RIGHT")
    pane.sortFill = headSort(414, 54, "/Favor", "fill", "Coût du lot par Favor, pour une caisse que tu as déjà.")
    headText(472, 62, "Caisse HV", "RIGHT")
    pane.sortBuy = headSort(536, 62, "Achat/Fav", "buy", "Acheter la caisse à l'HV puis la remplir : (caisse + lot) / Favor.")

    local scroll = SafeFrame("ScrollFrame", "SwapGearCratesScroll", pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -56)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(600, MAX_ROWS * 20)
    scroll:SetScrollChild(content)

    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, content)
        row:SetSize(600, 18)
        row:SetPoint("TOPLEFT", 2, -(i - 1) * 20)
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        local function fs(x, w, justify)
            local f = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            f:SetPoint("LEFT", x, 0)
            f:SetWidth(w)
            f:SetJustifyH(justify or "LEFT")
            if f.SetWordWrap then f:SetWordWrap(false) end
            return f
        end
        row.check  = fs(2, 22)
        row.name   = fs(24, 150)
        row.favor  = fs(176, 34, "RIGHT")
        row.bundle = fs(218, 130)
        row.cost   = fs(350, 60, "RIGHT")
        row.per    = fs(414, 54, "RIGHT")
        row.crate  = fs(472, 62, "RIGHT")
        row.buy    = fs(536, 62, "RIGHT")
        row:SetScript("OnEnter", RowTooltip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", RowClick)
        row:Hide()
        rows[i] = row
    end
end

local function SetTab(fr, tab)
    activeTab = tab
    local crates = (tab == "crates")
    if not baseWidth then baseWidth = fr:GetWidth() end
    if type(baseWidth) == "number" then fr:SetWidth(crates and 650 or baseWidth) end
    if crates then pane:Show(); Refresh() else pane:Hide() end
    -- les boutons de scan des Writs n'ont pas de sens sur l'onglet Caisses
    if fr.scanBtn then if crates then fr.scanBtn:Hide() else fr.scanBtn:Show() end end
    if fr.quickBtn then if crates then fr.quickBtn:Hide() else fr.quickBtn:Show() end end
    fr.tabWrits:SetAlpha(crates and 0.6 or 1)
    fr.tabCrates:SetAlpha(crates and 1 or 0.6)
end

NS.OnWritsFrameBuilt = function(fr)
    writsFrame = fr
    BuildPane(fr)
    fr.tabWrits = W().MakeButton(fr, 90, 22, "Writs")
    fr.tabWrits:SetPoint("TOPLEFT", fr, "BOTTOMLEFT", 12, 2)
    fr.tabWrits:SetScript("OnClick", function() SetTab(fr, "writs") end)
    fr.tabCrates = W().MakeButton(fr, 90, 22, "Caisses")
    fr.tabCrates:SetPoint("LEFT", fr.tabWrits, "RIGHT", 4, 0)
    fr.tabCrates:SetScript("OnClick", function() SetTab(fr, "crates") end)
    SetTab(fr, "writs")
end

-- mise à jour quand les sacs changent (onglet ouvert)
local ev = CreateFrame("Frame")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("PLAYER_LOGIN")
local refreshQueued = false
ev:SetScript("OnEvent", function(_, event, itemID)
    if event == "PLAYER_LOGIN" then
        C_Timer.After(8, function() if W() then ProbeCrateIDs() end end)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if itemID and pending[itemID] then
            pending[itemID] = nil
            LearnByName(itemID)
            if pane and pane:IsShown() and not refreshQueued then
                refreshQueued = true
                C_Timer.After(0.5, function() refreshQueued = false; Refresh() end)
            end
        end
    elseif pane and pane:IsShown() then
        ScanBags(); for _, r in ipairs(results) do r.owned = bags.labeled[r.crate.label] or 0 end; UpdatePane()
    end
end)

-- /writs caisses : ouvrir directement l'onglet
NS.ShowCratesTab = function()
    if writsFrame then SetTab(writsFrame, "crates") end
end