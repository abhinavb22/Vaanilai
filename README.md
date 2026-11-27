# Vaanilai (வானிலை)

A macOS desktop weather widget that uses your own pictures and shows the weather in your own words: in English, India's 22 scheduled languages, Spanish, French, German, Russian, Italian or Greek.

*Vaanilai* is Tamil for "weather".

## What it does

- **Desktop widget** (small, medium and large). It shows a picture for the current weather, the temperature in °C / °F, and a word for the condition (Clear, Rain, Windy…) in the language you choose.
  - It has day and night pictures, a "windy" picture when the wind picks up, a frosted-glass frame, and it stays in colour when the desktop isn't in focus.
- **Customize tab** in the app:
  - **Location:** search for any city.
  - **Language:** 29 languages.
  - **Words:** change any word.
  - **Pictures:** drag in your own picture for any condition.
- **Data tab** in the app:
  - Today's sunrise, sunset and daylight as a curve.
  - Air quality: US AQI and pollutants.
  - Hour-by-hour charts for today: temperature, rain and humidity, wind and gusts, clouds, UV.
  - Charts for the next 7 days.
  - Weather alerts (US only).

### Languages

English · Assamese · Bengali · Bodo · Dogri · Gujarati · Hindi · Kannada · Kashmiri · Konkani · Maithili · Malayalam · Manipuri · Marathi · Nepali · Odia · Punjabi · Sanskrit · Santali · Sindhi · Tamil · Telugu · Urdu · Spanish · French · German · Russian · Italian · Greek

The starting words for Bodo, Dogri, Kashmiri, Konkani, Maithili, Manipuri, Santali and Sindhi still need checking by native speakers. Corrections are very welcome: open an issue or pull request. The words are in [`Shared/WidgetContent.swift`](Shared/WidgetContent.swift). You can change any word yourself in the app.

## Install

1. Download `Vaanilai.dmg` from the [Releases](../../releases) page.
2. Open it and drag **Vaanilai** into **Applications**.
3. Open Vaanilai from Applications.
   - The app isn't signed with a paid Apple Developer ID, so macOS will say it "could not verify" Vaanilai.
   - Click **Done**, then go to **System Settings → Privacy & Security**.
   - Scroll down and click **Open Anyway** next to Vaanilai, then confirm.
   - You only need to do this once.
4. In the app's **Customize** tab, search for your city and pick it.
5. Right-click the desktop → **Edit Widgets** → find **Vaanilai** and add it.

Clicking the widget opens the Vaanilai app.

**Requires macOS 15 (Sequoia) or later.**

## Build from source

You need Xcode 27 or later; the project uses Xcode's newer project format.

```bash
git clone https://github.com/abhinavb22/Vaanilai.git
cd Vaanilai
open Vaanilai.xcodeproj
```

To build it yourself:

1. Select the **Vaanilai** scheme.
2. Under *Signing & Capabilities*, set your own team for both targets: **Vaanilai** and **VaanilaiWidgetExtension**.
3. Change the app group in `Vaanilai.entitlements`, `VaanilaiWidgetExtension.entitlements` and `SharedStore.appGroup` (in `Shared/WidgetContent.swift`) to `<YOUR_TEAM_ID>.vaanilai`. The app and the widget share settings through this group.
4. Build and run.

### Project layout

| Path | What's in it |
|---|---|
| `Vaanilai/` | The app: window with the Data and Customize tabs |
| `VaanilaiWidget/` | The widget, plus the built-in pictures (`Assets.xcassets`) |
| `Shared/` | Code used by both: location, languages, words, picture slots, saved settings |

## Weather data

All free, no API keys:

- [Open-Meteo](https://open-meteo.com): forecasts, hourly and daily data, air quality, city search.
- [US National Weather Service](https://www.weather.gov/documentation/services-web-api) (US locations only): real station readings, written forecasts, alerts.

## Licence

[MIT](LICENSE)
