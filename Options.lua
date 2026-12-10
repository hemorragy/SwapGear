-- ============================================================================
--  SwapGear - OPTIONS
--  Échap > Options > AddOns > SwapGear, ou /sg options.
--  Activer / désactiver chaque module (par personnage) et régler les seuils
--  des Writs (compte).
-- ============================================================================
local ADDON, NS = ...

local panel = CreateFrame("Frame", "SwapGearOptionsPanel")
panel.name = "SwapGear"
panel:Hide()

local function SafeFrame(kind, name, parent, template)
    if template then
        local ok, fr = pcall(CreateFrame, kind, name, parent, template)
        if ok and fr then return fr end
    end
    return CreateFrame(kind, name, parent)
end

-- libellé d'une case à cocher, quel que soit le modèle disponible
local function CheckLabel(cb)
    for _, l in ipairs({ rawget(cb, "Text"), rawget(cb, "text"), cb:GetName() and _G[cb:GetName() .. "Text"] }) do
        if type(l) == "table" and l.SetText then return l end
    end
    local l = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    l:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    return l
end

local built = false
local checks, edits = {}, {}

local function Build()
    built = true
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("SwapGear")
    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText("Modules (réglage propre à ce personnage)")

    local y = -64
    for _, m in ipairs(NS.ModuleList) do
        local cb = SafeFrame("CheckButton", "SwapGearOpt_" .. m.key, panel, "UICheckButtonTemplate")
        cb:SetSize(26, 26)
        cb:SetPoint("TOPLEFT", 16, y)
        local label = CheckLabel(cb)
        label:SetText(m.label .. "  |cff999999" .. m.desc .. "|r")
        cb:SetScript("OnClick", function(self)
            NS.SetEnabled(m.key, self:GetChecked() and true or false)
        end)
        checks[m.key] = cb
        y = y - 30
    end

    local note = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", 20, y - 2)
    note:SetText("LootClickFix : après l'avoir désactivé, un /reload remet le comportement d'origine à coup sûr.")
    y = y - 34

    local wt = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    wt:SetPoint("TOPLEFT", 16, y)
    wt:SetText("Writs : prix maximum (Writ + objet), en pièces d'or. Vide ou 0 = niveau ignoré.")
    y = y - 28

    for _, tier in ipairs({ { "journeyman", "Journeyman" }, { "expert", "Expert" }, { "artisan", "Artisan" } }) do
        local key, label = tier[1], tier[2]
        local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        fs:SetPoint("TOPLEFT", 24, y - 4)
        fs:SetText(label)
        local eb = SafeFrame("EditBox", "SwapGearOpt_writ_" .. key, panel, "InputBoxTemplate")
        eb:SetSize(70, 20)
        eb:SetPoint("TOPLEFT", 130, y)
        eb:SetAutoFocus(false)
        eb:SetNumeric(false)
        local function save(self)
            local txt = (self:GetText() or ""):gsub(",", ".")   -- gsub renvoie 2 valeurs : on garde la 1re
            local v = tonumber(txt)
            NS.WritSettings()[key] = (v and v > 0) and v or 0
            if NS.WritsUpdateUI then NS.WritsUpdateUI() end
        end
        eb:SetScript("OnEnterPressed", function(self) save(self); self:ClearFocus() end)
        eb:SetScript("OnEditFocusLost", save)
        eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        local po = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        po:SetPoint("LEFT", eb, "RIGHT", 6, 0)
        po:SetText("po")
        edits[key] = eb
        y = y - 28
    end

    -- âge maximum des prix Auctionator pour le scan rapide
    do
        local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        fs:SetPoint("TOPLEFT", 24, y - 4)
        fs:SetText("Scan rapide : prix Auctionator acceptés jusqu'à")
        local eb = SafeFrame("EditBox", "SwapGearOpt_writ_atrAge", panel, "InputBoxTemplate")
        eb:SetSize(40, 20)
        eb:SetPoint("LEFT", fs, "RIGHT", 10, 0)
        eb:SetAutoFocus(false)
        local function save(self)
            local v = tonumber(self:GetText() or "")
            NS.WritSettings().atrMaxAge = (v and v >= 0) and math.floor(v) or 1
        end
        eb:SetScript("OnEnterPressed", function(self) save(self); self:ClearFocus() end)
        eb:SetScript("OnEditFocusLost", save)
        eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        local d = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        d:SetPoint("LEFT", eb, "RIGHT", 6, 0)
        d:SetText("jour(s)  (0 = aujourd'hui seulement)")
        edits._atrAge = eb
        y = y - 28
    end

    local useAtr = SafeFrame("CheckButton", "SwapGearOpt_writsAtr", panel, "UICheckButtonTemplate")
    useAtr:SetSize(26, 26)
    useAtr:SetPoint("TOPLEFT", 16, y - 4)
    CheckLabel(useAtr):SetText("Afficher les objets dans Auctionator (Shopping) plutôt que dans l'HV du jeu")
    useAtr:SetScript("OnClick", function(self)
        NS.WritSettings().useAuctionator = self:GetChecked() and true or false
        if NS.WritsUpdateUI then NS.WritsUpdateUI() end
    end)
    checks._writsAtr = useAtr
    y = y - 30

    local auto = SafeFrame("CheckButton", "SwapGearOpt_writsAuto", panel, "UICheckButtonTemplate")
    auto:SetSize(26, 26)
    auto:SetPoint("TOPLEFT", 16, y - 4)
    local al = CheckLabel(auto)
    al:SetText("Ouvrir la fenêtre des Writs avec l'hôtel des ventes (sinon : /writs)")
    auto:SetScript("OnClick", function(self) NS.WritSettings().autoShow = self:GetChecked() and true or false end)
    checks._writsAuto = auto
    y = y - 30

    local skip = SafeFrame("CheckButton", "SwapGearOpt_writsSkip", panel, "UICheckButtonTemplate")
    skip:SetSize(26, 26)
    skip:SetPoint("TOPLEFT", 16, y - 4)
    CheckLabel(skip):SetText("Ignorer les Writs déjà rendues par ce personnage (usage unique depuis le patch 1.60.1)")
    skip:SetScript("OnClick", function(self) NS.WritSettings().skipDone = self:GetChecked() and true or false end)
    checks._writsSkip = skip
