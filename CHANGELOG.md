# Nem: DPS Alerts — Changelog

---

## v12.1.22 — December 26, 2026

### AddOn List & Options UI

- **New miniature hex-only AddOn List icon.** Added `Media/addon-icon.tga` and pointed both Retail and WoW Forever `.toc` `## IconTexture:` headers to it while keeping existing logo assets intact.
- **Fixed stale alert card labels after async spell load.** Options-panel alert cards no longer keep stale English fallback labels or default text after `SPELL_DATA_LOAD_RESULT` resolves localized spell names.

### Test Coverage

- **Added Patch 12.2 Hunter & Rogue readiness tests.** Added Lua 5.1 fail-closed behavioral readiness tests covering `Aimed Shot`, `Secret Technique`, `Roll the Bones`, and `Blade Flurry`.

## v12.1.21 — December 25, 2026

### Combat Performance & Diagnostics

- **Eliminated combat hot-path Lua GC allocations.** Localized hot globals and removed per-evaluation allocations across the rotation engine and alert loop (`468.75 KB` down to `0.00 KB` per 1,000 iterations).
- **Pooled shared `/nemdiag` log formatting and ring-buffer slots.** Reused `NemDiagnostics` scratch arrays and ring-buffer entries to remove diagnostic allocation churn.

### Options UI & Preview

- **Cleaner Live HUD Preview header.** Moved the `NemFramework` Live HUD Preview alert-name pill into the top header strip and trimmed the redundant `Live HUD · ` prefix from the preview summary when focused.

## v12.1.20 — December 25, 2026

### Core Architecture & Combat Safety

- **Modularized core subsystems and centralized secret-value guards.** Split options, profiles, and voice scheduling into dedicated modules (`NemDPSOptions.lua`, `NemDPSProfiles.lua`, `NemDPSVoice.lua`) and routed combat reads through secrecy-first `NemSafeValues.lua` helpers.
- **Cleaner WoW Forever integration and precomputed lookups.** Replaced runtime Forever monkey-patches with explicit extension hooks and precomputed spec lookup tables.

### Diagnostics & Localization

- **Upgraded shared `/nemdiag` diagnostics to v4 rev 4.** Synced shared `NemDiagnostics.lua` across the Nem suite and retired the redundant DPS-only diagnostics overlay.
- **Aligned rest-area options copy across all 11 locales.** Standardized the Disable in Town / rest-area label wording across English and all 10 translated locales.

## v12.1.19 — December 24, 2026

### Rotation Tracking & Combat Reliability

- **Preserved ready alerts across Global Cooldowns.** Already-ready alerts no longer lose their proven ready state when an ambiguous mid-GCD update arrives before the next cooldown event.
- **Improved cooldown recovery and proc resets during GCDs.** Cooldowns that finish or reset via procs while a Global Cooldown is active now recover readiness immediately, while freshly cast spells wait for their real cooldown sample before reporting ready again.
- **Fixed chained cooldown wake-ups.** Tracking multiple simultaneous cooldowns (including with **Mute Already-Ready Spells on Pull**) now reschedules the next wake timer after each expiry instead of stopping after the first cooldown finishes.
- **Instant override spell re-seeding on Retail.** Added `COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED` tracking so base and override spell alerts re-evaluate immediately when a spell override changes.

### Combat Performance

- **Coalesced cooldown evaluations and cached row rendering.** Batched `SPELL_UPDATE_COOLDOWN` bursts into a single per-frame evaluation, cached alert row text and colors to skip redundant font-string updates, and restricted `debugprofilestop` timing overhead to verbose shared `/nemdiag` diagnostic sessions.

## v12.1.18 — December 23, 2026

### Rotation Tracking & Combat Performance

