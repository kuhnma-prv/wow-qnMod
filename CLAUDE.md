# qn addons for WoW Classic Forever

Repository `D:\Games\dev\wow-qnMod` for **WoW Classic Forever** (flavor wow_classic_beta,
build 1.60.1, `## Interface: 16001`, game type **camelot**, Midnight engine).
Applies to the qn* addons. **Auctionator and Titan* are third-party addons: do not touch, do not include**
(read Titan only as the interface for qnViewPort/qnInventory).

Development language is **English** (code, comments, commit messages, keys of the localization).
Replies to the user are in German.

## Layout

```
AddOns\        all addons of the client; only qn* are in the repository (the rest is excluded via .gitignore)
tests\         test environment (fengari, stub.lua, scenarios per addon)
tools\         developer tools (Get-Screen, Get-WowWindow, New-QnPatterns, New-QnSkinArt)
docs\user\     user documentation: en\ and de\, each README.md (overview) + <Addon>.md per addon
docs\plans\    plans and working notes – always put plans here; content is not in the repository
CHANGELOG.md   changes per release (Keep a Changelog)
.github\       Actions: test.yml (tests + translations), release.yml (ZIP on tag v*)
```

WoW loads the addons through a junction: `…\World of Warcraft\_classic_beta_\Interface\AddOns` →
`D:\Games\dev\wow-qnMod\AddOns`. Paths inside addons (TOC, textures) stay `Interface\AddOns\…`.

Addons in `_retail_`, `_classic_`, `_anniversary_`, `_classic_era_` do not belong to this project:
do not touch them, do not use them as template or source, do not mention them in code.

## Addons

