local addonName, addonTable = ...
addonTable.Snapshot = { corruption = nil, recommendationAt = nil, activeDots = {}, combatStartedAt = nil }

local snapshot, spells = addonTable.Snapshot, addonTable.Spells

local function EnsureDB()
    AffliMetricsDB = AffliMetricsDB or { sessions = {} }
    AffliMetricsDB.sessions = AffliMetricsDB.sessions or {}
end

local function CurrentStats()
    -- These are percentage damage buffs that can be observed on the player in 3.3.5.
    -- New effects can be added here without changing the snapshot algorithm.
    local modifiers = { [57933] = 1.15, [26297] = 1.20 }
    local multiplier = 1
    for i = 1, 40 do
        local name = UnitBuff("player", i)
        if not name then break end
        for spellID, value in pairs(modifiers) do
            if name == GetSpellInfo(spellID) then multiplier = multiplier * value end
        end
    end
    return {
        crit = GetSpellCritChance(6) or 0,
        power = GetSpellBonusDamage(6) or 0,
        modifier = multiplier,
    }
end

function snapshot:StartCombat()
    EnsureDB()
    self.combatStartedAt = GetTime()
    self.activeDots = {}
    addonTable.Targets:Reset()
    self.session = { started = time(), duration = 0, dotUptime = {}, earlyRefreshes = 0, procReactionMS = {} }
end

function snapshot:StopCombat()
    if not self.session then return end
    local elapsed = math.max(0.01, GetTime() - self.combatStartedAt)
    self.session.duration = elapsed
    for spellID, state in pairs(self.activeDots) do
        if state.appliedAt then state.total = state.total + (GetTime() - state.appliedAt) end
    end
    for spellID, state in pairs(self.activeDots) do self.session.dotUptime[spellID] = math.min(100, (state.total or 0) / elapsed * 100) end
    table.insert(AffliMetricsDB.sessions, self.session)
    self.session, self.combatStartedAt = nil, nil
end

function snapshot:RecordCorruption()
    self.corruption = CurrentStats()
    if self.recommendationAt and self.session then
        table.insert(self.session.procReactionMS, math.floor((GetTime() - self.recommendationAt) * 1000))
    end
    self.recommendationAt = nil
end

function snapshot:ShouldRefreshCorruption()
    if not self.corruption or not addonTable.Logic:HasAura("target", spells.corruption, "HARMFUL|PLAYER") then return false end
    local now = CurrentStats()
    local oldPotential = self.corruption.power * (1 + self.corruption.crit / 100) * self.corruption.modifier
    local newPotential = now.power * (1 + now.crit / 100) * now.modifier
    return newPotential >= oldPotential * (1 + addonTable:GetProfile().snapshotGainPercent / 100)
end

function snapshot:MarkRecommendationShown()
    if not self.recommendationAt then self.recommendationAt = GetTime() end
end

function snapshot:TrackDot(spellID, event)
    if not self.session then return end
    local state = self.activeDots[spellID] or { total = 0 }
    self.activeDots[spellID] = state
    if event == "SPELL_AURA_APPLIED" then
        state.appliedAt = GetTime()
    elseif event == "SPELL_AURA_REFRESH" then
        if state.appliedAt then self.session.earlyRefreshes = self.session.earlyRefreshes + 1 end
    elseif event == "SPELL_AURA_REMOVED" and state.appliedAt then
        state.total = state.total + GetTime() - state.appliedAt
        state.appliedAt = nil
    end
end

function snapshot:HandleCombatLog(...)
    local _, event, _, sourceGUID, _, _, _, destGUID, _, _, _, spellID = ...
    if sourceGUID ~= UnitGUID("player") then return end
    if event == "SPELL_CAST_SUCCESS" and spellID == addonTable.Logic:GetKnownSpell("corruption") then self:RecordCorruption() end
    local corruption = addonTable.Logic:GetKnownSpell("corruption")
    local unstableAffliction = addonTable.Logic:GetKnownSpell("unstableAffliction")
    local curseOfAgony = addonTable.Logic:GetKnownSpell("curseOfAgony")
    if destGUID == UnitGUID("target") and (spellID == corruption or spellID == unstableAffliction or spellID == curseOfAgony) then
        self:TrackDot(spellID, event)
    end
end
