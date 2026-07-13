local addonName, addonTable = ...

local core = CreateFrame("Frame")
core:RegisterEvent("PLAYER_TARGET_CHANGED")
core:RegisterEvent("UNIT_AURA")
core:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
core:RegisterEvent("PLAYER_REGEN_DISABLED")
core:RegisterEvent("PLAYER_REGEN_ENABLED")
core:RegisterEvent("PLAYER_ENTERING_WORLD")
core:RegisterEvent("PLAYER_LOGOUT")

SLASH_AFFLIHELPER1 = "/affli"
SLASH_AFFLIHELPER2 = "/afflihelper"
SlashCmdList.AFFLIHELPER = function(message)
    local command, value = string.match(string.lower(message or ""), "^(%S*)%s*(.*)$")
    local profile = addonTable:GetProfile()
    if command == "lock" then
        profile.locked = true
        addonTable.UI:ApplyProfile()
        print("AffliHelper: frame locked.")
    elseif command == "unlock" then
        profile.locked = false
        addonTable.UI:ApplyProfile()
        local preview = addonTable.Logic:GetKnownSpell("shadowBolt") or addonTable.Logic:GetKnownSpell("lifeTap")
        if preview then addonTable.UI:ShowAction(preview) end
        print("AffliHelper: drag the icon, then use /affli lock.")
    elseif command == "next" then
        profile.showNext = not profile.showNext
        addonTable.Logic:SafeUpdate()
        print("AffliHelper: next action " .. (profile.showNext and "shown." or "hidden."))
    elseif command == "snapshot" then
        profile.snapshots = not profile.snapshots
        addonTable.Logic:SafeUpdate()
        print("AffliHelper: snapshot hints " .. (profile.snapshots and "enabled." or "disabled."))
    elseif command == "aoe" and (value == "auto" or value == "single" or value == "off") then
        profile.aoeMode = value
        addonTable.Logic:SafeUpdate()
        print("AffliHelper: area mode " .. value .. ".")
    elseif command == "filler" and (value == "drain" or value == "bolt") then
        profile.filler = value == "bolt" and "shadowBolt" or "drainLife"
        addonTable.Logic:SafeUpdate()
        print("AffliHelper: filler set to " .. value .. ".")
    elseif command == "scale" and tonumber(value) then
        profile.scale = math.min(2, math.max(0.5, tonumber(value)))
        addonTable.UI:ApplyProfile()
        print("AffliHelper: scale " .. profile.scale .. ".")
    elseif command == "reset" then
        AffliMetricsDB.profile = nil
        addonTable.UI:ApplyProfile()
        print("AffliHelper: settings reset.")
    else
        print("AffliHelper: /affli lock | unlock | next | snapshot | aoe auto|single | filler drain|bolt | scale 0.5-2 | reset")
    end
end

core:SetScript("OnEvent", function(self, event, ...)
    if event == "UNIT_AURA" then
        local unit = ...
        if unit ~= "player" and unit ~= "target" then return end
        addonTable.Logic:SafeUpdate()
    elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        addonTable.Logic:SafeUpdate()
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        addonTable.Targets:HandleCombatLog(...)
        addonTable.Snapshot:HandleCombatLog(...)
        addonTable.Logic:SafeUpdate()
    elseif event == "PLAYER_REGEN_DISABLED" then
        addonTable.Snapshot:StartCombat()
        addonTable.Logic:SafeUpdate()
    elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_LOGOUT" then
        addonTable.Snapshot:StopCombat()
    end
end)
