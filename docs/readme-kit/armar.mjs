// Dibuja las imágenes y arma README.md y README.es.md.
// Uso (desde la raíz del repo, en macOS con Node 22): node docs/readme-kit/armar.mjs
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { C, caja, circulo, degradado, foto, hastaCompletar, lienzo, mover, parrafo, resplandor, trazo, txt } from './base.mjs';
import { boton, cierre, defsLuces, galeria, ICONOS, luces, portada, presentacion, rejilla } from './piezas.mjs';

const RAIZ = join(dirname(fileURLToPath(import.meta.url)), '../..');
// Colores de la app (AirAlign/DesignSystem2/DesignColor.swift).
const A = { cielo: '#C9DDEA', suelo: '#17324D', alerta: '#B93D0B', ref: '#FFC531' };
Object.assign(C, { fondo: '#0b1420', panel: '#101f31', ficha: '#14283b', linea: '#2c4d6e', tinta: '#eef5fa', gris: '#a9c2d8' });
const pantalla = (id, n) => `pantallas/${id}/${n}.jpg`;
const RAZON = 912 / 420;
const WEB = 'https://uriel-cast.github.io/Uriel-Cast/';

const TEXTOS = {
  en: {
    archivo: 'README.md',
    idioma: '<b>English</b> · <a href="README.es.md">Español</a>',
    lema: ['You can\'t see your', 'own posture.'],
    bajada: 'Your AirPods can. An iPhone app that alerts you when your head stays down.',
    fichas: ['SwiftUI', 'CoreMotion', 'SwiftData', 'iPhone Duo', 'MIT license'],
    botones: [['how', 'How it works', '#how-it-works'], ['run', 'Run it', '#run-it-yourself']],
    presentacion: 'AirAlign reads [how your head tilts] from the motion sensors in your AirPods and draws it as [a horizon]. Sit well and the ground stays low. Look down past [your own line] and, if it lasts, you [hear it in your ears].',
    como: 'How it works',
    altEscena: 'A head leans forward, the ground of the horizon rises past the line, turns orange and the alert sounds',
    limite: 'your line',
    estados: [['In your range', 'Nothing to do.', '0°'], ['Looking down', 'A countdown fills along your line.', '18°'], ['Lift your gaze', 'It sounds in your AirPods.', '19°']],
    pasos: [
      ['1. Put on your AirPods', 'Allow motion access. Without AirPods you can try the demo.'],
      ['2. Show your two postures', 'First the way you want to sit, then the way you slump.'],
      ['3. Draw your line', 'Drag it on the screen. Each degree clicks under your finger.'],
      ['4. Leave it on screen', 'It waits before alerting, and stays quiet once you correct.'],
    ],
    tuyoTitulo: 'Make it yours',
    tuyo: [
      ['Your own tap', 'Tap the rhythm you want to be alerted with.'],
      ['Switches you can feel', 'Sound, vibration and notification, each with its own haptic.'],
      ['A record of the week', 'See the hours when you drop, and each session as a flight recorder trace.'],
      ['English and Spanish', 'Switch inside the app, without changing your iPhone.'],
    ],
    pantallasTitulo: 'The app',
    pantallas: [['In your range', 'now', 'Home screen: the horizon with the ground low and the words In your range'], ['Alert', 'alerted', 'Alert: the ground has passed the line and turned orange'], ['Record', 'record', 'Record: the hours of the week when you drop the most'], ['Settings', 'settings', 'Settings: three physical switches and a wheel for the wait']],
    notaPantallas: 'Screens from the app running with sample data.',
    privacidad: 'Your sessions stay on your iPhone. The app has no network code; you can export or delete your data at any time.',
    limites: 'AirAlign only measures the angle of your head. It is not a medical device.',
    correr: 'Run it yourself',
    requisitos: 'You need a Mac with Xcode 27.1 or later, an iPhone with iOS 26.2 or later and AirPods with motion sensors.',
    despues: 'Pick your iPhone, choose your signing team and run. The simulator has no AirPods: use “Try without AirPods” there.',
    dev: 'For developers',
    carpetas: [['Folder', 'What is inside'], ['`Contracts`', 'Shared types, protocols and in-app language'], ['`Engine`', 'Calibration and the posture state machine, with no clocks or UI'], ['`Device`', 'Headphone motion, tones, haptics and notifications'], ['`Data`', 'SwiftData store, metrics and export'], ['`DesignSystem2`', 'The horizon instrument, the trace, colors and type'], ['`Screens`', 'Onboarding, home, summary, record, settings and iPhone Duo'], ['`App`', 'Session controller and live wiring']],
    pendiente: 'The design is in [docs/DESIGN.md](docs/DESIGN.md) (in Spanish). This version has been tested in the simulator only; sensor behavior, sound, haptics and background data still need checking on real AirPods. There is no Live Activity yet.',
    contribuir: 'Before contributing, read [CONTRIBUTING.md](CONTRIBUTING.md) and the [commit convention](COMMIT_CONVENTION.md).',
    licencia: 'MIT license © 2026 Uriel Castillo. See [LICENSE](LICENSE).',
    cierre: ['Made by Uriel Castillo', 'More apps and how I build them.', 'See my work'],
  },
  es: {
    archivo: 'README.es.md',
    idioma: '<a href="README.md">English</a> · <b>Español</b>',
    lema: ['No puedes verte', 'la postura.'],
    bajada: 'Tus AirPods sí. Una app de iPhone que te avisa cuando la cabeza se queda abajo.',
    fichas: ['SwiftUI', 'CoreMotion', 'SwiftData', 'iPhone Duo', 'Licencia MIT'],
    botones: [['how', 'Cómo funciona', '#cómo-funciona'], ['run', 'Pruébala', '#pruébala']],
    presentacion: 'AirAlign lee [cómo se inclina tu cabeza] con los sensores de movimiento de tus AirPods y lo dibuja como [un horizonte]. Si te sientas bien, el suelo queda abajo. Si miras abajo más allá de [tu línea] y se mantiene, [lo oyes en tus oídos].',
    como: 'Cómo funciona',
    altEscena: 'Una cabeza se inclina, el suelo del horizonte sube hasta pasar la línea, se vuelve naranja y suena el aviso',
    limite: 'tu línea',
    estados: [['En tu zona', 'No tienes que hacer nada.', '0°'], ['Mirando abajo', 'Una cuenta se llena sobre tu línea.', '18°'], ['Levanta la vista', 'Suena en tus AirPods.', '19°']],
    pasos: [
      ['1. Ponte tus AirPods', 'Permite el movimiento. Sin AirPods puedes probar la demo.'],
      ['2. Enseña tus dos posturas', 'Primero como quieres sentarte y después como te encorvas.'],
      ['3. Marca tu línea', 'Arrástrala en la pantalla. Cada grado se siente bajo el dedo.'],
      ['4. Déjala a la vista', 'Espera antes de avisar y se calla en cuanto corriges.'],
    ],
    tuyoTitulo: 'Hazla tuya',
    tuyo: [
      ['Tu propio toque', 'Toca el ritmo con el que quieres que te avise.'],
      ['Interruptores que se sienten', 'Sonido, vibración y notificación, cada uno con su háptico.'],
      ['El registro de la semana', 'Las horas en que te caes y cada sesión como una caja negra.'],
      ['Español e inglés', 'Se cambia dentro de la app, sin tocar el idioma del iPhone.'],
    ],
    pantallasTitulo: 'La app',
    pantallas: [['En tu zona', 'now', 'Pantalla principal: el horizonte con el suelo abajo y las palabras En tu zona'], ['Aviso', 'alerted', 'Aviso: el suelo ha pasado la línea y se ha vuelto naranja'], ['Registro', 'record', 'Registro: las horas de la semana en que más te caes'], ['Ajustes', 'settings', 'Ajustes: tres interruptores físicos y una rueda para la espera']],
    notaPantallas: 'Pantallas de la app con datos de ejemplo.',
    privacidad: 'Tus sesiones se quedan en tu iPhone. La app no tiene código de red; puedes exportar o borrar tus datos cuando quieras.',
    limites: 'AirAlign solo mide el ángulo de tu cabeza. No es un producto médico.',
    correr: 'Pruébala',
    requisitos: 'Necesitas una Mac con Xcode 27.1 o posterior, un iPhone con iOS 26.2 o posterior y AirPods con sensores de movimiento.',
    despues: 'Elige tu iPhone, selecciona tu equipo de firma y ejecuta. El simulador no tiene AirPods: usa ahí «Probar sin AirPods».',
    dev: 'Para quienes programan',
    carpetas: [['Carpeta', 'Qué hay dentro'], ['`Contracts`', 'Tipos compartidos, protocolos e idioma dentro de la app'], ['`Engine`', 'Calibrado y máquina de estados de la postura, sin relojes ni interfaz'], ['`Device`', 'Movimiento de los auriculares, tonos, hápticos y notificaciones'], ['`Data`', 'Almacén SwiftData, métricas y exportación'], ['`DesignSystem2`', 'El instrumento de horizonte, la traza, colores y tipografía'], ['`Screens`', 'Primer minuto, principal, resumen, registro, ajustes y iPhone Duo'], ['`App`', 'Controlador de sesión y servicios reales']],
    pendiente: 'El diseño está en [docs/DESIGN.md](docs/DESIGN.md). Esta versión solo se ha probado en el simulador; faltan por comprobar con AirPods reales el sensor, el sonido, los hápticos y los datos en segundo plano. Aún no hay Live Activity.',
    contribuir: 'Antes de contribuir, lee [CONTRIBUTING.md](CONTRIBUTING.md) y la [convención de commits](COMMIT_CONVENTION.md) (en inglés).',
    licencia: 'Licencia MIT © 2026 Uriel Castillo. Ver [LICENSE](LICENSE).',
    cierre: ['Hecha por Uriel Castillo', 'Más apps y cómo las construyo.', 'Ver mi trabajo'],
  },
};

