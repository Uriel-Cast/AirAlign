# AirAlign 2.0: notas de diseño

Describe la app como está. Los números son valores iniciales para ajustar con mediciones reales.

## 0. Reglas para contribuir

1. **Todo el código en inglés**: tipos, funciones, variables, comentarios, nombres de archivo y commits (Conventional Commits, ver `COMMIT_CONVENTION.md`).
2. Ningún texto visible escrito en el código: todo va en el String Catalog con `es` (español de México) e `en`. La clave es el texto en inglés.
3. SwiftUI y SwiftData, sin dependencias externas. Mínimo iOS 26.2.
4. Ramas y PRs según `CONTRIBUTING.md`: `feature/*` desde `develop`.
5. Cada entrega dice qué se probó y qué quedó sin comprobar.

## 1. Principios

1. La app mide la orientación de la cabeza y lo dice así. Nunca "espalda", "cuello" ni diagnóstico.
2. Un solo personaje, la **gota**: muestra la postura, se puede tocar y avisa cuando hace falta.
3. Lo que no se midió no cuenta, ni a favor ni en contra.
4. Los datos no salen del dispositivo.
5. Lo que se ajusta se siente en la mano: cada control tiene su propio toque háptico.
6. El estado siempre lleva una palabra además del color y del dibujo.

## 2. La gota

Un cuerpo blando de 48 puntos con velocidad propia, presión, ondas entre vecinos y un resorte al centro (`LiquidDrop`). Encima se dibujan el agua, las burbujas, el brillo y la cara (`DropStage`).

| Momento | Qué hace |
|---|---|
| En tu zona | Flota, parpadea, mira alrededor y de vez en cuando salta o se menea |
| Mirando abajo | Baja hacia la línea del límite, pesa más y cambia de color; el límite cuenta los segundos |
| Aviso | Se derrama en un charco sobre un fondo rojo. Se junta otra vez al levantar la cabeza |
| Calibrando | La rodea un anillo que se cierra con la captura |
| Sin señal o en pausa | Duerme, gris |
| Con el dedo | Se estira hacia donde jalas y regresa; reacciona a toques |
| Con el iPhone | Se inclina y se agita con el movimiento del teléfono (`PhoneSlosh`) |

Con Reducir movimiento la animación se detiene o se actualiza pocas veces. Para VoiceOver es un solo elemento, "Ángulo de la cabeza"; se anuncian los cambios de estado, no cada grado.

## 3. Navegación

```
Primera vez:  Bienvenida → AirPods → Postura buena → Postura caída → Límite → Prueba del aviso → Ahora
Después:      NavigationStack { Ahora }
              barra superior: Registro (izquierda), Ajustes (derecha)
              Ajustes → Ritmo del aviso, Tu límite, Silencio y tus datos, AirPods compatibles
              Registro → detalle de sesión
Modales:      Posponer, Resumen (al terminar), Recalibrar, ¿Qué AirPods sirven?
```

Las pantallas empujadas navegan por valor (`NowRoute`, `SettingsRoute`, `RecordRoute`). No mezclar con `NavigationLink { Vista() }`: se pierden los destinos.

## 4. Pantallas

- **Primer uso.** La conexión es una lista de tres pasos que se marcan solos: permiso, AirPods en el iPhone y "mueve la cabeza". La calibración muestra un tubo de agua que se llena, con los segundos en grande; si te mueves, espera. Sin AirPods hay una demo que no guarda nada.
- **Ahora.** La gota, la palabra de estado y los botones.
- **Resumen.** Porcentaje en tu zona y el recorrido de la sesión con cada aviso.
- **Registro.** Rejilla de 7 días por hora (8 a 20) donde cada hora es una marca que se inclina más entre más tiempo pasaste mirando abajo, y la lista de sesiones.
- **Ajustes.** Tres interruptores en forma de gota (apagada duerme, encendida se llena y su icono actúa); la rueda de espera (10 a 90 s, 30 por defecto); y las entradas en bloques separados.
- **Ritmo del aviso.** Se golpea un círculo con hasta 6 golpes en 2,5 s, o se elige uno hecho. El ritmo guardado es el aviso.

### Vocabulario háptico

Con Core Haptics, detrás de un protocolo para poder probarlo. Respetar los ajustes del sistema y el interruptor de Vibración (que apaga también los toques de los controles salvo al marcar el ritmo).

