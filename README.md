# Anki card mining for KOReader

![KOReader plugin](https://img.shields.io/badge/KOReader-plugin-blue)
[![CI](https://github.com/D0m7n7c/anki.koplugin/actions/workflows/ci.yml/badge.svg)](https://github.com/D0m7n7c/anki.koplugin/actions/workflows/ci.yml)
![License: AGPL-3.0-or-later](https://img.shields.io/badge/license-AGPL--3.0--or--later-green)

Turns KOReader dictionary look-ups into Anki cards, offline. Tap a word, tap Add
to Anki: the card is built from the sentence and your local dictionaries and
queued on the device. Sync sends the queue to Anki via AnkiConnect.

Works on old and new KOReader: uses `addToDictButtons` and falls back to the
`onDictButtonsReady` event.

## Features

- Add to Anki button in the dictionary pop-up.
- Fully offline: only KOReader's local dictionaries, no translation service, no
  network, no dependencies.
- Tag palette per profile, tags chosen per card.
- Optional book tag `book::<title>` to filter cards by book.
- Named profiles, picked per book by language, overridable per book.
- Offline queue, sent to Anki on sync.
- Desktop Anki: a missing deck or note type is created on the first sync.

## The card

| Side | Field | Source |
| --- | --- | --- |
| Front | `Sentence` | sentence with the looked-up word marked |
| Front | `FrontDefinition` | front dictionary (usually monolingual, target language) |
| Back | `BackDefinition` | back dictionary (usually bilingual, target to native language) |

A missing dictionary or entry gives a placeholder (`[No dictionary assigned]`,
`[No entry in “<dict>”]`) and the tag `no-dict-entry`, so incomplete cards are
easy to find. The card type is a module in `cardtypes/`; later card types build
on it ([Roadmap](#roadmap)).

## Requirements

- A recent KOReader on any device (Tolino, Kobo, PocketBook, Android, …).
- Anki with AnkiConnect, reachable from the device.
- One StarDict dictionary in KOReader per dictionary role you use.

### AnkiConnect on Android

[AnkiConnect Android](https://github.com/KamWithK/AnkiconnectAndroid) works but
cannot create note types or decks (no `createModel`, no `createDeck`). Create
them once in AnkiDroid: the note type `KOReader Offline` with exactly the fields
`Word`, `Sentence`, `FrontDefinition`, `BackDefinition`, plus the deck. Desktop
Anki does this automatically.

## Installation

1. Download the repository (`Code ▸ Download ZIP`) or clone it.
2. Copy the contents into a folder named exactly `anki.koplugin` (the name must
   end in `.koplugin`).
3. Put it into KOReader's `plugins` folder, on Android usually:
   ```
   /storage/emulated/0/koreader/plugins/anki.koplugin/
   ```
4. Restart KOReader. The plugin is in the search menu (magnifying glass) under
   Settings ▸ Anki settings, next to the dictionary settings.

### Updating

Delete the old `anki.koplugin` folder before copying the new one: leftover files
of the old version can crash KOReader. Profiles and queue are kept, they live in
KOReader's `settings` folder (`anki_koplugin.lua`, `anki_koplugin_queue.jsonl`).

## Setup

1. Anki settings ▸ AnkiConnect settings: enter the URL (e.g.
   `http://127.0.0.1:8765`, or the LAN IP of the computer running Anki), tap Test.
2. Anki settings ▸ New profile: a wizard for name, deck, languages, front and back
   dictionary, tags and book tag. Each step is confirmed with Next; without a
   sensible default nothing is pre-selected. Works offline too: if AnkiConnect
   is unreachable, you type the deck name.

A book gets the profile whose target language matches the book's language from
KOReader's book information (file metadata, or your own value under Book
information). If several match, the plugin asks once per book. Change the choice
under Anki settings ▸ Profile for this book; edit, rename or delete profiles
under Manage profiles.

## Tags

- Auto tag: set per profile, on every card, pre-selected in the tag dialog.
- Tag palette: optional tags, picked per card in the dialog after Add to Anki.
  No palette, no dialog: the card is saved at once and the message lists its tags.
- Book tag: off by default, turned on per profile. Form `book::<title>`, e.g.
  `book::Der_Prozess`. The title is the one KOReader shows (Book information,
  else file metadata, else file name) without the subtitle after the first `: `,
  so “Broken Money: Warum …” becomes `book::Broken_Money`. Shown in the tag
  dialog or the message. Change it for the open book under Anki settings ▸ Book
  tag; a blank field restores the automatic tag.

In Anki, `tag:book` finds the cards of all books and the sidebar groups them
under "book". Anki tags cannot contain spaces, so spaces become `_`
(`hard word` → `hard_word`).

## Duplicates

Always added, even if the word is already in Anki; no check, no setting. Desktop
Anki marks duplicates in its editor and lists them under Browse ▸ Notes ▸ Find
Duplicates, to tag or delete them later.

## Usage

- Mine: look a word up, tap Add to Anki, pick tags (only with a tag palette),
  tap Add. Word, sentence and dictionary entries are captured at the tap; the
  note goes to the queue, whose size shows next to Sync now.
- Sync: Anki settings ▸ Sync now. On desktop Anki, a missing deck or note type
  can be created on the spot, then the sync continues.

Move or hide the pop-up button under KOReader's Dictionary settings ▸ Customize
buttons.

## Troubleshooting

### Dictionary fields are empty

The note type in Anki lacks `FrontDefinition` or `BackDefinition` (e.g. an older
note type with the same name). Rename or delete it in Anki so the plugin can
create `KOReader Offline` with the right fields. On AnkiConnect Android, create
it yourself (see above).

### "Connection failed" with AnkiConnect Android

Update the plugin: the connection check uses the `version` action, which
AnkiConnect Android supports.

### Sync says "Couldn't get model ID"

The note type is missing in AnkiDroid and AnkiConnect Android cannot create it.
Add it as described under AnkiConnect on Android.

### The Add to Anki button is missing

Check that KOReader loads this plugin and not an older copy, then restart
KOReader completely.

## Roadmap

More card types on top of the offline one, fetched online during sync:

- Machine translation of the sentence.
- Pronunciation audio.

## Development

Pure-logic modules are tested with
[busted](https://lunarmodules.github.io/busted/), everything is linted with
[luacheck](https://github.com/lunarmodules/luacheck):

```bash
luarocks install busted luacheck   # once
busted                             # run the tests
luacheck .                         # lint
```

CI runs both on every push (`.github/workflows/ci.yml`). KOReader-facing code is
isolated in `koreader_compat.lua`; the rest is plain Lua, tested outside
KOReader.

## Contributing

Issues and pull requests are welcome. Use
[Conventional Commits](https://www.conventionalcommits.org/) and update
`CHANGELOG.md`.

## Credits

Fork of [Ajatt-Tools/anki.koplugin](https://github.com/Ajatt-Tools/anki.koplugin)
(AGPL-3.0), the original KOReader Anki mining plugin, largely rewritten around
offline capture and profiles.

## License

[AGPL-3.0-or-later](./LICENSE), inherited from the upstream project.
