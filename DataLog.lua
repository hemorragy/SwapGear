-- ============================================================================
--  SwapGear - DataLog (enregistreur de données en instance)
--  Ne fait rien d'autre qu'écrire ce que le jeu laisse voir, pour préparer
--  la détection des boss (SwapGear, MarkTrack) :
--    - entrée / sortie d'instance, carte, sous-zones, position si lisible ;
--    - début / fin de rencontre (ENCOUNTER_START / END, BOSS_KILL) ;
--    - cadres de boss (boss1..5), cible, survol, barres de nom : nom, GUID,
--      type de créature, classification... et ce qui est « secret » ;
--    - entrée / sortie de combat avec ce qui est visible à ce moment ;
--    - cris et emotes des boss ; morts (journal de combat, si autorisé) ;
--    - boss déjà tués (sauvegarde de raid) ; pistage actif.
--  Tout part dans SwapGearLogDB (fichier WTF/Account/<compte>/SavedVariables/
--  SwapGear.lua), écrit par le jeu à la déconnexion ou au /reload.
--  Actif seulement en instance (raid et donjon), désactivé par défaut :
--  /sglog on (ou la case dans les options).
-- ============================================================================
local ADDON, NS = ...

local MAX_LINES = 12000        -- par session
local MAX_SESSIONS = 15
local MAX_UNITS = 600          -- créatures différentes par session

local function Print(...) NS.Print("DataLog", ...) end
local function On() return NS.IsEnabled("datalog") end

-- ----------------------------------------------------------------------------
--  Valeurs secrètes : on ne doit ni les comparer, ni les concaténer
-- ----------------------------------------------------------------------------
local function IsSecret(v) return issecretvalue and issecretvalue(v) or false end
local function V(v)
    if IsSecret(v) then return "<secret>" end
    if v == nil then return "nil" end
    local ok, s = pcall(tostring, v)
    return ok and s or "<?>"
end
-- appel protégé qui renvoie TOUTES les valeurs (ou "<absent>" / "<erreur>")
local function Pass(ok, ...)
    if not ok then return "<erreur>" end
    return ...
end
local function Call(fn, ...)
    if not fn then return "<absent>" end
    return Pass(pcall(fn, ...))
end

local function NpcID(guid)
    if not guid or IsSecret(guid) or type(guid) ~= "string" then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
    return nil
end

-- ----------------------------------------------------------------------------
--  Session
-- ----------------------------------------------------------------------------
local cur            -- session en cours (nil hors instance)
local seenUnits, seenYells, nDeaths = {}, {}, 0
local t0 = 0
local cleuOK          -- le journal de combat est-il autorisé ?

