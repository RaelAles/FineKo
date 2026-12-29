<p align="right"><a href="https://raelales.com/apoiar" title="Support Rael Ales and his projects"><img src=".github/assets/support-en.svg" alt="Support me"></a></p>

# FineKo

FineKo is a set of three add-ons for the KOReader e-reader. They fetch book information and cover images from free online sources, show a random quote from your books when you open the app or wake the device, and draw each book's title and reading progress over its cover in the shelf.

## Commands

- Syntax-check all Lua files (same check as release CI): `find . -name '*.lua' -not -path './.git/*' -print0 | while IFS= read -r -d '' f; do luajit -e "assert(loadfile('$f'))" || exit 1; done`
- Syntax-check a single file: `luajit -e "assert(loadfile('atualizarmetadados.koplugin/main.lua'))"`
- Regenerate translation catalogs (`.po`/`.mo` for every plugin and language): `python3 i18n/build.py` — requires `msgfmt` (gettext) in PATH.
- Release: push a `v*` tag; `.github/workflows/release.yml` validates all Lua files with luajit, zips the repo, and publishes a GitHub Release.
- There is no automated test suite and no single-test command; CI only validates Lua syntax.

## Architecture

FineKo is three independent KOReader plugins, one per root-level `*.koplugin` directory. There is no shared runtime module between them and no compilation step: each plugin directory contains its own `main.lua`, `_meta.lua`, a copy of `fineko_i18n.lua`, and `l10n/<locale>/fineko.po` + `fineko.mo`.

- `atualizarmetadados.koplugin/main.lua` (`AtualizarMetadados`, a `WidgetContainer`): adds a "Atualizar metadados" entry to the FileManager file dialogs by invoking `addFileDialogButtons` on `FileManager`, history, collections, searcher and book info views, and patches `FileManagerBookInfo.extendProps` to show local ISBN/metadata. Sources are queried per ISBN by `searchGoogleBooks*` (v1, GData, ViewAPI), `searchOpenLibrary`, `searchInventaire`, `searchAmazon` (per-language domains) and `searchBingImages`/`extraCovers` for extra covers. `fetchMetadata`/`_fetchStep` run the sources as a progressive state machine; `mergeResults` normalizes and merges fields with scoring (field-level picker dialogs, `pickBestCover`, `showResultWindow`), and `applyMetadata`/`applyBestCover`/`renameToStandard` write results to the book via `DocSettings` and `FileManager`.
- `destaquealeatorio.koplugin/main.lua` (`RandomHighlight`): scans highlight sidecar metadata files across configured roots (`scanRoots`, incremental `scanTick`/`scanStep`, cached index in `indexCachePath`), picks an item with `pickFromIndex`/`pickFromHistory`/`pickRandomItem`, and shows it in a tappable `QuoteWidget` or `ButtonDialog`. Triggered on plugin `init` (startup) and `onResume` (wake from suspend), plus a manual menu action; behavior toggles live in `G_reader_settings` (`destaquealeatorio_on_startup`, `destaquealeatorio_on_resume`).
- `estantemosaico.koplugin/main.lua` + `em_overlay.lua` (`EstanteMosaico` / `Overlay`): works as a layer over the native Cover browser plugin in mosaic mode. `Overlay.apply()` is idempotent and monkeypatches `MosaicMenu._updateItemsBuildUI` (and `FileChooser._updateItemsBuildUI` when already in mosaic mode) to replace `paintTo` with `Overlay.paintItem`, which draws the title band and progress/completed badge from `paintBand`/`paintBadge`. Menu options `estantemosaico_band` and `estantemosaico_badge` are read at paint time, so toggling only repaints (`refresh`); `Overlay.restore()` undoes the patch when the shelf instance is closed.

### Localization

`i18n/translations.py` is the single source of truth: `MSGIDS` (Portuguese source strings used as msgids in `_(...)`), `TR` (translations for 21 languages) and `DOMAIN_KEYS`. `i18n/build.py` validates that every key has a domain and a translation in every language, verifies the three `fineko_i18n.lua` copies are byte-identical, writes the full catalog `fineko.mo` for each plugin and language, and requires the `Plural-Forms` header that KOReader's gettext loader expects.

Every plugin's `main.lua` and `_meta.lua` call `require("fineko_i18n").load(plugin_dir, "fineko")` at load time; `fineko_i18n.lua` normalizes the language from `G_reader_settings` (`language`) or `GetText.current_lang`, loads the matching `.mo`, falls back to `en`, and merges the catalog into the global gettext domain. Because the catalog is duplicated in each plugin and the module name is the same, load order does not matter.