// ---------- Dibujos propios ----------
// El icono real de la app, exportado de AirAlign/IconAirAlingn.icon (rama develop).
const marca = (x, y, t) => `<image href="${foto('icono.png')}" x="${x}" y="${y}" width="${t}" height="${t}"/>`;

const linea = (d, c, x, y, g = 2.4) => mover(x, y, trazo(d, c, g));
const ICONO = [
  (x, y, c) => circulo(x - 2, y - 6, 8, 'none', `stroke="${c}" stroke-width="2.4"`) + linea('M-4 1v10a3 3 0 0 0 6 0V1M10 -12q5 6 0 12', c, x, y),
  (x, y, c) => circulo(x, y, 13, 'none', `stroke="${c}" stroke-width="2.4"`) + `<path d="M${x - 4} ${y - 6}L${x + 7} ${y}L${x - 4} ${y + 6}Z" fill="${c}"/>`,
  (x, y, c) => circulo(x, y, 9, 'none', `stroke="${c}" stroke-width="2.4"`) + circulo(x, y, 2.5, c) + linea('M0 -15v6M0 9v6M-15 0h6M9 0h6', c, x, y),
  (x, y, c) => caja(x - 7, y - 13, 14, 26, 4, 'none', `stroke="${c}" stroke-width="2.4"`) + linea('M-13 -6q-4 6 0 12M13 -6q4 6 0 12', c, x, y),
];