- **Fixed cooldown alerts staying hidden after an overlapping GCD.** Cooldown alerts whose proven timer expires while an unrelated Global Cooldown is active now recover readiness on schedule instead of waiting for a later cooldown event.
- **Enhancement Shaman — Surging Totem tracking fix.** Updated `Surging Totem` to its 60-second base cooldown with `HIGH` voice priority and suppressed the alert while its temporary override spell (`1221348`) is active.
- **Reduced combat garbage collection and animation churn.** Pooled per-tracker cooldown and charge evaluation buffers, cached saved-variable lookup keys, skipped empty sound-candidate allocations, and added a zero-allocation playback guard in `SyncBreathingPlayback` so unchanged alert animations do not re-trigger every evaluation.

### Diagnostics, AddOn List & Visual Polish

- **Hardened shared `/nemdiag` diagnostics for Patch 12.1 secret values.** Added `canaccessvalue` guards on log format templates and stringified values, and safely coerced non-string/non-number log arguments in Lua 5.1 (shared diagnostics uses `/nemdiag`, `/nem`, and snapshot shortcut `/nemd`; DPS options use `/nda`).
- **Combat AddOn category and V4A icon refresh.** Added `## Category-enUS: Combat` to both Retail and WoW Forever `.toc` files for clean AddOn-list grouping, updated `Media/logo.tga` to the V4A recolored icon, and synced the `NemFramework` fallback media path.

## v12.1.17 — December 22, 2026

### WoW Forever Voice Audio & Hot-Path Performance

- **Dedicated 11-locale voice audio for WoW Forever Warrior `Reckless Swings`.** Shipped dedicated ElevenLabs `Warrior: Reckless Swings` voice clips across all 11 supported locales and wired `Forever/Specs/Warrior.lua` so players on default sound settings hear the dedicated voice cue instead of the placeholder `Ping` fallback shipped in `v12.1.16`.
- **Reduced hot-path table and closure allocations during combat evaluation.** Removed redundant `CopyTable` copies and reused scratch sets in `UpdateAlertDisplay` (preserving the staleness identity check), hoisted the `C_PetBattles.IsInBattle` field reader in `NemRotationEngine.lua`, and cached per-spec `Evaluate:<specKey>` error labels.

## v12.1.16 — December 20, 2026

### Midnight Hero Procs, Spec Alerts & 11-Locale Voice Audio

- **Override-active Midnight Hero Proc alerts across 11 specs.** Added dedicated `override-active` alerts for `Hammer of Light`, `Reaver's Glaive`, `Coup de Grace`, `Tempest`, `Primordial Storm`, `Ravage`, `Frostbane`, `Festering Scythe`, and `Vampiric Strike`.
- **New Retail and WoW Forever DPS alerts with 11-locale voice cues.** Added Retail `<=60s` alerts for `Sundering`, `Chomp`, `Slicing Winds`, `Malevolence`, `Thistle Tea`, `Ancestral Swiftness`, and Devourer Demon Hunter, plus WoW Forever alerts for `Ice Lance`, `Reckless Swings`, `Riposte`, `Counterattack`, `Tiger's Fury`, `Chain Lightning`, and opt-in out-of-combat weapon poison/imbue reminders — all with dedicated ElevenLabs voice audio across all 11 supported locales.
- **Retired obsolete alerts.** Removed retired `Sweeping Strikes` and standalone `Hammer of Wrath` alerts.
- **Resource cap buffers and charge-cap indicators.** Added Death Knight Rune and Elemental Shaman Maelstrom pre-cap alerts with `0/1` cap buffers, visual-first sub-10s fillers, and `(2/2)` charge-cap suffixes.

### HUD Separation, Voice Coordination & UI Polish

- **Separated default HUD position from Nem: Pet Alerts.** Moved the default DPS HUD vertical offset to `y=115` (with untouched-default migration clearing `NemPetAlerts` at `y=265`).
- **4-addon voice coordination and pet arbitration.** Added cross-suite 4-addon voice coordination, CRITICAL-protected Pet voice arbitration, `requireLivingPet` gating, and **Mute Already-Ready Spells on Pull**.
- **Layout, tooltips, and framework upgrades.** Added loadout pills, spell tooltips, `28px` layout and semantic color polish, and phase-locked `NemFramework` breathing, mover, and preview motion with built-in bounded DEFLATE profile import.

