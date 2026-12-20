# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-12-20

### Added
- **Profiles can be created without AnkiConnect.** When AnkiConnect is not
  reachable (no network, Anki closed), the deck step asks for the deck name
  instead of stopping. Without a network connection AnkiConnect is not asked at
  all, unless it runs on the device itself (`localhost` / `127.0.0.1`).
- The profile overview (wizard summary and Manage profiles) shows the book tag
  setting on its own line, and it can be switched directly in Manage profiles.
- **Book tag** `book::<title>` on every card when turned on in the profile (off by
  default), made from the title KOReader shows without its subtitle (the part
  after the first `: `). It is shown in the tag dialog, or in the message when
  there is no dialog. **Book tag** in Anki settings changes it for the open book.
- **Several matching profiles:** "Add to Anki" asks which one to use for the book
  instead of silently taking the alphabetically first.

### Fixed
- Notes without tags failed on AnkiConnect Android: an empty tag list was sent
  as a JSON object (`{}`) instead of a list (`[]`).
- Tags with spaces were split into several tags by AnkiConnect; spaces now
  become `_`.
- The first card mined in a book (after the "Profile … will be used" prompt)
  could lose its sentence: the note was built after the pop-up had closed. The
  word, sentence and dictionary entries are now captured the moment you tap
  "Add to Anki".
- The book's language now comes from KOReader's book information, so a language
  set under "Book information" in KOReader is used too.
- The "Create and sync" prompt now creates the deck and note type of the note
  that failed, not those of the current book's profile. Previously, syncing from
  a book with a different profile created the wrong deck and showed the prompt
  again on every sync.
- One note with a missing deck no longer blocks the rest of the queue: all other
  notes are still sent.
- A deck or note type that cannot be created (e.g. on AnkiConnect Android) now
  shows a clear message instead of repeating the prompt.
- The final sync message counts notes that were synced before the prompt.
- "Tags:" was empty in Manage profiles when no auto tag was set.
- "Add to Anki" without any profile no longer claims that no profile matches the
  book's language.

### Changed
- **Duplicates are always added.** Every mined word becomes a card, also when it
  is already in Anki; there is no duplicate check and no "already in Anki" count.
  Previously desktop Anki rejected a word that existed anywhere in the
  collection (e.g. a German "Hand" when an English "Hand" existed) and the note
  was dropped from the queue without notice, while AnkiConnect Android added it.
  Any error from Anki now keeps the note in the queue.
- The tag dialog after "Add to Anki" only appears when there is a choice (the
  profile has a tag palette). Otherwise the card is saved at once and the
  message lists its tags (`Saved to queue (3)` / `Tags: KOReader, book::…`).
- All messages reviewed for correct English: full sentences, typographic quotes,
  identical wording wherever the same thing is reported (e.g. the connection
  test). Messages shown from the dictionary pop-up name the full menu path.
- Sync without AnkiConnect reports "AnkiConnect is not reachable" instead of the
  raw network error.
- Placeholders on new cards are capitalized: `[No dictionary assigned]`,
  `[No entry in “<dict>”]`.

## [0.1.0] - 2026-08-07

First release of an offline-first rewrite of Ajatt-Tools/anki.koplugin.

### Added
- **Offline card capture.** The card is built entirely from KOReader's local
  dictionaries at look-up time — no translation service or network required.
- **Offline card type `KOReader Offline`** (`Word`, `Sentence`, `FrontDefinition`,
  `BackDefinition`), as a pluggable module under `cardtypes/`.
- **Dictionary roles** (Front / Back). Entries are pulled from the pop-up results
  **by dictionary name**, so it doesn't matter which dictionary was on screen when
  the word was tapped. Missing entries become placeholders and add a
  `no-dict-entry` tag.
- **Named profiles** with a **New profile** wizard (Back/Cancel navigation,
  checkbox selection confirmed with **Next**), **Manage profiles**
  (edit/rename/delete), and a global AnkiConnect connection.
- **Per-book profile selection** by document language, with a manual override.
- **Per-card tag palette** offered in a dialog on every mine.
- **Offline JSONL queue** with a **Sync now** action; duplicates are treated as
  done, other failures stay queued.
- **Reactive setup** on desktop Anki: a missing deck/note type is created on the
  first sync via a confirmation prompt.
- **Note-type conflict detection**: if a note type of the same name exists with
  different fields, the plugin reports it (rename/delete in Anki) instead of
  writing into the wrong fields.
- Project tooling: **README**, `CHANGELOG.md`, `.luacheckrc`, **busted** tests for
  the pure-logic modules, and a **luacheck + busted CI** workflow.

### Changed
- Reworked around KOReader's current `addToDictButtons` API, with the legacy
  `onDictButtonsReady` event kept as a fallback.
- All KOReader-facing calls isolated behind `koreader_compat.lua`.

### Compatibility
- Works with desktop Anki + AnkiConnect. Also works with
  [AnkiConnect Android](https://github.com/KamWithK/AnkiconnectAndroid), except
  that it cannot create note types/decks there — create `KOReader Offline` and its
  deck manually in AnkiDroid (see README).
