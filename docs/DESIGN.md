# AirAlign 2.0: especificación de diseño

Estado: **aprobada para programar** (2026-12-31).

Pantallas y prototipo: lienzo privado «AirAlign 2.0 · Flujo y pantallas». Este documento se basta solo: si no puedes abrir el enlace, sigue el texto. Si ambos difieren, manda el texto. Los códigos (O1, D2, F4, U3…) son los nombres de las pantallas del lienzo.

Los números de este documento son **valores iniciales** para ajustar con mediciones reales.

## 0. Reglas para quien programe

1. **Todo el código en inglés**: tipos, funciones, variables, comentarios, nombres de archivo, commits en inglés (Conventional Commits, ver `COMMIT_CONVENTION.md`).
2. Ningún texto visible escrito en el código: todo va en un String Catalog con `es` y `en`. La clave es el texto en inglés.
3. SwiftUI y SwiftData, sin dependencias externas. Mínimo iOS 26.2.
4. Ramas y PRs según `CONTRIBUTING.md`: `feature/*` desde `develop`.
5. Cada entrega dice qué se probó y qué quedó sin comprobar.

## 1. Principios

1. La app mide la orientación de la cabeza y lo dice así. Nunca "espalda", "cuello" ni diagnóstico.
2. El silencio es el estado normal. Sin celebraciones, rachas ni frases motivacionales.
3. Un solo objeto visual, el **instrumento** (un horizonte artificial), en todas las superficies.
4. Lo que no se midió no cuenta, ni a favor ni en contra.
5. Los datos no salen del dispositivo.
6. Lo que se ajusta se siente en la mano: cada control tiene su propio toque háptico.

## 2. El instrumento

Dos campos de color a pantalla completa, cielo arriba y suelo abajo, separados por un horizonte. **Al bajar la cabeza, el suelo sube.** El borde del suelo es la aguja.

| Parte | Regla |
|---|---|
| Referencia fija | Dos alas y un punto en `ref` con borde negro de 3 pt, centrados, a la altura R. Representa mirar al frente |
| R | 50 % del alto del instrumento (en iPhone, 440 de 874) |
| Escala | k = 9,5 pt por grado; 8 pt por grado si el alto es menor de 700 |
| Suelo | Borde superior en `R − tilt·k`. Gira con la inclinación lateral (roll) alrededor de (centro, R). `tilt` se limita a −15…40° |
| Escalera | A la izquierda: marca cada grado de 0 a 30, número cada 5. Cada marca toma el color que contrasta con el campo donde cae |
| Límite | Línea discontinua de 2 pt en `R − T·k`, con el rótulo "tu límite, T°" |
| Cuenta atrás | La línea de límite se llena de izquierda a derecha en `ref` (8 pt, borde negro) de 0 a S segundos |
| Valor | Cápsula blanca a la derecha, sobre el borde del suelo: "N°" |
| Color del suelo | `ground` normalmente. **`groundAlert` solo cuando ya ha sonado un aviso**. `groundOff` sin datos |
| Sin señal | Cielo y suelo grises, alas grises y una banda rayada con el texto de la causa ("Sin señal", "Falta tu permiso") |
| Texto | Palabra de estado y botones abajo, sobre el suelo |

Accesibilidad: el instrumento es un solo elemento de VoiceOver con valor "Cabeza N grados hacia abajo, en tu zona / fuera de tu zona". Anunciar cambios de estado, no cada grado. Con Reduce Motion: actualización cada segundo, sin interpolar y sin giro. Con texto de accesibilidad grande, el bloque inferior se desplaza y el instrumento ocupa la parte de arriba. El estado siempre lleva una palabra además del color.

Versiones pequeñas (isla, pantalla bloqueada): el mismo cielo y suelo recortado, sin escalera ni rótulos.

## 3. Navegación

```
Primera vez:  O1 → O2 → O3 → O4 → O5 → O6 → Ahora (sesión en marcha)
Después:      NavigationStack { Ahora }
              barra superior: Registro (izquierda), Ajustes (derecha)
              Ajustes → Tu toque, Tu línea, Silencio y tus datos
              Registro → detalle de sesión
Modales:      Posponer (Menu nativo), Resumen (pantalla completa al terminar),
              Recalibrar (O3 → O4 → O5)
```

