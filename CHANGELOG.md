# Changelog

All notable changes to **SideBuffs** are documented in this file.

## 1.0.0

- Initial release for World of Warcraft: Forever (Interface `16001`).
- Added declarative multi-class buff tracking for **Druids** (Mark/Gift of the Wild, Thorns), **Mages** (Arcane Intellect/Brilliance), and **Priests** (Power Word: Fortitude/Prayer, Divine Spirit/Prayer, Shadow Protection/Prayer — Shadow off by default).
- Added class-based mana eligibility filtering so Bear/Cat Druids remain eligible for Intellect and Spirit while Warriors and Rogues are skipped.
- Added smart raid subgroup threshold switching (`groupMinMissing`, default `3`) with Left-click / Right-click primary and secondary spell binding.
- Added single-pass secret-safe `C_UnitAuras` engine with GUID-keyed combat secrecy cache, periodic pruning, and per-refresh-pass unit memoization.
- Added zero-taint side-anchored `SecureActionButtonTemplate` overlays supporting CompactRaid, CompactParty, Party, and Player frames with automatic combat fallback and post-combat handoff.
- Added Blizzard Settings canvas options panel and `/sb` (`/sidebuffs`) slash commands.
