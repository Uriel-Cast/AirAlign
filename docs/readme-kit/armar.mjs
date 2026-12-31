// Dibuja las imágenes y arma README.md y README.es.md.
// Uso (desde la raíz del repo, en macOS con Node 22): node docs/readme-kit/armar.mjs
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { C, caja, circulo, degradado, foto, hastaCompletar, lienzo, mover, parrafo, resplandor, trazo, txt } from './base.mjs';
import { boton, cierre, defsLuces, galeria, ICONOS, luces, portada, presentacion, rejilla } from './piezas.mjs';

const RAIZ = join(dirname(fileURLToPath(import.meta.url)), '../..');
// Colores de la app (AirAlign/DesignSystem/Colors.swift, modo oscuro).
Object.assign(C, { fondo: '#0b120e', panel: '#101b15', ficha: '#17251d', linea: '#2b4035', tinta: '#e2f2e9', gris: '#93b5a2', menta: '#35c587', ambar: '#ffbf33', rojo: '#ff6666' });
const PANTALLAS = ['live', 'stats', 'log', 'setup'].map((n) => `pantallas/${n}.jpg`);
const RAZON = 912 / 420;
const WEB = 'https://uriel-cast.github.io/Uriel-Cast/';

const TEXTOS = {
  en: {
    archivo: 'README.md',
    idioma: '<b>English</b> · <a href="README.es.md">Español</a>',
    lema: ['Your AirPods notice', 'when you slouch.'],
    bajada: 'A posture awareness app for iPhone that uses the motion sensors in your AirPods.',
    fichas: ['Swift', 'SwiftUI', 'CoreMotion', 'SwiftData', 'MIT license'],
    botones: [['how', 'How it works', '#how-it-works'], ['run', 'Run it', '#run-it-yourself']],
    presentacion: 'AirAlign is a posture awareness app that [turns AirPods] into a real-time [head alignment sensor]. Using motion data from supported AirPods, it detects when your head [tilts forward] and gives [a subtle tap] when the angle persists.',
    como: 'How it works',
    altEscena: 'A head leans forward while the gauge goes from green to amber to red and the iPhone vibrates',
    estados: [['Aligned', 'You are within your limit.', '0°'], ['Slouching', 'Your head goes forward and a countdown starts.', '-18°'], ['A tap', 'If it lasts, your iPhone vibrates.', '-30°']],
    pasos: [
      ['1. Put on your AirPods', 'Use AirPods with motion sensors, such as AirPods Pro.'],
      ['2. Start a session', 'Tap “Start Session” on the Live screen and keep the app open.'],
      ['3. Set your neutral posture', 'In SetUp, sit upright, look forward and run the 8-second calibration.'],
      ['4. Feel the reminder', 'If your head stays forward past your limit, the iPhone vibrates.'],
    ],
    pantallasTitulo: 'The app',
    pantallas: [['Live', 'Live screen: 87% good posture today, current angle, time upright and state'], ['Stats', 'Stats screen: weekly score, reminders and a day-by-day breakdown'], ['Log', 'Log screen: the events of a session'], ['SetUp', 'SetUp screen: calibration, sensitivity, haptics and Live Activity']],
    notaPantallas: 'Screens from the app running with sample data.',
    sensibilidad: 'Choose how strict it is',
    niveles: [['Low', 20, 'for 20 seconds'], ['Medium', 12, 'for 14 seconds'], ['High', 6, 'for 8 seconds']],
    porDefecto: 'default',
    masDe: 'more than',
    privacidad: 'Your sessions are saved on your iPhone with SwiftData. The app has no network code.',
    correr: 'Run it yourself',
    requisitos: 'You need a Mac with Xcode, an iPhone with iOS 26.2 or later and AirPods with motion sensors.',
    despues: 'Pick your iPhone, choose your signing team and run. The simulator has no AirPods, so it shows no readings.',
    dev: 'For developers',
    carpetas: [['Folder', 'What is inside'], ['`Core/Navigation`', 'The four tabs'], ['`Features`', 'Live, Stats, Log and SetUp screens'], ['`Services`', 'Motion, calibration, evaluation, sessions and haptics'], ['`Domain/Models`', 'Sessions, events, daily summaries and settings'], ['`Data/Persistence`', 'SwiftData container'], ['`DesignSystem`', 'Colors, typography, spacing and components'], ['`Preview`', 'Sample data for SwiftUI previews']],
    pendiente: 'The Live Activity switch is in SetUp, but the ActivityKit integration is still pending.',
    contribuir: 'Before contributing, read [CONTRIBUTING.md](CONTRIBUTING.md) and the [commit convention](COMMIT_CONVENTION.md).',
    licencia: 'MIT license © 2026 Uriel Castillo. See [LICENSE](LICENSE).',
    cierre: ['Made by Uriel Castillo', 'More apps and how I build them.', 'See my work'],
  },
  es: {
    archivo: 'README.es.md',
    idioma: '<a href="README.md">English</a> · <b>Español</b>',
    lema: ['Tus AirPods notan', 'cuando te encorvas.'],
    bajada: 'Una app de iPhone para cuidar tu postura con los sensores de movimiento de tus AirPods.',
    fichas: ['Swift', 'SwiftUI', 'CoreMotion', 'SwiftData', 'Licencia MIT'],
    botones: [['how', 'Cómo funciona', '#cómo-funciona'], ['run', 'Pruébala', '#pruébala']],
    presentacion: 'AirAlign es una app de postura que [convierte tus AirPods] en un [sensor de alineación] de la cabeza en tiempo real. Con los datos de movimiento de AirPods compatibles, detecta cuando tu cabeza [se va hacia adelante] y te da [un toque suave] si el ángulo se mantiene.',
    como: 'Cómo funciona',
    altEscena: 'Una cabeza se inclina mientras el medidor pasa de verde a ámbar y a rojo y el iPhone vibra',
    estados: [['Alineado', 'Estás dentro de tu límite.', '0°'], ['Encorvado', 'La cabeza se va al frente y empieza una cuenta.', '-18°'], ['Un toque', 'Si se mantiene, tu iPhone vibra.', '-30°']],
    pasos: [
      ['1. Ponte tus AirPods', 'Usa AirPods con sensores de movimiento, como los AirPods Pro.'],
      ['2. Inicia una sesión', 'Toca «Start Session» en la pantalla Live y deja la app abierta.'],
      ['3. Marca tu postura neutra', 'En SetUp, siéntate derecho, mira al frente y calibra durante 8 segundos.'],
      ['4. Siente el aviso', 'Si tu cabeza se queda al frente más allá del límite, el iPhone vibra.'],
    ],
    pantallasTitulo: 'La app',
    pantallas: [['Live', 'Pantalla Live: 87 % de buena postura hoy, ángulo actual, tiempo derecho y estado'], ['Stats', 'Pantalla Stats: calificación semanal, avisos y detalle por día'], ['Log', 'Pantalla Log: los eventos de una sesión'], ['SetUp', 'Pantalla SetUp: calibración, sensibilidad, vibración y Live Activity']],
    notaPantallas: 'Pantallas de la app con datos de ejemplo. La app está en inglés.',
    sensibilidad: 'Elige qué tan estricta es',
    niveles: [['Low', 20, 'durante 20 segundos'], ['Medium', 12, 'durante 14 segundos'], ['High', 6, 'durante 8 segundos']],
    porDefecto: 'de inicio',
    masDe: 'más de',
    privacidad: 'Tus sesiones se guardan en tu iPhone con SwiftData. La app no tiene código de red.',
    correr: 'Pruébala',
    requisitos: 'Necesitas una Mac con Xcode, un iPhone con iOS 26.2 o posterior y AirPods con sensores de movimiento.',
    despues: 'Elige tu iPhone, selecciona tu equipo de firma y ejecuta. El simulador no tiene AirPods, así que no muestra lecturas.',
    dev: 'Para quienes programan',
    carpetas: [['Carpeta', 'Qué hay dentro'], ['`Core/Navigation`', 'Las cuatro pestañas'], ['`Features`', 'Pantallas Live, Stats, Log y SetUp'], ['`Services`', 'Movimiento, calibración, evaluación, sesiones y vibración'], ['`Domain/Models`', 'Sesiones, eventos, resúmenes diarios y ajustes'], ['`Data/Persistence`', 'Contenedor de SwiftData'], ['`DesignSystem`', 'Colores, tipografía, espacios y componentes'], ['`Preview`', 'Datos de ejemplo para las vistas previas']],
    pendiente: 'El interruptor de Live Activity está en SetUp, pero la integración con ActivityKit sigue pendiente.',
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

/** La escena: la cabeza se inclina, el medidor cambia y el iPhone vibra; el estado actual se resalta. */
function escena(t, m) {
  const w = m ? 420 : 880, h = m ? 672 : 372;
  const colores = [C.menta, C.ambar, C.rojo];
  const arco = 'M58 214A132 132 0 1 1 302 214';
  let e = circulo(180, 160, 170, 'url(#aura)') + trazo(arco, C.linea, 12);
  e += colores.map((c, i) => trazo(arco, c, 12, `class="f${i}" ${i ? 'opacity="0"' : ''}`)).join('');
  e += '<path d="M108 292c6-42 36-58 70-58s66 16 74 58z" fill="#20352c"/>';
  const cabeza = caja(-18, -62, 36, 72, 16, '#e7f5ee') + circulo(6, -98, 50, '#e7f5ee') + '<path d="M52 -112q22 18 2 26z" fill="#e7f5ee"/>' + circulo(32, -106, 4.5, '#123') +
    circulo(-6, -92, 12, '#fff', 'stroke="#9fb8ad" stroke-width="2"') + caja(-10, -86, 8, 32, 4, '#fff', 'stroke="#9fb8ad" stroke-width="2"');
  e += mover(172, 236, `<g class="cabeza">${cabeza}</g>`);
  t.estados.forEach(([, , grados], i) => { e += `<g class="f${i}" ${i ? 'opacity="0"' : ''}>${txt(8, 294, grados, { f: 'titulo', s: 40, c: colores[i] })}</g>`; });
  e += '<g class="zumbido">' + mover(304, 250, caja(-20, -38, 40, 76, 10, C.ficha, `stroke="${C.tinta}" stroke-width="2.5"`) + caja(-7, -33, 14, 4, 2, C.tinta)) +
    '<g class="f2" opacity="0">' + [0, 1].map((i) => trazo(`M${274 - i * 10} ${232 - i * 6}q${-8 - i * 4} ${18 + i * 6} 0 ${36 + i * 12}M${334 + i * 10} ${232 - i * 6}q${8 + i * 4} ${18 + i * 6} 0 ${36 + i * 12}`, C.rojo, 2.6)).join('') + '</g></g>';

  let s = luces(w, h) + mover(m ? 30 : 36, m ? 14 : 28, e);
  const fx = m ? 16 : 446, fw = m ? 388 : 408, fy = m ? 348 : 36;
  t.estados.forEach(([titulo, texto], i) => {
    const y = fy + i * 104, alto = m ? 96 : 92;
    s += caja(fx, y, fw, alto, 18, C.ficha, `stroke="${C.linea}" stroke-width="1.5"`) +
      `<g class="f${i}" ${i ? 'opacity="0"' : ''}>${caja(fx, y, fw, alto, 18, 'none', `stroke="${colores[i]}" stroke-width="2.5"`)}</g>` +
      circulo(fx + 30, y + alto / 2, 9, colores[i]);
    s += txt(fx + 56, y + (m ? 36 : 40), titulo, { f: 'titulo', s: 20 }) + parrafo(fx + 56, y + (m ? 61 : 66), texto, fw - 70, { s: 14.5, c: C.gris }).svg;
  });
  return lienzo(w, h, s, {
    defs: defsLuces(C.menta, C.menta) + resplandor('aura', C.menta, 0.2),
    css: '.cabeza{animation:cabeza 8s ease-in-out infinite}' + ciclo('cabeza', [['0%,22%', 'transform:rotate(0deg)'], ['36%,46%', 'transform:rotate(12deg)'], ['58%,80%', 'transform:rotate(30deg)'], ['94%,100%', 'transform:rotate(0deg)']]) +
      '.f0{animation:f0 8s infinite}.f1{animation:f1 8s infinite}.f2{animation:f2 8s infinite}' +
      ciclo('f0', [['0%,28%', 'opacity:1'], ['32%,86%', 'opacity:0'], ['90%,100%', 'opacity:1']]) +
      ciclo('f1', [['0%,28%', 'opacity:0'], ['32%,50%', 'opacity:1'], ['54%,100%', 'opacity:0']]) +
      ciclo('f2', [['0%,50%', 'opacity:0'], ['54%,86%', 'opacity:1'], ['90%,100%', 'opacity:0']]) +
      '.zumbido{animation:zumbido 8s linear infinite}' + ciclo('zumbido', [['0%,54%', 'transform:translate(0,0)'], ['56%', 'transform:translate(-4px,0)'], ['58%', 'transform:translate(4px,0)'], ['60%', 'transform:translate(-4px,0)'], ['62%', 'transform:translate(4px,0)'], ['64%', 'transform:translate(-3px,0)'], ['66%,100%', 'transform:translate(0,0)']]),
    titulo: t.altEscena,
  });
}

/** Los tres niveles de sensibilidad, quietos: ángulo y tiempo antes del aviso. */
function niveles(t, m) {
  const w = m ? 420 : 880, gap = 12;
  const cw = m ? w : (w - gap * 2) / 3, ch = m ? 128 : 236;
  const colores = [C.menta, C.ambar, C.rojo];
  let s = '';
  t.niveles.forEach(([nombre, grados, tiempo], i) => {
    const x = m ? 0 : i * (cw + gap), y = m ? i * (ch + gap) : 0;
    s += caja(x + 0.75, y + 0.75, cw - 1.5, ch - 1.5, 20, C.panel, `stroke="${i === 1 ? colores[i] : C.linea}" stroke-width="1.5"`);
    // Un abanico que abre tanto como el ángulo permitido.
    const cx = m ? x + 52 : x + cw / 2, cy = m ? y + 104 : y + 112, r = 78;
    const a = (grados * 2 * Math.PI) / 180;
    s += trazo(`M${cx} ${cy}V${cy - r}`, C.linea, 3) + `<path d="M${cx} ${cy}L${cx} ${cy - r}A${r} ${r} 0 0 1 ${(cx + r * Math.sin(a)).toFixed(1)} ${(cy - r * Math.cos(a)).toFixed(1)}Z" fill="${colores[i]}" opacity=".3"/>` +
      trazo(`M${cx} ${cy}L${(cx + r * Math.sin(a)).toFixed(1)} ${(cy - r * Math.cos(a)).toFixed(1)}`, colores[i], 3.5) + circulo(cx, cy, 6, colores[i]);
    const tx = m ? x + 160 : x + cw / 2, ancla = m ? 'start' : 'middle', ty = m ? y + 46 : y + 154;
    s += txt(tx, ty, nombre + (i === 1 ? ` · ${t.porDefecto}` : ''), { f: 'titulo', s: 22, c: colores[i], a: ancla }) +
      txt(tx, ty + 32, `${t.masDe} ${grados}°`, { f: 'fuerte', s: 18, a: ancla }) + txt(tx, ty + 58, tiempo, { s: 15, c: C.gris, a: ancla });
  });
  return lienzo(w, m ? ch * 3 + gap * 2 : ch, s, { fondo: 'none', r: 0, titulo: t.niveles.map(([n, g, s2]) => `${n}: ${t.masDe} ${g}° ${s2}`).join('. ') });
}

// ---------- Imágenes ----------
const imagenes = hastaCompletar(() => {
  const lista = [];
  for (const [id, t] of Object.entries(TEXTOS)) {
    for (const m of [false, true]) {
      const n = (nombre) => `${id}/${nombre}${m ? '-m' : ''}.svg`;
      lista.push([n('portada'), portada({ nombre: 'AirAlign', lema: t.lema, bajada: t.bajada, fichas: t.fichas, pantallas: [PANTALLAS[1], PANTALLAS[0], PANTALLAS[3]], razon: RAZON, tono: C.menta, otro: '#7fe3c4', icono: marca }, m)]);
      lista.push([n('boton-how'), boton(t.botones[0][1], '#2aa774', ICONOS.lista, m, { tinta: '#06130d' })]);
      lista.push([n('boton-run'), boton(t.botones[1][1], '#1f2d26', ICONOS.codigo, m)]);
      lista.push([n('idea'), presentacion(t.presentacion, [C.menta, '#7fe3c4'], m)]);
      lista.push([n('escena'), escena(t, m)]);
      lista.push([n('pasos'), rejilla(t.pasos.map(([titulo, texto], i) => ({ titulo, texto, icono: ICONO[i], color: C.menta })), m)]);
      lista.push([n('pantallas'), galeria(t.pantallas.map(([titulo, alt], i) => ({ img: PANTALLAS[i], titulo, alt })), m, { razon: RAZON, columnasMovil: 2 })]);
      lista.push([n('niveles'), niveles(t, m)]);
      lista.push([n('cierre'), cierre({ titulo: t.cierre[0], sub: t.cierre[1], accion: t.cierre[2], tono: C.menta, otro: '#7fe3c4' }, m)]);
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

${centro(imagen(id, 'pantallas', t.pantallas.map((p) => p[1]).join('. ')))}

${centro(`<i>${t.notaPantallas}</i>`)}

## ${t.sensibilidad}

${centro(imagen(id, 'niveles', t.niveles.map(([n, g, s]) => `${n}: ${t.masDe} ${g}° ${s}`).join('. ')))}

> [!NOTE]
> ${t.privacidad}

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