## v12.1.15 — December 19, 2026

### Reliability & Alert Suppression

- **Suppress alerts outside normal gameplay.** Alerts now automatically pause while in a vehicle, using an override action bar, in a pet battle, or under loss of control, as well as while mounted or on a taxi out of combat, and resume cleanly when gameplay returns.
- **Same-spec zoning refresh.** Zoning or reloading on the same specialization now immediately refreshes spell availability and cooldown tracking so alerts stay accurate across loading screens.
- **Cold-cache spell name retry.** Alerts whose spell names are not yet cached at login now retry cleanly once spell data arrives instead of getting stuck with missing labels.
- **Leaner combat event handling.** Scoped unit events directly to the player and removed redundant cooldown re-evaluations during combat.

### WoW Forever

- **Spec-activation fallback & fresh role verification.** Added a class-based spec-activation fallback when WoW Forever specialization queries return unexpected values, while requiring fresh DPS role verification before reactivating after being disabled or recovering from an unreadable talent state.

### Display, Localization & Diagnostics

- **Full Latin & Cyrillic uppercase support.** Alert text uppercasing now properly handles accented Latin and Cyrillic UTF-8 characters across localized clients.
- **Updated Audio priority legend.** Clarified the Audio tab priority wording across all 11 supported languages to reflect shared cue pacing and priority ordering.
- **Hardened shared `/nemdiag` diagnostics.** Added Patch 12.1 secret-value guards, WoW Forever two-part character name support, and upgrade migration guards across shared NemDiagnostics (snapshot shortcut `/nemd`; DPS options use `/nda`).

## v12.1.14 — December 14, 2026

### Localization — Complete 10-Language Options Panel

- **Full options panel translations.** Completed translations across all 10 supported non-English languages (German, Spanish EU/MX, French, Italian, Korean, Portuguese, Russian, Simplified Chinese, and Traditional Chinese) for every `/nda` options tab, alert row control, voice priority label, HUD typography setting, and profile import/export message.

### Rotation & Spec Alert Fixes (Patch 12.1.7)

- **Fire Mage:** Removed the obsolete Phoenix Flames alert and repositioned Meteor to the center default offset so the remaining alerts stack cleanly.
- **Arcane Mage:** Set the Spend Arcane Charges alert to disabled by default on new profiles (the voice cue remains available if you turn it back on). Existing profiles keep their saved toggle; you can switch it off anytime in `/nda` -> Alerts.
- **Beast Mastery Hunter:** Removed the legacy Bloodshed and Marksmanship-only Kill Shot alerts and tightened Wild Thrash into the updated alert stack.
- **Marksmanship Hunter:** Enabled the Volley alert by default on new profiles. Existing profiles keep their saved toggle; you can switch it on anytime in `/nda` -> Alerts.
- **Survival Hunter:** Removed the unlearnable Flanking Strike, Explosive Shot, and Kill Shot alerts from the Survival alert list.
- **Elemental Shaman:** Removed the Elemental Blast alert, updated Voltaic Blaze's tracked cooldown from 10 seconds to 15 seconds, and re-packed the remaining alert positions.
- **Enhancement Shaman:** Corrected Surging Totem's tracked cooldown from 25 seconds to 60 seconds so the alert stays accurate after casting.
- **Shaman verification note:** The Elemental and Enhancement Shaman fixes above were checked by code review and static checks only, not tested in game.
- **Outlaw Rogue:** Cleaned up Roll the Bones spell tracking to use only the active Midnight spell ID so cooldown tracking stays reliable.
- **Smaller addon package:** Removed the 44 retired voice audio files for Phoenix Flames, Flanking Strike, Bloodshed, and Elemental Blast across all 11 languages.

## v12.1.13 — December 13, 2026

### UI & Visual Polish

