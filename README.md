# Vaanilai (வானிலை)
This is a Mac Widget completely coded by Claude Opus 5.5. The pictures were generated with ChatGPT. I have zero contributions to the actual code other than the high-level design choices. Since this is for my personal use, I don't want to pay $99 for the Apple Developer Program. That means installing it can be a bit tricky. 

Option1: 
Go to the latest release on the right side of the page, you will find the .dmg in the assets section. Download the .dmg file and try to install it. You would get the error message "Apple could not verify Vaanilai..." Then do "System Settings → Privacy & Security → Open Anyway".  Of course this means you carry the risk of running an application that you just downloaded from the internet. 

Option2:
If you have Claude Code or other AI tools, you can download this and ask it to inspect this code for safety, and build the app yourself. See "Build from source" below written by Claude.

Of course if you are a programmer you know what to do better than me.

The following are instructions written by Opus 5.5:

A macOS desktop weather widget that uses your own pictures and shows the weather in your own words, in any of 87 languages. These include all 22 of India's scheduled languages, major African, Middle Eastern and Asian languages, and rare and Indigenous languages such as Tamazight, Tibetan, Cherokee, Inuktitut, Hawaiian and Māori.

*Vaanilai* is Tamil for "weather".

## What it does

- **Desktop widget** (small, medium and large). It shows a picture for the current weather, the temperature in °C / °F, and a word for the condition (Clear, Rain, Windy…) in the language you choose.
  - It has day and night pictures, a "windy" picture when the wind picks up, a frosted-glass frame, and it stays in colour when the desktop isn't in focus.
- **Customize tab** in the app:
  - **Location:** search for any city.
  - **Language:** 87 languages, grouped by region.
  - **Words:** change any word.
  - **Pictures:** drag in your own picture for any condition.
- **Data tab** in the app:
  - Today's sunrise, sunset and daylight as a curve.
  - Air quality: US AQI and pollutants.
  - Hour-by-hour charts for today: temperature, rain and humidity, wind and gusts, clouds, UV.
  - Charts for the next 7 days.
  - Weather alerts (US only).

### Languages

- **Indian Subcontinent:** Assamese · Bengali · Bodo · Dogri · Gujarati · Hindi · Kannada · Kashmiri · Konkani · Maithili · Malayalam · Manipuri · Marathi · Nepali · Odia · Punjabi · Sanskrit · Santali · Sindhi · Tamil · Telugu · Urdu (India's 22 scheduled languages) · Sinhala · Dhivehi
- **Africa:** Swahili · Amharic · Tigrinya · Oromo · Somali · Yoruba · Hausa · Igbo · Akan (Twi) · Wolof · Kinyarwanda · Zulu · Xhosa · Shona · Afrikaans · Malagasy · Tamazight
- **Middle East & Central Asia:** Arabic · Persian · Hebrew · Turkish · Kurdish (Sorani) · Pashto · Armenian · Georgian · Azerbaijani · Kazakh · Uzbek
- **East & Southeast Asia:** Chinese (Simplified and Traditional) · Japanese · Korean · Mongolian · Tibetan · Vietnamese · Thai · Lao · Khmer · Burmese · Indonesian · Malay · Filipino
- **Europe:** English · Spanish · Portuguese · French · German · Italian · Russian · Greek · Welsh · Irish · Basque · Icelandic · Yiddish · Latin · Esperanto
- **Americas & Pacific (Indigenous):** Quechua · Navajo · Cherokee · Inuktitut · Hawaiian · Māori

Each language is shown in its own script: Ethiopic, Tifinagh, Tibetan, Thaana, Cherokee, Inuktitut syllabics, Ol Chiki and others. macOS includes fonts for all of them.

**Help wanted from native speakers.** Many starting words are best guesses, especially for the rarer languages. They're marked `// check:` in [`Shared/WidgetContent.swift`](Shared/WidgetContent.swift). Corrections are very welcome: open an issue or pull request. You can also change any word yourself in the app's Customize tab.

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
2. Under *Signing & Capabilities*, set your own team for both targets: **Vaanilai** and **VaanilaiWidgetExtension**. Also change the **Bundle Identifier** on both. The current ones are registered to the original author's Apple account, so Xcode won't let you sign with them. For example:
   - Vaanilai: `com.yourname.vaanilai`
   - VaanilaiWidgetExtension: `com.yourname.vaanilai.VaanilaiWidgetExtension` (it must start with the app's identifier)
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
