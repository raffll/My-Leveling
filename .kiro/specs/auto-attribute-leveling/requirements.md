# Requirements Document

## Introduction

A new OpenMW Lua mod that replaces the vanilla level-up window with automatic attribute progression. Instead of accumulating skill increases toward multipliers and manually picking 3 attributes on level-up, attributes increase incrementally each time a governed skill levels up — mirroring how skills themselves progress through use. The vanilla level-up window is suppressed entirely. Level increments and health gains happen automatically when the player rests after reaching the required skill-up threshold. The progression rate is tuned to approximate vanilla's average attribute growth over a playthrough.

## Vanilla Mechanics Reference

- 10 major/minor skill level-ups trigger a level-up (GMST `iLevelUpTotal`).
- Each skill is governed by one attribute (`Skill.record(id).attribute`).
- On level-up, the player picks 3 attributes. Each gets a multiplier (x1–x5) based on how many skill increases occurred in skills governed by that attribute (GMSTs `iLevelUp01Mult` through `iLevelUp10Mult`).
- Default multiplier table: 1–4 increases → x2, 5–7 → x3, 8–9 → x4, 10+ → x5.
- Health gain on level-up: `endurance.base * fLevelUpHealthEndMult` (default 0.1).
- Attributes capped at 100.

## Equivalent Progression Math

In vanilla optimal play, a focused player gets ~x5 on one attribute and ~x2–x3 on two others per level, averaging ~9–11 total attribute points per level across 10 skill-ups. With the auto-leveling system, each skill level-up grants a fractional attribute point to its governing attribute. A configurable ratio (`skillUpsPerAttributePoint`, default 2) controls the rate: every N skill level-ups in skills governed by an attribute grants +1 to that attribute. At default (2), 10 skill-ups yield ~5 attribute points distributed across governing attributes — slightly below vanilla optimal but above vanilla average play.

## Glossary

- **Auto_Leveler** — The player-script subsystem that intercepts skill level-ups, accumulates fractional attribute progress, applies attribute increases, and handles automatic level-up.
- **Attribute_Progress** — A per-attribute fractional accumulator (0.0 to < 1.0) tracking partial progress toward the next +1 attribute point.
- **Governing_Attribute** — The attribute associated with a skill via `Skill.record(skillid).attribute`.
- **Level_Trigger** — The moment when `levelStat.progress >= iLevelUpTotal` and the player rests, causing an automatic level increment.
- **Health_Gain** — The automatic health increase applied on level-up, calculated as `endurance.base * fLevelUpHealthEndMult`.
- **Skill_Ups_Per_Attribute_Point** — The configurable number of skill level-ups in a governing attribute's skills required to grant +1 to that attribute (default: 2).

## Requirements

### Requirement 1: Suppress Vanilla Level-Up Window

**User Story:** As a player, I want the vanilla level-up window to never appear, so that leveling is handled entirely by the automatic system.

#### Acceptance Criteria

1. WHEN the UI mode changes to "LevelUp", THE Auto_Leveler SHALL immediately call `interfaces.UI.removeMode("LevelUp")` to dismiss the window.
2. THE Auto_Leveler SHALL suppress the level-up window regardless of how it was triggered (rest, console, or other mods).
3. THE Auto_Leveler SHALL not use `registerWindow` to override the level-up window.

### Requirement 2: Automatic Attribute Increase on Skill Level-Up

**User Story:** As a player, I want my attributes to increase automatically when I level up skills, so that attribute growth is tied directly to skill usage without manual selection.

#### Acceptance Criteria

1. WHEN a skill levels up (via any source: Usage, Trainer, Book), THE Auto_Leveler SHALL add `1 / skillUpsPerAttributePoint` to the Attribute_Progress for the skill's Governing_Attribute.
2. WHEN Attribute_Progress for any attribute reaches or exceeds 1.0, THE Auto_Leveler SHALL increase that attribute's `.base` by 1 (floored integer) and subtract 1.0 from the Attribute_Progress.
3. THE Auto_Leveler SHALL not increase an attribute's `.base` beyond 100.
4. WHEN an attribute is already at 100, THE Auto_Leveler SHALL discard any further Attribute_Progress for that attribute (progress does not accumulate past the cap).
5. THE Auto_Leveler SHALL handle the case where `skillUpsPerAttributePoint` is 1 (every skill-up grants +1 immediately) without accumulating fractional progress.
6. WHEN the skill level-up source is "jail" (skill decrease), THE Auto_Leveler SHALL not add Attribute_Progress for the governing attribute and SHALL instead increment a per-skill debt counter by the absolute value of the skill decrease (typically 1).
7. WHEN a skill levels up (source is not "jail") AND that skill has a debt counter greater than 0, THE Auto_Leveler SHALL decrement the debt counter by 1, SHALL not add Attribute_Progress for the governing attribute, and SHALL set `options.levelUpProgress = nil` to prevent level progress for that skill-up.
8. WHEN a skill levels up (source is not "jail") AND that skill has a debt counter of 0, THE Auto_Leveler SHALL process the skill-up normally (add Attribute_Progress and allow level progress).

