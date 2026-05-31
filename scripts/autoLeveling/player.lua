local self = require("openmw.self")
local core = require("openmw.core")
local types = require("openmw.types")
local ui = require("openmw.ui")
local ambient = require("openmw.ambient")
local storage = require("openmw.storage")
local I = require("openmw.interfaces")

local Actor = types.Actor
local Player = types.Player
local Skill = core.stats.Skill

local TRIUMPH_MUSIC = "Music/Special/MW_Triumph.mp3"

local attrProgress = {}
local skillDebt = {}
local initialized = false

local function getSetting(key)
    local section = storage.playerSection("SettingsAutoLeveling")
    return section:get(key)
end

local function initState()
    for _, attr in ipairs(core.stats.Attribute.records) do
        if not attrProgress[attr.id] then
            attrProgress[attr.id] = 0
        end
    end
    for _, skill in ipairs(Skill.records) do
        if not skillDebt[skill.id] then
            skillDebt[skill.id] = 0
        end
    end
end

local function applyAttributeProgress(attrId, amount)
    if not attrId or amount <= 0 then return end

    local attr = Actor.stats.attributes[attrId](self)
    if attr.base >= 100 then
        attrProgress[attrId] = 0
        return
    end

    attrProgress[attrId] = attrProgress[attrId] + amount

    while attrProgress[attrId] >= 1.0 and attr.base < 100 do
        attrProgress[attrId] = attrProgress[attrId] - 1.0
        attr.base = attr.base + 1
        local record = core.stats.Attribute.record(attrId)
        ui.showMessage("Your " .. record.name .. " attribute increased to " .. tostring(attr.base) .. ".")
    end

    if attr.base >= 100 then
        attrProgress[attrId] = 0
    end
end

local function getRetroactiveHealth(level)
    local strength = Actor.stats.attributes.strength(self).base
    local endurance = Actor.stats.attributes.endurance(self).base
    local mult = core.getGMST("fLevelUpHealthEndMult")
    return (strength + endurance) / 2 + (level - 1) * endurance * mult
end

local function getDreamText(level)
    local key = "Level_Up_Level" .. tostring(level)
    local text = core.getGMST(key)
    if not text or text == "" then
        text = core.getGMST("Level_Up_Default")
    end
    return text or ""
end

local function doLevelUp()
    local levelStat = Actor.stats.level(self)
    local total = core.getGMST("iLevelUpTotal")

    if levelStat.progress < total then return end

    levelStat.progress = levelStat.progress - total
    if levelStat.progress < 0 then levelStat.progress = 0 end

    levelStat.current = levelStat.current + 1

    for _, attr in ipairs(core.stats.Attribute.records) do
        levelStat.skillIncreasesForAttribute[attr.id] = 0
    end

    local luck = Actor.stats.attributes.luck(self)
    if luck.base < 100 then
        luck.base = luck.base + 1
    end

    local oldHealthBase = Actor.stats.dynamic.health(self).base
    local newHealthBase = getRetroactiveHealth(levelStat.current)
    local diff = newHealthBase - oldHealthBase
    Actor.stats.dynamic.health(self).base = newHealthBase
    Actor.stats.dynamic.health(self).current = Actor.stats.dynamic.health(self).current + diff

    ambient.streamMusic(TRIUMPH_MUSIC)

    local dreamText = getDreamText(levelStat.current)
    local message = dreamText .. "\n\n"
        .. "You are now level " .. tostring(levelStat.current) .. ".\n"
        .. "Luck +1"

    I.UI.showInteractiveMessage(message)
end

I.SkillProgression.addSkillLevelUpHandler(function(skillid, source, options)
    if not initialized then return end

    if source == I.SkillProgression.SKILL_INCREASE_SOURCES.Jail then
        local decrease = math.abs(options.skillIncreaseValue or 1)
        skillDebt[skillid] = (skillDebt[skillid] or 0) + decrease
        options.levelUpAttribute = nil
        options.levelUpAttributeIncreaseValue = nil
        return
    end

    if (skillDebt[skillid] or 0) > 0 then
        skillDebt[skillid] = skillDebt[skillid] - 1
        options.levelUpAttribute = nil
        options.levelUpAttributeIncreaseValue = nil
        options.levelUpProgress = nil
        return
    end

    local skillRecord = Skill.record(skillid)
    local govAttr = skillRecord.attribute
    local rate = 1 / getSetting("skillUpsPerAttributePoint")
    applyAttributeProgress(govAttr, rate)

    options.levelUpAttribute = nil
    options.levelUpAttributeIncreaseValue = nil
end)

local function onUpdate()
    if not initialized and Player.isCharGenFinished(self) then
        initState()
        initialized = true
    end
end

local function uiModeChanged(data)
    if not initialized then return end

    if data.newMode == "LevelUp" then
        I.UI.removeMode("LevelUp")
        return
    end

    local sleepModes = { Rest = true, RestBed = true }
    if sleepModes[data.oldMode] and not sleepModes[data.newMode] then
        doLevelUp()
    end
end

local function onSave()
    return {
        attrProgress = attrProgress,
        skillDebt = skillDebt,
    }
end

local function onLoad(data)
    if data then
        attrProgress = data.attrProgress or {}
        skillDebt = data.skillDebt or {}
    else
        attrProgress = {}
        skillDebt = {}
    end
    initState()
    initialized = true
end

I.Settings.registerPage({
    key = "AutoLeveling",
    l10n = "AutoLeveling",
    name = "Auto Leveling",
    description = "Automatic attribute progression on skill level-up.",
})

I.Settings.registerGroup({
    key = "SettingsAutoLeveling",
    page = "AutoLeveling",
    l10n = "AutoLeveling",
    name = "Progression",
    description = "",
    permanentStorage = false,
    settings = {
        {
            key = "skillUpsPerAttributePoint",
            renderer = "number",
            argument = { integer = true, min = 1, max = 10 },
            name = "Skill-ups per attribute point",
            description = "How many skill level-ups in a governing attribute's skills are needed to grant +1 to that attribute. Lower = faster growth.",
            default = 3,
        },
    },
})

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
    },
    eventHandlers = {
        UiModeChanged = uiModeChanged,
    },
}
