# Map, Stealth & Controls

> Spoiler-free World Map layers, amber compass glow, `Undetected` stealth rules, keybinds, requirements, installation, and project development.

**English** | [Español](map-stealth-and-controls.es.md) | [Back to README](../../README.md)

---

## World Map Search, Location & Discovery Areas (`M`)

- Displays per-target approximate search circles using a fixed random offset (with automatic radius scaling on city/subzone maps) and optional soft-orange captured target location circles; circles clear per target as each objective is completed (as well as when the quest is completed or deactivated).
- All three map layers (**Search Areas**, **Location**, and **Discovery**) are off by default for players and can be toggled independently per quest in **MAP MARKERS** (while any **Show map markers: not recommended** note from **Recommend no map markers to player** appears in **MISSION DETAILS**).
- **Show on Map** (`M`) remains available whenever a map/area is defined.
- **Compass Area Glow:** Displays a gold/amber border glow on the compass when you are inside an active target area.

---

## Stealth (`Undetected`)

- Use the **Undetected Stealth Condition** dropdown in the quest editor (`Disabled`, `Optional`, or `Required`) to track stealth as a bonus condition or fail the quest immediately upon detection.

---

## Controls (`Settings -> Controls -> RPQuest - Custom Quests`)

| Action | Description |
| :--- | :--- |
| **Capture Target Under Reticle (NPC)** | Captures the living NPC currently under your reticle into the quest draft. |
| **Open / Close Custom Quests Tab** | Opens or closes the Quest Journal directly on the **RPQuests** tab. |
| **Open / Cycle Quest Parchments** | Opens or cycles through unlocked quest parchments in ESO's Lore Reader. |

---

## Requirements & Compatibility

- **Game Version:** The Elder Scrolls Online (`APIVersion: 101051 101052`)
- **External Libraries:** None (`Zero-Dependency`)
- **SavedVariables:** `RPQuest_SavedVariables` (account-wide, isolated per megaserver)
- **Supported Languages:** English (`en`), German (`de`), Spanish (`es`), French (`fr`), Japanese (`jp`), Russian (`ru`), Simplified Chinese (`zh`)

---

## Installation

1. Download the latest release archive (or clone this repository).
2. Extract the `RPQuest` folder into your ESO AddOns directory:
   - **Windows:** `Documents\Elder Scrolls Online\live\AddOns\RPQuest\`
   - **macOS:** `~/Documents/Elder Scrolls Online/live/AddOns/RPQuest/`
   - **Linux (Steam/Proton):** `<SteamLibrary>/steamapps/compatdata/306130/pfx/drive_c/users/steamuser/Documents/Elder Scrolls Online/live/AddOns/RPQuest/`
3. Verify that `RPQuest.txt` is located directly inside `AddOns/RPQuest/RPQuest.txt`.
4. Launch ESO and enable **RPQuest** in the **Add-Ons** menu. No external libraries are required.

---

## Project Structure & Development

```text
RPQuest/
├── RPQuest.txt                  # Official ESO add-on manifest
├── RPQuest.lua                  # Entry point & EVENT_ADD_ON_LOADED lifecycle
├── Bindings.xml                 # Native keybind definitions
├── readme.txt                   # Plaintext package readme for ESOUI
├── LICENSE                      # GNU General Public License v3.0
├── lang/                        # Localization dictionaries (en, de, es, fr, jp, ru, zh)
├── src/                         # Addon modules (Codecs, Mail, Runtime, Trackers, Journal UI)
├── scripts/                     # Verification, ESOUI compliance, hooks & ZIP packaging
├── docs/
│   ├── esoui-description.bbcode # ESOUI addon page BBCode description
│   ├── manuals/                 # Topic-based bilingual manuals (EN + ES)
│   ├── release-checklist.md     # Pre-release & promotion checklist
│   ├── roadmap-references.md    # Feature & UX reference notes
│   └── adr/                     # Architecture Decision Records (MADR)
└── tests/                       # Hermetic unit test suite runner (LuaJIT) & EsoUI mocks
```

### Running Tests
```bash
./scripts/check.sh
luajit tests/run.lua
./scripts/check-esoui.sh
```
