# Emoji Picker

A centered emoji picker for searching, copying, and pasting emoji in Dux Shell.
Search works in English and 20 other languages.

![screenshot](screenshot.png)
## Installation

Open Dux Shell Settings → Plugins, find **Emoji Picker**, then install and enable it.

## Usage

Bind this command to a compositor shortcut:

```bash
dms ipc call emojiPicker toggle
```

Additional commands:

```bash
dms ipc call emojiPicker open
dms ipc call emojiPicker close
```

## Multilingual search

Search is not limited to English. Emoji names and tags from [Unicode CLDR](https://github.com/unicode-org/cldr/tree/main/common/annotations) (`common/annotations` plus `common/annotationsDerived`, which supplies localized flag names) are bundled as per-locale JSON files under `i18n/` for the locales below:

`ar` · `bg` · `de` · `es` · `fa` · `fr` · `he` · `hu` · `it` · `ja` · `ko` · `nl` · `pl` · `pt` · `ru` · `sv` · `tr` · `uk` · `vi` · `zh_CN` · `zh_TW`

English is always searchable. In **Settings → Search Language**, you can choose **Auto (UI / System)** (default, loads only your active UI or system locale), **English only**, a specific language, or **All Languages**. For example, each of these queries finds 😀:

| Query | Language |
| :--- | :--- |
| `笑脸` / `高兴` | Chinese (Simplified) |
| `笑顔` | Japanese |
| `cara sonriendo` | Spanish |
| `visage rieur` | French |
| `grinsendes gesicht` | German |

Esperanto (`eo`) has no CLDR annotation data, so that locale falls back to the English keywords.

## Controls

| Input | Action |
| --- | --- |
| Left click | Copy emoji |
| Right click | Copy and paste emoji |
| Shift+left click | Add emoji to the composition queue |
| Shift+Enter | Add selected emoji to the composition queue |
| Enter / Ctrl+C | Copy queued emojis, or the selected emoji when the queue is empty |
| Ctrl+Enter / Ctrl+V | Copy and paste queued emojis, or the selected emoji when the queue is empty |
| Ctrl+F | Return focus to the search bar and select all search text |
| Backspace | Remove the last queued emoji when the grid is focused or search is empty |
| Backspace / Delete in grid | Clear the search and return focus to the search bar when the queue is empty |
| Typing anywhere | Focus search and type into it |
| Down / Tab from search | Focus the first emoji |
| Ctrl+Tab / Ctrl+Shift+Tab | Select the next / previous category |
| Left / Right on categories | Move between categories |
| Down from categories | Focus the first emoji |
| Arrow keys | Navigate the emoji grid |
| Ctrl+H / Ctrl+J / Ctrl+K / Ctrl+L | Vim-style left / down / up / right navigation |
| Up from the first row | Return to the search bar |
| Escape | Discard a non-empty queue; close the picker when the queue is empty |

### Categories

| Shortcut | Category |
| --- | --- |
| Ctrl+\` | Recently Used |
| Ctrl+1 | Smileys & People |
| Ctrl+2 | Animals & Nature |
| Ctrl+3 | Food & Drink |
| Ctrl+4 | Activities |
| Ctrl+Q | Travel & Places |
| Ctrl+W | Objects |
| Ctrl+E | Symbols |
| Ctrl+R | Flags |

## Settings

Open Dux Shell Settings → Plugins → Emoji Picker to change:

- Default category
- Search language (`Auto (UI / System)` by default, `English only`, a specific locale, or `All Languages`)
- Picker size
- Recent history size
- Emojis per row
- Copy confirmation toast
- Default action

Set **Default Action** to *Paste at cursor* to make left click and Enter paste, and right click and Ctrl+Enter copy only.

## Credits

- [Emote](https://github.com/tom-james-watson/emote) for the emoji catalog and inspiration
- [OpenMoji](https://openmoji.org/) for the emoji metadata credited by Emote
- [Unicode CLDR](https://github.com/unicode-org/cldr/tree/main/common/annotations) for multilingual emoji search annotations (Unicode-3.0)

See [ATTRIBUTION.txt](ATTRIBUTION.txt), [LICENSE-EMOTE.md](LICENSE-EMOTE.md), and [LICENSE-UNICODE.txt](LICENSE-UNICODE.txt) for attribution and licensing details.

## License

GPL-3.0-or-later.

## Translations

<!-- TRANSLATIONS_TABLE_START -->
| Language | Locale | Progress | Coverage | Status |
| :--- | :--- | :---: | :---: | :---: |
| Arabic | `ar` | 37/81 | 45.7% | 🟠 In Progress |
| Bulgarian | `bg` | 37/81 | 45.7% | 🟠 In Progress |
| German | `de` | 37/81 | 45.7% | 🟠 In Progress |
| Esperanto | `eo` | 37/81 | 45.7% | 🟠 In Progress |
| Spanish | `es` | 37/81 | 45.7% | 🟠 In Progress |
| Persian | `fa` | 37/81 | 45.7% | 🟠 In Progress |
| French | `fr` | 37/81 | 45.7% | 🟠 In Progress |
| Hebrew | `he` | 37/81 | 45.7% | 🟠 In Progress |
| Hungarian | `hu` | 37/81 | 45.7% | 🟠 In Progress |
| Italian | `it` | 37/81 | 45.7% | 🟠 In Progress |
| Japanese | `ja` | 37/81 | 45.7% | 🟠 In Progress |
| Korean | `ko` | 37/81 | 45.7% | 🟠 In Progress |
| Dutch | `nl` | 37/81 | 45.7% | 🟠 In Progress |
| Polish | `pl` | 37/81 | 45.7% | 🟠 In Progress |
| Portuguese | `pt` | 37/81 | 45.7% | 🟠 In Progress |
| Russian | `ru` | 37/81 | 45.7% | 🟠 In Progress |
| Swedish | `sv` | 37/81 | 45.7% | 🟠 In Progress |
| Turkish | `tr` | 37/81 | 45.7% | 🟠 In Progress |
| Ukrainian | `uk` | 37/81 | 45.7% | 🟠 In Progress |
| Vietnamese | `vi` | 37/81 | 45.7% | 🟠 In Progress |
| Chinese (Simplified) | `zh_CN` | 37/81 | 45.7% | 🟠 In Progress |
| Chinese (Traditional) | `zh_TW` | 37/81 | 45.7% | 🟠 In Progress |
<!-- TRANSLATIONS_TABLE_END -->
