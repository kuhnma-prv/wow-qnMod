# Changelog

All notable changes to the qnMod addons are documented in this file: new features, changes and
bug fixes, per release. The addons are versioned individually; each entry names the addon and, where
it changed, its new version (`## Version` in the TOC). Releases are the `v*` tags of the repository
(ZIP with all addons).

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Categories: **Added** (new features), **Changed** (changes to existing behavior), **Removed**,
**Fixed** (bug fixes).

## [Unreleased]

### Added

- **qnInventory 0.5.0:** "Clean Up Bags" puts items marked as unsellable in the first slots, all
  others follow in the game's order (can be turned off on the page "Unsellable Items").
- **qnInventory 0.4.0:** items can be marked as unsellable with Alt-right-click in the bags or on the
  equipment; they show a small no-stopping sign, are locked while a merchant is open and cannot be sold. The new options page
  "Unsellable Items" lists them and removes marks.
- **qnViewPort 0.1.11:** the Titan Panel page shows a red hint "Turned off in Titan" next to a bar that is
  placed on a monitor but not turned on in Titan (so it is not displayed).

### Changed

- **qnInventory 0.6.0:** "Clean Up Bags" with items marked as unsellable puts junk (gray items) at the end,
  from the last slot of the last bag backwards, as the game does.
- **qnUnitFrames 0.4.1:** for hunters the range icon at the target and focus frame always shows Aimed Shot
  in ranged range, instead of whichever shot came first in the spellbook.

### Fixed

- **qnBuffMod 0.1.4:** non-expiring buffs that are grouped before all others now also stay above weapon
  enchants.

- **qnInventory 0.5.2:** "Clean Up Bags" works again while a merchant is open and an item marked as
  unsellable is in the bags: the marked items are unlocked for the moment of the sorting (the bag slots do
  not react to clicks meanwhile) and locked again afterwards.

- **qnInventory 0.5.1:** using an item from your bags no longer fails with "qnInventory was blocked":
  the views (buttons of the bar, character dropdown, Titan plugin, `/qninv bags`) no longer open or
  close Blizzard's bags. While your bags are closed, the bags view shows their stored contents instead.

- **qnViewPort 0.1.12:** context menus (e.g. on a character name in the chat) near the edge of a monitor
  are now moved completely into that monitor; before, they could stick out on the second monitor.

- **qnInventory 0.3.6:** the bags view of another character opens again (it failed with a missing
  slot template), and opening it no longer blocks item actions in your own bags afterwards. While
  Blizzard's bags are open, the view appears to their left instead of closing them. The slots are
  now in the same order as in your own bags (Hearthstone at the top left).

- **qnCore 0.3.1:** using an item from the bags after opening the bank (or merchant, mail ...) no longer
  fails with "qnCore was blocked"; the bag automation leaves bags alone that Blizzard's window already opened.

## [0.4.1] - 2026-11-08

### Added

- **qnCore 0.3.0:** own header size for the Objective Tracker (8–13, independent of the text size,
  default "Like the text") and new option for the header font of the Damage Meter windows (8–12;
  the header bar shrinks with it).
- **qnMarkers 0.3.1:** new addon: movable raid marker bar. Left-click a marker to set it on your
  target (player or NPC), right-click to place its world marker (swappable in the options); placed
  world markers glow (also those of others).
  Buttons for ready check, pull timer 5/10 seconds, clearing world markers or the target marker and
  leaving the group (with confirmation), each can be switched off. The grip moves, minimizes
  (left-click) and clears all markers (right-click). Horizontal/vertical, floating, scale, icon size,
  spacing, colors; visibility always / in a group / in a raid (also in combat), optionally only as
  leader or assistant. Opt-in markers above nameplates: class, role or texture icon (with fallback)
  for friendly players, group members, enemy players (opt-in), PvP-flagged players, NPCs and pets;
  role filter, hearts for friends and shields for guild members, size, offset, shape, background,
  class-colored border, target glow, optionally only in arenas. Opt-in: hide Blizzard's raid manager
  (transparent and click-through, the raid frames stay). Options pages, `/qnmarkers`.
