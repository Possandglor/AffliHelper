local addonName, addonTable = ...

-- The combat log sees enemies even when nameplates are disabled.  Entries expire
-- quickly, so a dead or escaped enemy does not keep the addon in an AoE mode.
addonTable.Targets = { enemies = {}, ttl = 8 }

function addonTable.Targets:Reset()
    self.enemies = {}
end

function addonTable.Targets:Touch(guid)
    if guid and guid ~= UnitGUID("player") then self.enemies[guid] = GetTime() end
end

function addonTable.Targets:HandleCombatLog(...)
    local _, _, _, sourceGUID, _, sourceFlags, _, destGUID, _, _, _ = ...
    local playerGUID = UnitGUID("player")
    if sourceGUID == playerGUID then
        self:Touch(destGUID)
    elseif destGUID == playerGUID and sourceFlags and bit and COMBATLOG_OBJECT_REACTION_HOSTILE
        and bit.band(sourceFlags, COMBATLOG_OBJECT_REACTION_HOSTILE) ~= 0 then
        self:Touch(sourceGUID)
    end
end

function addonTable.Targets:Count()
    local now, count = GetTime(), 0
    for guid, seenAt in pairs(self.enemies) do
        if now - seenAt > self.ttl then self.enemies[guid] = nil else count = count + 1 end
    end
    return count
end

function addonTable.Targets:GetMode()
    local profile, count = addonTable:GetProfile(), self:Count()
    if profile.aoeMode == "single" or profile.aoeMode == "off" then return "single", count end
    if count >= profile.aoeTargets then return "aoe", count end
    if count >= profile.cleaveTargets then return "cleave", count end
    return "single", count
end
