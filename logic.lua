local addonName, addonTable = ...
addonTable.Logic = {}

local spells, config = addonTable.Spells, addonTable.Config

function addonTable.Logic:GetKnownSpell(key)
    local ranks = addonTable.SpellRanks[key]
    if not ranks then return spells[key] end
    if type(IsSpellKnown) == "function" then
        for i = #ranks, 1, -1 do
            if IsSpellKnown(ranks[i]) then return ranks[i] end
        end
    end

    -- Some 3.3.5 clients do not report all ranks consistently through
    -- IsSpellKnown.  The spellbook is the authoritative fallback.
    local wantedName = GetSpellInfo(ranks[1])
    if wantedName and GetSpellBookItemName and GetSpellBookItemInfo then
        for slot = 1, 200 do
            local name = GetSpellBookItemName(slot, BOOKTYPE_SPELL)
            if name == wantedName then
                local spellType, spellID = GetSpellBookItemInfo(slot, BOOKTYPE_SPELL)
                if spellType == "SPELL" and spellID then return spellID end
            end
        end
    end
    return nil
end

local function SpellName(spellID)
    return GetSpellInfo(spellID)
end

local function AuraRemaining(unit, spellID, filter)
    local wanted = SpellName(spellID)
    if not wanted then return nil end
    for i = 1, 40 do
        local name, _, _, _, _, duration, expires, caster = UnitAura(unit, i, filter)
        if not name then break end
        if name == wanted and (not filter or not string.find(filter, "PLAYER") or caster == "player") then
            return math.max(0, (expires or 0) - GetTime()), duration or 0
        end
    end
    return nil
end

function addonTable.Logic:HasAura(unit, spellID, filter)
    return AuraRemaining(unit, spellID, filter) ~= nil
end

function addonTable.Logic:HasLifeTapGlyph()
    if not GetGlyphSocketInfo then return false end
    for socket = 1, 6 do
        local enabled, _, glyphSpellID = GetGlyphSocketInfo(socket)
        if enabled and glyphSpellID == spells.glyphLifeTap then return true end
    end
    return false
end

function addonTable.Logic:GetHauntRefreshTime()
    local _, _, _, castMS = GetSpellInfo(spells.haunt)
    local _, _, _, latency = GetNetStats()
    return (castMS or 1500) / 1000 + (latency or 0) / 1000 + config.hauntTravelPadding
end

function addonTable.Logic:IsReady(spellID)
    local start, duration = GetSpellCooldown(spellID)
    return not start or start == 0 or duration == 0
end

function addonTable.Logic:GetAlert(spellID)
    if not spellID then return nil end
    local usable, noMana = IsUsableSpell(spellID)
    if noMana then return "red" end
    local name = SpellName(spellID)
    if name and IsSpellInRange and IsSpellInRange(name, "target") == 0 then return "red" end
    return nil
end

function addonTable.Logic:GetNextAction()
    local target = "target"
    local ua, agony, corruption = self:GetKnownSpell("unstableAffliction"), self:GetKnownSpell("curseOfAgony"), self:GetKnownSpell("corruption")
    if ua and not self:HasAura(target, ua, "HARMFUL|PLAYER") then return ua end
    if agony and not self:HasAura(target, agony, "HARMFUL|PLAYER") then return agony end
    if corruption and not self:HasAura(target, corruption, "HARMFUL|PLAYER") then return corruption end
    return nil
end

function addonTable.Logic:GetAreaAction(mode)
    local corruption, seed = self:GetKnownSpell("corruption"), self:GetKnownSpell("seedOfCorruption")
    if mode == "cleave" and corruption and not self:HasAura("target", corruption, "HARMFUL|PLAYER") then return corruption end
    if seed then return seed end
    return nil
end