Sin barra de pestañas. Usar `.toolbar` con fondo oculto para los botones superiores: así el sistema los coloca en vertical en iPhone Duo. Botones con estilo nativo de vidrio (`.glass` / `.glassProminent`).

## 4. Pantallas

### Primer minuto

| Id | Título | Contenido y acciones | Sale cuando |
|---|---|---|---|
| O1 | No puedes verte la postura | Instrumento de ejemplo a 19° con `groundAlert`; qué hace y qué no. `Continuar` | toque |
| O2 | Buscando tus AirPods → AirPods conectados | Instrumento gris con la banda "Falta tu permiso". `Permitir movimiento` (desactivado hasta detectarlos), `Probar sin AirPods` | permiso concedido; la banda se retira y el instrumento cobra vida |
| O3 | Siéntate como quieres sentarte | Captura 5 s con cifra grande de cuenta atrás, `Cancelar` | captura válida |
| O4 | Ahora déjate caer como sueles | El suelo sube; una marca "te caes hasta N°" se queda en el máximo. Captura 4 s, `Saltar este paso` | captura o salto |
| O5 | Pon tu línea | Tirador arrastrable sobre el límite, de 8 a 20°. `Usar T°`, `Repetir la medida` | toque |
| O6 | ¿La has oído? | Aviso de prueba a los 3 s fuera de zona, suelo `groundAlert`. `Sí, empezar`, `Cambiar sonido` | toque |

Casos:

- Permiso denegado (O2): explica para qué se usa y ofrece `Abrir Ajustes`.
- Sin auriculares compatibles: texto con los modelos. **Verificar la lista oficial antes de publicarla.**
- `Probar sin AirPods`: instrumento movido con un control deslizante, rotulado "Demo", sin guardar nada.
- Notificaciones: se piden al salir de O6.

### Cada día (Ahora)

Arriba, centrado: modelo de AirPods o duración de la sesión.

| Id | Estado | Palabra | Frase | Botones |
|---|---|---|---|---|
| D1 | listo | Listo | Hoy llevas X, con un P % en tu zona. (Sin datos: "Mira al frente al empezar.") | `Empezar sesión` |
| — | centrando | Mira al frente | Centrando. | `Cancelar` |
| D2 | en zona | En tu zona | No tienes que hacer nada. | `Posponer`, `Terminar` |
| D3 | fuera, contando | Mirando abajo | Suena en X segundos. | `Posponer`, `Terminar` |
| D4 | avisado | Levanta la vista | Ha sonado en tus AirPods. | `Posponer`, `Falsa alarma` |
| D5 | menú de posponer | — | "Posponer el aviso": 5, 15, 30 minutos, hasta que termine | — |
| D6 | pausa | En pausa | Según la causa. "Este rato no cuenta." | `Terminar sesión` |

Sin AirPods en D1: instrumento gris y palabra "Sin AirPods", botón desactivado. La frase de D4 nombra los canales realmente usados.

### Fuera y después

- **F1** Isla: disco cielo/suelo y ángulo. Pantalla bloqueada: estado, duración, instrumento pequeño, `Posponer`, `Terminar`. Notificación: "Llevas un rato mirando abajo" con `Posponer 15 min`.
- **F2 Resumen:** título "N minutos fuera de tu zona"; "De M medidos, entre las hh:mm y las hh:mm." **Registro de caja negra**: el tiempo baja, el ángulo va a la derecha, banda de zona, límite discontinuo, tramos fuera rellenos en `groundAlert`, cada aviso anotado ("10:14, 24°" / "corregiste en 5 s"), las pausas como huecos rotulados. `Listo`, `Los avisos me molestaron` (ofrece esperar 60 s o volver a medir).
- **F3 Registro:** título "Te caes de H1 a H2"; rejilla de los últimos 7 días (filas) por horas de 8 a 20 (columnas); lista de sesiones con duración y porcentaje.
  - Casilla: % fuera de esa hora. Casi nada < 5, algo 5–15, bastante 15–30, mucho > 30 (con una raya además del color). Menos de 10 min medidos: punto.
  - Sin patrón todavía: "Aún no hay patrón" / "Aparece con 5 días de al menos 20 minutos."
  - Sin sesiones: "Tus sesiones aparecen aquí después de la primera."