### Requirement 3: Level Progress and Automatic Level-Up

**User Story:** As a player, I want my character to level up automatically when I rest after reaching the skill-up threshold, so that the level increment happens without a manual window.

#### Acceptance Criteria

1. THE Auto_Leveler SHALL allow the vanilla `levelUpProgress` accumulation to proceed normally (major/minor skill-ups still add to `levelStat.progress`).
2. WHEN `levelStat.progress >= iLevelUpTotal` AND the player finishes resting (detected via UiModeChanged from a rest/sleep mode), THE Auto_Leveler SHALL trigger the level-up sequence.
3. THE level-up sequence SHALL: increment `levelStat.current` by 1, add health via the retroactive formula (Requirement 4), increase Luck by 1 (Requirement 11), subtract `iLevelUpTotal` from `levelStat.progress` (clamped to minimum 0), clear all `skillIncreasesForAttribute` counters to 0, play triumph music, and show the level-up message.
4. THE Auto_Leveler SHALL grant exactly one level per sleep session. IF `levelStat.progress >= iLevelUpTotal` still holds after the level-up, the remaining progress SHALL be preserved and the player must sleep again to gain the next level.
5. THE Auto_Leveler SHALL play triumph music and show a localized level-up message when a level is gained.

### Requirement 4: Retroactive Health Gain Calculation

**User Story:** As a player, I want my health to increase on level-up based on my current endurance, and I want past levels to be retroactively recalculated so that early endurance investment is never wasted.

#### Acceptance Criteria

1. WHEN a level-up occurs, THE Auto_Leveler SHALL recalculate total health from scratch using the retroactive formula: `base health = (strength.base + endurance.base) / 2 + (currentLevel - 1) * endurance.base * fLevelUpHealthEndMult`.
2. THE Auto_Leveler SHALL set `health.base` to the retroactively calculated value.
3. THE Auto_Leveler SHALL add the difference between the new `health.base` and the old `health.base` to `health.current` (so the player gains the health immediately without full-healing).
4. THE retroactive formula SHALL use the player's current `endurance.base` and `strength.base` at the moment of level-up, reflecting any attribute increases gained during the current or previous levels.
5. IF the retroactively calculated health is lower than the current `health.base` (e.g. due to endurance loss from jail), THE Auto_Leveler SHALL still set `health.base` to the calculated value (health can decrease).

### Requirement 5: Configurable Progression Rate

**User Story:** As a player, I want to adjust how quickly attributes grow relative to skill increases, so that I can tune the difficulty to my preference.

#### Acceptance Criteria

1. THE Config SHALL expose a `skillUpsPerAttributePoint` value (integer, default: 2, minimum: 1, maximum: 10).
2. THE Settings_System SHALL register `skillUpsPerAttributePoint` as a setting changeable via the OpenMW settings UI.
3. WHEN `skillUpsPerAttributePoint` changes mid-session, THE Auto_Leveler SHALL apply the new rate to all future skill level-ups without retroactively adjusting existing Attribute_Progress values.
4. THE effective attribute gain per skill level-up SHALL be exactly `1 / skillUpsPerAttributePoint` added to the governing attribute's progress.

### Requirement 6: Persistence (Save/Load)

**User Story:** As a player, I want my fractional attribute progress to persist across saves, so that partial progress is not lost.

#### Acceptance Criteria

1. WHEN the game is saved, THE Auto_Leveler SHALL persist the Attribute_Progress table (one float per attribute) and the per-skill debt counters in the `onSave` return data.
2. WHEN a saved game is loaded with persisted data, THE Auto_Leveler SHALL restore each attribute's fractional progress and each skill's debt counter from the saved values.
3. WHEN a saved game is loaded without persisted data (save predates the mod), THE Auto_Leveler SHALL initialize all Attribute_Progress values to 0.0 and all debt counters to 0.
4. THE Auto_Leveler SHALL persist and restore using attribute IDs as keys (e.g. "strength", "intelligence") and skill IDs as keys (e.g. "longblade", "destruction") to remain stable across config changes.

### Requirement 7: SkillLevelUpHandler Integration

**User Story:** As a mod system, I want the auto-leveling to integrate cleanly with OpenMW's SkillProgression interface, so that other mods' handlers are not disrupted.

#### Acceptance Criteria

