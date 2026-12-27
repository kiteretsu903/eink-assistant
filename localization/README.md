# Localization

The apps, website and READMEs share 12 locales.

## Sources and generated files

| Content | Editable source | Generated or translated output |
|---|---|---|
| Locale codes, native names, direction, README membership | `locales.json` | `Resources/locales.json`, `docs/locales.json` |
| Shared app UI | `source/app.en.json`, `translations/<locale>/app.json` | `Resources/<locale>.lproj/Localizable.strings` |
| Windows-specific localization layer | `source/windows.en.json`, `translations/<locale>/windows.json` | `Resources/<locale>.lproj/Windows.strings` |
| Product website, both changelogs, dialogs, metadata, accessibility and runtime labels | `source/site.en.json`, `translations/<locale>/site.json`, `site-templates/` | `docs/index.html`, `docs/changelog.html`, and `docs/<locale>/` |
| README prose | `source/README.en.md` (translation baseline), `README.md`, `docs/i18n/README.<locale>.md` | Language navigation generated from the registry |

Paths in this table are relative to this directory for sources and the repository
root for generated output. English website routes remain at the root. Other
languages have static HTML at their own locale paths, with complete content
available without JavaScript. Existing `?lang=` links are redirected to these
paths. The selector preserves the current page, platform query and fragment.
A direct locale path takes priority over browser/saved preferences.

## Validation

Run both generators after editing catalogs. Add `--check` to verify existing output without writing files.

```sh
python3 scripts/build-localizations.py
python3 scripts/build-localized-site.py
python3 scripts/check-localized-site.py
python3 scripts/check-readmes.py
node tests/test_site_locale.cjs
python3 -m unittest discover -s tests
```
