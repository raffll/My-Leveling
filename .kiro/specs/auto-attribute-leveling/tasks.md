# Tasks

## Task 1: Create omwscripts registration file

- [x] Create `AutoLeveling.omwscripts` with `PLAYER: scripts/autoLeveling/player.lua`

**Requirements:** N/A (infrastructure)

---

## Task 2: Create l10n localization file

- [x] Create `l10n/AutoLeveling/en.yaml` with settings page labels

**Requirements:** Req 5 (Configurable Progression Rate)

---

## Task 3: Implement settings registration

- [x] Register settings page "AutoLeveling" via `I.Settings.registerPage`
- [x] Register settings group with `skillUpsPerAttributePoint` (integer, default 2, min 1, max 10)
- [x] Read setting value via `storage.playerSection("SettingsAutoLeveling")`

**Requirements:** Req 5

---

## Task 4: Implement state initialization and persistence

- [x] Initialize `attrProgress` table (one float per attribute, default 0.0)
- [x] Initialize `skillDebt` table (one integer per skill, default 0)
- [x] Implement `onSave` returning both tables
- [x] Implement `onLoad` restoring both tables (or initializing to defaults if nil)
- [x] Gate initialization behind `Player.isCharGenFinished(self)`

**Requirements:** Req 6

---

## Task 5: Implement SkillLevelUpHandler

- [x] Register handler via `I.SkillProgression.addSkillLevelUpHandler`
- [x] Set `options.levelUpAttribute = nil` and `options.levelUpAttributeIncreaseValue = nil` to prevent vanilla accumulation
- [x] Leave `options.levelUpProgress` and `options.skillIncreaseValue` unchanged
- [x] Return nil (not false) to allow default handler to proceed

**Requirements:** Req 7

---

## Task 6: Implement attribute progress accumulation

- [x] On non-jail skill level-up with debt = 0: add `1 / skillUpsPerAttributePoint` to governing attribute's progress
- [x] When progress >= 1.0: increment attribute `.base` by 1, subtract 1.0 from progress
- [x] Cap attribute at 100, discard progress when capped
- [x] Handle `skillUpsPerAttributePoint = 1` (immediate +1)
- [x] All skill types (major/minor/misc) contribute equally

**Requirements:** Req 2, Req 8

---

## Task 7: Implement jail debt system

- [x] On jail source: increment `skillDebt[skillid]` by absolute decrease value
- [x] On non-jail source with debt > 0: decrement debt, skip attribute progress, set `options.levelUpProgress = nil`
- [x] On non-jail source with debt = 0: process normally

**Requirements:** Req 2 (criteria 6-8)

---

## Task 8: Implement level-up window suppression

- [x] In `UiModeChanged` handler: when `data.newMode == "LevelUp"`, call `I.UI.removeMode("LevelUp")`

**Requirements:** Req 1

---

## Task 9: Implement sleep detection and auto level-up

- [x] In `UiModeChanged` handler: detect sleep completion (`data.oldMode` is "Rest" or "RestBed" and `data.newMode` is not a sleep mode)
- [x] On sleep completion: check if `levelStat.progress >= iLevelUpTotal`
- [x] Grant exactly one level per sleep (preserve excess progress for next sleep)

**Requirements:** Req 3, Req 9

---

## Task 10: Implement level-up sequence

- [x] Increment `levelStat.current` by 1
- [x] Subtract `iLevelUpTotal` from `levelStat.progress` (clamp to 0)
- [x] Clear all `skillIncreasesForAttribute` counters to 0
- [x] Increase Luck by 1 (capped at 100)
- [x] Calculate retroactive health and apply
- [x] Play triumph music
- [x] Show interactive message with dream text + level number + "Luck +1"

**Requirements:** Req 3, Req 4, Req 11

---

## Task 11: Implement retroactive health formula

- [x] Formula: `(strength.base + endurance.base) / 2 + (currentLevel - 1) * endurance.base * fLevelUpHealthEndMult`
- [x] Set `health.base` to calculated value
- [x] Add difference to `health.current` (no full-heal)
- [x] Allow health to decrease if formula yields lower value

**Requirements:** Req 4

---

## Task 12: Implement storage write for future HUD

- [x] Write `attrProgress` values to `storage.playerSection` with keys `"attrProgress_{attributeId}"`
- [x] Update storage after each attribute progress change

**Requirements:** Req 12
