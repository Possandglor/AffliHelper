local addonName, addonTable = ...

addonTable.Config = {
    frameSize = 50,
    nextFrameSize = 25,
    xOffset = 0,
    yOffset = -100,
    hauntTravelPadding = 0.15,
    lifeTapRefreshTime = 2,
    snapshotGainPercent = 3,
    spellSchool = 6, -- Shadow
}

addonTable.Spells = {
    lifeTap = 57946,
    haunt = 59164,
    unstableAffliction = 47843,
    curseOfAgony = 47864,
    corruption = 47813,
    drainSoul = 47855,
    drainLife = 47858,
    shadowBolt = 47809,
    seedOfCorruption = 47836,
    shadowTrance = 17941,
    glyphLifeTap = 63320,
    glyphLifeTapBuff = 63321,
}

-- Ordered from the first available rank to the WotLK maximum rank.
-- The rules engine always selects the highest rank that is actually known.
addonTable.SpellRanks = {
    lifeTap = { 1454, 1455, 1456, 11687, 11688, 11689, 27222, 57946 },
    haunt = { 48181, 59164 },
    unstableAffliction = { 30108, 30404, 30405, 47841, 47843 },
    curseOfAgony = { 980, 1014, 6217, 11711, 11712, 11713, 27218, 47863, 47864 },
    corruption = { 172, 6222, 6223, 7648, 11671, 11672, 25311, 27216, 47812, 47813 },
    drainSoul = { 1120, 8288, 8289, 11675, 27217, 47855 },
    drainLife = { 689, 699, 709, 7651, 11699, 11700, 27219, 47857, 47858 },
    shadowBolt = { 686, 695, 705, 1088, 1106, 7641, 11659, 11660, 11661, 25307, 27209, 47808, 47809 },
    seedOfCorruption = { 27243, 47835, 47836 },
}

local defaults = {
    point = "CENTER", relativePoint = "CENTER", x = 0, y = -100,
    scale = 1, locked = false, showNext = true, snapshots = true,
    snapshotGainPercent = 3,
    aoeMode = "auto", cleaveTargets = 2, aoeTargets = 4,
    filler = "drainLife",
}

function addonTable:GetProfile()
    AffliMetricsDB = AffliMetricsDB or {}
    AffliMetricsDB.profile = AffliMetricsDB.profile or {}
    for key, value in pairs(defaults) do
        if AffliMetricsDB.profile[key] == nil then AffliMetricsDB.profile[key] = value end
    end
    return AffliMetricsDB.profile
end
