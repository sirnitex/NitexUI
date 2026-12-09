# NitexUI – Project Context

A lightweight World of Warcraft addon that tweaks the default Blizzard interface.
Read this file at the start of every session. These rules are standing instructions from the owner and always apply.

- GitHub repo: https://github.com/sirnitex/NitexUI
- Addon name (in game): **NitexUI**, slash command `/nitex`
- **Starting from scratch.** Do NOT use, copy or build on any previous "NitexEssentials" addon or code. That name is retired.
- Current version: 0.1.0

## Non-negotiable rules

1. **Every update and version is pushed to the GitHub repo `NitexUI`.** No version exists only locally. Bump the version, commit, push.
2. **Only Blizzard's own API and systems.** No third-party libraries (no Ace3, LibStub, etc.) and no bundled dependencies. Keep the addon as minimal as possible.
3. **No custom systems or calculations without asking first.** If a feature needs our own engine, formulas, tracking or logic beyond what Blizzard's API provides, stop and ask the owner for permission before writing it.
4. **FPS and performance always come first.** Avoid OnUpdate loops, per-frame work, garbage-creating code in hot paths, and unnecessary event registrations. Prefer event-driven code, cache API results, and hook sparingly. If a feature costs performance, say so and ask.
5. **A disabled setting or module does NOTHING.** When off, it registers no events, creates no frames, installs no hooks and runs no code. Enabling it should work with `/reload` or live, but disabled means zero footprint.
6. **Modules are independent.** Each module works on its own, has no dependency on other modules, and can be removed without breaking the rest. The core only provides loading, saved variables and the options window.
7. **Always update the owner's local addon folders directly with each new version**, in addition to pushing to GitHub. Both installs get the same files:
   - `G:\World of Warcraft\_retail_\Interface\AddOns\NitexUI`
   - `G:\World of Warcraft\_forever_\Interface\AddOns\NitexUI`
8. **Must work on both Retail and Forever.** One codebase, both clients. The `.toc` lists both interface versions (retail 120105/120107 and Forever 16001 were used by the old install; verify before use). Guard any API that differs between clients instead of forking the code.

## Design

### Logo: Option A, "Rune N" (gold on slate)
- A gold N over a faint diamond rune. Closest to Blizzard's own icon style.
- Square 64x64 source, exported as 64x64 TGA.
- Used for: AddOn list icon (`## IconTexture`), minimap button, and the options window header.
- Key art stays inside the centre 86% because Blizzard crops icon edges, and it must read inside the round minimap mask (and at 32 px and 16 px).
- Colours: gold N with dark brown outline, diamond rune in muted bronze, background dark slate.

### Options window (from the owner's mock-up, "standalone Nitex window")
- Dark, near-black panel with thin gold/bronze border. Rounded corners where the API allows.
- Header: logo overlapping the top-left corner, title **NitexUI** in gold, version `v0.1.0` in grey, red close button (X) at top right.
- Left column: search box ("Search modules"), then module list. Each row has a status dot (green = on, grey = off) and an `On` / `Off` label on the right. Selected row has a gold-tinted highlight.
- Modules in the list: Action Bars, Chat, Tooltips, Minimap, Nameplates, Unit Frames.
- Right panel: module title (gold) with an **Enabled** checkbox at the top right, a short description line, a divider, then an **Options** section (gold heading) with that module's checkboxes, sliders (with live value, e.g. `100%`) and dropdowns.
- Footer: hint text "Open with /nitex or the AddOns button on the minimap", plus dark red **Defaults** and **Reload UI** buttons on the right.
- Opened with `/nitex` or the AddOns button on the minimap.
- Palette: near-black backgrounds, gold/yellow for titles and accents, muted grey for secondary text, green for "On", dark red for destructive/reload buttons.
- Settings window itself must also follow rule 4: no OnUpdate, build lazily on first open.

## Architecture guidelines

- The addon lives in `NitexUI/` at the repo root (this is the folder that gets copied into AddOns). Planned layout: `NitexUI.toc`, `Core/`, `UI/`, `Modules/`, `Media/`.
- Each module lives in its own file under `Modules/` and registers itself with the core. The core only calls a module's `Enable()` when its saved setting is on, and its `Disable()` must fully undo everything.
- Saved variables in one table, per-module sub-tables, with defaults applied only for modules that are loaded.
- Target the current retail interface version in the `.toc`.

## Code structure (as built in 0.1.0)

- `Core/Init.lua`: namespace, module registry (`NUI:NewModule`), login flow, `/nitex`, AddOns compartment click. Only registers ADDON_LOADED and PLAYER_LOGIN, then releases them.
- `Core/Database.lua`: `NitexUIDB` with `profiles`, `profileKeys` (one profile per character) and `ui` (window position).
- `Core/Profiles.lua`: switch, create, copy, reset, delete, export, import.
- `UI/`: `Theme.lua`, `Widgets.lua` (only plain Blizzard frame types, no OnUpdate), `Window.lua` (built lazily on first `/nitex`).
- `Modules/General`: homepage (status, login message option, reset window position, command list).
- `Modules/Profiles`: the profile page. `General` and `Profiles` are `alwaysOn` core pages with no Enabled checkbox.

### Writing a module
`NUI:NewModule(key, { title, desc, order, defaults, OnEnable(db), OnDisable(), OnProfileChanged(db), BuildOptions(page), Refresh(page) })`.
`enabled = false` is added to `defaults` automatically. `OnDisable` must undo everything `OnEnable` did. Add the file to the `.toc`.

### Profile sharing
Export/import uses Blizzard's own `C_EncodingUtil` (CBOR, deflate, base64), string prefix `!NUI1!`. Imported data is filtered against each module's `defaults` (known keys and matching types only). If a client has no `C_EncodingUtil`, sharing is switched off. Adding our own serializer for those clients needs the owner's permission (rule 3).

## Workflow checklist (every change)

1. Confirm the change respects rules 2-6 and 8 (ask if it needs a custom system).
2. Update version number in the `.toc`, the options window header and this file if it changed.
3. Commit with a clear message and push to `NitexUI` on GitHub.
4. Copy the new version into BOTH local AddOns folders listed in rule 7.
5. Tell the owner what changed and that `/reload` is needed.