const ciclo = (nombre, tramos) => `@keyframes ${nombre}{${tramos.map(([p, v]) => `${p}{${v}}`).join('')}}`;

/** La escena: la cabeza se inclina, el suelo sube, pasa la línea y suena; el estado actual se resalta. */
function escena(t, m) {
  const w = m ? 420 : 880, h = m ? 672 : 372;
  const colores = [C.tinta, A.ref, '#ff7a45'];
  const fx = m ? 22 : 36, fy = 26, fan = m ? 184 : 196, fal = 320;
  const cx = fx + fan / 2, ala = fy + 196, linea = ala - 48;

  // El instrumento: cielo fijo, suelo que sube con la cabeza y la línea propia.
  let dentro = caja(fx, fy, fan, fal, 0, A.cielo);
  let suelo = caja(fx, ala, fan, 240, 0, A.suelo) + `<g class="f2" opacity="0">${caja(fx, ala, fan, 240, 0, A.alerta)}</g>`;
  t.estados.forEach(([, , grados], i) => {
    suelo += `<g class="f${i}" ${i ? 'opacity="0"' : ''}>` + caja(fx + fan - 52, ala - 15, 44, 28, 14, '#fff', 'stroke="#000" stroke-width="1.5"') +
      txt(fx + fan - 30, ala + 5, grados, { f: 'titulo', s: 16, c: '#000', a: 'middle' }) + '</g>';
  });
  dentro += `<g class="suelo">${suelo}</g>`;
  dentro += `<path d="M${fx} ${linea}H${fx + fan}" stroke="#000" stroke-width="2" stroke-dasharray="7 6" fill="none"/>` +
    `<g class="cuenta" opacity="0"><rect class="llena" x="${fx}" y="${linea - 4}" width="${fan}" height="8" fill="${A.ref}" stroke="#000"/></g>` +
    txt(fx + 14, linea - 10, t.limite, { f: 'fuerte', s: 13, c: '#000' });
  for (const g of [`M${cx - 40} ${ala}h20l12 12`, `M${cx + 40} ${ala}h-20l-12 12`]) dentro += trazo(g, '#000', 9) + trazo(g, A.ref, 5);
  dentro += circulo(cx, ala, 5, A.ref, 'stroke="#000" stroke-width="2"');

  let e = `<g clip-path="url(#visor)">${dentro}</g>` + caja(fx, fy, fan, fal, 30, 'none', `stroke="${C.linea}" stroke-width="3"`);
  const cabeza = caja(-18, -62, 36, 72, 16, '#e7eef5') + circulo(6, -98, 50, '#e7eef5') + '<path d="M52 -112q22 18 2 26z" fill="#e7eef5"/>' + circulo(32, -106, 4.5, '#123') +
    circulo(-6, -92, 12, '#fff', 'stroke="#9fb3c4" stroke-width="2"') + caja(-10, -86, 8, 32, 4, '#fff', 'stroke="#9fb3c4" stroke-width="2"');
  const cabx = m ? 298 : 320;
  e += `<path d="M${cabx - 66} 346c6-42 36-58 68-58s66 16 74 58z" fill="#23496b"/>` + mover(cabx, 290, `<g class="cabeza">${cabeza}</g>`);
  e += '<g class="f2" opacity="0">' + [0, 1].map((i) => trazo(`M${cabx - 36 - i * 10} ${186 - i * 6}q${-8 - i * 4} ${18 + i * 6} 0 ${36 + i * 12}`, '#ff7a45', 2.8)).join('') + '</g>';

  let s = luces(w, h) + mover(0, 0, e);
  const tx = m ? 16 : 446, tw = m ? 388 : 408, ty = m ? 368 : 36;
  t.estados.forEach(([titulo, texto], i) => {
    const y = ty + i * (m ? 101 : 104), alto = m ? 93 : 92;
    s += caja(tx, y, tw, alto, 18, C.ficha, `stroke="${C.linea}" stroke-width="1.5"`) +
      `<g class="f${i}" ${i ? 'opacity="0"' : ''}>${caja(tx, y, tw, alto, 18, 'none', `stroke="${colores[i]}" stroke-width="2.5"`)}</g>` +
      circulo(tx + 30, y + alto / 2, 9, colores[i]);
    s += txt(tx + 56, y + (m ? 36 : 40), titulo, { f: 'titulo', s: 20 }) + parrafo(tx + 56, y + (m ? 61 : 66), texto, tw - 70, { s: 14.5, c: C.gris }).svg;
  });
  return lienzo(w, h, s, {
    defs: defsLuces(A.ref, A.cielo) + `<clipPath id="visor"><rect x="${fx}" y="${fy}" width="${fan}" height="${fal}" rx="30"/></clipPath>`,
    css: '.cabeza{animation:cabeza 8s ease-in-out infinite}' + ciclo('cabeza', [['0%,22%', 'transform:rotate(0deg)'], ['36%,86%', 'transform:rotate(27deg)'], ['94%,100%', 'transform:rotate(0deg)']]) +
      '.suelo{animation:suelo 8s ease-in-out infinite}' + ciclo('suelo', [['0%,22%', 'transform:translateY(0)'], ['36%,86%', 'transform:translateY(-74px)'], ['94%,100%', 'transform:translateY(0)']]) +
      '.cuenta{animation:cuenta 8s infinite}' + ciclo('cuenta', [['0%,32%', 'opacity:0'], ['33%,86%', 'opacity:1'], ['90%,100%', 'opacity:0']]) +
      `.llena{transform-origin:${fx}px ${linea}px;animation:llena 8s linear infinite}` + ciclo('llena', [['0%,33%', 'transform:scaleX(0)'], ['54%,100%', 'transform:scaleX(1)']]) +
      '.f0{animation:f0 8s infinite}.f1{animation:f1 8s infinite}.f2{animation:f2 8s infinite}' +
      ciclo('f0', [['0%,28%', 'opacity:1'], ['32%,86%', 'opacity:0'], ['90%,100%', 'opacity:1']]) +
      ciclo('f1', [['0%,28%', 'opacity:0'], ['32%,50%', 'opacity:1'], ['54%,100%', 'opacity:0']]) +
      ciclo('f2', [['0%,50%', 'opacity:0'], ['54%,86%', 'opacity:1'], ['90%,100%', 'opacity:0']]),
    titulo: t.altEscena,
  });
}

