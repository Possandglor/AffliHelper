local addonName, addonTable = ...
addonTable.UI = {}

local config = addonTable.Config

local function AddBorder(frame, color)
    local border = {}
    local points = {
        { "TOPLEFT", "TOPRIGHT", 0, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, -2 },
        { "TOPLEFT", "BOTTOMLEFT", -2, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 2, 0 },
    }
    for i, point in ipairs(points) do
        local pixel = frame:CreateTexture(nil, "OVERLAY")
        pixel:SetTexture("Interface\\Buttons\\WHITE8X8")
        pixel:SetVertexColor(color[1], color[2], color[3], 1)
        pixel:SetPoint(point[1], frame, point[2], point[3], point[4])
        if i <= 2 then pixel:SetHeight(2) else pixel:SetWidth(2) end
        pixel:Hide()
        border[i] = pixel
    end
    return border
end

local function SetBorder(border, visible)
    for _, pixel in ipairs(border) do
        if visible then pixel:Show() else pixel:Hide() end
    end
end

local main = CreateFrame("Frame", "AffliHelperFrame", UIParent)
main:SetSize(config.frameSize, config.frameSize)
main:SetFrameStrata("MEDIUM")
main:SetMovable(true)
main:EnableMouse(true)
main:RegisterForDrag("LeftButton")
main:SetClampedToScreen(true)
main.icon = main:CreateTexture(nil, "BACKGROUND")
main.icon:SetAllPoints()
main.redBorder = AddBorder(main, { 1, 0.08, 0.08 })
main.greenGlow = AddBorder(main, { 0.15, 1, 0.2 })
main.shardText = main:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
main.shardText:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", -2, 2)
main.shardText:SetJustifyH("RIGHT")
main.shardText:Hide()
main.modeText = main:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
main.modeText:SetPoint("TOPLEFT", main, "TOPLEFT", 2, -2)
main.modeText:Hide()
main:Hide()

local nextFrame = CreateFrame("Frame", "AffliHelperNextFrame", main)
nextFrame:SetSize(config.nextFrameSize, config.nextFrameSize)
nextFrame:SetPoint("LEFT", main, "RIGHT", 5, 0)
nextFrame.icon = nextFrame:CreateTexture(nil, "BACKGROUND")
nextFrame.icon:SetAllPoints()
nextFrame:Hide()

function addonTable.UI:ShowAction(spellID, alert, shardCount, mode, targetCount)
    local _, _, icon = GetSpellInfo(spellID)
    if not icon then self:Hide() return end
    main.icon:SetTexture(icon)
    SetBorder(main.redBorder, alert == "red")
    SetBorder(main.greenGlow, alert == "green")
    if shardCount then
        main.shardText:SetText(shardCount .. " / 30")
        main.shardText:Show()
    else
        main.shardText:Hide()
    end
    if mode and mode ~= "single" then
        main.modeText:SetText((mode == "aoe" and "AoE" or "x") .. (targetCount or ""))
        main.modeText:Show()
    else
        main.modeText:Hide()
    end
    main:Show()
end

function addonTable.UI:ShowNext(spellID)
    if not addonTable:GetProfile().showNext then nextFrame:Hide() return end
    local _, _, icon = GetSpellInfo(spellID)
    if icon then nextFrame.icon:SetTexture(icon); nextFrame:Show() else nextFrame:Hide() end
end

function addonTable.UI:HideNext()
    nextFrame:Hide()
end

function addonTable.UI:Hide()
    main:Hide()
    self:HideNext()
end

function addonTable.UI:ApplyProfile()
    local profile = addonTable:GetProfile()
    main:ClearAllPoints()
    main:SetPoint(profile.point, UIParent, profile.relativePoint, profile.x, profile.y)
    main:SetScale(profile.scale)
    main:EnableMouse(not profile.locked)
end

main:SetScript("OnDragStart", function(self)
    if not addonTable:GetProfile().locked then self:StartMoving() end
end)
main:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relativePoint, x, y = self:GetPoint(1)
    local profile = addonTable:GetProfile()
    profile.point, profile.relativePoint, profile.x, profile.y = point, relativePoint, math.floor(x + 0.5), math.floor(y + 0.5)
end)

addonTable.UI:ApplyProfile()