## Diagram

```mermaid
flowchart TD

subgraph group_metadata["Metadata Updates"]
  node_metadata_plugin["Metadata plugin<br/>[main.lua]"]
  node_metadata_sources{{"Metadata sources"}}
  node_book_data[("Book data")]
end

subgraph group_highlights["Random Highlights"]
  node_highlight_plugin["Highlight plugin<br/>[main.lua]"]
  node_highlight_sidecars[("Highlight sidecars")]
  node_ko_events["KOReader events"]
end

subgraph group_shelf["Mosaic Shelf"]
  node_shelf_plugin["Mosaic plugin<br/>[main.lua]"]
  node_cover_browser["Cover browser"]
end

node_reader(("KOReader reader"))
node_translations[("Translation catalog<br/>[translations.py]")]

node_reader -->|"requests metadata"| node_metadata_plugin
node_metadata_plugin -->|"queries sources"| node_metadata_sources
node_metadata_plugin -->|"updates book"| node_book_data
node_reader -->|"requests quote"| node_highlight_plugin
node_ko_events -->|"triggers display"| node_highlight_plugin
node_highlight_plugin -->|"scans highlights"| node_highlight_sidecars
node_reader -->|"enables overlay"| node_shelf_plugin
node_shelf_plugin -->|"layers on"| node_cover_browser

click node_metadata_plugin "https://github.com/raelales/fineko/blob/main/atualizarmetadados.koplugin/main.lua"
click node_highlight_plugin "https://github.com/raelales/fineko/blob/main/destaquealeatorio.koplugin/main.lua"
click node_shelf_plugin "https://github.com/raelales/fineko/blob/main/estantemosaico.koplugin/main.lua"
click node_translations "https://github.com/raelales/fineko/blob/main/i18n/translations.py"

classDef toneNeutral fill:#f8fafc,stroke:#334155,stroke-width:1.5px,color:#0f172a
classDef toneBlue fill:#dbeafe,stroke:#2563eb,stroke-width:1.5px,color:#172554
classDef toneAmber fill:#fef3c7,stroke:#d97706,stroke-width:1.5px,color:#78350f
classDef toneMint fill:#dcfce7,stroke:#16a34a,stroke-width:1.5px,color:#14532d
classDef toneRose fill:#ffe4e6,stroke:#e11d48,stroke-width:1.5px,color:#881337
classDef toneIndigo fill:#e0e7ff,stroke:#4f46e5,stroke-width:1.5px,color:#312e81
classDef toneTeal fill:#ccfbf1,stroke:#0f766e,stroke-width:1.5px,color:#134e4a
class node_metadata_plugin,node_metadata_sources,node_book_data toneBlue
class node_highlight_plugin,node_highlight_sidecars,node_ko_events,node_translations toneAmber
class node_shelf_plugin,node_cover_browser toneMint
class node_reader toneIndigo
```

## Components

### Metadata Updates

