# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-12-20

### Added
- Profile creation without AnkiConnect: if it is unreachable (no network, Anki
  closed), the deck step asks for the deck name. Without a network AnkiConnect
  is not contacted at all, unless it runs on the device (`localhost`,
  `127.0.0.1`).
- Book tag `book::<title>`, set per profile, off by default. Made from the title
  KOReader shows, without the subtitle after the first `: `. Shown in the tag
  dialog or the message; Anki settings ▸ Book tag changes it for the open book.
- Book tag setting on its own line in the profile overview (wizard summary,
  Manage profiles), switchable in Manage profiles.
- Several profiles matching the book's language: Add to Anki asks which one to
  use, instead of silently taking the alphabetically first.

### Fixed
- AnkiConnect Android rejected notes without tags: the empty tag list was sent
  as `{}` instead of `[]`.
- AnkiConnect split tags with spaces into several tags; spaces now become `_`.
- The first card of a book (after the "Profile … will be used" prompt) could
  lose its sentence, as the note was built after the pop-up had closed. Word,
  sentence and dictionary entries are now captured at the tap.
- The book's language now comes from KOReader's book information, so a language
  set under Book information is used.
- "Create and sync" creates the deck and note type of the failed note, not those
  of the current book's profile. Before, syncing from a book with another
  profile created the wrong deck and repeated the prompt on every sync.
- A note with a missing deck no longer blocks the rest of the queue.
- A deck or note type that cannot be created (e.g. on AnkiConnect Android) gives
  a clear message instead of repeating the prompt.
- The final sync message includes notes synced before the prompt.
- "Tags:" in Manage profiles was empty without an auto tag.
- Add to Anki without any profile no longer claims that no profile matches the
  book's language.

### Changed
- Duplicates are always added; no check, no "already in Anki" count. Before,
  desktop Anki rejected a word found anywhere in the collection (e.g. a German
  "Hand" next to an English "Hand") and the note silently left the queue, while
  AnkiConnect Android added it. Any error from Anki now keeps the note queued.
- The tag dialog only appears with a tag palette. Otherwise the card is saved at
  once and the message lists its tags (`Saved to queue (3)`,
  `Tags: KOReader, book::…`).
- All messages reviewed for correct English: full sentences, typographic
  quotes, one wording per situation (e.g. the connection test). Messages from
  the dictionary pop-up name the full menu path.
- Sync without AnkiConnect reports "AnkiConnect is not reachable" instead of the
  raw network error.
- Card placeholders are capitalized: `[No dictionary assigned]`,
  `[No entry in “<dict>”]`.

## [0.1.0] - 2026-08-07

First release of an offline-first rewrite of Ajatt-Tools/anki.koplugin.

### Added
- Offline capture: the card is built from KOReader's local dictionaries at
  look-up time, without translation service or network.
- Card type `KOReader Offline` (`Word`, `Sentence`, `FrontDefinition`,
  `BackDefinition`), a module under `cardtypes/`.
- Dictionary roles (front, back), taken from the pop-up results by dictionary
  name, independent of the dictionary on screen. Missing entries become
  placeholders and add the tag `no-dict-entry`.
- Named profiles: New profile wizard (Back and Cancel, checkbox choices
  confirmed with Next), Manage profiles (edit, rename, delete), one global
  AnkiConnect connection.
- Per-book profile selection by document language, with manual override.
- Per-card tag palette in a dialog on every mine.
- Offline JSONL queue with Sync now. Duplicates count as done, other failures
  stay queued.
- Reactive setup on desktop Anki: a missing deck or note type is created on the
  first sync after a prompt.
- Note type conflict detection: a note type of the same name with different
  fields is reported (rename or delete it in Anki) instead of being filled
  wrongly.
- Tooling: README, `CHANGELOG.md`, `.luacheckrc`, busted tests for the
  pure-logic modules, CI with luacheck and busted.

### Changed
- Built on KOReader's `addToDictButtons` API, with the legacy
  `onDictButtonsReady` event as fallback.
- All KOReader calls isolated in `koreader_compat.lua`.

### Compatibility
- Desktop Anki with AnkiConnect.
  [AnkiConnect Android](https://github.com/KamWithK/AnkiconnectAndroid) works
  too, but cannot create note types or decks: create `KOReader Offline` and its
  deck in AnkiDroid (see README).