- **qnGatherer 0.7.4:** new addon (in development): gathering database for herbs, ore, fishing and
  treasure. Records nodes while gathering (also nodes you lack the skill or the profession for, with
  the required skill), fish schools, every fishing catch per character and the fishing areas you
  learn. Shows the nodes on the world map (tooltip, right-click menu: delete, waypoint, TomTom) and on the minimap (tracking
  ring nearby, nodes outside slide along the edge, rotating and square minimaps). Options pages
  (visibility per kind, world map, minimap, filter, fishing, data maintenance), `/qngatherer`, key
  bindings, minimap button and Titan plugin. Journal window (zones with search, map preview with
  nodes and areas, resources with required skill and catches) and an info window that opens while
  fishing (optionally while gathering). Import from GatherMate2 and GatherTogether (in the game while
  they are loaded, otherwise with the offline tool `tools\Convert-QnGatherer.ps1`), text export/import
  between qnGatherer users. Exchange of nodes with guild members who use qnGatherer (on by default,
  can be switched off; nothing is deleted through it), with a chat line when new nodes arrive.
- **qnUnitFrames 0.4.0:** opt-in "Align target frame": places the target frame with its top edge at the
  top edge of the player frame, with an adjustable gap (default 40 pixels); it is placed again when
  Blizzard moves it, but never while the Edit Mode is open. Also `/qnuf aligntarget`.
- **qnUnitFrames 0.3.0:** the range icon shows the actual distance to the unit inside the icon, where
  the game reports it (no estimate); option "Show distance" per frame, on by default; `/qnuf distance`
  shows what the game reports for the target.

### Changed

- **qnNumKeyPad 0.2.1:** provides a global interface for qnLoadout to place spells and macros on the numpad keys.
- **qnViewPort 0.1.10:** `Set-WowWindow.ps1` now resizes the WoW Forever window (`Wow.exe` from the `_forever_` folder) by default; new parameter `-Client`.
- **qnCore 0.2.2:** texts used by several qn addons are translated once in qnCore; `/qncore options`
  opens the options like `/qncore config`.
- **qnThreatMeter 0.2.2:** the bar texture list shows the own textures first, then those of
  LibSharedMedia; "Raid" uses Blizzard's name (German client: "Schlachtzug").

### Fixed

- **qnInventory 0.3.5:** the bags, bank and mail views of other characters close again when you click
  their button a second time, your own bank and mail views update while open, and opening your own bags
  hides the bags view of another character instead of overlapping it.
- **qnCore 0.2.3:** after going back to an older addon version, settings saved by a newer version are
  left untouched (this session works on a copy and says that changes are not saved).
- **qnBuffMod 0.1.3:** changing target, focus or pet in combat no longer leaves the auras of the previous
  unit in its window until the end of the fight.
- **qnTooltip 0.1.5:** `/qntt reset` in combat now says that the settings will be reset after combat
  instead of "Settings reset.".
- **qnViewPort 0.1.9:** Blizzard menus (e.g. the chat button menu) and their submenus now open completely inside
  the monitor they belong to; submenus go to the left of their entry if there is no room on the right.
- **qnUnitFrames 0.3.0:** for hunters the range icon no longer uses Hunter's Mark (shown up to
  100 yards, far beyond any attack) and disappears again in the dead zone below the minimum range of
  the shots.

## [0.3.0] - 2026-10-10

### Added

- **qnViewPort 0.1.6:** optional "Talent window on" (page "Placement"): the talent window keeps
  Blizzard's position, but relative to a chosen monitor instead of centered across all monitors.
- User documentation in English and German (`docs/user/en`, `docs/user/de`): overview and one page
  per addon.
- **qnUnitFrames 0.2.0:** optional range icon to the right of the target and the focus frame. It
  shows the icon of your farthest ranged action that can be used right now while the unit is in its
  range, and the auto attack icon in melee range. Size and position per frame, stored in the profile.
- **qnSkins 0.1.0:** new addon. Artwork around UI elements: a band across the monitor with a cord
  line, boxes around the action bars, threat meter and numpad, and a 3D figure (city guard of your
  faction). Optional "Position elements" gives these elements a predefined position and scale. Page
  "Figures" to tune the figures.
- **qnLoadout 0.1.0:** new addon. Sets of `qn` macros and numpad assignments per class (G502 sets for
  Priest, Druid, Hunter, Warrior and Mage). Loading only creates or edits macros with the prefix `qn`
  and never deletes anything; the current state can be exported.