### Ajustes: un panel que se toca

No es una lista de filas. Fondo `ground`, controles grandes y físicos.

**F4 El panel**, de arriba abajo:

1. **La frase**, que dice siempre qué va a pasar y cambia al tocar cualquier control: "Te aviso con sonido en tus AirPods, vibración y notificación." Solo vibración: "Solo vibro, y solo con AirAlign en pantalla." Nada: "No te voy a avisar. Solo llevo el registro."
2. **Tres balancines**: Sonido, Vibración, Notificación. Arriba encendido (`ref`, marca "I"), abajo apagado (marca "O"). Para VoiceOver son `Toggle`.
3. **Rueda de espera**: rueda moleteada que se gira con el pulgar, de 10 a 90 s en pasos de 5, 30 por defecto. Cifra grande al lado. VoiceOver: ajustable.
4. **Tu toque** (lleva a F5) y **Tu línea, T°** (lleva a F6).
5. **Idioma**: Sistema · Español · English.
6. **Silencio y tus datos**: horas de silencio, actividad en vivo, exportar, borrar (con confirmación), qué mide y qué no.

**F5 Marca tu toque:** un círculo grande de 300 pt. El usuario golpea su propio ritmo (hasta 6 golpes en 2,5 s; una pausa de 1,2 s empieza de nuevo). Cada golpe da un toque háptico, un sonido y una onda. Debajo, los golpes como puntos en una línea de tiempo. Ritmos hechos: "Dos golpes" (0, 220 ms), "Latido" (0, 180, 900, 1080), "Tres cortos" (0, 150, 300). `Probar`, `Guardar`. **El ritmo guardado es el aviso**: vibra en el iPhone y suena en los AirPods. Alternativa accesible: elegir un ritmo hecho.

**F6 Tu línea:** el instrumento a pantalla completa con el tirador. `Volver a medir`.

**F7:** el panel en inglés. El cambio de idioma es inmediato, sin reiniciar.

### Vocabulario háptico

Con Core Haptics, detrás de un protocolo para poder probarlo. Respetar los ajustes del sistema y el balancín de Vibración (que apaga también los toques de los controles salvo en F5).

| Momento | Toque |
|---|---|
| Cada grado al arrastrar la línea | transitorio suave (intensidad 0,4; nitidez 0,7) |
| Pasar por el límite propuesto | transitorio firme (1,0; 0,4) |
| Cada muesca de la rueda | transitorio seco (0,5; 0,9); en 15, 30 y 60, más fuerte (0,8) |
| Balancín al encender | dos transitorios crecientes (0,5 y 0,9, separados 60 ms) |
| Balancín al apagar | un golpe sordo (0,8; 0,2) |
| Cambiar idioma | un clic ligero |
| Calibrando | un pulso por segundo; al terminar, patrón de éxito |
| Aviso de postura | el ritmo del usuario (0,9; 0,5) |
| Volver a la zona tras un aviso | un toque muy suave |

**Límite real:** los AirPods no vibran y el iPhone solo puede tocar un patrón propio con la app en primer plano. En segundo plano o con la pantalla bloqueada queda la vibración estándar de la notificación. La app lo dice en la frase de F4; no lo disimules.

### Sonido

Tono corto generado por código, repetido con el ritmo del usuario. Sonidos: "Gota" (por defecto), "Madera", "Campana", y "Ninguno" equivale a apagar el balancín. Se mezcla con la música del usuario (atenúa, no detiene). La categoría de audio y si suena con el interruptor de silencio se verifican en dispositivo.

### Idioma

- `AppLanguage`: `system`, `es`, `en`, guardado en `UserDefaults`.
- La elección se aplica a toda la interfaz sin reiniciar (entorno `locale` y el paquete de idioma correspondiente), también a textos creados fuera de una vista: notificaciones, frase de F4, VoiceOver.
- Con `system`, seguir el idioma del sistema, con `en` como respaldo.
- Fechas, números y duraciones se formatean con la misma `Locale`.

