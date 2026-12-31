<!-- Generado por docs/readme-kit/armar.mjs: los textos se editan ahí. -->
<p align="center">
<b>English</b> · <a href="README.es.md">Español</a>
</p>

# AirAlign

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/portada-m.svg"><img src="docs/img/en/portada.svg" width="100%" alt="AirAlign. You can't see your own posture. Your AirPods can. An iPhone app where a drop of water follows your head and speaks up when it stays down."></picture>
</p>

<p align="center">
<a href="#how-it-works"><picture><source media="(max-width: 899px)" srcset="docs/img/en/boton-how-m.svg"><img src="docs/img/en/boton-how.svg" width="26%" alt="How it works"></picture></a>
<a href="#run-it-yourself"><picture><source media="(max-width: 899px)" srcset="docs/img/en/boton-run-m.svg"><img src="docs/img/en/boton-run.svg" width="26%" alt="Run it"></picture></a>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/idea-m.svg"><img src="docs/img/en/idea.svg" width="100%" alt="AirAlign reads how your head tilts from the motion sensors in your AirPods and turns it into a living drop of water. Sit well and it floats, happy. Look down past your own limit and it sinks. Stay there and it spills, and you hear it in your ears."></picture>
</p>

## How it works

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/escena-m.svg"><img src="docs/img/en/escena.svg" width="100%" alt="A head leans forward, the drop sinks to the limit, turns into a puddle on a red screen and the alert sounds"></picture>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/pasos-m.svg"><img src="docs/img/en/pasos.svg" width="100%" alt="1. Put on your AirPods. Allow motion access. Without AirPods you can try the demo. 2. Show your two postures. The way you want to sit, then the way you slump. A water bar counts the seconds. 3. Set your limit. Drag it on the screen. Each degree clicks under your finger. 4. Leave it on screen. It waits before alerting, and the drop recovers once you correct."></picture>
</p>

## The app

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/pantallas-m.svg"><img src="docs/img/en/pantallas.svg" width="100%" alt="Home screen: a smiling drop above the limit line. Alert: the drop is a puddle on a red screen. Calibration: a ring and a water bar count the seconds. Record: the hours of the week when you drop the most"></picture>
</p>

<p align="center">
<i>Screens from the app running with sample data.</i>
</p>

## Make it yours

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/tuyo-m.svg"><img src="docs/img/en/tuyo.svg" width="100%" alt="Your alert rhythm. Tap the rhythm you want to be alerted with. Switches that act it out. The speaker sends waves, the phone shakes and the bell rings. A record of the week. Each hour is a mark: the flatter and warmer it is, the more you slumped. English and Spanish. Switch inside the app, without changing your iPhone."></picture>
</p>

> [!NOTE]
> Your sessions stay on your iPhone. The app has no network code; you can export or delete your data at any time. AirAlign only measures the angle of your head. It is not a medical device.

## Which AirPods work

The app needs headphones that sense how your head moves.

| ✅ Work | ❌ Do not work |
| --- | --- |
| AirPods Pro | AirPods 1st and 2nd generation |
| AirPods 3, 4 and 5 | Headphones without motion sensors |
| AirPods Max |  |
| Beats Fit Pro and other Beats with head tracking |  |

AirPods list from [Apple's user guide](https://support.apple.com/guide/airpods/control-spatial-audio-and-head-tracking-dev00eb7e0a3/web). The app has not been tried with every model.

## Run it yourself

You need a Mac with Xcode 27.1 or later, an iPhone with iOS 26.2 or later and [compatible AirPods](#which-airpods-work).

```bash
git clone https://github.com/Uriel-Cast/AirAlign.git
open AirAlign/AirAlign.xcodeproj
```

Pick your iPhone, choose your own signing team (and a bundle identifier of your own) and run. The simulator has no AirPods: use “Try without AirPods” there.

## Open source

AirAlign is free software under the MIT license: use it, change it and share it. Issues and pull requests are welcome. Before contributing, read [CONTRIBUTING.md](CONTRIBUTING.md) and the [commit convention](COMMIT_CONVENTION.md). Run the tests with:

```bash
xcodebuild test -project AirAlign.xcodeproj -scheme AirAlign -destination 'platform=iOS Simulator,name=iPhone 17'
```

<details>
<summary><b>Inside the project</b></summary>

<br>

| Folder | What is inside |
| --- | --- |
| `Contracts` | Shared types, protocols and in-app language |
| `Engine` | Calibration and the posture state machine, with no clocks or UI |
| `Device` | Headphone motion, tones, haptics and notifications |
| `Data` | SwiftData store, metrics and export |
| `DesignSystem2` | The living drop (soft body, face, water), colors and type |
| `Screens` | Onboarding, home, summary, record, settings and iPhone Duo |
| `App` | Session controller and live wiring |

Design notes are in [docs/DESIGN.md](docs/DESIGN.md) (in Spanish). Checked in the simulator and on one iPhone with AirPods. Battery use, background behavior and the other headphone models have not been checked. Deleting your data does not remove the history file left by version 1.0. There is no Live Activity yet.

</details>

MIT license © 2026 Uriel Castillo. See [LICENSE](LICENSE). AirPods, Beats and iPhone are trademarks of Apple Inc. This project is not affiliated with Apple.

<p align="center">
<a href="https://uriel-cast.github.io/Uriel-Cast/"><picture><source media="(max-width: 899px)" srcset="docs/img/en/cierre-m.svg"><img src="docs/img/en/cierre.svg" width="100%" alt="Made by Uriel Castillo. More apps and how I build them. See my work"></picture></a>
</p>