- **qnNumKeyPad 0.2.0:** page "Mouse" (Logitech G502: which mouse button triggers which numpad
  key), page "Mouse Buttons" (spell or macro per mouse button), Ctrl set (while Ctrl is held, keys
  1–12 use action bar page 15).
- **qnViewPort 0.1.5:** minimap tooltips (tracking, zone text, mail, calendar, clock) and the tracking
  menu stay on the minimap's monitor; optional "Open below the clock" for the clock window.

### Changed

- **qnViewPort 0.1.8:** new options page "Maps" (after "Placement") with the World Map settings first, then the Zone Map settings; they moved here from "Placement".
- **qnMeter is now qnThreatMeter (0.2.0)**, slash commands `/qnm` and `/qnthreatmeter`. Settings of
  qnMeter are not taken over automatically: copy `SavedVariables\qnMeter.lua` to
  `SavedVariables\qnThreatMeter.lua` and rename `qnMeterDB` to `qnThreatMeterDB` inside it.
- Slash commands accept English subcommands only (German aliases such as `/qncore profil`,
  `/qnvp monitore`, `/qnuf klicks` and `optionen` were removed).
- **qnCore 0.2.0:** every addon stores a settings version and repairs invalid saved values on load.

### Removed

- Conversions of saved settings from old pre-release formats (all addons).

### Fixed

- **qnInventory 0.3.3:** with Titan Panel 9.3 the plugins "qnInventory Bank/Bags" and "qnInventory Gold"
  were missing, because Titan renamed the functions qnInventory uses to register them.
- **qnViewPort 0.1.7:** with Titan Panel 9.3 the "Titan Panel" options page was missing and the bars
  spanned all monitors again, because Titan renamed the functions and values qnViewPort uses.
- **qnCore 0.2.1:** new option "Hide the gamepad bag bar" (Bag Automation, off by default): hides the
  stray backpack icon Forever shows next to the search box of the combined bags, which covered the
  sort button and showed the ammo count.
- **qnInventory 0.3.4:** the bags view of another character listed the bags and slots in reverse
  order; it now matches Blizzard's combined bags (backpack first, slots ascending, from the
  bottom right).
- **qnUnitFrames 0.2.1:** the range icon showed the auto attack icon for a friendly target within
  about 10 yards (e.g. as a druid in caster form); units you cannot attack now get no icon.

## [0.2.0] - 2026-09-28

### Added

- **qnInventory 0.2.0:** bags, bank and mailbox of every character as windows like Blizzard's, with
  character selection, anywhere (also `/qninv bags|bank|mail [name]`).
- **qnInventory 0.3.0:** Titan Panel plugins for bank/bag slots and gold, account bank (gold at any
  time, content at the banker), options page with faction options and deleting characters.
- **qnViewPort:** zone map size (50–200 %) on the "Placement" page.
- **qnTooltip 0.1.2:** line editor on the "Lines" pages (on/off, order, preview, edit dialog with
  color, filter and format).

### Changed

- All options pages share the look of Blizzard's pages (title, "Defaults", divider, scrolling
  content); lists scroll with the page.

### Fixed

- **qnViewPort:** bag slot tooltips (including comparison tooltips) no longer reach onto the
  neighboring monitor.
- **qnTooltip:** Cancel in the color picker restores the previous color.
- **qnCore:** errors in the objective tracker ("Auras cannot be accessed when secret while tainted")
  after changing the font size; qnCore no longer rebuilds the tracker itself.

## [0.1.0] - 2026-09-28

### Added

- First release: **qnCore** (profiles per Edit Mode layout, bag automation, minimap tracking,
  objective tracker font), **qnMeter** (threat meter), **qnNumKeyPad** (numpad action bar),
  **qnViewPort** (smaller 3D area, multi-monitor support, Titan Panel per monitor), **qnInventory**
  (items and gold per character), **qnBuffMod** (aura windows), **qnUnitFrames** (click casting on
  party and raid frames), **qnTooltip** (customizable tooltips).

[Unreleased]: https://github.com/kuhnma-prv/wow-qnMod/compare/v0.4.1...develop
[0.4.1]: https://github.com/kuhnma-prv/wow-qnMod/compare/v0.3.0...v0.4.1
[0.3.0]: https://github.com/kuhnma-prv/wow-qnMod/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/kuhnma-prv/wow-qnMod/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/kuhnma-prv/wow-qnMod/releases/tag/v0.1.0