// ---------- Imágenes ----------
const imagenes = hastaCompletar(() => {
  const lista = [];
  for (const [id, t] of Object.entries(TEXTOS)) {
    for (const m of [false, true]) {
      const n = (nombre) => `${id}/${nombre}${m ? '-m' : ''}.svg`;
      lista.push([n('portada'), portada({ nombre: 'AirAlign', lema: t.lema, bajada: t.bajada, fichas: t.fichas, pantallas: ['record', 'now', 'settings'].map((x) => pantalla(id, x)), razon: RAZON, tono: A.ref, otro: A.cielo, icono: marca }, m)]);
      lista.push([n('boton-how'), boton(t.botones[0][1], A.ref, ICONOS.lista, m, { tinta: '#14140a' })]);
      lista.push([n('boton-run'), boton(t.botones[1][1], '#1d3a57', ICONOS.codigo, m)]);
      lista.push([n('idea'), presentacion(t.presentacion, [A.ref, A.cielo], m)]);
      lista.push([n('escena'), escena(t, m)]);
      lista.push([n('pasos'), rejilla(t.pasos.map(([titulo, texto], i) => ({ titulo, texto, icono: ICONO[i], color: A.ref })), m)]);
      lista.push([n('tuyo'), rejilla(t.tuyo.map(([titulo, texto], i) => ({ titulo, texto, icono: ICONO[(i + 3) % 4], color: A.cielo })), m)]);
      lista.push([n('pantallas'), galeria(t.pantallas.map(([titulo, x, alt]) => ({ img: pantalla(id, x), titulo, alt })), m, { razon: RAZON, columnasMovil: 2 })]);
      lista.push([n('cierre'), cierre({ titulo: t.cierre[0], sub: t.cierre[1], accion: t.cierre[2], tono: A.ref, otro: A.cielo }, m)]);
    }
  }
  return lista;
});