- [Metadata plugin](https://github.com/raelales/fineko/blob/main/atualizarmetadados.koplugin/main.lua): `atualizarmetadados.koplugin/main.lua`
- **Metadata sources**
- **Book data**

### Random Highlights

- [Highlight plugin](https://github.com/raelales/fineko/blob/main/destaquealeatorio.koplugin/main.lua): `destaquealeatorio.koplugin/main.lua`
- **Highlight sidecars**
- **KOReader events**

### Mosaic Shelf

- [Mosaic plugin](https://github.com/raelales/fineko/blob/main/estantemosaico.koplugin/main.lua): `estantemosaico.koplugin/main.lua`
- **Cover browser**

### Other components

- **KOReader reader**
- [Translation catalog](https://github.com/raelales/fineko/blob/main/i18n/translations.py): `i18n/translations.py`

## Connections

- KOReader reader → Metadata plugin: requests metadata (evidence: `README.md`)
- Metadata plugin → Metadata sources: queries sources (evidence: `README.md`)
- Metadata plugin → Book data: updates book (evidence: `README.md`)
- KOReader reader → Highlight plugin: requests quote (evidence: `README.md`)
- KOReader events → Highlight plugin: triggers display (evidence: `README.md`)
- Highlight plugin → Highlight sidecars: scans highlights (evidence: `README.md`)
- KOReader reader → Mosaic plugin: enables overlay (evidence: `README.md`)
- Mosaic plugin → Cover browser: layers on (evidence: `README.md`)

## Diagram

```mermaid
flowchart TD

subgraph group_metadata["Metadata Updates"]
  node_metadata_plugin["Metadata plugin<br/>[main.lua]"]
  node_metadata_sources{{"Metadata sources"}}
  node_book_data[("Book data")]
end

subgraph group_highlights["Random Highlights"]
  node_highlight_plugin["Highlight plugin<br/>[main.lua]"]
  node_highlight_sidecars[("Highlight sidecars")]
  node_ko_events["KOReader events"]
end

subgraph group_shelf["Mosaic Shelf"]
  node_shelf_plugin["Mosaic plugin<br/>[main.lua]"]
  node_cover_browser["Cover browser"]
end

node_reader(("KOReader reader"))
node_translations[("Translation catalog<br/>[translations.py]")]

node_reader -->|"requests metadata"| node_metadata_plugin
node_metadata_plugin -->|"queries sources"| node_metadata_sources
node_metadata_plugin -->|"updates book"| node_book_data
node_reader -->|"requests quote"| node_highlight_plugin
node_ko_events -->|"triggers display"| node_highlight_plugin
node_highlight_plugin -->|"scans highlights"| node_highlight_sidecars
node_reader -->|"enables overlay"| node_shelf_plugin
node_shelf_plugin -->|"layers on"| node_cover_browser

click node_metadata_plugin "https://github.com/raelales/fineko/blob/main/atualizarmetadados.koplugin/main.lua"
click node_highlight_plugin "https://github.com/raelales/fineko/blob/main/destaquealeatorio.koplugin/main.lua"
click node_shelf_plugin "https://github.com/raelales/fineko/blob/main/estantemosaico.koplugin/main.lua"
click node_translations "https://github.com/raelales/fineko/blob/main/i18n/translations.py"

classDef toneNeutral fill:#f8fafc,stroke:#334155,stroke-width:1.5px,color:#0f172a
classDef toneBlue fill:#dbeafe,stroke:#2563eb,stroke-width:1.5px,color:#172554
classDef toneAmber fill:#fef3c7,stroke:#d97706,stroke-width:1.5px,color:#78350f
classDef toneMint fill:#dcfce7,stroke:#16a34a,stroke-width:1.5px,color:#14532d
classDef toneRose fill:#ffe4e6,stroke:#e11d48,stroke-width:1.5px,color:#881337
classDef toneIndigo fill:#e0e7ff,stroke:#4f46e5,stroke-width:1.5px,color:#312e81
classDef toneTeal fill:#ccfbf1,stroke:#0f766e,stroke-width:1.5px,color:#134e4a
class node_metadata_plugin,node_metadata_sources,node_book_data toneBlue
class node_highlight_plugin,node_highlight_sidecars,node_ko_events,node_translations toneAmber
class node_shelf_plugin,node_cover_browser toneMint
class node_reader toneIndigo
```

## Components

### Metadata Updates

- [Metadata plugin](https://github.com/raelales/fineko/blob/main/atualizarmetadados.koplugin/main.lua): `atualizarmetadados.koplugin/main.lua`
- **Metadata sources**
- **Book data**

### Random Highlights

- [Highlight plugin](https://github.com/raelales/fineko/blob/main/destaquealeatorio.koplugin/main.lua): `destaquealeatorio.koplugin/main.lua`
- **Highlight sidecars**
- **KOReader events**

### Mosaic Shelf

- [Mosaic plugin](https://github.com/raelales/fineko/blob/main/estantemosaico.koplugin/main.lua): `estantemosaico.koplugin/main.lua`
- **Cover browser**

### Other components

- **KOReader reader**
- [Translation catalog](https://github.com/raelales/fineko/blob/main/i18n/translations.py): `i18n/translations.py`

## Connections

- KOReader reader → Metadata plugin: requests metadata (evidence: `README.md`)
- Metadata plugin → Metadata sources: queries sources (evidence: `README.md`)
- Metadata plugin → Book data: updates book (evidence: `README.md`)
- KOReader reader → Highlight plugin: requests quote (evidence: `README.md`)
- KOReader events → Highlight plugin: triggers display (evidence: `README.md`)
- Highlight plugin → Highlight sidecars: scans highlights (evidence: `README.md`)
- KOReader reader → Mosaic plugin: enables overlay (evidence: `README.md`)
- Mosaic plugin → Cover browser: layers on (evidence: `README.md`)