1. THE Auto_Leveler SHALL register a `SkillLevelUpHandler` that processes attribute progress accumulation.
2. THE handler SHALL allow the skill level-up to proceed normally (return nil, not false) so that the default handler still increments the skill, plays sounds, and shows messages.
3. THE handler SHALL set `options.levelUpAttribute = nil` and `options.levelUpAttributeIncreaseValue = nil` to prevent the vanilla handler from accumulating `skillIncreasesForAttribute` (since the auto-leveler manages attribute growth directly).
4. THE handler SHALL leave `options.levelUpProgress` unchanged so that vanilla level progress tracking continues.
5. THE handler SHALL leave `options.skillIncreaseValue` unchanged so that the skill itself still levels up normally.

### Requirement 8: Misc Skill Contribution

**User Story:** As a player, I want miscellaneous skill increases to also contribute to attribute growth, so that all skill usage is rewarded.

#### Acceptance Criteria

1. WHEN a miscellaneous skill (not major or minor) levels up, THE Auto_Leveler SHALL add Attribute_Progress to the governing attribute at the same rate as major/minor skills (`1 / skillUpsPerAttributePoint`).
2. THE Auto_Leveler SHALL not distinguish between major, minor, and miscellaneous skills for attribute progress purposes — all skill level-ups contribute equally.

### Requirement 9: Level-Up Detection via Sleep

**User Story:** As a player, I want the automatic level-up to trigger only when I sleep (not wait), because leveling requires dreams — matching the vanilla lore justification.

#### Acceptance Criteria

1. THE Auto_Leveler SHALL detect sleep completion by monitoring `UiModeChanged` events where `data.oldMode` is a sleep-related mode ("Rest", "RestBed") and `data.newMode` is nil or a non-rest mode.
2. WHEN sleep completes AND `levelStat.progress >= iLevelUpTotal`, THE Auto_Leveler SHALL execute the level-up sequence.
3. WHEN sleep completes AND `levelStat.progress < iLevelUpTotal`, THE Auto_Leveler SHALL not execute any level-up logic.
4. THE Auto_Leveler SHALL not trigger level-ups during waiting (only sleeping/resting in a bed or wilderness rest counts).
5. THE Auto_Leveler SHALL not trigger level-ups during gameplay, in menus, or mid-combat.

### Requirement 10: Compatibility with Stat Capping

**User Story:** As a user of the Stats & Potions Limit mod, I want the auto-leveling system to respect the attribute cap from that mod if both are active.

#### Acceptance Criteria

1. BEFORE increasing an attribute's `.base`, THE Auto_Leveler SHALL check whether the attribute is already at or above 100 and skip the increase if so.
2. THE Auto_Leveler SHALL not directly reference or depend on the Stats & Potions Limit mod — compatibility is achieved by both mods operating on the same underlying attribute `.base` values.
3. IF another mod reduces an attribute below 100 after it was capped, THE Auto_Leveler SHALL resume accumulating progress for that attribute normally.

### Requirement 11: Level-Up Message, Sound, and Luck

**User Story:** As a player, I want to see a dream message, hear music, and receive +1 Luck when I gain a level, so that the event feels meaningful and Luck (which has no governing skills) still progresses.

#### Acceptance Criteria

1. WHEN a level-up occurs, THE Auto_Leveler SHALL display a centered interactive message (via `I.UI.showInteractiveMessage`) containing the dream description text for the new level, the new level number, and the Luck increase. The player must dismiss it with an OK button.
2. THE dream description text SHALL be retrieved from the engine's fallback values (`Level_Up_Level{N}` for levels 2–20, `Level_Up_Default` for levels above 20).
3. WHEN a level-up occurs, THE Auto_Leveler SHALL play the triumph music via `ambient.streamMusic("Music/Special/MW_Triumph.mp3")`.
4. WHEN a level-up occurs, THE Auto_Leveler SHALL increase `luck.base` by 1 (capped at 100), since Luck has no governing skills and cannot gain progress through the normal attribute accumulation system.
5. THE interactive message SHALL include the Luck increase notification (e.g. "Luck +1") as part of the displayed text.
6. THE Auto_Leveler SHALL show the vanilla "#{sLevelUpMsg}" message when level progress first reaches the threshold (before sleeping), matching vanilla behavior — this is already handled by the default SkillLevelUpHandler and SHALL not be duplicated.

### Requirement 12: Attribute Progress Display (Optional HUD)

**User Story:** As a player, I want to optionally see my current fractional attribute progress, so that I know how close each attribute is to the next point.

#### Acceptance Criteria

1. THE Auto_Leveler SHALL write current Attribute_Progress values to `storage.playerSection` so that a future HUD element can read them.
2. THE storage keys SHALL follow the pattern `"attrProgress_{attributeId}"` (e.g. `"attrProgress_strength"`).
3. A HUD display for attribute progress is NOT required for the initial version — only the storage write is required to enable future extension.