- **Updated NemFramework V4 emblem collar and V4A addon icons.** Updated the header emblem collar (`Media/emblem-frame.tga`) to the V4 flat-top 6-bar segmented hex design and refreshed the per-addon emblem mark (`Media/emblem-mark.tga`) and unified Nem Orange V4A addon logo (`Media/logo.tga`).
- **Crisper small-icon rendering.** Enabled trilinear filtering with pixel-snap guards on header emblem, logo, and class/spec gate emblem textures.
- **Preserved full V4A logo colors.** Removed vertex tinting on `Media/logo.tga` fallback slots so full V4A colors remain intact.

## v12.1.12 — December 13, 2026

### WoW Forever — Shared Cooldowns & Reset Handling

- **Shared cast fan-out in the rotation engine.** Multiple alerts sharing a cooldown category now all update together when any shared spell is cast or emits a scoped cooldown update.
- **Hunter (WoW Forever):** Linked `Strider Kick` (`1317257`), `Aimed Shot`, and `Multi-Shot` (`2643`) so casting any of the three refreshes both the Aimed Shot and Strider Kick alerts together.
- **Rogue (WoW Forever):** Casting `Preparation` (`14185`) now immediately re-checks `Shank`'s cooldown so the alert updates right away when Preparation resets it.
- **Mage & Paladin (WoW Forever):** Linked `Ice Lance` to `Fire Blast` and `Hammer of the Righteous` to `Holy Strike` so casting the shared-category spell updates the tracked alert immediately.

### Diagnostics & Tooling

- **Diagnostic snapshot readiness field.** Replaced the stale `armed` field in shared `/nemdiag` (`/nemd`) diagnostic snapshots with the tracker's live `ready` state.

## v12.1.11 — December 5, 2026

### Patch 12.2 PTR Compatibility

- **Updated interface support for Patch 12.2.** Added interface `120200` alongside current Retail interfaces so the addon loads cleanly on the Patch 12.2 PTR and at launch without out-of-date warnings.

### Shadow Priest — Removed Standalone Halo Alert

- **Removed the standalone Halo alert and voice cues.** With Patch 12.2 baking Halo directly into Voidform for Archon, Halo is no longer a separate rotation button. The remaining four Shadow Priest alerts have been re-centered cleanly, and existing saved profiles migrate automatically without errors.

## v12.1.10 — November 29, 2026

### Alert Display — Non-Latin Text Fix

- **Readable non-Latin alert text.** Live alert rows and the unlocked mover label now fall back to the game's own Russian, Korean, and Chinese fonts for characters your chosen font cannot draw, matching what the Live HUD preview already showed instead of blank boxes.
- **Font changes apply reliably.** Switching fonts or sizes now always refreshes text that was already on screen, so it no longer keeps showing the old font until a reload.

### Profiles — Clearer Import Errors

- **Accurate import failure messages.** When an imported profile string cannot be used, the Profiles tab now tells you why: it belongs to a different addon, it was made by a newer version, or it is not compatible.

### WoW Forever — Character Profile Hardening

- **No shared profiles between same-name characters.** A migrated regional character profile is now claimed by one character only, so a second character with the same first name no longer inherits its settings.
- **No guessed profile names.** If your character's regional name or surname cannot be read at login yet, the addon waits for it and uses a temporary session profile instead of saving settings under a guessed name.

## v12.1.9 — November 28, 2026

### Options Panel — Language Dropdown Font Fix

- **Readable non-Latin language names.** Russian, Korean, Simplified Chinese, and Traditional Chinese now display their real names instead of blank boxes in the Language dropdown menu and on the closed dropdown button, while keeping the rest of the options panel in its crisp default font.

## v12.1.8 — November 28, 2026

### Options Panel — Visual Polish & Preview Controls

The options window has been refined for clearer contrast, richer class-colored lighting, and smoother configuration across every tab.

- **Clearer depth & class-colored lighting.** Lifted the dark slate surfaces so cards and borders stay crisp without crushing to black, added pure class-colored ambient lighting with a subtle emblem watermark behind the content area, and updated the header emblem and status indicators with sharper faceted artwork.
- **Click-to-preview alert rows.** Clicking any alert row on the Alerts tab highlights it and shows that alert directly in the Live HUD preview bar. Click it again to return to the default preview.
- **Center-snap dragging & layout polish.** Dragging the unlocked alert frame near horizontal center now snaps cleanly to center. The top-right specialization badge now shows both your specialization and class name, Display controls align down a single clean edge, the Audio priority reference fills the card evenly, and locked offset fields stay readable while Single Alert Mode is enabled.