## 5. Sesión: estados y transiciones

| Desde | Ocurre | Va a |
|---|---|---|
| listo | `Empezar` con AirPods y permiso | centrando |
| centrando | 2 s estables | en zona |
| en zona | ángulo filtrado > T | fuera |
| fuera | ángulo < T−3 durante 3 s seguidos | en zona (reinicia la cuenta) |
| fuera | la cuenta llega a S | fuera, avisado |
| avisado | ángulo < T−3 durante 3 s | en zona; guarda tiempo de corrección |
| cualquiera activo | sin muestras 3 s, caminando 3 s, llamada o interrupción | pausa (con causa) |
| pausa | vuelve la señal o termina la causa | centrando |
| pausa | 10 min seguidos | terminada |
| cualquiera activo | `Terminar` | terminada → Resumen |

- Entre T−3 y T, estando fuera, sigue fuera. Por debajo de T−3 la cuenta se congela hasta cumplir los 3 s.
- Posponer no es un estado: se sigue midiendo y registrando. Al acabar, la cuenta empieza de cero.
- Las sesiones con menos de 60 s medidos (sin contar pausas) se descartan.
- Si la app muere, al abrirla se cierra la sesión en la última muestra guardada.

## 6. Reglas del motor

**Señal.** Muestras del sensor (~25 Hz), filtro paso bajo con τ = 0,5 s. `tilt` = grados hacia delante respecto al neutro (positivo = hacia abajo).

**Calibración.**

- Neutro = mediana de 5 s; se rechaza y reinicia si la desviación estándar supera 3°.
- Caído = mediana de 4 s. `delta = |caído − neutro|`. El signo de esa diferencia define "hacia delante".
- `T = redondear(0,55 × delta)`, limitado a 8–20°.
- Si `delta < 8`: T = 8 y aviso "Con tu forma de encorvarte, puede que no lo note bien."
- Si se salta O4: T = 12 y signo por defecto (`pitch` negativo = hacia abajo, **por verificar en dispositivo**).

**Centrado al empezar.** 2 s; actualiza solo el neutro. Si difiere más de 10° del calibrado, preguntar "¿Estás como quieres sentarte?" con `Repetir` y `Usar así`.

**Espera (S).** El valor de la rueda, 10–90 s, 30 por defecto. No cambia T.

**Avisos.**

1. A los S segundos: el aviso del usuario (sonido y vibración según los balancines).
2. A los S+20 s: se repite y sale la notificación; después 180 s de silencio.
3. Si sigue fuera tras el silencio, la cuenta empieza otra vez.
4. Tres ciclos sin corregir: 600 s de silencio y ofrecer pausar.
5. Máximo 6 ciclos por hora móvil.
6. Corregir reinicia el contador de ciclos ignorados y termina el silencio pendiente (no el de una falsa alarma).
7. `Falsa alarma`: marca el aviso, silencio de 180 s; con 3 en una sesión, proponer recalibrar.

Horas de silencio: miden, no suenan ni vibran.

**Pausas.** Caminando: `CMHeadphoneActivityManager`. Cabeza girada más de 40° respecto al centrado: la cuenta se congela, sin pausar; a los 30 s seguidos esa dirección pasa a ser el nuevo frente.

## 7. Datos y métricas

```
Session(id, start, end?, endReason, thresholdDeg, waitSeconds, trace)
Segment(session, kind: inZone | out | paused, reason?, start, end)
Alert(session, time, peakDeg, level, correctedAfter?, falseAlarm)
Calibration(date, neutral, slumped?, sign, thresholdDeg)
```

