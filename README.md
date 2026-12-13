# SideBuffs

Clickable missing-buff icons anchored cleanly beside Blizzard raid, party, and player frames for **World of Warcraft: Forever** (Interface `16001`).

Built for **Druids**, **Mages**, and **Priests** with zero Blizzard frame taint, full WoW Forever 1.60.1 secret-value safety, and seamless combat fallback handoff.

## Screenshots

| Party & Raid Frames (Mark + Tank Thorns) | Solo Player Frame (Mark + Self Thorns) |
| :---: | :---: |
| ![Party & Raid Frames](media/party-raid-frames.png) | ![Solo Player Frame](media/solo-player-frame.png) |

## Features

- **Smart Raid & Party Placement (`placement = "auto"`)**:
  - In raids and multi-column layouts, automatically tucks compact `16px` `SecureActionButtonTemplate` icons inside the `BOTTOMRIGHT` corner of each unit's own frame (clearing visible power bars) so icons never overlap neighboring raid columns.
  - In 5-man parties and on solo `PlayerFrame`, places `20px` icons cleanly beside the frame (`right` or `left` side) — never covering health bars or tainting Blizzard unit frames.
- **Smart Raid Group-Buff Switching & Visual Badges**:
  - Solo and 5-man parties always default to the single-target buff.
  - In raids, automatically switches to the group buff (**Left-click: Group**, **Right-click: Single**) only when at least `groupMinMissing` (default `3`) eligible living players in range within that raid subgroup need the buff; otherwise **Left-click: Single**, **Right-click: Group**.
  - Group casts show a cyan border and gold missing-count badge; missing reagents show a red `!` badge; out-of-range allies desaturate and dim (`0.45` alpha) with a muted gray border.
- **Percentage Expiry Warnings (`10%` Default)**:
  - Automatically surfaces buffs with `<= 10%` duration remaining slightly faded (`0.65` alpha) with an amber border and countdown text (or optionally `<= N` seconds via `/sb warn`).
- **Smart Class & Role Filtering**:
  - Mana buffs (**Arcane Intellect**, **Divine Spirit**) filter by unit class (`UnitClass`), so Bear/Cat Druids stay eligible while Warriors and Rogues are automatically skipped and never inflate raid subgroup missing counts.
  - **Thorns** defaults to assigned tanks (`TANK` role or raid `MAINTANK`) when any tank is set in your group, and falls back to yourself when solo or no tank role is assigned.
- **WoW Forever 1.60.1 Combat Safety**:
  - All `C_UnitAuras` reads, field accesses, range checks, and comparisons run inside `pcall` with a GUID-keyed combat secrecy cache (preserving `duration` and `expirationTime`).
  - If a buff drops or expires mid-combat while the secure button is hidden, a non-secure visual indicator appears in the exact same spot and swaps seamlessly to the clickable secure button on `PLAYER_REGEN_ENABLED`.
- **Zero-Overhead Architecture**:
  - Single-pass aura scanner with per-refresh memoization (walks a unit's auras at most once per pass even with multiple tracked Priest buffs).
  - Zero `OnUpdate` loops; coalesced event refreshes, parent-synced frame strata/level, `ActionButtonUseKeyDown`-aware click registration, and a dual-rate ticker (`2.0s` idle expiry watch / `0.75s` active) that stops completely when idle.
  - Complete no-op on non-buffing classes (Warrior, Rogue, Hunter, Warlock, Paladin, Shaman).
- **In-Game Options Panel & Slash Commands**: Native Retail/Forever `Settings` canvas panel plus full `/sb` and `/sidebuffs` CLI control.

## Supported Classes & Default Rules

| Class | Buff ID | Single Spell | Group Spell (Raid) | Eligibility | Default |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Druid** | `mark` | Mark of the Wild (`1126`) | Gift of the Wild (`21849`) | All living allies | ON |
| **Druid** | `thorns` | Thorns (`467`) | — | Tanks if assigned, else self (`default`) | ON |
| **Mage** | `intellect` | Arcane Intellect (`1459`) | Arcane Brilliance (`23028`) | Mana classes (incl. Bear/Cat Druids) | ON |
| **Mage** | `armor` | Molten / Mage / Ice / Frost Armor | — | Self only (any active armor satisfies) | ON |
| **Priest** | `fortitude` | Power Word: Fortitude (`1243`) | Prayer of Fortitude (`21562`) | All living allies | ON |
| **Priest** | `spirit` | Divine Spirit (`14752`) | Prayer of Spirit (`27681`) | Mana classes (incl. Bear/Cat Druids) | ON |
| **Priest** | `shadow` | Shadow Protection (`976`) | Prayer of Shadow Protection (`27683`) | All living allies | OFF |
| **Priest** | `innerfire` | Inner Fire (`588`) | — | Self only | ON |
| **Priest** | `shadowform` | Shadowform (`15473`) | — | Self only (auto-hidden if unknown) | ON |

## Slash Commands

Use `/sb` or `/sidebuffs`:

- `/sb` — print current status
- `/sb help` — list available commands
- `/sb config` or `/sb options` — open the Blizzard Settings panel
- `/sb on` | `/sb off` — enable or disable SideBuffs
- `/sb placement auto|inside|side` — `auto` places inside raid frames and outside party/solo frames (default `auto`)
- `/sb corner br|bl|tr` — set inside-frame anchor corner (`BOTTOMRIGHT`, `BOTTOMLEFT`, `TOPRIGHT`)
- `/sb raidsize <10-32>` — set inside-raid icon size in pixels (default `16`)
- `/sb insideoffset <x> <y>` — set inside-frame corner inset (default `2 2`, range `-200..200`)
- `/sb side left` | `/sb side right` — anchor outside icons on the left or right edge of frames (default `right`)
- `/sb offset <x> <y>` — set outward horizontal gap `x` and vertical nudge `y` for outside raid/party frames (default `3 0`, range `-200..200`)
- `/sb playeroffset <x> <y>` — set outward horizontal gap `x` and vertical nudge `y` for solo `PlayerFrame` (default `4 0`, range `-200..200`)
- `/sb size <12-36>` — set outside icon size in pixels (default `20`)
- `/sb groupmin <1-5>` — set raid subgroup missing threshold for group buffs (default `3`)
- `/sb buff <id> on|off` — toggle a tracked buff (e.g. `/sb buff shadow on`)
- `/sb thorns default|tanks|self|everyone|off` — set Druid Thorns targeting mode
- `/sb armor auto|molten|mage|ice|frost` — set preferred Mage Armor for left-click (any active armor hides the icon)
- `/sb click on|off` — toggle click-to-cast secure buttons
- `/sb player on|off` — toggle icon beside solo `PlayerFrame` (auto-hides whenever a Compact Party/Raid frame already displays you)
- `/sb warnpct <0-50>` — warn when `<= N%` duration remains (default `10`, `0` = off)
- `/sb warn <0-1800>` — also show expiring buffs with `<= N` seconds remaining (or pass `<0-50>%`, `0` = off)
- `/sb debug` — print live tracked frame and button state
- `/sb reset` — reset all settings to defaults

## Installation

1. Download the latest `SideBuffs-x.y.z.zip` from Releases (or CurseForge).
2. Extract the `SideBuffs` folder into your WoW Forever AddOns directory:
   ```text
   World of Warcraft/_forever_/Interface/AddOns/SideBuffs/
   ```
3. Confirm `SideBuffs.toc` is directly inside `Interface/AddOns/SideBuffs/`.
4. Launch World of Warcraft: Forever and type `/sb help` or open **Options -> AddOns -> SideBuffs**.

## License

MIT License — see [LICENSE](LICENSE).