end

local function Refresh()
    if not built then Build() end
    for _, m in ipairs(NS.ModuleList) do checks[m.key]:SetChecked(NS.IsEnabled(m.key)) end
    local w = NS.WritSettings()
    for key, eb in pairs(edits) do
        if key == "_atrAge" then
            eb:SetText(tostring(w.atrMaxAge or 1))
        else
            local v = w[key]
            eb:SetText((v and v > 0) and tostring(v) or "")
        end
        eb:SetCursorPosition(0)
    end
    checks._writsAuto:SetChecked(w.autoShow == true)
    checks._writsAtr:SetChecked(w.useAuctionator ~= false)
    checks._writsSkip:SetChecked(w.skipDone ~= false)
end
panel:SetScript("OnShow", Refresh)

-- ----------------------------------------------------------------------------
--  Enregistrement dans les options du jeu (API moderne ou ancienne), sinon
--  fenêtre autonome.
-- ----------------------------------------------------------------------------
local category, standalone

local reg = CreateFrame("Frame")
reg:RegisterEvent("PLAYER_LOGIN")
reg:SetScript("OnEvent", function()
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, "SwapGear")
        if ok and cat then
            category = cat
            pcall(Settings.RegisterAddOnCategory, cat)
            return
        end
    end
    if InterfaceOptions_AddCategory then
        pcall(InterfaceOptions_AddCategory, panel)
        category = panel
    end
end)

function NS.OpenOptions()
    if category and Settings and Settings.OpenToCategory and category.GetID then
        local ok = pcall(Settings.OpenToCategory, category:GetID())
        if ok then return end
    end
    if category == panel and InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)   -- 2 fois : bug connu du client
        return
    end
    -- secours : le panneau dans sa propre fenêtre
    if not standalone then
        standalone = SafeFrame("Frame", "SwapGearOptionsWindow", UIParent, "BackdropTemplate")
        standalone:SetSize(600, 440)
        standalone:SetPoint("CENTER")
        standalone:SetFrameStrata("DIALOG")
        standalone:EnableMouse(true)
        if standalone.SetBackdrop then
            standalone:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true, tileSize = 32, edgeSize = 32,
                insets = { left = 8, right = 8, top = 8, bottom = 8 },
            })
        end
        local close = SafeFrame("Button", nil, standalone, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        close:SetSize(24, 24)
        close:SetScript("OnClick", function() standalone:Hide() end)
        panel:SetParent(standalone)
        panel:SetAllPoints()
        if UISpecialFrames then table.insert(UISpecialFrames, "SwapGearOptionsWindow") end
    end
    standalone:Show()
    panel:Show()
    Refresh()
end