- `trace`: el ángulo medio de cada 5 s, un byte con signo por punto (`Data`). Las pausas van en los segmentos. Es lo que dibuja F2.
- Sin agregados guardados: todo se calcula desde segmentos y traza.
- `% en tu zona = inZone / (inZone + out)`. Las pausas no entran.
- Tiempo en corregir = desde el primer aviso hasta la corrección; más de 120 s cuenta como "no corregido".
- Días y semana ponderados por tiempo.
- Patrón horario: solo con 5 o más días de al menos 20 min; franja de 2 h con peor porcentaje, si está 5 puntos o más por debajo de la media. La segunda frase nombra los días en que esa franja supera la media.
- Archivo de almacén nuevo. **No borrar ni migrar el anterior.**

## 8. Segundo plano (pendiente de comprobar en dispositivo)

| | Modo A: llegan datos en segundo plano | Modo B: no llegan (suposición actual) |
|---|---|---|
| Sesión | Sigue con la pantalla bloqueada | La app debe estar visible; pantalla sin apagado automático |
| Al salir | Actividad en vivo y notificaciones | Pausa, y una sola notificación: "AirAlign en pausa: ábrela para seguir" |
| F1 | Completa | No se construye la actividad en vivo |

Se programa el **modo B**. F1 (salvo la notificación) queda fuera hasta medir en un iPhone con AirPods; incluir una pantalla de diagnóstico que registre si llegan muestras en segundo plano. No usar audio silencioso ni otros trucos para mantener la app viva.

## 9. iPhone Duo

| Postura | Tamaño de referencia | Disposición |
|---|---|---|
| Cerrado (U1) | 466×678 pt | Instrumento; los botones los coloca el sistema al lado |
| Abierto apaisado (U2) | 951×669 pt | Izquierda: instrumento. Derecha: "Esta sesión", con el registro vertical de F2 en directo |
| Semiabierto sobre la mesa (U3) | 669×951 pt | Arriba: instrumento y palabra a 80 pt. Abajo: últimos 10 minutos (el tiempo va a la derecha, el ángulo hacia abajo) y botones |

- Decidir por size classes y regiones reservadas, nunca por modelo de dispositivo ni medidas fijas.
- `ArrangementView` y `ReservedRegion` son **iOS 27.1+**: usar `@available` y dar una alternativa con `HStack`/`VStack`.
- Al plegar no se reinicia la sesión.
- La cámara interior no se dibuja si no está en uso.

## 10. Color y tipografía

| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `sky` | #C9DDEA | #0B1420 | cielo |
| `ground` | #17324D | #32679A | suelo, panel de ajustes, botón principal sobre papel |
| `groundAlert` | #B93D0B | #B4440F | tras sonar el aviso; tramos fuera |
| `skyOff` / `groundOff` | #D5D5D0 / #4C4C47 | #16161A / #62625C | sin señal |
| `ref` | #FFC531 | #FFC531 | alas, cuenta atrás, encendido (siempre con borde negro sobre cielo) |
| `ink` | #000000 | #FFFFFF | texto sobre cielo y papel |
| `onGround` | #FFFFFF | #FFFFFF | texto sobre suelo |
| `paper` | #FFFFFF | #000000 | Resumen, Registro |
| `band` | #DCEAF3 | #14283B | banda de zona en el registro |
| Rejilla | #DCEAF3 · #9FBFD6 · #E8A27E · #B93D0B | mismos | casi nada → mucho |

El modo oscuro está propuesto pero sin pantallas dibujadas: revisarlo al programar.

**Tipografía.** La del sistema (decisión del 2026-12-31: no se incluyen fuentes externas). Anchura condensada para palabras de estado, títulos y cifras; anchura normal para el resto. Con estilos que crecen con Dynamic Type. Las capturas del lienzo usan Barlow: son la referencia de tamaño y jerarquía, no de familia. Frases en mayúscula inicial, sin etiquetas en mayúsculas.

Tamaños base: estado 68–72, título 52, frase 19, botón 18, secundario 16. Botones de 56 pt, cápsula. Márgenes de 24 pt.

## 11. Textos en inglés

