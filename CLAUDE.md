# NitexUI / NitexEssentials – Project Context

A lightweight World of Warcraft addon that tweaks the default Blizzard interface.
Read this file at the start of every session. These rules are standing instructions from the owner and always apply.

- GitHub repo: https://github.com/sirnitex/NitexUI
- Addon name (in game): **NitexEssentials**, slash command `/nitex`
- Current version: 0.13.2 (baseline imported from the owner's install; the 0.1.0 shown in the mock-up is just placeholder text)

## Non-negotiable rules

1. **Every update and version is pushed to the GitHub repo `NitexUI`.** No version exists only locally. Bump the version, commit, push.
2. **Only Blizzard's own API and systems.** No third-party libraries (no Ace3, LibStub, etc.) and no bundled dependencies. Keep the addon as minimal as possible.
3. **No custom systems or calculations without asking first.** If a feature needs our own engine, formulas, tracking or logic beyond what Blizzard's API provides, stop and ask the owner for permission before writing it.
4. **FPS and performance always come first.** Avoid OnUpdate loops, per-frame work, garbage-creating code in hot paths, and unnecessary event registrations. Prefer event-driven code, cache API results, and hook sparingly. If a feature costs performance, say so and ask.
5. **A disabled setting or module does NOTHING.** When off, it registers no events, creates no frames, installs no hooks and runs no code. Enabling it should work with `/reload` or live, but disabled means zero footprint.
6. **Modules are independent.** Each module works on its own, has no dependency on other modules, and can be removed without breaking the rest. The core only provides loading, saved variables and the options window.
7. **Always update the owner's local addon folders directly with each new version**, in addition to pushing to GitHub. Both installs get the same files:
   - `G:\World of Warcraft\_retail_\Interface\AddOns\NitexEssentials`
   - `G:\World of Warcraft\_forever_\Interface\AddOns\NitexEssentials`
8. **Must work on both Retail and Forever.** One codebase, both clients. The `.toc` lists both interface versions (currently `## Interface: 120105, 120107, 16001`). Guard any API that differs between clients instead of forking the code.

## Design

### Logo: Option A, "Rune N" (gold on slate)
- A gold N over a faint diamond rune. Closest to Blizzard's own icon style.
- Square 64x64 source, exported as 64x64 TGA.
- Used for: AddOn list icon (`## IconTexture`), minimap button, and the options window header.
- Key art stays inside the centre 86% because Blizzard crops icon edges, and it must read inside the round minimap mask (and at 32 px and 16 px).
- Colours: gold N with dark brown outline, diamond rune in muted bronze, background dark slate.

### Options window (from the owner's mock-up, "standalone Nitex window")
- Dark, near-black panel with thin gold/bronze border. Rounded corners where the API allows.
- Header: logo overlapping the top-left corner, title **NitexEssentials** in gold, version `v0.1.0` in grey, red close button (X) at top right.
- Left column: search box ("Search modules"), then module list. Each row has a status dot (green = on, grey = off) and an `On` / `Off` label on the right. Selected row has a gold-tinted highlight.
- Modules in the list: Action Bars, Chat, Tooltips, Minimap, Nameplates, Unit Frames.
- Right panel: module title (gold) with an **Enabled** checkbox at the top right, a short description line, a divider, then an **Options** section (gold heading) with that module's checkboxes, sliders (with live value, e.g. `100%`) and dropdowns.
- Footer: hint text "Open with /nitex or the AddOns button on the minimap", plus dark red **Defaults** and **Reload UI** buttons on the right.
- Opened with `/nitex` or the AddOns button on the minimap.
- Palette: near-black backgrounds, gold/yellow for titles and accents, muted grey for secondary text, green for "On", dark red for destructive/reload buttons.
- Settings window itself must also follow rule 4: no OnUpdate, build lazily on first open.

## Architecture guidelines

- The addon lives in `NitexEssentials/` at the repo root (this is the folder that gets copied into AddOns). Layout: `NitexEssentials.toc`, `Core/`, `UI/`, `Modules/`, `Media/`.
- Existing modules at baseline: General, Interface, UnitFrames, ActionBars, Nameplates, DamageMeter, QualityOfLife, Forever. Everything is off by default.
- Each module lives in its own file under `Modules/` and registers itself with the core. The core only calls a module's `Enable()` when its saved setting is on, and its `Disable()` must fully undo everything.
- Saved variables in one table, per-module sub-tables, with defaults applied only for modules that are loaded.
- Target the current retail interface version in the `.toc`.

## Workflow checklist (every change)

1. Confirm the change respects rules 2-6 and 8 (ask if it needs a custom system).
2. Update version number in the `.toc`, the options window header and this file if it changed.
3. Commit with a clear message and push to `NitexUI` on GitHub.
4. Copy the new version into BOTH local AddOns folders listed in rule 7.
5. Tell the owner what changed and that `/reload` is needed.
