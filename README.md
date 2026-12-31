<!-- Generado por docs/readme-kit/armar.mjs: los textos se editan ahí. -->
<p align="center">
<b>English</b> · <a href="README.es.md">Español</a>
</p>

# AirAlign

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/portada-m.svg"><img src="docs/img/en/portada.svg" width="100%" alt="AirAlign. You can't see your own posture. Your AirPods can. An iPhone app that alerts you when your head stays down."></picture>
</p>

<p align="center">
<a href="#how-it-works"><picture><source media="(max-width: 899px)" srcset="docs/img/en/boton-how-m.svg"><img src="docs/img/en/boton-how.svg" width="26%" alt="How it works"></picture></a>
<a href="#run-it-yourself"><picture><source media="(max-width: 899px)" srcset="docs/img/en/boton-run-m.svg"><img src="docs/img/en/boton-run.svg" width="26%" alt="Run it"></picture></a>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/idea-m.svg"><img src="docs/img/en/idea.svg" width="100%" alt="AirAlign reads how your head tilts from the motion sensors in your AirPods and draws it as a horizon. Sit well and the ground stays low. Look down past your own line and, if it lasts, you hear it in your ears."></picture>
</p>

## How it works

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/escena-m.svg"><img src="docs/img/en/escena.svg" width="100%" alt="A head leans forward, the ground of the horizon rises past the line, turns orange and the alert sounds"></picture>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/pasos-m.svg"><img src="docs/img/en/pasos.svg" width="100%" alt="1. Put on your AirPods. Allow motion access. Without AirPods you can try the demo. 2. Show your two postures. First the way you want to sit, then the way you slump. 3. Draw your line. Drag it on the screen. Each degree clicks under your finger. 4. Leave it on screen. It waits before alerting, and stays quiet once you correct."></picture>
</p>

## The app

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/pantallas-m.svg"><img src="docs/img/en/pantallas.svg" width="100%" alt="Home screen: the horizon with the ground low and the words In your range. Alert: the ground has passed the line and turned orange. Record: the hours of the week when you drop the most. Settings: three physical switches and a wheel for the wait"></picture>
</p>

<p align="center">
<i>Screens from the app running with sample data.</i>
</p>

## Make it yours

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/en/tuyo-m.svg"><img src="docs/img/en/tuyo.svg" width="100%" alt="Your own tap. Tap the rhythm you want to be alerted with. Switches you can feel. Sound, vibration and notification, each with its own haptic. A record of the week. See the hours when you drop, and each session as a flight recorder trace. English and Spanish. Switch inside the app, without changing your iPhone."></picture>
</p>

> [!NOTE]
> Your sessions stay on your iPhone. The app has no network code; you can export or delete your data at any time. AirAlign only measures the angle of your head. It is not a medical device.

## Run it yourself

You need a Mac with Xcode 27.1 or later, an iPhone with iOS 26.2 or later and AirPods with motion sensors.

```bash
git clone https://github.com/Uriel-Cast/AirAlign.git
open AirAlign/AirAlign.xcodeproj
```

Pick your iPhone, choose your signing team and run. The simulator has no AirPods: use “Try without AirPods” there.

<details>
<summary><b>For developers</b></summary>

<br>

| Folder | What is inside |
| --- | --- |
| `Contracts` | Shared types, protocols and in-app language |
| `Engine` | Calibration and the posture state machine, with no clocks or UI |
| `Device` | Headphone motion, tones, haptics and notifications |
| `Data` | SwiftData store, metrics and export |
| `DesignSystem2` | The horizon instrument, the trace, colors and type |
| `Screens` | Onboarding, home, summary, record, settings and iPhone Duo |
| `App` | Session controller and live wiring |

The design is in [docs/DESIGN.md](docs/DESIGN.md) (in Spanish). This version has been tested in the simulator only; sensor behavior, sound, haptics and background data still need checking on real AirPods. There is no Live Activity yet.

Before contributing, read [CONTRIBUTING.md](CONTRIBUTING.md) and the [commit convention](COMMIT_CONVENTION.md).

</details>

MIT license © 2026 Uriel Castillo. See [LICENSE](LICENSE).

<p align="center">
<a href="https://uriel-cast.github.io/Uriel-Cast/"><picture><source media="(max-width: 899px)" srcset="docs/img/en/cierre-m.svg"><img src="docs/img/en/cierre.svg" width="100%" alt="Made by Uriel Castillo. More apps and how I build them. See my work"></picture></a>
</p>
