// Dibuja las imágenes y arma README.md y README.es.md.
// Uso (desde la raíz del repo, en macOS con Node 22): node docs/readme-kit/armar.mjs
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { C, caja, circulo, degradado, foto, hastaCompletar, lienzo, mover, parrafo, resplandor, trazo, txt } from './base.mjs';
import { boton, cierre, defsLuces, galeria, ICONOS, luces, portada, presentacion, rejilla } from './piezas.mjs';

const RAIZ = join(dirname(fileURLToPath(import.meta.url)), '../..');
// Colores de la app (AirAlign/DesignSystem2/DesignColor.swift).
const A = { gota: '#2ADBC4', honda: '#00A08E', agua: '#BDEDE5', alerta: '#B4371F', coral: '#FF8A70', charco: '#FFB4A3', tinta: '#0C2F36', fondo: '#E9F6F3' };
Object.assign(C, { fondo: '#07191d', panel: '#0c2429', ficha: '#112f35', linea: '#23505a', tinta: '#eef9f7', gris: '#a6c7c6' });
const pantalla = (id, n) => `pantallas/${id}/${n}.jpg`;
const RAZON = 912 / 420;
const WEB = 'https://uriel-cast.github.io/Uriel-Cast/';

const TEXTOS = {
  en: {
    archivo: 'README.md',
    idioma: '<b>English</b> · <a href="README.es.md">Español</a>',
    lema: ['You can\'t see your', 'own posture.'],
    bajada: 'Your AirPods can. An iPhone app where a drop of water follows your head and speaks up when it stays down.',
    fichas: ['SwiftUI', 'CoreMotion', 'SwiftData', 'iPhone Duo', 'MIT license'],
    botones: [['how', 'How it works', '#how-it-works'], ['run', 'Run it', '#run-it-yourself']],
    presentacion: 'AirAlign reads [how your head tilts] from the motion sensors in your AirPods and turns it into [a living drop of water]. Sit well and it floats, happy. Look down past [your own limit] and it sinks. Stay there and it spills, and you [hear it in your ears].',
    como: 'How it works',
    altEscena: 'A head leans forward, the drop sinks to the limit, turns into a puddle on a red screen and the alert sounds',
    limite: 'your limit',
    estados: [['In your range', 'Nothing to do.', '3°'], ['Looking down', 'The drop sinks while your limit fills.', '14°'], ['Lift your gaze', 'It spills and sounds in your AirPods.', '19°']],
    pasos: [
      ['1. Put on your AirPods', 'Allow motion access. Without AirPods you can try the demo.'],
      ['2. Show your two postures', 'The way you want to sit, then the way you slump. A water bar counts the seconds.'],
      ['3. Set your limit', 'Drag it on the screen. Each degree clicks under your finger.'],
      ['4. Leave it on screen', 'It waits before alerting, and the drop recovers once you correct.'],
    ],
    tuyoTitulo: 'Make it yours',
    tuyo: [
      ['Your alert rhythm', 'Tap the rhythm you want to be alerted with.'],
      ['Switches that act it out', 'The speaker sends waves, the phone shakes and the bell rings.'],
      ['A record of the week', 'Each hour is a mark: the flatter and warmer it is, the more you slumped.'],
      ['English and Spanish', 'Switch inside the app, without changing your iPhone.'],
    ],
    pantallasTitulo: 'The app',
    pantallas: [['In your range', 'now', 'Home screen: a smiling drop above the limit line'], ['Alert', 'alerted', 'Alert: the drop is a puddle on a red screen'], ['Calibration', 'calibrate', 'Calibration: a ring and a water bar count the seconds'], ['Record', 'record', 'Record: the hours of the week when you drop the most']],
    notaPantallas: 'Screens from the app running with sample data.',
    audifonos: {
      titulo: 'Which AirPods work',
      texto: 'The app needs headphones that sense how your head moves.',
      si: ['Work', ['AirPods Pro', 'AirPods 3, 4 and 5', 'AirPods Max', 'Beats Fit Pro and other Beats with head tracking']],
      no: ['Do not work', ['AirPods 1st and 2nd generation', 'Headphones without motion sensors']],
      fuente: 'AirPods list from [Apple\'s user guide](https://support.apple.com/guide/airpods/control-spatial-audio-and-head-tracking-dev00eb7e0a3/web). The app has not been tried with every model.',
    },
    privacidad: 'Your sessions stay on your iPhone. The app has no network code; you can export or delete your data at any time.',
    limites: 'AirAlign only measures the angle of your head. It is not a medical device.',
    correr: 'Run it yourself',
    requisitos: 'You need a Mac with Xcode 27.1 or later, an iPhone with iOS 26.2 or later and [compatible AirPods](#which-airpods-work).',
    despues: 'Pick your iPhone, choose your own signing team (and a bundle identifier of your own) and run. The simulator has no AirPods: use “Try without AirPods” there.',
    abierto: {
      titulo: 'Open source',
      texto: 'AirAlign is free software under the MIT license: use it, change it and share it. Issues and pull requests are welcome. Before contributing, read [CONTRIBUTING.md](CONTRIBUTING.md) and the [commit convention](COMMIT_CONVENTION.md). Run the tests with:',
    },
    dev: 'Inside the project',
    carpetas: [['Folder', 'What is inside'], ['`Contracts`', 'Shared types, protocols and in-app language'], ['`Engine`', 'Calibration and the posture state machine, with no clocks or UI'], ['`Device`', 'Headphone motion, tones, haptics and notifications'], ['`Data`', 'SwiftData store, metrics and export'], ['`DesignSystem2`', 'The living drop (soft body, face, water), colors and type'], ['`Screens`', 'Onboarding, home, summary, record, settings and iPhone Duo'], ['`App`', 'Session controller and live wiring']],
    pendiente: 'Design notes are in [docs/DESIGN.md](docs/DESIGN.md) (in Spanish). Checked in the simulator and on one iPhone with AirPods. Battery use, background behavior and the other headphone models have not been checked. Deleting your data does not remove the history file left by version 1.0. There is no Live Activity yet.',
    marcas: 'AirPods, Beats and iPhone are trademarks of Apple Inc. This project is not affiliated with Apple.',
    licencia: 'MIT license © 2026 Uriel Castillo. See [LICENSE](LICENSE).',
    cierre: ['Made by Uriel Castillo', 'More apps and how I build them.', 'See my work'],
  },
  es: {
    archivo: 'README.es.md',
    idioma: '<a href="README.md">English</a> · <b>Español</b>',
    lema: ['No puedes verte', 'la postura.'],
    bajada: 'Tus AirPods sí. Una app de iPhone donde una gota de agua sigue tu cabeza y te avisa cuando se queda abajo.',
    fichas: ['SwiftUI', 'CoreMotion', 'SwiftData', 'iPhone Duo', 'Licencia MIT'],
    botones: [['how', 'Cómo funciona', '#cómo-funciona'], ['run', 'Pruébala', '#pruébala']],
    presentacion: 'AirAlign lee [cómo se inclina tu cabeza] con los sensores de movimiento de tus AirPods y lo convierte en [una gota de agua viva]. Si te sientas bien, flota contenta. Si bajas la cabeza más allá de [tu límite], se hunde. Si no la levantas, se derrama y [lo escuchas en tus oídos].',
    como: 'Cómo funciona',
    altEscena: 'Una cabeza se inclina, la gota se hunde hasta el límite, se vuelve un charco en una pantalla roja y suena el aviso',
    limite: 'tu límite',
    estados: [['En tu zona', 'No tienes que hacer nada.', '3°'], ['Mirando abajo', 'La gota se hunde y tu límite se llena.', '14°'], ['Levanta la vista', 'Se derrama y suena en tus AirPods.', '19°']],
    pasos: [
      ['1. Ponte tus AirPods', 'Permite el movimiento. Sin AirPods puedes probar la demo.'],
      ['2. Muestra tus dos posturas', 'Como quieres sentarte y después como te encorvas. Una barra de agua cuenta los segundos.'],
      ['3. Pon tu límite', 'Arrástralo en la pantalla. Cada grado se siente bajo el dedo.'],
      ['4. Déjala a la vista', 'Espera antes de avisar y la gota se recupera en cuanto corriges.'],
    ],
    tuyoTitulo: 'Hazla tuya',
    tuyo: [
      ['Ritmo del aviso', 'Marca el ritmo con el que quieres que te avise.'],
      ['Interruptores que lo actúan', 'La bocina lanza ondas, el teléfono se sacude y la campana suena.'],
      ['El registro de la semana', 'Cada hora es una marca: entre más acostada y cálida, más te encorvaste.'],
      ['Español e inglés', 'Se cambia dentro de la app, sin tocar el idioma del iPhone.'],
    ],
    pantallasTitulo: 'La app',
    pantallas: [['En tu zona', 'now', 'Pantalla principal: una gota sonriente arriba de la línea de límite'], ['Aviso', 'alerted', 'Aviso: la gota es un charco en una pantalla roja'], ['Calibración', 'calibrate', 'Calibración: un anillo y una barra de agua cuentan los segundos'], ['Registro', 'record', 'Registro: las horas de la semana en que más te encorvas']],
    notaPantallas: 'Pantallas de la app con datos de ejemplo.',
    audifonos: {
      titulo: 'Qué AirPods sirven',
      texto: 'La app necesita audífonos que sientan cómo se mueve tu cabeza.',
      si: ['Sí sirven', ['AirPods Pro', 'AirPods 3, 4 y 5', 'AirPods Max', 'Beats Fit Pro y otros Beats con seguimiento de cabeza']],
      no: ['No sirven', ['AirPods de 1.ª y 2.ª generación', 'Audífonos sin sensores de movimiento']],
      fuente: 'La lista de AirPods sale de la [guía de Apple](https://support.apple.com/guide/airpods/control-spatial-audio-and-head-tracking-dev00eb7e0a3/web). La app no se ha probado con todos los modelos.',
    },
    privacidad: 'Tus sesiones se quedan en tu iPhone. La app no tiene código de red; puedes exportar o borrar tus datos cuando quieras.',
    limites: 'AirAlign solo mide el ángulo de tu cabeza. No es un producto médico.',
    correr: 'Pruébala',
    requisitos: 'Necesitas una Mac con Xcode 27.1 o posterior, un iPhone con iOS 26.2 o posterior y [AirPods compatibles](#qué-airpods-sirven).',
    despues: 'Elige tu iPhone, selecciona tu propio equipo de firma (y un bundle identifier tuyo) y ejecuta. El simulador no tiene AirPods: usa ahí «Probar sin AirPods».',
    abierto: {
      titulo: 'Código abierto',
      texto: 'AirAlign es software libre con licencia MIT: úsala, cámbiala y compártela. Los issues y pull requests son bienvenidos. Antes de contribuir, lee [CONTRIBUTING.md](CONTRIBUTING.md) y la [convención de commits](COMMIT_CONVENTION.md) (en inglés). Corre las pruebas con:',
    },
    dev: 'Qué hay en el proyecto',
    carpetas: [['Carpeta', 'Qué hay dentro'], ['`Contracts`', 'Tipos compartidos, protocolos e idioma dentro de la app'], ['`Engine`', 'Calibración y máquina de estados de la postura, sin relojes ni interfaz'], ['`Device`', 'Movimiento de los audífonos, tonos, hápticos y notificaciones'], ['`Data`', 'Almacén SwiftData, métricas y exportación'], ['`DesignSystem2`', 'La gota viva (cuerpo blando, cara, agua), colores y tipografía'], ['`Screens`', 'Primer uso, principal, resumen, registro, ajustes y iPhone Duo'], ['`App`', 'Controlador de sesión y servicios reales']],
    pendiente: 'Las notas de diseño están en [docs/DESIGN.md](docs/DESIGN.md). Probada en el simulador y en un iPhone con AirPods. Faltan por comprobar la batería, el funcionamiento en segundo plano y los demás modelos de audífonos. Borrar tus datos no elimina el archivo de historial que dejó la versión 1.0. Aún no hay Live Activity.',
    marcas: 'AirPods, Beats y iPhone son marcas de Apple Inc. Este proyecto no está afiliado a Apple.',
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

/** La gota de la app: punta suave, panza redonda, brillo y cara. */
function gota(x, y, r, color, { cara = 'feliz' } = {}) {
  const forma = `M${-0.16 * r} ${-1.17 * r}Q0 ${-1.36 * r} ${0.16 * r} ${-1.17 * r}C${0.5 * r} ${-0.9 * r} ${r} ${-0.45 * r} ${r} ${0.12 * r}` +
    `C${r} ${0.7 * r} ${0.6 * r} ${r} 0 ${r}C${-0.6 * r} ${r} ${-r} ${0.7 * r} ${-r} ${0.12 * r}C${-r} ${-0.45 * r} ${-0.5 * r} ${-0.9 * r} ${-0.16 * r} ${-1.17 * r}Z`;
  const ojo = (dx) => circulo(dx, -0.02 * r, r * 0.17, '#fff') + circulo(dx, 0, r * 0.11, A.tinta) + circulo(dx - r * 0.04, -0.05 * r, r * 0.04, '#fff');
  const boca = cara === 'feliz'
    ? `M${-0.2 * r} ${0.3 * r}q${0.2 * r} ${0.22 * r} ${0.4 * r} 0`
    : `M${-0.18 * r} ${0.42 * r}q${0.18 * r} ${-0.18 * r} ${0.36 * r} 0`;
  return mover(x, y, `<path d="${forma}" fill="${color}"/>` +
    `<ellipse cx="${-0.45 * r}" cy="${-0.42 * r}" rx="${0.24 * r}" ry="${0.11 * r}" fill="#fff" opacity=".85" transform="rotate(-38 ${-0.45 * r} ${-0.42 * r})"/>` +
    ojo(-0.3 * r) + ojo(0.3 * r) + trazo(boca, A.tinta, r * 0.08));
}

/** La escena: la cabeza se inclina, la gota se hunde, llega al límite, se derrama y suena. */
function escena(t, m) {
  const w = m ? 420 : 880, h = m ? 672 : 372;
  const colores = [C.tinta, A.gota, A.coral];
  const fx = m ? 22 : 36, fy = 26, fan = m ? 184 : 196, fal = 320;
  const cx = fx + fan / 2, linea = fy + 222, r = 50;

  // La pantalla de la app: se vuelve roja cuando avisa.
  let dentro = caja(fx, fy, fan, fal, 0, A.fondo) + `<g class="f2" opacity="0">${caja(fx, fy, fan, fal, 0, A.alerta)}</g>`;
  dentro += `<path d="M${fx} ${linea}H${fx + fan}" stroke="${A.tinta}" stroke-opacity=".55" stroke-width="2.5" stroke-dasharray="2 8" stroke-linecap="round" fill="none"/>`;
  dentro += `<g class="cuenta" opacity="0"><rect class="llena" x="${fx}" y="${linea - 3}" width="${fan}" height="6" rx="3" fill="${A.honda}"/></g>`;
  dentro += `<g class="entera"><g class="hunde">${gota(cx, fy + 108, r, A.gota)}</g></g>`;
  dentro += `<g class="f2" opacity="0"><ellipse cx="${cx}" cy="${linea - 14}" rx="${fan * 0.42}" ry="19" fill="${A.charco}"/>` +
    circulo(cx - 24, linea - 19, 6, '#fff') + circulo(cx - 23, linea - 18, 4, A.tinta) + circulo(cx + 24, linea - 19, 6, '#fff') + circulo(cx + 25, linea - 18, 4, A.tinta) +
    trazo(`M${cx - 10} ${linea - 4}q10 -10 20 0`, A.tinta, 3.5) + '</g>';
  t.estados.forEach(([titulo, , grados], i) => {
    dentro += `<g class="f${i}" ${i ? 'opacity="0"' : ''}>` +
      txt(fx + fan - 16, fy + 36, grados, { f: 'titulo', s: 20, c: i === 2 ? '#fff' : A.tinta, a: 'end' }) +
      txt(cx, fy + fal - 36, titulo, { f: 'titulo', s: 21, c: i === 2 ? '#fff' : A.tinta, a: 'middle' }) +
      txt(fx + 14, linea + 22, t.limite, { f: 'fuerte', s: 13, c: i === 2 ? '#fff' : A.tinta }) + '</g>';
  });

  let e = `<g clip-path="url(#visor)">${dentro}</g>` + caja(fx, fy, fan, fal, 30, 'none', `stroke="${C.linea}" stroke-width="3"`);
  const cabeza = caja(-18, -62, 36, 72, 16, '#e7f5f2') + circulo(6, -98, 50, '#e7f5f2') + '<path d="M52 -112q22 18 2 26z" fill="#e7f5f2"/>' + circulo(32, -106, 4.5, A.tinta) +
    circulo(-6, -92, 12, '#fff', 'stroke="#9fc0bc" stroke-width="2"') + caja(-10, -86, 8, 32, 4, '#fff', 'stroke="#9fc0bc" stroke-width="2"');
  const cabx = m ? 298 : 320;
  e += `<path d="M${cabx - 66} 346c6-42 36-58 68-58s66 16 74 58z" fill="#1d5660"/>` + mover(cabx, 290, `<g class="cabeza">${cabeza}</g>`);
  e += '<g class="f2" opacity="0">' + [0, 1].map((i) => trazo(`M${cabx - 36 - i * 10} ${186 - i * 6}q${-8 - i * 4} ${18 + i * 6} 0 ${36 + i * 12}`, A.coral, 2.8)).join('') + '</g>';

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
    defs: defsLuces(A.gota, A.agua) + `<clipPath id="visor"><rect x="${fx}" y="${fy}" width="${fan}" height="${fal}" rx="30"/></clipPath>`,
    css: '.cabeza{animation:cabeza 8s ease-in-out infinite}' + ciclo('cabeza', [['0%,22%', 'transform:rotate(0deg)'], ['36%,86%', 'transform:rotate(27deg)'], ['94%,100%', 'transform:rotate(0deg)']]) +
      '.hunde{animation:hunde 8s ease-in-out infinite}' + ciclo('hunde', [['0%,22%', 'transform:translateY(0)'], ['36%,86%', 'transform:translateY(62px)'], ['94%,100%', 'transform:translateY(0)']]) +
      '.entera{animation:entera 8s infinite}' + ciclo('entera', [['0%,50%', 'opacity:1'], ['54%,86%', 'opacity:0'], ['90%,100%', 'opacity:1']]) +
      '.cuenta{animation:cuenta 8s infinite}' + ciclo('cuenta', [['0%,32%', 'opacity:0'], ['33%,52%', 'opacity:1'], ['56%,100%', 'opacity:0']]) +
      `.llena{transform-origin:${fx}px ${linea}px;animation:llena 8s linear infinite}` + ciclo('llena', [['0%,33%', 'transform:scaleX(0)'], ['52%,100%', 'transform:scaleX(1)']]) +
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
      lista.push([n('portada'), portada({ nombre: 'AirAlign', lema: t.lema, bajada: t.bajada, fichas: t.fichas, pantallas: ['alerted', 'now', 'settings'].map((x) => pantalla(id, x)), razon: RAZON, tono: A.gota, otro: A.agua, icono: marca }, m)]);
      lista.push([n('boton-how'), boton(t.botones[0][1], A.gota, ICONOS.lista, m, { tinta: '#052024' })]);
      lista.push([n('boton-run'), boton(t.botones[1][1], '#1d4f59', ICONOS.codigo, m)]);
      lista.push([n('idea'), presentacion(t.presentacion, [A.gota, A.agua], m)]);
      lista.push([n('escena'), escena(t, m)]);
      lista.push([n('pasos'), rejilla(t.pasos.map(([titulo, texto], i) => ({ titulo, texto, icono: ICONO[i], color: A.gota })), m)]);
      lista.push([n('tuyo'), rejilla(t.tuyo.map(([titulo, texto], i) => ({ titulo, texto, icono: ICONO[(i + 3) % 4], color: A.agua })), m)]);
      lista.push([n('pantallas'), galeria(t.pantallas.map(([titulo, x, alt]) => ({ img: pantalla(id, x), titulo, alt })), m, { razon: RAZON, columnasMovil: 2 })]);
      lista.push([n('cierre'), cierre({ titulo: t.cierre[0], sub: t.cierre[1], accion: t.cierre[2], tono: A.gota, otro: A.agua }, m)]);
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

## ${t.audifonos.titulo}

${t.audifonos.texto}

| ✅ ${t.audifonos.si[0]} | ❌ ${t.audifonos.no[0]} |
| --- | --- |
${t.audifonos.si[1].map((a, i) => `| ${a} | ${t.audifonos.no[1][i] ?? ''} |`).join('\n')}

${t.audifonos.fuente}

## ${t.correr}

${t.requisitos}

\`\`\`bash
git clone https://github.com/Uriel-Cast/AirAlign.git
open AirAlign/AirAlign.xcodeproj
\`\`\`

${t.despues}

## ${t.abierto.titulo}

${t.abierto.texto}

\`\`\`bash
xcodebuild test -project AirAlign.xcodeproj -scheme AirAlign -destination 'platform=iOS Simulator,name=iPhone 17'
\`\`\`

<details>
<summary><b>${t.dev}</b></summary>

<br>

| ${cabecera[0]} | ${cabecera[1]} |
| --- | --- |
${filas.map(([a, b]) => `| ${a} | ${b} |`).join('\n')}

${t.pendiente}

</details>

${t.licencia} ${t.marcas}

${centro(`<a href="${WEB}">${imagen(id, 'cierre', `${t.cierre[0]}. ${t.cierre[1]} ${t.cierre[2]}`)}</a>`)}
`);
}
console.log(`${imagenes.length} imágenes y 2 README listos.`);
