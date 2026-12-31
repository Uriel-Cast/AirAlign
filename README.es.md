<!-- Generado por docs/readme-kit/armar.mjs: los textos se editan ahí. -->
<p align="center">
<a href="README.md">English</a> · <b>Español</b>
</p>

# AirAlign

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/portada-m.svg"><img src="docs/img/es/portada.svg" width="100%" alt="AirAlign. No puedes verte la postura. Tus AirPods sí. Una app de iPhone que te avisa cuando la cabeza se queda abajo."></picture>
</p>

<p align="center">
<a href="#cómo-funciona"><picture><source media="(max-width: 899px)" srcset="docs/img/es/boton-how-m.svg"><img src="docs/img/es/boton-how.svg" width="26%" alt="Cómo funciona"></picture></a>
<a href="#pruébala"><picture><source media="(max-width: 899px)" srcset="docs/img/es/boton-run-m.svg"><img src="docs/img/es/boton-run.svg" width="26%" alt="Pruébala"></picture></a>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/idea-m.svg"><img src="docs/img/es/idea.svg" width="100%" alt="AirAlign lee cómo se inclina tu cabeza con los sensores de movimiento de tus AirPods y lo dibuja como un horizonte. Si te sientas bien, el suelo queda abajo. Si miras abajo más allá de tu línea y se mantiene, lo oyes en tus oídos."></picture>
</p>

## Cómo funciona

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/escena-m.svg"><img src="docs/img/es/escena.svg" width="100%" alt="Una cabeza se inclina, el suelo del horizonte sube hasta pasar la línea, se vuelve naranja y suena el aviso"></picture>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/pasos-m.svg"><img src="docs/img/es/pasos.svg" width="100%" alt="1. Ponte tus AirPods. Permite el movimiento. Sin AirPods puedes probar la demo. 2. Enseña tus dos posturas. Primero como quieres sentarte y después como te encorvas. 3. Marca tu línea. Arrástrala en la pantalla. Cada grado se siente bajo el dedo. 4. Déjala a la vista. Espera antes de avisar y se calla en cuanto corriges."></picture>
</p>

## La app

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/pantallas-m.svg"><img src="docs/img/es/pantallas.svg" width="100%" alt="Pantalla principal: el horizonte con el suelo abajo y las palabras En tu zona. Aviso: el suelo ha pasado la línea y se ha vuelto naranja. Registro: las horas de la semana en que más te caes. Ajustes: tres interruptores físicos y una rueda para la espera"></picture>
</p>

<p align="center">
<i>Pantallas de la app con datos de ejemplo.</i>
</p>

## Hazla tuya

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/tuyo-m.svg"><img src="docs/img/es/tuyo.svg" width="100%" alt="Tu propio toque. Toca el ritmo con el que quieres que te avise. Interruptores que se sienten. Sonido, vibración y notificación, cada uno con su háptico. El registro de la semana. Las horas en que te caes y cada sesión como una caja negra. Español e inglés. Se cambia dentro de la app, sin tocar el idioma del iPhone."></picture>
</p>

> [!NOTE]
> Tus sesiones se quedan en tu iPhone. La app no tiene código de red; puedes exportar o borrar tus datos cuando quieras. AirAlign solo mide el ángulo de tu cabeza. No es un producto médico.

## Pruébala

Necesitas una Mac con Xcode 27.1 o posterior, un iPhone con iOS 26.2 o posterior y AirPods con sensores de movimiento.

```bash
git clone https://github.com/Uriel-Cast/AirAlign.git
open AirAlign/AirAlign.xcodeproj
```

Elige tu iPhone, selecciona tu equipo de firma y ejecuta. El simulador no tiene AirPods: usa ahí «Probar sin AirPods».

<details>
<summary><b>Para quienes programan</b></summary>

<br>

| Carpeta | Qué hay dentro |
| --- | --- |
| `Contracts` | Tipos compartidos, protocolos e idioma dentro de la app |
| `Engine` | Calibrado y máquina de estados de la postura, sin relojes ni interfaz |
| `Device` | Movimiento de los auriculares, tonos, hápticos y notificaciones |
| `Data` | Almacén SwiftData, métricas y exportación |
| `DesignSystem2` | El instrumento de horizonte, la traza, colores y tipografía |
| `Screens` | Primer minuto, principal, resumen, registro, ajustes y iPhone Duo |
| `App` | Controlador de sesión y servicios reales |

El diseño está en [docs/DESIGN.md](docs/DESIGN.md). Esta versión solo se ha probado en el simulador; faltan por comprobar con AirPods reales el sensor, el sonido, los hápticos y los datos en segundo plano. Aún no hay Live Activity.

Antes de contribuir, lee [CONTRIBUTING.md](CONTRIBUTING.md) y la [convención de commits](COMMIT_CONVENTION.md) (en inglés).

</details>

Licencia MIT © 2026 Uriel Castillo. Ver [LICENSE](LICENSE).

<p align="center">
<a href="https://uriel-cast.github.io/Uriel-Cast/"><picture><source media="(max-width: 899px)" srcset="docs/img/es/cierre-m.svg"><img src="docs/img/es/cierre.svg" width="100%" alt="Hecha por Uriel Castillo. Más apps y cómo las construyo. Ver mi trabajo"></picture></a>
</p>