### WoW Forever — Two-Name Character Profiles

- **Reliable profiles for two-part character names.** On WoW Forever, characters with regional first-and-last names or a blank realm name now resolve to a unique character profile instead of colliding under an empty realm name.
- **Automatic profile migration.** Existing WoW Forever character profiles from earlier releases are automatically carried over to your updated character name on login so your saved settings stay intact.

## v12.1.7 — November 27, 2026

### Options Panel — Machined Lit Slate Redesign

The options window has been redesigned with the NemFramework v3.5 Machined Lit Slate theme for clearer depth, cleaner controls, and better readability across every class color.

- **Machined slate surfaces & depth.** Built on a four-tier cool-slate elevation hierarchy with a 9-slice drop shadow, subtle anodized brushed chrome grain, top-lit chamfered plates, shadowed input wells, and a recessed hexagonal emblem seat with a full-width milled header seam.
- **Custom flat glyph controls.** Replaced legacy Blizzard dropdown chrome and close buttons with a flat custom glyph kit, added a subtle 4% bottom-right hex lattice on sparse tabs, and added top/bottom scroll fades with an auto-hiding scrollbar.
- **Class accent lighting & active tab clarity.** Replaced muddy khaki fills on bright class accents such as Rogue with additive warm-gold class light pipes, added a live class-colored HUD preview dot and reticle, and fixed active sidebar tab visibility.
- **Display & Audio layout polish.** Aligned controls on the Display tab and cleaned up the Audio priority legend for faster scanning.

## v12.1.6 — November 26, 2026

### Options Panel — Floating Dark-Slate Window & Unified Alerts Tab

The options panel now opens in a movable, resizable dark-slate window (880x600 by default) so you can position and test alerts without Blizzard's Settings menu covering your combat HUD.

- **Collapsible Live HUD preview.** A Live HUD preview strip sits at the top of the options window so you can see typography, color, and animation changes immediately, and collapse or expand it whenever you want more room.
- **Unified Alerts tab.** Per-alert visual and audio settings now live together in a single two-line Alerts tab with live search filtering, a Compact Rows toggle, Mute All / Unmute All, and per-alert Reset controls.
- **Blizzard Settings launcher.** Opening Nem: DPS Alerts from Blizzard's AddOns settings menu shows a launcher button that opens the floating configuration window directly.

## v12.1.5 — November 18, 2026

### Compatibility — Ready for Patch 12.1.7

Nem: DPS Alerts is now marked compatible with World of Warcraft patch 12.1.7, so it will not show
as out of date when the patch arrives.

Every game function and event the addon uses was checked against the 12.1.7 test build, and none
was removed or changed in a way that affects the alerts. The alerts have not been played on 12.1.7
yet, because the patch is not live. Nothing changes on 12.1.5 or on WoW Forever.

## v12.1.4 — November 11, 2026

### WoW Forever — First Release

Nem: DPS Alerts now runs on WoW Forever. The same download works on both games, and the
retail addon behaves exactly as before.

Forever alerts cover Feral Druid, Hunter, Mage, Retribution Paladin, Shadow Priest, Rogue,
Enhancement Shaman, Warlock, and Arms and Fury Warrior. Balance Druid and Elemental Shaman
have no Forever alerts yet.

- **Alerts follow your talents.** Alerts turn on when the tree holding most of your talent
  points is a damage tree. With no points spent, or with a healing or tank tree tied for
  the most points, they stay off.
- **Each alert needs its ability.** An alert for a talent ability appears only after you
  learn that talent.
- **Combo point reminders.** Rogue and Feral Druid reminders count the combo points on
  your current target and stay quiet when the game does not provide that count.
