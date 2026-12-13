# Changelog

All notable changes to **SideBuffs** are documented in this file.

## 1.2.0 (2026-12-12)

- **Priest Self-Buffs (Inner Fire & Shadowform)**: Added self-only tracking for **Inner Fire** (Ranks 1–6: `588`, `7128`, `602`, `1006`, `10951`, `10952`) and **Shadowform** (`15473`), both enabled by default and toggleable via `/sb config` or `/sb buff innerfire|shadowform on|off`. Shadowform automatically stays hidden for Priests who do not know the spell.
- **Mage Armor Self-Buff (Mutually Exclusive)**: Added self-only tracking for **Molten Armor**, **Mage Armor**, **Ice Armor**, and **Frost Armor** (`armor`, ON by default). Any active Mage armor hides the icon; Left-click casts your preferred armor (`auto` picks highest priority known: Molten > Mage > Ice > Frost) and Right-click casts your next known armor. Customize via `/sb config` or `/sb armor auto|molten|mage|ice|frost`.
- **Self-Buff Secure Click Binding**: All self-only buffs (`targetFilter = "self"`) show exclusively on your own frame (solo `PlayerFrame`, party, or raid) and bind secure click attributes directly to `"player"`.

## 1.1.0 (2026-12-08)

- **Auto Inside-Frame Raid Layout**: Added `placement = "auto"` (default), placing compact `16px` icons inside the `BOTTOMRIGHT` corner of each unit's own frame in raids and multi-column layouts (with automatic visible `powerBar` clearance), eliminating neighbor-column overlap while keeping outside `side` placement (`20px`) for 5-man party frames and solo `PlayerFrame`.
- **Reliable Out-of-Range Dimming & Desaturation**: Upgraded range detection (`CheckUnitInRange`) to check `UnitIsVisible`, numeric spellID `C_Spell.IsSpellInRange` (with single-target fallback), `UnitInRange`, and parent frame alpha (`< 0.80`) under secret-value guards. Out-of-range icons drop to `outOfRangeAlpha` (`0.45`), desaturate, and use a muted gray border.
- **Percentage Expiry Warnings**: Added `warnPercent = 10` (default) so buffs with `<= 10%` duration remaining surface slightly faded (`expiringAlpha = 0.65`) with an amber border, countdown text, and `"Expiring ..."` tooltips. Added `aura.duration` caching through combat secrecy and a dual-rate ticker (`2.0s` idle when expiry warnings are enabled, `0.75s` when icons are visible or in combat).
- **Group Buff & Reagent Clarity**: Subgroup group-buff switching is now range-aware for in-range targets (`inRangeMissing >= groupMinMissing`). Group casts display a cyan border and gold missing-count badge, missing reagents display a red `!` badge, and hover tooltips show raid missing/in-range counts.
- **Click, Strata, and Combat Bugfixes**: `RegisterForClicks` now respects `ActionButtonUseKeyDown` (preventing double-fire clicks) and updates on `CVAR_UPDATE`. Icon strata and level sync to each parent frame (`level + 10`) instead of hardcoded `HIGH / 50`.
- **New Options & Slash Commands**: Added Placement, Inside Corner, Raid Inside Size, and Expiry Warning (%) controls to `/sb config`, plus `/sb placement auto|inside|side`, `/sb corner br|bl|tr`, `/sb raidsize <10-32>`, `/sb insideoffset <x> <y>`, `/sb warnpct <0-50>`, and `/sb warn <0-50>%`.

## 1.0.0

- Initial release for World of Warcraft: Forever (Interface `16001`).
- Added declarative multi-class buff tracking for **Druids** (Mark/Gift of the Wild, Thorns), **Mages** (Arcane Intellect/Brilliance), and **Priests** (Power Word: Fortitude/Prayer, Divine Spirit/Prayer, Shadow Protection/Prayer — Shadow off by default).
- Added class-based mana eligibility filtering so Bear/Cat Druids remain eligible for Intellect and Spirit while Warriors and Rogues are skipped.
- Added smart raid subgroup threshold switching (`groupMinMissing`, default `3`) with Left-click / Right-click primary and secondary spell binding.
- Added single-pass secret-safe `C_UnitAuras` engine with GUID-keyed combat secrecy cache, periodic pruning, and per-refresh-pass unit memoization.
- Added zero-taint side-anchored `SecureActionButtonTemplate` overlays supporting CompactRaid, CompactParty, Party, and Player frames with automatic combat fallback and post-combat handoff.
- Added Blizzard Settings canvas options panel and `/sb` (`/sidebuffs`) slash commands.