function addonTable.Logic:Update()
    local target = "target"
    if not UnitExists(target) or not UnitCanAttack("player", target) or UnitIsDead(target) then
        addonTable.UI:Hide()
        return
    end

    local action
    local mode, targetCount = addonTable.Targets:GetMode()
    local lifeTap, haunt = self:GetKnownSpell("lifeTap"), self:GetKnownSpell("haunt")
    local glyphRemaining = AuraRemaining("player", spells.glyphLifeTapBuff, "HELPFUL")
    if lifeTap and (UnitMana("player") / math.max(1, UnitManaMax("player")) < 0.15
        or (self:HasLifeTapGlyph() and (not glyphRemaining or glyphRemaining < config.lifeTapRefreshTime))) then
        action = lifeTap
    else
        local hauntRemaining = haunt and AuraRemaining(target, haunt, "HARMFUL|PLAYER")
        if haunt and (not hauntRemaining or hauntRemaining <= self:GetHauntRefreshTime()) then
            action = haunt
        else
            if mode ~= "single" then action = self:GetAreaAction(mode) end
            action = action or self:GetNextAction()
            if not action then
                local drainSoul = self:GetKnownSpell("drainSoul")
                if drainSoul and UnitHealth(target) / math.max(1, UnitHealthMax(target)) <= 0.25 then
                    action = drainSoul
                else
                    local shadowBolt, drainLife = self:GetKnownSpell("shadowBolt"), self:GetKnownSpell("drainLife")
                    if addonTable:GetProfile().filler == "shadowBolt" or self:HasAura("player", spells.shadowTrance, "HELPFUL") then
                        action = shadowBolt or drainLife
                    else
                        action = drainLife or shadowBolt
                    end
                end
            end
        end
    end

    -- Do not make the display disappear because a low-level spell is missing.
    -- A known filler is always preferred; this final guard only protects UI state.
    action = action or self:GetKnownSpell("drainLife") or self:GetKnownSpell("shadowBolt")
    if not action then addonTable.UI:Hide() return end
    local alert = self:GetAlert(action)
    if addonTable:GetProfile().snapshots and addonTable.Snapshot and addonTable.Snapshot:ShouldRefreshCorruption() then
        action = self:GetKnownSpell("corruption")
        alert = "green"
        addonTable.Snapshot:MarkRecommendationShown()
    end
    local shards
    if action == self:GetKnownSpell("drainSoul") then shards = GetItemCount(6265, false) end
    addonTable.UI:ShowAction(action, alert, shards, mode, targetCount)

    local nextAction = self:GetNextAction()
    if nextAction and nextAction ~= action then addonTable.UI:ShowNext(nextAction) else addonTable.UI:HideNext() end
end

function addonTable.Logic:SafeUpdate()
    local ok, message = xpcall(function() self:Update() end, function(errorMessage) return errorMessage end)
    if not ok then
        self:ShowCompatibilityAction()
        if not self.lastError or self.lastError ~= message then
            self.lastError = message
            print("AffliHelper error: " .. tostring(message))
        end
    end
end

-- Minimal 3.3.5-compatible priority path.  It is only used if an optional API
-- from the full rules engine is absent on a custom client; DoTs must never be
-- replaced by a blind filler recommendation.
function addonTable.Logic:ShowCompatibilityAction()
    if not UnitExists("target") or not UnitCanAttack("player", "target") or UnitIsDead("target") then
        addonTable.UI:Hide()
        return
    end

    local function HasDebuff(spellID)
        local wanted = GetSpellInfo(spellID)
        for index = 1, 40 do
            local name = UnitDebuff("target", index, "PLAYER")
            if not name then break end
            if name == wanted then return true end
        end
        return false
    end

    local ua, agony, corruption = self:GetKnownSpell("unstableAffliction"), self:GetKnownSpell("curseOfAgony"), self:GetKnownSpell("corruption")
    local action
    if ua and not HasDebuff(ua) then action = ua
    elseif agony and not HasDebuff(agony) then action = agony
    elseif corruption and not HasDebuff(corruption) then action = corruption
    else
        local shadowTrance = GetSpellInfo(spells.shadowTrance)
        local hasTrance = shadowTrance and UnitBuff("player", shadowTrance)
        action = hasTrance and self:GetKnownSpell("shadowBolt") or self:GetKnownSpell("drainLife")
        action = action or self:GetKnownSpell("shadowBolt")
    end
    if action then addonTable.UI:ShowAction(action) else addonTable.UI:Hide() end
end