| Addon | Purpose | SavedVariables |
|---|---|---|
| qnCore | main addon + library (global `qnCore`): profiles, settings builder, widgets, automatic bag handling, remembering minimap tracking, objective tracker font below 12 (per profile, `QuestTracker.lua`), page "Profiles" | qnCoreDB (with its own `profiles`), qnCoreCharDB |
| qnThreatMeter | threat meter | qnThreatMeterDB |
| qnNumKeyPad | numpad action bar; gaming mouse (Logitech G502) with button → numpad key assignment, account-wide in `global` (`Mice.lua`, page "Mouse"); page "Mouse Buttons" places spells/macros into the bar's own action slot of each button's numpad key (`MouseActions.lua`, PlaceAction, not in combat); modifier sets: while Ctrl/Alt is held keys 1–12 page to `ctrlPage` (15) / `altPage` (2) via the "page" state driver, CTRL-/ALT- bindings only for keys 1–12; arrow keys and Alt set switched off for now (Sanitize, disabled controls; code stays) | qnNumKeyPadProfiles |
| qnLoadout | sets of qn macros + qnNumKeyPad assignments per class: JSON in `qnLoadout\Sets` (English spell/item names, `Spells.json`/`Items.json` = English name → ID, translated into the client language via `Translate.lua`; item names loaded asynchronously) → `tools\Convert-QnLoadout.ps1` → `Data.lua`; loading only creates/edits macros with prefix `qn` (`EditMacro` keeps bar places, nothing deleted) and places via the global API `qnNumKeyPad` (= its ns); export on the options page + `qnLoadoutDB.exports`, `Convert-QnLoadout.ps1 -Import` writes JSON | qnLoadoutDB |
| qnViewPort | smaller 3D area, border color/pattern, dual-monitor mode; with Titan (OptionalDeps) Titan bars per monitor and tooltips at the monitor edge (`Titan.lua`); bag slot tooltips entirely on the bag's monitor (`Layout.FitToMonitor`, for other bag views `qnViewPort.BagTooltip(tip, owner)`, used by qnInventory); Minimap tooltips (tracking, zone text, mail, calendar, clock) and the tracking menu entirely on the minimap's monitor; opt-in clock window (TimeManagerFrame) below the clock (`SecondScreen.lua`) | qnViewPortDB |
| qnInventory | items/gold per character, tooltip lines; bags/bank/mail views of every character (replicas of Blizzard's windows with character selection, `View*.lua`); with Titan (OptionalDeps) plugins `qnInvBank`/`qnInvGold` (`Titan.lua`, texts from Titan's localization); account bank in `qnInventoryDB.account` (gold always, content at the banker); account-wide options (`qnInventoryDB.options`: other faction in tooltips/views, opt-in), delete character; items marked as unsellable (`Unsellable.lua`: Alt-right-click menu via `HandleModifiedItemClick`, item IDs in `qnInventoryDB.unsellable`, `C_Item.LockItem` while a merchant is open; list `UnsellablePage.lua`; sign on the slots `UnsellableSign.lua`; `UnsellableSort.lua`: "Clean Up Bags" with marked items first – Blizzard's button: own sorting with the game's order derived in `SortOrder.lua` (check: `/qninv sortcheck`), swaps to the final slots, meanwhile `SortPreview.lua` shows the final layout over the open bags; bag menu/fallback: the game sorts, then own swaps; no locks, `SortBags` does not sort reliably with locked items; at a merchant the locks in the sorted bags are suspended while a sorting runs (`ns.SuspendLocks`) and `SortPreview.lua` shields the slots from clicks) | qnInventoryDB |
| qnBuffMod | freely configurable aura windows | qnBuffModDB |
| qnUnitFrames | click casting (like HealBot) on Blizzard's party/raid frames via secure attributes; bindings per profile and class; opt-in range icon right of TargetFrame/FocusFrame (`Range.lua`: icon of the farthest usable harmful spell from the spell book while in its range, auto attack icon in melee range; size/offset per frame in the profile) | qnUnitFramesDB |
| qnTooltip | tooltips: appearance (own backdrop instead of NineSlice), position only on request, unit header lines built from elements (pages "Lines"), health bar, target, item level, IDs | qnTooltipDB |
| qnSkins | artwork around UI elements (skins in `Skins.lua`: panels, 3D figures via `PlayerModel`, textures; own frames in BACKGROUND strata placed by rectangles, never anchored to Blizzard frames); opt-in "Position elements" moves/scales the Edit Mode systems with the **raw widget methods** (the Lua overrides of `EditModeSystemMixin` would run Blizzard code tainted) and re-applies after Blizzard's `SetPoint` (hooksecurefunc), after combat and after the Edit Mode; monitor from `qnCore.Visible` | qnSkinsDB |
| qnGatherer | gathering database (in development, plan `docs\plans\Plan-qnGatherer.md`): every source (own gathering, guild sync, import adapters) hands records to `DB.Ingest(rec, origin)` (`DB.lua`: validation, merging within the radius per kind, rare variants, tombstones, locks); resource keys `o:<objectID>`/`i:<itemID>`/`n:<kind>:<name>` (`Collector.lua`: gathering cast → loot source/first item, skill error → name key, later upgraded via `DB.ReplaceRes`; `Fishing.lua`: catches, learned areas, schools, opt-in sound boost with restore from `global.soundRestore`); display: `Display.lua` (visibility per kind always/profession via `C_SkillInfo`/tracking/never, filters, names, icons; `Display.Refresh` debounced), `WorldMap.lua` (own MapCanvas data provider, pin templates in `WorldMapPins.xml`), `Minimap.lua` (own pins over the minimap, `Minimap.Project` for rotation/shapes/edge); `Options.lua` (pages, `/qngatherer`, `ns.SetOption`/toggles, `ns.Actions`), `Journal.lua` (journal: zones/search, map preview from map art + explored overlays + `Journal.ExtraOverlays` hook for imports, resource rows), `Mini.lua` (info window while fishing/gathering, pinned in `global.windows.mini`), `Import.lua` (adapter registry `Import.Register{key,name,Available,Version,Read}`, merge/replace, auto import, text export "QNG|1", `global.pendingImport` of the offline tool), `ImportGatherMate2.lua`/`ImportGatherTogether.lua` (read the other addons' globals; GatherTogether IDs are object IDs = `o:` keys), `Sync.lua` (guild exchange, prefix "qnGather", fields "~": H hello with digest on GUILD, L/M/ME list and R/D/DE map requests by WHISPER only to members whose hello came through GUILD, B live own nodes; `global.sync.seen` digests per member, own throttle queue, no deletions), `Launcher.lua` (minimap button, `global.launcher`), `Titan.lua` (OptionalDeps); data account-wide in `global`, display settings per profile | qnGathererDB |
| qnMarkers | raid marker bar and opt-in nameplate markers (plan `docs\plans\Plan-qnMarkers.md`). `Plates.lua`: own frame per nameplate as child of the nameplate base frame (never its pooled UnitFrame, nothing written into Blizzard tables), units tracked from NAME_PLATE_UNIT_ADDED/REMOVED, debounced full refresh over `nameplate1-60`; `ns.MarkerFor(unit)` picks the icon (pets: portrait; friends heart, guild shield; filters; role filter for group members; icon type class/role/texture + fallback per side `plates.friendly`/`plates.enemy`), every unit value through `Plain`; textures in `qnMarkers\Media` from `tools\New-QnMarkersArt.ps1`. `RaidManager.lua` (opt-in `hideRaidManager`): alpha 0 and mouse off only for the own regions, `displayFrame` and tab buttons of `CompactRaidFrameManager` (never the manager alpha: Classic parents the raid frames to it), originals restored, out of combat, re-applied on group change. Bar: protected `qnMarkersBar` (SecureHandlerStateTemplate, visibility state driver `[group]`/`[group:raid]`, "only as leader or assistant" out of combat), grip `qnMarkersBarGrip` (drag via `UI.Movable`, left-click minimize in PostClick, right-click macro `/cwm <ALL>` + `/tm 0`), marker buttons `qnMarkersBarMarker1-8` with the secure actions `raidtarget`/`worldmarker` (`Markers.lua`; option `leftClick` "target" = left target marker, right world marker, "world" = swapped; without `IsRaidMarkerSystemEnabled()` both clicks set the target marker), glow from `IsRaidMarkerActive` (throttled OnUpdate), ready check/pull timer/leave via `C_PartyInfo`; position TOPLEFT to UIParent TOPLEFT, everything per profile | qnMarkersDB |

All except qnCore: `## Dependencies: qnCore`, `## IconTexture: Interface\AddOns\qnCore\Media\qnIcon`,
`## Category-<language>:` like Titan (Benutzerinterface/User Interface), `## Title: qnMod [|cffeda55f<short name>|r] |cff00aa00<version>|r` (like Titan; update the version in the title with every change of
`## Version`). On load `qnCore.NewAddon(ns, ADDON)` (sets version, Print, IsSecret, Plain, AnySecret,
`ns.events` = event hub, `ns.OnLoad(fn)` for the addon's own ADDON_LOADED).

**Shared code belongs in qnCore** as soon as it occurs in at least 3 addons; the addons then use the
library instead of own copies. Available among others: `qnCore.RegisterSlash`, `qnCore.Settings.NewCategory`/`SetIn`,
`store:Set`/`SetValues`, `qnCore.DeferInCombat`, `qnCore.Debounce`, `qnCore.ClassColor(classFile)`,
`qnCore.Popup.Confirm`/`EditText`, `qnCore.AnchorFactors`/`PointOffset`/`NearestCorner`, `qnCore.PointEntries(cornersOnly)` (anchor points for a dropdown), `qnCore.Visible`
(bring frames into the visible area; qnViewPort provides the monitors), `qnCore.UI.*` (canvas building blocks, `UI.Page` for every canvas page),
`qnCore.Patterns` (own tile patterns `{ key, name, file, LSM name }` in `qnCore\Media\Patterns`,
generated with `tools\New-QnPatterns.ps1`, additionally registered with LibSharedMedia as "qn …").

## User requirements

- **No compatibility layers** for other WoW versions. Use Forever APIs directly, check them in the
  Forever source first. Guards only for C/widget functions that cannot be verified.
- **A choice among several options is always a dropdown button** that shows the active selection
  (`qnCore.UI.Dropdown` on canvas pages, `Settings.CreateDropdown` on proxy pages). No cycle buttons.
- **Options in Blizzard's settings window** (Settings API), not in own option windows.
- **Uniform look of all options pages** like Blizzard's vertical pages: at the top the title
  = name of the page (as in the list on the left, without addon prefix), optionally the "Defaults" button to the right,
  below it the divider, below that the content with a scroll bar (only visible if it does not fit).
  - Where possible, vertical pages (`Settings.RegisterVerticalLayout…`, `qnCore.Settings`) – they provide this.
  - Free-form pages (canvas) **always via `qnCore.UI.Page(title, { desc, descWidth, defaults })`**
    (`Widgets.lua`, replica of Blizzard's `SettingsListTemplate`): returns `panel` (register, OnShow etc.),
    `content` (parent of all controls), `top` (anchor for the first element: the description),
    `Fit()` (call after showing/hiding elements), `padLeft`/`padTop`. Do not build own titles,
    dividers or scroll areas.
  - Page description via `desc` (below the divider), not in the title.
  - "Defaults" (`defaults`) only if there is a real reset to this page's defaults; then
    no own reset button in the content.
  - Lists (rows) live directly in the content and scroll with the page – no second, inner list with
    its own mouse wheel scrolling.
- **Profiles:** active profile = active Edit Mode layout (`preset:<n>`, `account:<name>`,
  `char:<name-realm>:<name>`), take character-specific layouts into account. New layout = copy of the
  previously active profile. Register via `qnCore.Profiles.Register{ ns, sv, defaults, settingsVersion,
  migrations, obsolete, sanitize, onSwitch }` (name comes from NewAddon); `ns.db` is always the active profile.
- **Settings version per addon** (`settingsVersion`, stored in the saved variable, independent of the
  addon version, started with `"1.0"`):
  - **minor** (`1.0` → `1.1`): something new (the defaults fill it in) or something dropped without
    replacement (key into `obsolete`).
  - **major** (`1.x` → `2.0`): only if stored data has to be converted; then add exactly one
    `migrations[2] = function(sv) … end` that converts every profile (`sv.profiles`) and `sv.global`.
  - Saved variables without profiles (e.g. `qnInventoryDB`) use `qnCore.Migrate(sv, { name, settingsVersion,
    migrations, print })` directly. A stored major newer than the code is left untouched (warning in chat).
  - `sanitize(db)` repairs invalid values on every load (setting a value to nil brings back its default);
    it is not a migration. Old conversions from before 1.0 do not exist anymore – the addons only run on
    the user's PC and the saved data there is current.
  - Every migration gets a test scenario.
- **qnCore's bag and tracking options are always account-wide** (`qnCoreDB.global`), never per profile/character (the remembered tracking selection itself is per character).
- **Never move Blizzard frames automatically** (do not hook into events/hooks), only through an
  explicit action in the options. Exceptions only as opt-in (bags, zone map in qnViewPort).
- When restructuring settings: keep previous values via the settings version (see above).
- Comments in English. Display texts are written in English and **always localized**
  (English + German, see "Localization").

## Localization

- **English is the source language; German clients get the German translation.** Behavior in the
  game: German client → German texts, every other client → English texts. Mechanism in qnCore
  (`Library.lua`): key = English text; `ns.L["English text"]` returns the key itself on non-German
  clients and the German translation on deDE. If it is missing, English appears on deDE and
  `/qncore locale` lists it there.
- Every addon has a `Locale.lua` (in the TOC before all files with texts; for qnCore directly after
  `Library.lua`):
  `local ADDON, ns = ...` / `local L = qnCore.NewLocale(ns, ADDON)` / `if not qnCore.GERMAN then return end` /
  `L["English text"] = "Deutscher Text"`. In all other files `local L = ns.L`.
- **Shared texts:** a key that several addons use with the same German text is translated only once,
  in qnCore's `Locale.lua` (section "Shared texts"); every addon's `L` falls back to qnCore's
  translations. An addon translates such a key itself only if it needs a different German text
  (e.g. "Center" as a button: "Zentrieren"). `check-locale.mjs` reports identical copies as SHARED.
- **Order when choosing a text:**
  1. **Blizzard GlobalString** if there is one whose **English text exactly matches** the intended
     English text and whose meaning fits: then use the Blizzard variable directly in the code
     (`BANK`, `DELETE`, `CANCEL`, `DEFAULT`, `GENERAL` …), no own key; the German text then comes from
     Blizzard. Look it up: `node tests\gs.mjs "Text"` (Forever GlobalStrings deDE/enUS in `tests\GlobalStrings`).
  2. Otherwise an own English key with German translation (use Blizzard terms: Edit Mode, Action Bar,
     Bags … and their German Blizzard equivalents: Bearbeitungsmodus, Aktionsleiste, Taschen …).
- Do not piece texts together: whole sentences as one key, values via `%s`/`%d`
  (`L["%s: on open"]:format(name)`). Multi-line help texts as one key.
- Not translated: slash commands, addon names, setting keys, event names, pure developer hints
  (mark with `-- do not translate` at the end of the line). Slash commands and their subcommands are
  English only – no German aliases.
- TOC: `## Notes:` English, `## Notes-deDE:` German.
- Check: `node tests\check-locale.mjs [Addon]` (missing/unused translations, leftover German texts
  outside `L[…]`, TOC) and `Invoke-QnTests.ps1` (runs on deDE **and** enUS; on deDE a scenario fails
  if a text was shown without translation). Never pin tests to displayed texts of one language, use
  `ns.L[...]`/`qnCore.GERMAN` instead.

## Forever specifics (verified in the source)

- **Secret values:** API results can be secret (`issecretvalue`). Do not compute with them, compare them
  or test them for truth; only pass them to SetText/SetFormattedText/StatusBar:SetValue/AbbreviateLargeNumbers.
  Helpers: `qnCore.IsSecret`, `qnCore.Plain(v, fallback)`. Aura data
  (`SecretWhenUnitAuraRestricted`), threat and damage meter values can be secret in combat.
- **Taint + secret values:** Blizzard code that reads auras fails as soon as its execution is tainted
  ("Auras cannot be accessed when secret while tainted"). Therefore never trigger Blizzard's updates
  from addon code (e.g. `ObjectiveTrackerManager:UpdateAll` – the scenario module reads auras
  via `ShouldShowMawBuffs`) and never write fields into Blizzard's tables; only `hooksecurefunc`.
- Combat log is blocked for addons. Built-in damage meter (`C_DamageMeter`) is available.
- **Mind the load conditions:** Forever loads Blizzard files only according to `[AllowLoadGameType …]` in the
  Blizzard TOCs. Example: `SecureAuraHeaderTemplate` does not exist (only game type classic) → qnBuffMod
  uses insecure windows only. For templates/files always check the TOC condition, not only whether the
  file exists.
- **Last names:** `UnitName` returns first and **last name** (not the realm; `NameUtil.GetUnitFirstName`),
  `UnitPVPName` "First Last". Realm via `GetPlayerInfoByGUID` (7th return, "" = own realm).
- Player tooltip: level line ("Level %s …", `TOOLTIP_UNIT_LEVEL`) without line type `UnitLevel`, class and
  faction in their own lines afterwards (seen in the game).
- Aura filter: `NOT_CANCELABLE` no longer exists → `!CANCELABLE` (negation with `!`).
- Action bars like Mainline: 180 slots, pages 13–15 = bars 6–8.
- Addon icons only appear in the addon list (20×20), there is no addon compartment at the minimap.
- Bank: Camelot BankFrame with tabs from `CharacterBankTab_1` (6); keyring = -1.

## Sources and tools

- Blizzard source: `git clone --depth 1 --branch forever https://github.com/Gethe/wow-ui-source`
  (branch `classic_beta` is outdated). Static checks only give candidates: GlobalStrings,
  C functions and widget methods are not in the source tree.
- Test environment `tests`: fengari (Lua VM in Node, locally in `node_modules`, not in the repository; fetched by
  `Invoke-QnTests.ps1` via `npm install` when needed) with the WoW stub `stub.lua` and scenarios
  in one folder per tested addon, numbered there (`tests\qnBuffMod\test3.lua`);
  scenarios for the shared library (profiles, migration, Visible …) live under `qnCore`.
  Run all: `pwsh tests\Invoke-QnTests.ps1` (`-Filter qnBuffMod` or `-Filter qnCore/test3`,
  `-Locale enUS`, `-Detail`); single: `node tests\run.mjs qnBuffMod/test3.lua` (addons from `AddOns`
  next to `tests`, language via `$env:QN_LOCALE`). The stub loads the real Forever GlobalStrings of the
  language (not in the repository; `run.mjs`/`gs.mjs` fetch missing ones via `globalstrings.mjs`, update with
  `node tests\globalstrings.mjs --update`); therefore never name test variables like GlobalStrings
  (`COMBAT` was one → now `QN_COMBAT`).
  Run all scenarios after every change; new features get their own scenario
  (next free number in the addon's folder).
  XML is not loaded. Check test failures against Blizzard's source first – mostly they are gaps in the
  stub; close them in the stub, not in the addon.
- Multi-monitor scripts: `qnViewPort\scripts` (`Initialize-WowMonitors.ps1`, `Set-WowWindow.ps1`,
  shared `qnMonitors.ps1`) write `qnViewPort\Monitors.lua` (global `qnViewPortMonitors`;
  depends on the machine, optional, not in the repository; the stub never loads it, scenarios set the data themselves);
  the monitor selection is stored in `monitors.json` in the WoW root folder (shared by all clients,
  outside the repository). WoW only loads files listed in the TOC. The scripts find the WoW root folder via
  `Get-QnWowRoot` (`-WowRoot`, `$env:QN_WOW_ROOT`, five levels above the scripts – only when called through
  the junction –, otherwise via a running client).
- Tools in `tools`: `Get-WowWindow.ps1` (position/frame of the WoW window, read only),
  `Get-Screen.ps1` (screenshot of all monitors to `tools\screen.png`, not in the repository),
  `New-QnPatterns.ps1` (tile patterns of qnCore), `New-QnSkinArt.ps1` (textures of qnSkins, e.g. the cord `Rope.tga`), `New-QnGathererArt.ps1` (textures of qnGatherer: `Area.tga`, `Ring.tga`), `New-QnInventoryArt.ps1` (texture of qnInventory: `NoSale.tga`), `New-QnMarkersArt.ps1` (textures of qnMarkers: `Circle`, `Glow`, `Arrow`, `Heart`, `Shield`), `Convert-QnGatherer.ps1` (+ `.mjs`: offline import of GatherMate2/GatherTogether data with qnGatherer's adapters in fengari into `qnGatherer.lua` SavedVariables; game must be closed), `Convert-QnLoadout.ps1` (qnLoadout sets JSON → `Data.lua`, `-Import` exports from the SavedVariables).
- Shared icon: `qnCore\Media\qnIcon.tga` (64×64 TGA).

## Way of working

- **Never change `main` or `develop` directly** (no commits, no pushes onto them). Every change starts
  with a new branch from `develop`: `feature/<name>` for new things, `bugfix/<name>` for fixes.
  To finish, always create a pull request (feature/bugfix → `develop`; `develop` → `main` also only via
  pull request).
- **Every change to what an addon does updates the user documentation** in the same branch:
  `docs\user\en\<Addon>.md` **and** `docs\user\de\<Addon>.md` (options with their UI texts as in
  `Locale.lua`, defaults, slash commands), and the overview `docs\user\{en,de}\README.md` if the
  purpose or the slash commands change. New addon = new pages in both languages + overview entry.
- **Every change also gets an entry in `CHANGELOG.md`** (format [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
  English): under `## [Unreleased]` in `Added` / `Changed` / `Removed` / `Fixed` – bug fixes always
  under `Fixed`. One short line from the player's view, starting with the addon and its new
  version (`- **qnUnitFrames 0.2.0:** …`). On a release (tag `v*`) `[Unreleased]` becomes
  `## [x.y.z] - YYYY-MM-DD` and the compare links at the end are updated. Pure repository/test
  changes without effect for players are not listed.
- Shell: PowerShell 7. **Never replace German quotation marks („ “ ‘ ’) inside double-quoted
  PowerShell strings**; PowerShell treats them as quote characters. Use the Edit tool for single
  changes (German translations in `Locale.lua` still contain such quotes).
- PowerShell: a list with only **one** pair (`@(@('old','new'))`) gets flattened – a
  replacement loop then replaces single characters (this destroyed `SettingsBuilder.lua`). Create pairs with
  `,@(...)` and check the pair length, or use the Edit tool.
- Keep the line endings of the existing file.
- Follow the surrounding style: tabs, English comments, `local ADDON, ns = ...`, section separators
  with `-----`.
- Commit messages in English.
- In reports clearly separate: verified in tests / confirmed in the game / not verifiable ("Ich weiß es nicht!").