local function Line(fmt, ...)
    if not cur then return end
    if #cur.lines >= MAX_LINES then
        if not cur.full then cur.full = true; cur.lines[#cur.lines + 1] = "!! limite de lignes atteinte" end
        return
    end
    local ok, txt = pcall(string.format, fmt, ...)
    cur.lines[#cur.lines + 1] = ("%7.1f %s"):format(GetTime() - t0, ok and txt or ("<format> " .. tostring(fmt)))
end

local function Where()
    local mapID = Call(C_Map and C_Map.GetBestMapForUnit, "player")
    local x, y = "?", "?"
    if type(mapID) == "number" and C_Map.GetPlayerMapPosition then
        local pos = Call(C_Map.GetPlayerMapPosition, mapID, "player")
        if type(pos) == "table" or type(pos) == "userdata" then
            local px, py = Call(pos.GetXY, pos)
            if type(px) == "number" and not IsSecret(px) then x, y = ("%.3f"):format(px), ("%.3f"):format(py) end
        else
            x = V(pos)
        end
    end
    return ("map=%s zone=%s sub=%s mini=%s pos=%s,%s"):format(V(mapID), V(Call(GetRealZoneText)),
        V(Call(GetSubZoneText)), V(Call(GetMinimapZoneText)), x, y)
end

local function Tracking()
    if not (C_Minimap and C_Minimap.GetNumTrackingTypes) then return "?" end
    local act = {}
    for i = 1, (Call(C_Minimap.GetNumTrackingTypes) or 0) do
        local info = Call(C_Minimap.GetTrackingInfo, i)
        if type(info) == "table" and not IsSecret(info.active) and info.active then act[#act + 1] = V(info.name) end
    end
    return #act > 0 and table.concat(act, ", ") or "aucun"
end

-- tout ce qu'on peut lire sur une unité, et ce qui est secret
local function DescribeUnit(unit)
    if not UnitExists(unit) then return nil end
    local guid = Call(UnitGUID, unit)
    local name = Call(UnitName, unit)
    local fields = {
        "name=" .. V(name),
        "npc=" .. V(NpcID(guid) or (IsSecret(guid) and guid) or "-"),
        "type=" .. V(Call(UnitCreatureType, unit)),
        "fam=" .. V(Call(UnitCreatureFamily, unit)),
        "class=" .. V(Call(UnitClassification, unit)),
        "lvl=" .. V(Call(UnitLevel, unit)),
        "hpmax=" .. V(Call(UnitHealthMax, unit)),
        "enemy=" .. V(Call(UnitCanAttack, "player", unit)),
        "player=" .. V(Call(UnitIsPlayer, unit)),
    }
    local secrets = {}
    for _, f in ipairs(fields) do if f:find("<secret>", 1, true) then secrets[#secrets + 1] = f:match("^(%w+)=") end end
    return table.concat(fields, " "), guid, name, secrets
end

-- une fois par créature et par session (sauf boss : à chaque fois)
local function LogUnit(src, unit, always)
    if not cur then return end
    local desc, guid, name, secrets = DescribeUnit(unit)
    if not desc then return end
    local isPlayer = Call(UnitIsPlayer, unit)
    if not IsSecret(isPlayer) and isPlayer == true then return end
    local key = NpcID(guid) or ((not IsSecret(name)) and name) or nil
    if not always then
        if key then
            if seenUnits[key] then return end
            seenUnits[key] = true
            cur.nUnits = (cur.nUnits or 0) + 1
            if cur.nUnits > MAX_UNITS then return end
        else
            -- tout est secret : on ne garde qu'un exemple par source et par sous-zone
            local k = src .. "|" .. V(Call(GetSubZoneText))
            if seenUnits[k] then return end
            seenUnits[k] = true
        end
    end
    Line("UNIT %s %s%s sub=%s", src, desc, #secrets > 0 and (" SECRETS=" .. table.concat(secrets, ",")) or "",
        V(Call(GetSubZoneText)))
end

local function BossFrames(tag)
    local any = false
    for i = 1, 5 do
        if UnitExists("boss" .. i) then any = true; LogUnit(tag .. ":boss" .. i, "boss" .. i, true) end
    end
    return any
end

-- sauvegarde du raid : boss déjà tués dans CETTE instance
local function LockInfo(tag)
    local left, prev, total, done = Call(GetInstanceLockTimeRemaining)
    Line("LOCK %s restant=%s précédente=%s boss=%s/%s", tag, V(left), V(prev), V(done), V(total))
    if type(total) == "number" and GetInstanceLockTimeRemainingEncounter then
        for i = 1, total do
            local bname, _, killed = Call(GetInstanceLockTimeRemainingEncounter, i)
            Line("LOCK   %d %s tué=%s", i, V(bname), V(killed))
        end
    end
end

local function SavedList()
    local n = Call(GetNumSavedInstances)
    if type(n) ~= "number" then Line("SAVED GetNumSavedInstances=%s", V(n)) return end
    local myName = Call(GetInstanceInfo)
    for i = 1, n do
        local name, id, reset, diff, locked, ext, _, isRaid, maxP, diffName, numEnc, progress = Call(GetSavedInstanceInfo, i)
        if not IsSecret(name) and not IsSecret(myName) and name == myName then
            Line("SAVED %s id=%s diff=%s(%s) locked=%s boss=%s/%s reset=%s", V(name), V(id), V(diffName), V(diff),
                V(locked), V(progress), V(numEnc), V(reset))
            if type(numEnc) == "number" and GetSavedInstanceEncounterInfo then
                for j = 1, numEnc do
                    local bname, _, killed = Call(GetSavedInstanceEncounterInfo, i, j)
                    Line("SAVED   %d %s tué=%s", j, V(bname), V(killed))
                end
            end
        end
    end
end

local function StartSession()
    SwapGearLogDB = SwapGearLogDB or {}
    SwapGearLogDB.sessions = SwapGearLogDB.sessions or {}
    local name, itype, diff, diffName, maxP, _, _, instID = Call(GetInstanceInfo)
    local _, class = UnitClass("player")
    cur = {
        date = date("%Y-%m-%d %H:%M"), char = V(UnitName("player")) .. "-" .. V(GetRealmName and GetRealmName()),
        class = class, instance = V(name), instanceID = V(instID), type = V(itype), difficulty = V(diffName),
        version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "?",
        lines = {},
    }
    table.insert(SwapGearLogDB.sessions, cur)
    while #SwapGearLogDB.sessions > MAX_SESSIONS do table.remove(SwapGearLogDB.sessions, 1) end
    wipe(seenUnits); wipe(seenYells); nDeaths = 0
    t0 = GetTime()
    Line("ENTER %s instID=%s type=%s diff=%s(%s) max=%s", V(name), V(instID), V(itype), V(diffName), V(diff), V(maxP))
    Line("WHERE %s", Where())
    Line("TRACK %s", Tracking())
    Line("API issecretvalue=%s", tostring(issecretvalue ~= nil))
    LockInfo("entrée")
    if RequestRaidInfo then pcall(RequestRaidInfo) end
    Print(("enregistrement en cours dans %s (rien à faire ; /sglog pour l'état)."):format(V(name)))
end

local function EndSession(reason)
    if not cur then return end
    Line("LEAVE %s (%d lignes, %d créatures)", reason or "", #cur.lines, cur.nUnits or 0)
    cur = nil
end

local function CheckInstance()
    if not On() then EndSession("module désactivé") return end
    local inInst, itype = IsInInstance()
    local want = inInst and (itype == "raid" or itype == "party")
    if want then
        local _, _, _, _, _, _, _, instID = GetInstanceInfo()
        if cur and cur.instanceID ~= V(instID) then EndSession("autre instance") end
        if not cur then StartSession() end
    else
        EndSession("sortie")
    end
end

-- ----------------------------------------------------------------------------
--  Événements
-- ----------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local EVENTS = {
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
    "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "INSTANCE_ENCOUNTER_ENGAGE_UNIT",
    "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
    "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_MONSTER_SAY", "RAID_BOSS_EMOTE", "RAID_BOSS_WHISPER",
    "UPDATE_INSTANCE_INFO", "MINIMAP_UPDATE_TRACKING", "SCENARIO_CRITERIA_UPDATE",
}
for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
-- Le journal de combat n'est PAS écouté : sur ce client, s'y abonner peut
-- être interdit aux addons et déclencher la fenêtre « SwapGear a été bloqué ».
cleuOK = false

local lastSaved, lastTrack, lastSub = 0, nil, nil

local handlers = {}

handlers.ENCOUNTER_START = function(id, name, diff, size)
    Line("ENCOUNTER_START id=%s name=%s diff=%s size=%s", V(id), V(name), V(diff), V(size))
    Line("WHERE %s", Where())
    C_Timer.After(1, function() BossFrames("encounter") end)
end
handlers.ENCOUNTER_END = function(id, name, diff, size, success)
    Line("ENCOUNTER_END id=%s name=%s diff=%s size=%s success=%s", V(id), V(name), V(diff), V(size), V(success))
    C_Timer.After(3, function()
        LockInfo("après rencontre")
        if RequestRaidInfo then pcall(RequestRaidInfo) end
    end)
end
handlers.BOSS_KILL = function(id, name) Line("BOSS_KILL id=%s name=%s", V(id), V(name)) end
handlers.INSTANCE_ENCOUNTER_ENGAGE_UNIT = function() Line("ENGAGE_UNIT"); BossFrames("engage") end

handlers.PLAYER_TARGET_CHANGED = function() LogUnit("target", "target") end
handlers.UPDATE_MOUSEOVER_UNIT = function() LogUnit("mouseover", "mouseover") end
handlers.NAME_PLATE_UNIT_ADDED = function(unit) if unit then LogUnit("plate", unit) end end

handlers.PLAYER_REGEN_DISABLED = function()
    local boss = BossFrames("combat")
    local d = DescribeUnit("target")
    Line("COMBAT_START boss=%s target=[%s] %s", tostring(boss), d or "aucune", Where())
end
handlers.PLAYER_REGEN_ENABLED = function() Line("COMBAT_END sub=%s", V(Call(GetSubZoneText))) end
handlers.PLAYER_DEAD = function() Line("PLAYER_DEAD %s", Where()) end
handlers.PLAYER_ALIVE = function() Line("PLAYER_ALIVE %s track=%s", Where(), Tracking()) end
handlers.PLAYER_UNGHOST = function() Line("PLAYER_UNGHOST %s track=%s", Where(), Tracking()) end

local function Yell(kind)
    return function(text, sender)
        local key = (not IsSecret(text)) and (text .. "|" .. V(sender)) or nil
        if key then
            if seenYells[key] then return end
            seenYells[key] = true
        end
        Line("%s from=%s text=%s", kind, V(sender), V(text))
    end
end
handlers.CHAT_MSG_MONSTER_YELL = Yell("YELL")
handlers.CHAT_MSG_MONSTER_EMOTE = Yell("EMOTE")
handlers.CHAT_MSG_MONSTER_SAY = Yell("SAY")
handlers.RAID_BOSS_EMOTE = Yell("BOSS_EMOTE")
handlers.RAID_BOSS_WHISPER = Yell("BOSS_WHISPER")

handlers.UPDATE_INSTANCE_INFO = function()
    if GetTime() - lastSaved < 20 then return end
    lastSaved = GetTime()
    SavedList()
end
handlers.MINIMAP_UPDATE_TRACKING = function()
    local t = Tracking()
    if t ~= lastTrack then lastTrack = t; Line("TRACK %s", t) end
end
handlers.SCENARIO_CRITERIA_UPDATE = function(id) Line("SCENARIO_CRITERIA %s", V(id)) end

handlers.COMBAT_LOG_EVENT_UNFILTERED = function()
    if not CombatLogGetCurrentEventInfo then return end
    local ok, _, sub, _, _, _, _, _, dguid, dname, dflags = pcall(CombatLogGetCurrentEventInfo)
    if not ok then
        if not cur.cleuErr then cur.cleuErr = true; Line("CLEU lecture impossible") end
        return
    end
    if IsSecret(sub) then
        if not cur.cleuSecret then cur.cleuSecret = true; Line("CLEU sous-événement secret") end
        return
    end
    if sub ~= "UNIT_DIED" then return end
    if NpcID(dguid) == nil and not IsSecret(dguid) then return end     -- joueurs, familiers
    nDeaths = nDeaths + 1
    if nDeaths > 400 then return end
    Line("DIED name=%s npc=%s", V(dname), V(NpcID(dguid) or dguid))
end

local function ZoneChange(event)
    if not cur then return end
    local sub = V(Call(GetSubZoneText))
    if sub ~= lastSub or event == "ZONE_CHANGED_NEW_AREA" then
        lastSub = sub
        Line("%s %s", event, Where())
    end
end

ev:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        local ok, err = pcall(CheckInstance)
        if not ok then Print("erreur :", tostring(err)) end
    end
    if not cur then return end
    local h = handlers[event]
    local ok, err
    if h then
        ok, err = pcall(h, ...)
    elseif event:find("^ZONE_CHANGED") then
        ok, err = pcall(ZoneChange, event)
    else
        ok = true
    end
    if not ok then Line("ERREUR %s : %s", event, tostring(err)) end
end)

NS.OnToggle("datalog", function(on)
    CheckInstance()
    Print(on and "activé : enregistrement automatique en raid et en donjon." or "désactivé.")
end)

-- ----------------------------------------------------------------------------
--  /sglog [on|off|clear|mark texte]
-- ----------------------------------------------------------------------------
SLASH_SWAPGEARLOG1 = "/sglog"
SlashCmdList.SWAPGEARLOG = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, rest = msg:match("^(%S*)%s*(.*)$")
    cmd = (cmd or ""):lower()
    if cmd == "on" then
        NS.SetEnabled("datalog", true)
    elseif cmd == "off" then
        NS.SetEnabled("datalog", false)
    elseif cmd == "clear" then
        EndSession("effacé")
        SwapGearLogDB = { sessions = {} }
        Print("journal effacé.")
        CheckInstance()
    elseif cmd == "mark" or cmd == "note" then
        if cur then Line("NOTE %s | %s", rest, Where()); Print("note ajoutée.") else Print("pas d'enregistrement en cours.") end
    else
        local n = SwapGearLogDB and SwapGearLogDB.sessions and #SwapGearLogDB.sessions or 0
        Print(("module %s · %s · %d session(s) gardée(s)."):format(On() and "|cff00ff00activé|r" or "|cffff4444désactivé|r",
            cur and ("enregistre %s : %d lignes, %d créatures"):format(cur.instance, #cur.lines, cur.nUnits or 0) or "hors instance",
            n))
        Print("/sglog on|off · /sglog note <texte> (repère, ex. « pull Lucifron ») · /sglog clear. "
            .. "Le fichier est écrit au /reload ou à la déconnexion : WTF/Account/<compte>/SavedVariables/SwapGear.lua")
    end
end