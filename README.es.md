<!-- Generado por docs/readme-kit/armar.mjs: los textos se editan ahí. -->
<p align="center">
<a href="README.md">English</a> · <b>Español</b>
</p>

# AirAlign

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/portada-m.svg"><img src="docs/img/es/portada.svg" width="100%" alt="AirAlign. No puedes verte la postura. Tus AirPods sí. Una app de iPhone donde una gota de agua sigue tu cabeza y te avisa cuando se queda abajo."></picture>
</p>

<p align="center">
<a href="#cómo-funciona"><picture><source media="(max-width: 899px)" srcset="docs/img/es/boton-how-m.svg"><img src="docs/img/es/boton-how.svg" width="26%" alt="Cómo funciona"></picture></a>
<a href="#pruébala"><picture><source media="(max-width: 899px)" srcset="docs/img/es/boton-run-m.svg"><img src="docs/img/es/boton-run.svg" width="26%" alt="Pruébala"></picture></a>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/idea-m.svg"><img src="docs/img/es/idea.svg" width="100%" alt="AirAlign lee cómo se inclina tu cabeza con los sensores de movimiento de tus AirPods y lo convierte en una gota de agua viva. Si te sientas bien, flota contenta. Si bajas la cabeza más allá de tu límite, se hunde. Si no la levantas, se derrama y lo escuchas en tus oídos."></picture>
</p>

## Cómo funciona

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/escena-m.svg"><img src="docs/img/es/escena.svg" width="100%" alt="Una cabeza se inclina, la gota se hunde hasta el límite, se vuelve un charco en una pantalla roja y suena el aviso"></picture>
</p>

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/pasos-m.svg"><img src="docs/img/es/pasos.svg" width="100%" alt="1. Ponte tus AirPods. Permite el movimiento. Sin AirPods puedes probar la demo. 2. Muestra tus dos posturas. Como quieres sentarte y después como te encorvas. Una barra de agua cuenta los segundos. 3. Pon tu límite. Arrástralo en la pantalla. Cada grado se siente bajo el dedo. 4. Déjala a la vista. Espera antes de avisar y la gota se recupera en cuanto corriges."></picture>
</p>

## La app

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/pantallas-m.svg"><img src="docs/img/es/pantallas.svg" width="100%" alt="Pantalla principal: una gota sonriente arriba de la línea de límite. Aviso: la gota es un charco en una pantalla roja. Calibración: un anillo y una barra de agua cuentan los segundos. Registro: las horas de la semana en que más te encorvas"></picture>
</p>

<p align="center">
<i>Pantallas de la app con datos de ejemplo.</i>
</p>

## Hazla tuya

<p align="center">
<picture><source media="(max-width: 899px)" srcset="docs/img/es/tuyo-m.svg"><img src="docs/img/es/tuyo.svg" width="100%" alt="Ritmo del aviso. Marca el ritmo con el que quieres que te avise. Interruptores que lo actúan. La bocina lanza ondas, el teléfono se sacude y la campana suena. El registro de la semana. Cada hora es una marca: entre más acostada y cálida, más te encorvaste. Español e inglés. Se cambia dentro de la app, sin tocar el idioma del iPhone."></picture>
</p>

> [!NOTE]
> Tus sesiones se quedan en tu iPhone. La app no tiene código de red; puedes exportar o borrar tus datos cuando quieras. AirAlign solo mide el ángulo de tu cabeza. No es un producto médico.

## Qué AirPods sirven

La app necesita audífonos que sientan cómo se mueve tu cabeza.

| ✅ Sí sirven | ❌ No sirven |
| --- | --- |
| AirPods Pro | AirPods de 1.ª y 2.ª generación |
| AirPods 3, 4 y 5 | Audífonos sin sensores de movimiento |
| AirPods Max |  |
| Beats Fit Pro y otros Beats con seguimiento de cabeza |  |

La lista de AirPods sale de la [guía de Apple](https://support.apple.com/guide/airpods/control-spatial-audio-and-head-tracking-dev00eb7e0a3/web). La app no se ha probado con todos los modelos.

## Pruébala

Necesitas una Mac con Xcode 27.1 o posterior, un iPhone con iOS 26.2 o posterior y [AirPods compatibles](#qué-airpods-sirven).

```bash
git clone https://github.com/Uriel-Cast/AirAlign.git
open AirAlign/AirAlign.xcodeproj
```

Elige tu iPhone, selecciona tu propio equipo de firma (y un bundle identifier tuyo) y ejecuta. El simulador no tiene AirPods: usa ahí «Probar sin AirPods».

## Código abierto

AirAlign es software libre con licencia MIT: úsala, cámbiala y compártela. Los issues y pull requests son bienvenidos. Antes de contribuir, lee [CONTRIBUTING.md](CONTRIBUTING.md) y la [convención de commits](COMMIT_CONVENTION.md) (en inglés). Corre las pruebas con:

```bash
xcodebuild test -project AirAlign.xcodeproj -scheme AirAlign -destination 'platform=iOS Simulator,name=iPhone 17'
```

<details>
<summary><b>Qué hay en el proyecto</b></summary>

<br>

| Carpeta | Qué hay dentro |
| --- | --- |
| `Contracts` | Tipos compartidos, protocolos e idioma dentro de la app |
| `Engine` | Calibración y máquina de estados de la postura, sin relojes ni interfaz |
| `Device` | Movimiento de los audífonos, tonos, hápticos y notificaciones |
| `Data` | Almacén SwiftData, métricas y exportación |
| `DesignSystem2` | La gota viva (cuerpo blando, cara, agua), colores y tipografía |
| `Screens` | Primer uso, principal, resumen, registro, ajustes y iPhone Duo |
| `App` | Controlador de sesión y servicios reales |

Las notas de diseño están en [docs/DESIGN.md](docs/DESIGN.md). Probada en el simulador y en un iPhone con AirPods. Faltan por comprobar la batería, el funcionamiento en segundo plano y los demás modelos de audífonos. Borrar tus datos no elimina el archivo de historial que dejó la versión 1.0. Aún no hay Live Activity.

</details>

Licencia MIT © 2026 Uriel Castillo. Ver [LICENSE](LICENSE). AirPods, Beats y iPhone son marcas de Apple Inc. Este proyecto no está afiliado a Apple.

<p align="center">
<a href="https://uriel-cast.github.io/Uriel-Cast/"><picture><source media="(max-width: 899px)" srcset="docs/img/es/cierre-m.svg"><img src="docs/img/es/cierre.svg" width="100%" alt="Hecha por Uriel Castillo. Más apps y cómo las construyo. Ver mi trabajo"></picture></a>
</p>