- **Off by default.** Blast Wave, Vampiric Embrace, and Sweeping Strikes start disabled.
  Enable them in the Alerts section if you want them.

### WoW Forever — Voice Cues

Added 17 voice cues for Forever abilities, recorded in all 11 supported languages. Every
other Forever alert uses the matching retail voice cue.

### WoW Forever — Troubleshooting

On WoW Forever, `/nda debug` also reports whether alerts are on, the points in each talent
tree, the selected alert set, and the talent each alert needs.

## v12.1.3 — October 13, 2026

### Patch 12.1.5 Compatibility

Updated for World of Warcraft 12.1.5. The addon is no longer flagged as out-of-date and is enabled by default again after the patch — no feature changes in this release.

## v12.1.2 — September 17, 2026

### Alerts — More Reliable Readiness

Cooldown and charge reminders now preserve confirmed readiness through unrelated game
events and global-cooldown updates. They still clear when you cast the ability, change
specializations, die, disable the alert, or the game no longer provides trustworthy
information.

Abilities with multiple spell forms now follow the active form more accurately, and
one-charge abilities keep their charge and cooldown information separate. Known expiry
times receive one precise recheck, reducing alerts that disappear early, return late, or
repeat without relying on background polling.

### Display — Stable Single Alert Mode

Single Alert Mode now holds an uncertain alert's place for up to two seconds instead of
immediately replacing it with a lower-priority reminder. The uncertain row stays hidden
during that short window and releases immediately when the alert is confirmed inactive or
disabled. This reduces flicker and incorrect alert swaps when the game briefly withholds
combat data.

### Audio — Predictable Gameplay Playback

All gameplay alert sounds now share the same spacing and repeat protection. A queued sound
is checked again before playback, so alerts that are no longer current do not speak late.
Failed playback no longer blocks the next valid reminder, and recovering from unreadable
combat data does not repeat an alert that was already announced.

When Nem: Pet Alerts exposes compatible voice coordination, DPS alerts yield its current
cue before starting their own. Death, disabling the addon, changing specializations, and
entering the visual Test preview now clear stale gameplay audio safely.

### Lifecycle — Recovery and Test Safety

Alert and voice state now recover consistently after resurrection, re-enabling the addon,
or returning to an available specialization. Dying stops the visual Test preview, and the
preview cannot be started while dead.

### Localized Audio — Shorter Voice Cues

Replaced seven unusually long voice cues with shorter complete recordings: Whirling Dragon
Punch and Shadow Word: Death in Spanish (Spain), Shadow Word: Death in Spanish (Latin
America), Shadow Word: Death, Summon Demonic Tyrant, and Call Dreadstalkers in Italian, and
Shadow Word: Death in Brazilian Portuguese. Displayed labels and saved sound selections are
unchanged.

## v12.1.1 — September 12, 2026

### Audio — Re-recorded English Voice Cues

Replaced 22 English voice cues with new recordings: Reap, Soul Immolation,
Essence Break, Eye Beam, Putrefy, Remorseless Winter, Eclipse, Ebon Might,
Black Arrow, Explosive Shot, Wild Thrash, Frozen Orb, Meteor, Spend Arcane Charges,
Touch of the Magi, Wake of Ashes, Halo, Shadow Word: Death, Secret Technique,
Summon Demonic Tyrant, Call Dreadstalkers, and Havoc.

Playback spacing now follows the length of each replacement recording.

### Display — Single Alert Test Preview

Test mode now respects Single Alert Mode and displays one enabled alert at its shared
position. Switching the setting during a test immediately changes the preview, and turning
it off restores each alert's saved position. Test previews remain silent.

### Appearance — Addon Logo

Updated the addon logo.

## v12.1.0 — September 8, 2026

### All Specs — Initial Release

Nem: DPS Alerts brings readable on-screen reminders and spoken cues to all 27 DPS
specializations, including Devourer Demon Hunter. The release includes 133 alerts for
selected short cooldowns, full charges, usable abilities, and capped resources.