| Momento | Toque |
|---|---|
| Cada grado al arrastrar el límite | transitorio suave (intensidad 0,4; nitidez 0,7) |
| Pasar por el límite propuesto | transitorio firme (1,0; 0,4) |
| Cada muesca de la rueda | transitorio seco (0,5; 0,9); en 15, 30 y 60, más fuerte (0,8) |
| Interruptor al encender | dos transitorios crecientes (0,5 y 0,9, separados 60 ms) |
| Interruptor al apagar | un golpe sordo (0,8; 0,2) |
| Cambiar idioma | un clic ligero |
| Calibrando | un pulso por segundo; al terminar, patrón de éxito |
| Aviso de postura | el ritmo del usuario (0,9; 0,5) |
| Volver a la zona tras un aviso | un toque muy suave |

**Límite real:** los AirPods no vibran y el iPhone solo puede tocar un patrón propio con la app en primer plano. En segundo plano o con la pantalla bloqueada queda la vibración estándar de la notificación. Hoy la pantalla de Ajustes no lo explica.

### Sonido

Tono corto generado por código, repetido con el ritmo del usuario. Sonidos: "Gota" (por defecto), "Madera", "Campana", y "Ninguno" equivale a apagar el interruptor. Se mezcla con la música del usuario (atenúa, no detiene). La categoría de audio y si suena con el interruptor de silencio se verifican en dispositivo.

### Idioma

- `AppLanguage`: `system`, `es`, `en`, guardado en `UserDefaults`.
- La elección se aplica a toda la interfaz sin reiniciar (entorno `locale` y el paquete de idioma correspondiente), también a textos creados fuera de una vista: notificaciones, VoiceOver.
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
- Si se salta la postura caída: T = 12 y signo por defecto (`pitch` negativo = hacia abajo, **por verificar en dispositivo**).

**Centrado al empezar.** 2 s; actualiza solo el neutro. Si difiere más de 10° del calibrado, preguntar "¿Estás como quieres sentarte?" con `Repetir` y `Usar así`.

**Espera (S).** El valor de la rueda, 10–90 s, 30 por defecto. No cambia T.

**Avisos.**

1. A los S segundos: el aviso del usuario (sonido y vibración según los interruptores).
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

- `trace`: el ángulo medio de cada 5 s, un byte con signo por punto (`Data`). Las pausas van en los segmentos. Es lo que dibuja el resumen.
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
| Actividad en vivo | Completa | No se construye la actividad en vivo |

Se programa el **modo B**. La actividad en vivo (salvo la notificación) queda fuera hasta medir en un iPhone con AirPods; incluir una pantalla de diagnóstico que registre si llegan muestras en segundo plano. No usar audio silencioso ni otros trucos para mantener la app viva.

## 9. iPhone Duo

| Postura | Disposición |
|---|---|
| Cerrado | La gota; los botones los coloca el sistema al lado |
| Abierto apaisado | Izquierda: la gota. Derecha: la sesión en curso |
| Semiabierto sobre la mesa | Arriba: la gota y la palabra. Abajo: los últimos minutos y los botones |

## 10. Color y tipografía

Los valores viven en `DesignSystem2/DesignColor.swift`.

| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `ground` | #E9F6F3 | #0A2126 | fondo |
| `groundAlert` | #B4371F | #8F2C1B | tras sonar el aviso |
| `ink` | #0C2F36 | #EAF7F5 | texto |
| `ref` | #2EC4B2 | #2EC4B2 | acento, anillo, cifras |
| `dropCalm` | #00B8A2 | #2ADBC4 | la gota en tu zona |
| `dropHeavy` | #F2A33A | #F2A33A | la gota mirando abajo |
| `dropAlert` | #FFB4A3 | #FFB4A3 | la gota sobre el fondo de aviso |
| `dropAsleep` | #A7BCBE | #57707A | sin señal |

Tipografía del sistema, redondeada, con estilos que crecen con Dynamic Type. Frases con mayúscula inicial.

## 11. Tono de los textos

Primera persona, frases cortas, español de México. "Toque" y "línea" se evitan en los nombres porque se prestan a malentendidos: son "Ritmo del aviso" y "Tu límite".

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

## 12. Sin verificar

- Con AirPods reales: datos en segundo plano, signo y deriva del sensor, quitar un AirPod, llamadas, batería.
- Modelos de audífonos distintos al que se ha usado.
- Que umbrales y tiempos sean cómodos y precisos.

## 13. Fuera de este diseño

Cámara para detectar la cabeza adelantada, Apple Watch, Live Activity y un diseño propio para iPad.