| es | en |
|---|---|
| Listo / Mira al frente | Ready / Look ahead |
| En tu zona / Mirando abajo / Levanta la vista | In your range / Looking down / Lift your gaze |
| No tienes que hacer nada. / Suena en %d segundos. | Nothing to do. / Sounds in %d seconds. |
| En pausa / Sin AirPods / Sin señal | Paused / No AirPods / No signal |
| Empezar sesión / Terminar / Posponer / Falsa alarma | Start session / End / Snooze / False alarm |
| Registro / Ajustes / Tu toque / Tu línea / Espero | Record / Settings / Your tap / Your line / I wait |
| Sonido / Vibración / Notificación | Sound / Vibration / Notification |
| No puedes verte la postura | You can't see your own posture |

El resto se escribe con el mismo tono: primera persona, frases cortas, sin rayas largas y sin la fórmula "no es X, es Y".

## 12. Paquetes de trabajo

`W0` va primero y solo. Después `W1`–`W4` en paralelo, luego `W5`–`W7` en paralelo, y al final `W8`. Cada paquete toca solo sus carpetas; **solo W0 y W6 editan el `.pbxproj`** (el proyecto usa carpetas sincronizadas: añadir archivos no lo requiere).

| Paquete | Carpetas (dentro de `AirAlign/`) | Entrega | Depende de |
|---|---|---|---|
| W0 Contratos | `Contracts/`, proyecto | Protocolos y tipos, objetivo de tests, String Catalog vacío | — |
| W1 Motor | `Engine/` | Calibración, filtro, máquina de estados, política de avisos, tests | W0 |
| W2 Dispositivo | `Device/` | Fuente de movimiento real, simulada y de demo; tonos; hápticos; notificaciones; diagnóstico | W0 |
| W3 Datos | `Data/` | Modelos SwiftData, métricas, patrón horario, exportar y borrar, tests | W0 |
| W4 Diseño | `DesignSystem2/` | Tokens, tipografía, `AttitudeInstrument`, registro de caja negra, botones, idioma | W0 |
| W5 Primer minuto | `Screens/Onboarding/` | O1–O6 | W1, W2, W4 |
| W6 Ahora | `Screens/Now/`, `Screens/Summary/`, `App/` | D1–D6, F2, navegación; retira el código antiguo | W1–W4 |
| W7 Registro y Ajustes | `Screens/Record/`, `Screens/Settings/` | F3–F7 | W1–W4 |
| W8 Duo | `Screens/Duo/` | U1–U3 | W6 |

El motor no usa relojes propios ni `Timer`: avanza con el tiempo de las muestras, para que los tests sean deterministas.

### Pruebas de aceptación del motor (S = 30, T = 12)

| Entrada | Resultado esperado |
|---|---|
| 22° sostenidos | aviso 1 a los 30 s, aviso 2 y notificación a los 50 s, silencio hasta los 230 s, aviso 1 a los 260 s |
| Igual, sin corregir nunca | al tercer ciclo, 600 s de silencio y ofrecer pausa |
| 22° durante 32 s y luego 2° | un aviso; vuelve a "en zona" 3 s después de corregir |
| Oscilación entre 11° y 13° | sin reinicios repetidos de la cuenta |
| 22° con una bajada a 2° de 1 s | la cuenta se congela y continúa |
| Caminar en mitad de la cuenta | pausa; la cuenta se reinicia; ese tiempo no suma |
| Sin muestras 3 s | pausa por falta de señal; nunca cuenta como "en zona" |

Los tiempos admiten ±1 s por el filtro.

### Terminado, para cualquier paquete

Compila sin avisos nuevos, sus tests pasan, sin texto fijo fuera del String Catalog, revisado con Dynamic Type grande, VoiceOver y modo oscuro, y dice qué no pudo verificar.

## 13. Sin verificar

- Todo lo que depende de un iPhone con AirPods: llegada de datos en segundo plano, signo y deriva del sensor, quitar un AirPod, llamadas, cómo se sienten los hápticos y cómo suenan los tonos.
- Que umbrales y tiempos sean cómodos y precisos.
- Que el instrumento se entienda de reojo (probar con personas).
- El prototipo simula las reglas principales; no incluye calibración, giro lateral, `Falsa alarma` ni horas de silencio.

## 14. Fuera de este diseño

Cámara para detectar la cabeza adelantada, Apple Watch y un diseño propio para iPad (usa la disposición del Duo abierto).
