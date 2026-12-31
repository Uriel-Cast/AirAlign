<!-- Generado por docs/readme-kit/armar.mjs: los textos se editan ahí. -->
<p align="center">
<a href="README.md">English</a> · <b>Español</b>
</p>

# AirAlign

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/portada-m.svg"><img src="docs/img/es/portada.svg" width="100%" alt="AirAlign. Tus AirPods notan cuando te encorvas. Una app de iPhone para cuidar tu postura con los sensores de movimiento de tus AirPods."></picture>
</p>

<p align="center">
<a href="#cómo-funciona"><picture><source media="(max-width: 899px)" srcset="docs/img/es/boton-how-m.svg"><img src="docs/img/es/boton-how.svg" width="26%" alt="Cómo funciona"></picture></a>
<a href="#pruébala"><picture><source media="(max-width: 899px)" srcset="docs/img/es/boton-run-m.svg"><img src="docs/img/es/boton-run.svg" width="26%" alt="Pruébala"></picture></a>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/idea-m.svg"><img src="docs/img/es/idea.svg" width="100%" alt="AirAlign es una app de postura que convierte tus AirPods en un sensor de alineación de la cabeza en tiempo real. Con los datos de movimiento de AirPods compatibles, detecta cuando tu cabeza se va hacia adelante y te da un toque suave si el ángulo se mantiene."></picture>
</p>

## Cómo funciona

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/escena-m.svg"><img src="docs/img/es/escena.svg" width="100%" alt="Una cabeza se inclina mientras el medidor pasa de verde a ámbar y a rojo y el iPhone vibra"></picture>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/pasos-m.svg"><img src="docs/img/es/pasos.svg" width="100%" alt="1. Ponte tus AirPods. Usa AirPods con sensores de movimiento, como los AirPods Pro. 2. Inicia una sesión. Toca «Start Session» en la pantalla Live y deja la app abierta. 3. Marca tu postura neutra. En SetUp, siéntate derecho, mira al frente y calibra durante 8 segundos. 4. Siente el aviso. Si tu cabeza se queda al frente más allá del límite, el iPhone vibra."></picture>
</p>

## La app

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/pantallas-m.svg"><img src="docs/img/es/pantallas.svg" width="100%" alt="Pantalla Live: 87 % de buena postura hoy, ángulo actual, tiempo derecho y estado. Pantalla Stats: calificación semanal, avisos y detalle por día. Pantalla Log: los eventos de una sesión. Pantalla SetUp: calibración, sensibilidad, vibración y Live Activity"></picture>
</p>

<p align="center">
<i>Pantallas de la app con datos de ejemplo. La app está en inglés.</i>
</p>

## Elige qué tan estricta es

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/niveles-m.svg"><img src="docs/img/es/niveles.svg" width="100%" alt="Low: más de 20° durante 20 segundos. Medium: más de 12° durante 14 segundos. High: más de 6° durante 8 segundos"></picture>
</p>

> [!NOTE]
> Tus sesiones se guardan en tu iPhone con SwiftData. La app no tiene código de red.

## Pruébala

Necesitas una Mac con Xcode, un iPhone con iOS 26.2 o posterior y AirPods con sensores de movimiento.

```bash
git clone https://github.com/Uriel-Cast/AirAlign.git
open AirAlign/AirAlign.xcodeproj
```

Elige tu iPhone, selecciona tu equipo de firma y ejecuta. El simulador no tiene AirPods, así que no muestra lecturas.

<details>
<summary><b>Para quienes programan</b></summary>

<br>

| Carpeta | Qué hay dentro |
| --- | --- |
| `Core/Navigation` | Las cuatro pestañas |
| `Features` | Pantallas Live, Stats, Log y SetUp |
| `Services` | Movimiento, calibración, evaluación, sesiones y vibración |
| `Domain/Models` | Sesiones, eventos, resúmenes diarios y ajustes |
| `Data/Persistence` | Contenedor de SwiftData |
| `DesignSystem` | Colores, tipografía, espacios y componentes |
| `Preview` | Datos de ejemplo para las vistas previas |

El interruptor de Live Activity está en SetUp, pero la integración con ActivityKit sigue pendiente.

Antes de contribuir, lee [CONTRIBUTING.md](CONTRIBUTING.md) y la [convención de commits](COMMIT_CONVENTION.md) (en inglés).

</details>

Licencia MIT © 2026 Uriel Castillo. Ver [LICENSE](LICENSE).

<p align="center">
<a href="https://uriel-cast.github.io/Uriel-Cast/"><picture><source media="(max-width: 899px)" srcset="docs/img/es/cierre-m.svg"><img src="docs/img/es/cierre.svg" width="100%" alt="Hecha por Uriel Castillo. Más apps y cómo las construyo. Ver mi trabajo"></picture></a>
</p>
