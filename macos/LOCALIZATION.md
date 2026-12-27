# macOS localization

The app loads `locales.json` from its bundle. The source of truth is
`localization/locales.json`; `macos/build.sh` copies it and generates
`CFBundleLocalizations` from its locale codes. Each code maps directly to a
`Resources/<code>.lproj/Localizable.strings` directory. The existing saved values
`system`, `en`, `zh-Hans`, `zh-Hant`, and `ja` retain their meaning.

System mode uses the primary preferred language only. Exact locale and script
matches take precedence, supported base languages handle regional variants,
Chinese region/script variants resolve to Hans or Hant, and unsupported languages
or unsupported explicit scripts fall back to English. If only regional locales
exist, registry order supplies the default (Portuguese resolves to pt-BR).
Every missing translation key falls back to English.

Switching languages refreshes the model, welcome view, tray accessibility label,
error messages, locale environment and right-to-left layout immediately.
Autonyms remain recognizable in the language menu. Numeric sliders and the tone
curve stay left-to-right deliberately, while surrounding labels and controls
follow the selected locale. Preset options stay on one row and fill the available width. The panel grows
from its 540-point baseline to fit the widest translated option row, including
bold labels and button padding; switching languages also repositions the bubble
within the screen. Prose grows vertically and the main panel scrolls.

## Validation

Run from the repository root.

```sh
bash macos/test-macos-localization.sh --resources
bash macos/test-macos-localization-preview.sh --snapshot /tmp/eink-preview --all
```