Cooldown and recharge alerts cover abilities with configured cooldowns of 60 seconds or
less. Charge alerts use the current maximum, and resource warnings tell you when to spend.
Alerts follow your active specialization and the replacement spells your build uses.

### All Specs — Readiness and Resource Reminders

Charge and cooldown reminders follow the game's current values, including refunds and
changes to charge capacity. Conditional abilities such as Black Arrow, Whirling Dragon
Punch, and Execute also check whether the ability is usable. Replacement Execute is
recognized for Massacre builds.

When the game hides the information an alert needs, that reminder stays hidden until
readable information returns. Returning from an unknown state does not repeat a voice cue
for an ability that was already ready. Disabling the addon, changing specs, or dying clears
stale alerts. Combat Only is enabled by default.

Highlights include:

- **Beast Mastery Hunter.** Wild Thrash readiness with a high-priority spoken reminder,
  alongside the spec's charge and cooldown alerts.
- **Elemental Shaman.** Spend Maelstrom at the current resource cap when the game makes
  that information available.
- **All Rogue specs.** Kidney Shot readiness and Spend Combo Points reminders.
- **Fury Warrior.** Thunder Clap or Thunder Blast for Mountain Thane builds, plus Raging
  Blow and Execute reminders.
- **Additional abilities.** Phoenix Flames, Deep Breath, Bloodshed, Flanking Strike,
  Explosive Shot, and Kill Shot are included for the specializations that use them.

Assassination Rogue's missing Garrote and Rupture reminders are not included. The addon
cannot reliably determine that your own damage-over-time effect is absent in restricted
combat and will not give a potentially false instruction.

### Display — Custom Alerts and Shared Positioning

Each alert has its own enable toggle, text, color, and vertical position. Default alerts
use the suite's framed text style and 25-point spacing, with red resource-spending reminders
at the bottom. Fonts, outlines, text size, and static, fade, or pulse presentation are
adjustable.

Single Alert Mode holds one reminder until it clears, then selects the highest-ranked
waiting alert. Collapsed DPS alerts use offset 0. The default frame anchor and Center
Position use Y = 140 to align with Nem: Pet Alerts. Custom saved positions remain available.

Test displays all enabled alerts at their individual positions without playing voices,
even in Single Alert Mode. Entering combat stops the preview. Unlock Frame provides a
draggable overlay while gameplay alerts remain click-through.

### Audio — Eleven Languages and Managed Voice Cues

Includes 117 voice cues in each of eleven language catalogs: English, German, Spanish for
Spain and Latin America, French, Italian, Korean, Brazilian Portuguese, Russian, Simplified
Chinese, and Traditional Chinese. Interface text and spell names also follow the selected
language. Translations are machine-assisted and welcome community wording corrections.

Spoken reminders use priority handling and overlap protection. Each alert has a sound
toggle, sound choice, and preview. Enable Voice Alerts controls spoken gameplay cues
separately from generic sounds and previews.

The English Kill Command cue was re-recorded. Secret Technique uses a dedicated
pronunciation spelling in its voice recipe, while retaining the normal spell name on screen.

### Fonts — Complete Local Catalog

Includes the restored 45-font catalog in the addon's own folder. Alert text defaults to
Gotham Narrow Ultra, and menus use Prototype, with language-appropriate fallbacks.
LibSharedMedia font choices are also available.

Saved font choices are preserved, including the restored catalog names. Gotham loads
correctly when selected instead of silently falling back to Roboto. A one-time repair
restores Gotham for profiles affected by the earlier default-font migration, while later
deliberate font selections remain intact.

### Settings — Profiles and Diagnostics

Open options with `/nda`. General, Audio, Visual, and Profiles use the same organization as
the other Nem alert addons. The addon is also accessible through Blizzard's AddOn Compartment.

Create, copy, switch, export, and import profiles. Restore Defaults resets the active
specialization's alert choices while preserving those for other specs. Profile repair keeps
valid settings, including those for unloaded specializations, and replaces damaged fields
with defaults.

`/nda debug` opens a copyable diagnostic report. Logging out without recording a new session
preserves the previous diagnostic history.
