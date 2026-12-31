# Regenerar las imágenes y los README

Se necesita macOS (usa `swift`) y Node 22. Desde la raíz del repo:

```bash
node docs/readme-kit/armar.mjs
```

Los textos se editan en `armar.mjs`, no en los README. Las capturas de `pantallas/<idioma>/` son de la app en el
simulador de iPhone 17, en modo claro, con datos de ejemplo (`-screen` y `-scenario`, ver `App/DebugLaunch.swift`): `now` en `inRange` y `alerted`,
`recalibration` en `firstRun` (a medio calibrar), `record` y `settings` en `ready`.

`icono.png` es el icono de la app, exportado con `ictool` (viene con Xcode, dentro de Icon Composer) desde
`AirAlign/IconAirAlingn.icon`. Para volver a exportarlo:

```bash
"$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool" AirAlign/IconAirAlingn.icon --export-image --output-file "$PWD/docs/readme-kit/icono.png" --platform iOS --rendition Default --width 192 --height 192 --scale 1
```
