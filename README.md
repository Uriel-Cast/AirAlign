<!-- Generado por docs/readme-kit/armar.mjs: los textos se editan ahí. -->
<p align="center">
<b>English</b> · <a href="README.es.md">Español</a>
</p>

# AirAlign

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/portada-m.svg"><img src="docs/img/en/portada.svg" width="100%" alt="AirAlign. Your AirPods notice when you slouch. A posture awareness app for iPhone that uses the motion sensors in your AirPods."></picture>
</p>

<p align="center">
<a href="#how-it-works"><picture><source media="(max-width: 899px)" srcset="docs/img/en/boton-how-m.svg"><img src="docs/img/en/boton-how.svg" width="26%" alt="How it works"></picture></a>
<a href="#run-it-yourself"><picture><source media="(max-width: 899px)" srcset="docs/img/en/boton-run-m.svg"><img src="docs/img/en/boton-run.svg" width="26%" alt="Run it"></picture></a>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/idea-m.svg"><img src="docs/img/en/idea.svg" width="100%" alt="AirAlign is a posture awareness app that turns AirPods into a real-time head alignment sensor. Using motion data from supported AirPods, it detects when your head tilts forward and gives a subtle tap when the angle persists."></picture>
</p>

## How it works

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/escena-m.svg"><img src="docs/img/en/escena.svg" width="100%" alt="A head leans forward while the gauge goes from green to amber to red and the iPhone vibrates"></picture>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/pasos-m.svg"><img src="docs/img/en/pasos.svg" width="100%" alt="1. Put on your AirPods. Use AirPods with motion sensors, such as AirPods Pro. 2. Start a session. Tap “Start Session” on the Live screen and keep the app open. 3. Set your neutral posture. In SetUp, sit upright, look forward and run the 8-second calibration. 4. Feel the reminder. If your head stays forward past your limit, the iPhone vibrates."></picture>
</p>

## The app

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/pantallas-m.svg"><img src="docs/img/en/pantallas.svg" width="100%" alt="Live screen: 87% good posture today, current angle, time upright and state. Stats screen: weekly score, reminders and a day-by-day breakdown. Log screen: the events of a session. SetUp screen: calibration, sensitivity, haptics and Live Activity"></picture>
</p>

<p align="center">
<i>Screens from the app running with sample data.</i>
</p>

## Choose how strict it is

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/niveles-m.svg"><img src="docs/img/en/niveles.svg" width="100%" alt="Low: more than 20° for 20 seconds. Medium: more than 12° for 14 seconds. High: more than 6° for 8 seconds"></picture>
</p>

> [!NOTE]
> Your sessions are saved on your iPhone with SwiftData. The app has no network code.

## Run it yourself

You need a Mac with Xcode, an iPhone with iOS 26.2 or later and AirPods with motion sensors.

```bash
git clone https://github.com/Uriel-Cast/AirAlign.git
open AirAlign/AirAlign.xcodeproj
```

Pick your iPhone, choose your signing team and run. The simulator has no AirPods, so it shows no readings.

<details>
<summary><b>For developers</b></summary>

<br>

| Folder | What is inside |
| --- | --- |
| `Core/Navigation` | The four tabs |
| `Features` | Live, Stats, Log and SetUp screens |
| `Services` | Motion, calibration, evaluation, sessions and haptics |
| `Domain/Models` | Sessions, events, daily summaries and settings |
| `Data/Persistence` | SwiftData container |
| `DesignSystem` | Colors, typography, spacing and components |
| `Preview` | Sample data for SwiftUI previews |

The Live Activity switch is in SetUp, but the ActivityKit integration is still pending.

Before contributing, read [CONTRIBUTING.md](CONTRIBUTING.md) and the [commit convention](COMMIT_CONVENTION.md).

</details>

MIT license © 2026 Uriel Castillo. See [LICENSE](LICENSE).

<p align="center">
<a href="https://uriel-cast.github.io/Uriel-Cast/"><picture><source media="(max-width: 899px)" srcset="docs/img/en/cierre-m.svg"><img src="docs/img/en/cierre.svg" width="100%" alt="Made by Uriel Castillo. More apps and how I build them. See my work"></picture></a>
</p>
