# Contributing to SideBuffs

## Local Testing in WoW Forever
- Run `.\tools\release.ps1 -SyncOnly` to copy `SideBuffs/` straight into your local WoW Forever `Interface\AddOns\SideBuffs\` folder.
- Type `/reload` in-game to pick up Lua, `.toc`, or `Icon.tga` changes (only a brand-new addon folder requires relogging).
- Check BugSack after `/reload` and verify `/sb`, `/sb config`, and `/sb debug`.

## Automated Checks & Offline Tests
Run from the repo root (Lua 5.1 or LuaJIT — no WoW install required):
- `luajit tools/check_packaging.lua` — validates `.toc` invariants, Lua 5.1 syntax, no legacy `UnitBuff`/`GetSpellInfo` calls, `Icon.tga` 64x64 32-bit TGA header, `CHANGELOG.md` order/tags, and GitHub Actions workflows.
- `luajit tools/test_sidebuffs.lua` — runs the full offline mock suite (Druid, Mage, Priest, rank/reagent/downrank logic, combat secrecy cache, combat lockdown fallbacks, zero Blizzard frame taint, options & slash commands).

## Key Invariants
- **Zero taint:** Never write fields onto Blizzard unit frames (`PlayerFrame`, `CompactUnitFrame*`, `PartyFrame`). Store overlays in addon-local tables and parent both secure buttons and fallback icons to `UIParent`.
- **Forbidden & secret safety:** Guard all frame hook callbacks with `IsForbidden()`, and keep all `C_UnitAuras` reads, field accesses, `issecretvalue` checks, and `UnitClass` lookups inside `pcall`.
- **Changelog format:** Keep `CHANGELOG.md` newest-first (`## x.y.z (YYYY-MM-DD)`). You can stage upcoming bullets under `## Unreleased` above the top version heading; the release automation promotes it automatically.

## Releasing (Zero-Touch)
Either option bumps `SideBuffs.toc`, updates `CHANGELOG.md`, runs all checks/tests, tags `main`, builds `SideBuffs-vX.Y.Z.zip`, creates the GitHub Release, and uploads to CurseForge (with full versioned `CHANGELOG.md` via `curl --form-string`):

1. **One-click in GitHub Actions UI:** Go to **Actions → Release → Run workflow**, choose `patch` / `minor` / `major` (or an explicit version), and click **Run workflow**.
2. **One command locally:** Run `.\tools\release.ps1 patch` (or `minor`, `major`, `1.2.0`; add `-DryRun` to preview first). This also syncs `SideBuffs/` into your local WoW Forever `AddOns` folder.

Never rewrite or delete a pushed release tag if something fails—fix the issue and release a patch version instead.