for (const id of Object.keys(TEXTOS)) rmSync(join(RAIZ, 'docs/img', id), { recursive: true, force: true });
for (const [ruta, svg] of imagenes) {
  mkdirSync(dirname(join(RAIZ, 'docs/img', ruta)), { recursive: true });
  writeFileSync(join(RAIZ, 'docs/img', ruta), svg);
}

// ---------- README ----------
const esc = (s) => s.replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;');
const imagen = (id, nombre, alt, ancho = '100%') =>
  `<picture><source media="(max-width: 899px)" srcset="docs/img/${id}/${nombre}-m.svg"><img src="docs/img/${id}/${nombre}.svg" width="${ancho}" alt="${esc(alt)}"></picture>`;
const centro = (x) => `<p align="center">\n${x}\n</p>`;

for (const [id, t] of Object.entries(TEXTOS)) {
  const [cabecera, ...filas] = t.carpetas;
  writeFileSync(join(RAIZ, t.archivo), `<!-- Generado por docs/readme-kit/armar.mjs: los textos se editan ahí. -->
${centro(t.idioma)}

# AirAlign

${centro(imagen(id, 'portada', `AirAlign. ${t.lema.join(' ')} ${t.bajada}`))}

${centro(t.botones.map(([clave, texto, destino]) => `<a href="${destino}">${imagen(id, `boton-${clave}`, texto, '26%')}</a>`).join('\n'))}

${centro(imagen(id, 'idea', t.presentacion.replace(/[[\]]/g, '')))}

## ${t.como}

${centro(imagen(id, 'escena', t.altEscena))}

${centro(imagen(id, 'pasos', t.pasos.map(([a, b]) => `${a}. ${b}`).join(' ')))}

## ${t.pantallasTitulo}

${centro(imagen(id, 'pantallas', t.pantallas.map((p) => p[2]).join('. ')))}

${centro(`<i>${t.notaPantallas}</i>`)}

## ${t.tuyoTitulo}

${centro(imagen(id, 'tuyo', t.tuyo.map(([a, b]) => `${a}. ${b}`).join(' ')))}

> [!NOTE]
> ${t.privacidad} ${t.limites}

## ${t.correr}

${t.requisitos}

\`\`\`bash
git clone https://github.com/Uriel-Cast/AirAlign.git
open AirAlign/AirAlign.xcodeproj
\`\`\`

${t.despues}

<details>
<summary><b>${t.dev}</b></summary>

<br>

| ${cabecera[0]} | ${cabecera[1]} |
| --- | --- |
${filas.map(([a, b]) => `| ${a} | ${b} |`).join('\n')}

${t.pendiente}

${t.contribuir}

</details>

${t.licencia}

${centro(`<a href="${WEB}">${imagen(id, 'cierre', `${t.cierre[0]}. ${t.cierre[1]} ${t.cierre[2]}`)}</a>`)}
`);
}
console.log(`${imagenes.length} imágenes y 2 README listos.`);
