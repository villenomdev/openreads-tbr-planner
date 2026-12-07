# Openreads TBR Planner

<p align='center'>
 <img src='doc/github/github-banner.png' width='100%'/>
</p>

[![GitHub tag (latest by date)](https://img.shields.io/github/v/tag/villenomdev/openreads-planejador?label=latest%20version&style=flat-square)](https://github.com/villenomdev/openreads-planejador/releases/latest)

**Openreads TBR Planner** is a privacy-oriented, open-source, cross-platform
book tracker written in Flutter for Android and iOS. It is a **fork of
[Openreads](https://github.com/mateusz-bak/openreads)** that adds two
features on top of the original app:

- a **Reading Planner (TBR Planner)** — plan *when* you will read the books
  on your wishlist, with dates, daily page goals and a calendar view;
- a **Catalog** — a read-only calendar of the books you have actually
  finished, built from your library.

Everything from Openreads is still here: four book lists (finished,
currently reading, want to read, unfinished), Open Library lookup, barcode
scanning, manual entry, statistics, tags, and CSV import/export. All data
stays on your device.

## Features

- Track books in four lists: finished, currently reading, want to read and
  unfinished.
- Add a book by looking it up in the [Open Library](https://openlibrary.org/)
  database, scanning its barcode, or entering its details manually.
- Custom tags, filters and statistics, including yearly reading challenges.
- **Reading Planner**: a wishlist, dated reading plans, a calendar view and
  a finished list, kept separate from the main library lists.
- **Catalog**: a calendar view of your finished readings, read straight from
  your library — no extra data entry.
- Planner backup import/export as a `tbr_planner.db` SQLite file, compatible
  with the KOReader TBR format.
- Works in the language you choose in Settings — the Planner and Catalog
  names and menus follow the app language (see
  [Language](#language)).

## Reading Planner (TBR Planner)

### The concept

A "to be read" list tells you *what* you want to read, but not *when*.
The Reading Planner adds the *when*: every book you intend to read gets a
place in time — a start date, an end date and, optionally, a daily page
goal. Books you are only dreaming about stay in the **Wishlist**, without
any date attached, until you decide to schedule them.

The Planner is a separate workspace inside the app. It has its own storage
(a `plannerTable` in the app database), so planning a book never changes
your main library lists, and finishing a book in the main library does not
automatically create or change a plan.

### How it works

Open the Planner from the home screen menu (⋮ → **Planner**) or from
Settings → **Planner**. It has four tabs:

1. **Wishlist** — books you want to read someday. No dates are required
   here. Add a book manually or pick one from your library; the title,
   author, page count and tags are filled in for you when you pick a book
   from the library. Wishlist items are ordered by priority, then by title.
2. **Planned** — books with a reading plan. Each plan has a start date, an
   end date, and optionally a total page count, a daily page goal, a
   priority, tags and a note or goal. The list is ordered by start date,
   then by priority.
3. **Calendar** — a month view of your plans. Each planned book appears as
   a block spanning its start and end dates. Tap a day to see the plans for
   that day, or to add a new plan starting on that date. Books that are
   active today are highlighted, and overdue plans are flagged.
4. **Finished** — plans you marked as finished. This is the Planner's own
   finished list; it is not the same as the Catalog (see below).

#### From wishlist to planned

1. In the **Wishlist** tab, tap **+** to add a book, or open an existing
   wishlist item and choose **Plan dates**.
2. In the plan dialog, set a **start date** and an **end date**. Both dates
   are required to move a wishlist item to **Planned** — the dialog will
   not save the plan without them.
3. Optionally set the **total pages** and **pages per day**. With a start
   date, a page count and a daily goal, **Calculate end date** works out
   the end date for you. If you move the start date of an existing plan,
   **Keep duration** shifts the end date so the plan keeps its length.
4. Save. The book moves to the **Planned** tab and appears on the
   calendar. If the end date ends up before the start date, the dialog
   corrects the order automatically.

#### Finishing, pausing and going back

- Mark a planned book as finished and it moves to the **Finished** tab.
- Move a planned book back to the **Wishlist** and its dates are cleared —
  it becomes a wish again, not a commitment.
- Delete a plan from the item menu. Deleting a plan never deletes the book
  from your library.

#### Planner backup

Planner → **Backup** exports all of your plans (Wishlist, Planned and
Finished) to a `tbr_planner.db` file, and imports plans back from such a
file. The file is a SQLite database that also contains the
KOReader-compatible `tbr_items` tables, so plans can be exchanged with
KOReader's TBR workflow. Importing matches plans by title and updates
existing ones instead of creating duplicates.

## Catalog

### The concept

The Catalog answers a different question from the Planner: not "what will
I read?", but "what have I actually finished, and when?". It is a
read-only calendar of your finished readings. You do not add anything to
it by hand — it is built automatically from the books already in your
library.

### How it works

Open the Catalog from the home screen menu (⋮ → **Catalog**) or from
Settings → **Catalog**. It shows a calendar in which every finished
reading appears as a block from its start date to its finish date (when a
reading has no start date, the finish date is used for both ends). Tap an
entry to open the book's details.

The Catalog is built only from your main library:

- books whose status is **Finished**, and
- any book that has a reading with a finish date.

Entries are deduplicated, so a book finished once appears once per finished
reading, even if it is also in other lists.

### How the Catalog differs from the Planner

The two features are deliberately separate:

| | Reading Planner | Catalog |
|---|---|---|
| **Source of data** | Its own `plannerTable` (plans you create) | Your main library (finished readings) |
| **What it shows** | Wishlist, dated plans, finished plans | Finished readings on a calendar |
| **Can you edit it?** | Yes — add, plan, edit, finish, delete | No — it is read-only; edit the book in the library |
| **Does one update the other?** | No | No |

Marking a plan as finished in the Planner puts it in the Planner's
**Finished** tab, but it does **not** add the book to the Catalog. A book
only appears in the Catalog when it is finished in the main library (with
a reading finish date). Likewise, finishing a book in the library does not
create or change any plan. This separation keeps planning (intentions)
and the Catalog (what actually happened) from getting mixed up.

## Language

The app follows the language selected in Settings → Language. The
**Planner** and **Catalog** names in the menus, in Settings, in the screen
titles and in the Planner tabs change with that setting, in all languages
supported by Openreads. The Planner and Catalog names are translated in
every supported language; the remaining Planner messages are available in
English and Brazilian Portuguese and fall back to English in other
languages. Contributions with translations for the Planner strings are
welcome (see [Contributing](#contributing)).

## Get the app

### Android (APK)

1. Go to the
   [latest release](https://github.com/villenomdev/openreads-planejador/releases/latest).
2. Download **`openreads-tbr.apk`** (the universal APK; per-ABI builds
   named `openreads-tbr-arm64.apk`, `openreads-tbr-armeabi-v7a.apk` and
   `openreads-tbr-x86_64.apk` are attached to the same release).
3. Open the file on your Android device and allow installation from that
   source when asked.

The APK is built on GitHub itself: every tag triggers the
`Build Openreads TBR Planner APK` workflow (`.github/workflows/build_apk.yml`),
which compiles the release APK with Flutter and uploads it to the release.
A published release also triggers `.github/workflows/github_release.yml`,
which attaches the renamed APK files to the release. No local build is
needed to get the APK.

> ⚠️ If you already have the original Openreads app installed, this fork
> installs as a separate app (same package id, different display name), so
> back up your books first if you plan to move your data.

## Build from source

1. Clone this repository:

   ```sh
   git clone https://github.com/villenomdev/openreads-planejador.git
   cd openreads-planejador
   ```

2. Download dependencies:

   ```sh
   flutter pub get
   ```

3. Build and install the app on your device:

   ```sh
   flutter run
   ```

   > ⚠️ If you already have the app installed on your device, this step
   > will uninstall it before installing the debug version. This deletes
   > all app data — make a backup first (Settings → Backup, and Planner →
   > Backup for your plans).

### Development notes

- Flutter version is pinned in `.flutter-version`.
- The Dart package name is still `openreads` (imports are
  `package:openreads/...`). Only the product/display name was changed to
  **Openreads TBR Planner** (app title, Android label and iOS display
  name); renaming the Dart package would have required rewriting every
  import, with no benefit to users.
- Translations live in `assets/translations/` and use
  [easy_localization](https://pub.dev/packages/easy_localization). Planner
  strings use the `tbr_*` keys. After adding a key, run the
  easy_localization code generator to refresh
  `lib/generated/locale_keys.g.dart` if you use the `LocaleKeys` constants;
  string-literal `'tbr_*'.tr()` calls do not need it.

## 🤝 Contributing

Do you want to support Openreads TBR Planner development? You are welcome
to:

- **Report bugs or suggest new ideas** — submit an issue here:
  [openreads-planejador issues](https://github.com/villenomdev/openreads-planejador/issues).
- **Translate the app** — the upstream project translates on
  [Weblate](https://hosted.weblate.org/engage/openreads/). Planner-specific
  strings (`tbr_*` keys in `assets/translations/`) are translated by pull
  request to this repository.
- **Read the contributors guide** — see [CONTRIBUTING.md](CONTRIBUTING.md).

## 📄 Attributions

### 👁️‍🗨️ Icons

[Font Awesome](https://fontawesome.com/ "Font Awesome")

## ❓ FAQ

- **What platforms is Openreads TBR Planner available for?**
  The app is written in the cross-platform framework Flutter. Android and
  iOS versions can be built from source; the Android APK is published on
  the [releases page](https://github.com/villenomdev/openreads-planejador/releases).
  Releasing an app to the App Store requires a paid Apple Developer
  account ($99 per year).
- **Does the app support importing/exporting CSV files?**
  Yes! See the format of the CSV file:
  [Openreads CSV format](doc/csv.md)
- **From which apps can it import CSV files?**
  GoodReads, BookWyrm.
- **Which data providers does the app use?**
  Currently the one and only data source is
  [OpenLibrary](https://openlibrary.org/), a FOSS crowdsourced library.
  There are no plans to add proprietary sources.
- **Is it possible to upload my book's data to OpenLibrary?**
  Not for now; see the upstream issue
  <https://github.com/mateusz-bak/openreads/issues/85>.
- **Are the Planner and the Catalog the same thing?**
  No. The Planner is where you schedule future reading; the Catalog is a
  read-only view of readings you have already finished in your library.
  See [Reading Planner](#reading-planner-tbr-planner) and
  [Catalog](#catalog).
- **Can I move my plans to another device?**
  Yes — use Planner → Backup to export a `tbr_planner.db` file and import
  it on the other device. Your library books are backed up separately
  from Settings → Backup.

## 📜 License

Openreads TBR Planner is licensed under the **GNU General Public License
v2.0** — see the [LICENSE](LICENSE) file. It is a fork of Openreads, which
is distributed under the same license.

## 🙏 Credits / Acknowledgements

- **Openreads** — the original project this fork is based on — was created
  by **[mateusz-bak](https://github.com/mateusz-bak)**. Openreads TBR
  Planner would not exist without it. Original project:
  <https://github.com/mateusz-bak/openreads>.
- The upstream Openreads community and translators, whose work on the
  original app — including its translations — is carried over into this
  fork.
- [Open Library](https://openlibrary.org/) for the book data used by the
  app's search.
- [Font Awesome](https://fontawesome.com/) for the icons.
