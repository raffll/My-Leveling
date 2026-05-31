# Analysis Findings — AutoLeveling

Tracks issues found during code analysis to prevent circular re-discovery.

## Dead Code (Fixed)

- **`writeStorage()` function and `STORAGE_KEY` constant** — writes `attrProgress` to `storage.playerSection("autoLevelingState")` but nothing ever reads from that storage section. The script uses `onSave`/`onLoad` for persistence. **REMOVED.**
- **`NPC` local variable** — `local NPC = types.NPC` assigned but never referenced. **REMOVED.**

## Naming Issues (Fixed)

- **`STORAGE_KEY`** — UPPER_SNAKE_CASE violates camelCase convention. **REMOVED** with dead code.
- **`end_`** in `getRetroactiveHealth` — underscore suffix to avoid keyword collision. **RENAMED** to `endurance`.
- **`skillid`** parameter in SkillLevelUpHandler — engine callback signature, cosmetic only. Left as-is.

## Confirmed By-Design (Do Not Re-Report)

- One level-up per sleep session — player must sleep multiple times for multiple levels. Intentional pacing.
- Retroactive health formula uses current `.base` Str/End — health adjusts whenever these attributes change, not just on level-up. Intentional retroactive health design.
- `permanentStorage = false` on settings group — OpenMW handles per-save persistence automatically.
- `options.levelUpProgress` left untouched in normal branch — vanilla level progress still accumulates to trigger `doLevelUp`. Intentional.
- `skillIncreasesForAttribute` reset on level-up — correct cleanup since vanilla level-up screen is bypassed.
- Changing `skillUpsPerAttributePoint` mid-session — no retroactive recalculation, fractional progress carries over naturally. Correct.
- `onLoad` with `data = nil` — correctly resets state for new games or saves predating the mod.
- ESP file is a TES3 header-only binary — MO2 marker file, no MWScript content needed.

## Missing (Noted)

- No README for the standalone mod.
- Settings page `description` is hardcoded in Lua, not in l10n YAML (minor inconsistency).
