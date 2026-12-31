// Herramientas comunes: colores, texto en trazos, formas y el armazón de cada SVG.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const AQUI = dirname(fileURLToPath(import.meta.url));
export const C = {
  fondo: '#07080d', panel: '#0d0f18', ficha: '#161a29', linea: '#272c42', tinta: '#f5f6fb', gris: '#9ea4bd', tenue: '#5d6480',
  naranja: '#ff7a45', rosa: '#ff4d8d', violeta: '#8b6cff', cian: '#38d3ff', menta: '#35c587', ambar: '#ffbf33', rojo: '#ff6666',
};

const FUENTES = {
  titulo: join(AQUI, 'fonts/space-grotesk-latin-700-normal.woff'),
  medio: join(AQUI, 'fonts/space-grotesk-latin-500-normal.woff'),
  texto: join(AQUI, 'fonts/dm-sans-latin-400-normal.woff'),
  fuerte: join(AQUI, 'fonts/dm-sans-latin-600-normal.woff'),
  mono: '/System/Library/Fonts/Menlo.ttc',
};

const incrustadas = new Map();
/** Lee una imagen (ruta relativa al kit) como dirección `data:`. */
export function foto(ruta) {
  if (!incrustadas.has(ruta)) incrustadas.set(ruta, `data:image/${ruta.endsWith('.png') ? 'png' : 'jpeg'};base64,${readFileSync(resolve(AQUI, ruta)).toString('base64')}`);
  return incrustadas.get(ruta);
}

// Primera pasada: se anotan los textos. Segunda: ya se conocen sus trazos.
const pedidos = new Map();
let trazos = {};
let letras = {};
// Cada letra recibe un identificador corto; cada imagen incluye solo las que usa.
const ids = new Map();
const formas = [];
function idLetra(clave) {
  if (!ids.has(clave)) { ids.set(clave, formas.length); formas.push(letras[clave]); }
  return `q${ids.get(clave)}`;
}
let faltan = false;
const clave = (f, s, t, ls) => `${f}|${s}|${ls}|${t}`;
function medir(t, { f = 'texto', s = 18, ls = 0 }) {
  const k = clave(f, s, t, ls);
  if (!pedidos.has(k)) pedidos.set(k, { k, f, s, t, ls });
  if (trazos[k]) return trazos[k];
  faltan = true;
  return { d: '', w: t.length * s * 0.5 };
}
/** Genera hasta que todos los textos tienen trazo (al medir, los cortes de línea pueden cambiar). */
export function hastaCompletar(generar) {
  for (;;) {
    faltan = false;
    const salida = generar();
    if (!faltan) return salida;
    resolverTextos();
  }
}
function resolverTextos() {
  ({ textos: trazos, letras } = JSON.parse(execFileSync('swift', [join(AQUI, 'trazo.swift')], {
    input: JSON.stringify({ fonts: FUENTES, items: [...pedidos.values()] }), maxBuffer: 1 << 28,
  })));
}

export const ancho = (t, o) => medir(t, o).w;

/** Una línea de texto. `a` es el ancla: start, middle o end. */
export function txt(x, y, t, { f = 'texto', s = 18, c = C.tinta, a = 'start', ls = 0, extra = '' } = {}) {
  const { d, w, g: usos = [] } = medir(t, { f, s, ls });
  const px = a === 'middle' ? x - w / 2 : a === 'end' ? x - w : x;
  // Un degradado debe abarcar la palabra entera, así que ahí se usa el trazo completo.
  if (c.startsWith('url(')) return `<path transform="translate(${px.toFixed(1)} ${y})" fill="${c}" ${extra} d="${d}"/>`;
  const piezas = usos.map(([letra, dx]) => `<use href="#${idLetra(letra)}"${dx ? ` x="${dx}"` : ''}/>`).join('');
  return `<g transform="translate(${px.toFixed(1)} ${y}) scale(${s / 100})" fill="${c}" ${extra}>${piezas}</g>`;
}

/** Párrafo partido por ancho. Devuelve el SVG y cuántas líneas salieron. */
export function parrafo(x, y, t, max, { s = 18, f = 'texto', c = C.gris, alto = 1.45, a = 'start' } = {}) {
  const lineas = [''];
  for (const palabra of t.split(' ')) {
    const junta = lineas.at(-1) ? `${lineas.at(-1)} ${palabra}` : palabra;
    if (lineas.at(-1) && ancho(junta, { f, s }) > max) lineas.push(palabra);
    else lineas[lineas.length - 1] = junta;
  }
  return { svg: lineas.map((l, i) => txt(x, y + i * s * alto, l, { f, s, c, a })).join(''), n: lineas.length, fin: y + (lineas.length - 1) * s * alto };
}

/** Tapa que se retira de izquierda a derecha, como si alguien fuera escribiendo. */
export const tapa = (x, y, w, h, color, clase) => `<rect class="tapa ${clase}" x="${x}" y="${y}" width="${w}" height="${h}" fill="${color}"/>`;
export const cssTapa = '.tapa{transform:scaleX(0);transform-box:fill-box;transform-origin:100% 50%}';
export const caja = (x, y, w, h, r, fill, extra = '') => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${fill}" ${extra}/>`;
export const circulo = (cx, cy, r, fill, extra = '') => `<circle cx="${cx}" cy="${cy}" r="${r}" fill="${fill}" ${extra}/>`;
export const trazo = (d, c, g = 2, extra = '') => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${g}" stroke-linecap="round" stroke-linejoin="round" ${extra}/>`;
export const g = (dentro, extra = '') => `<g ${extra}>${dentro}</g>`;
export const mover = (x, y, dentro, mas = '') => `<g transform="translate(${x} ${y}) ${mas}">${dentro}</g>`;

/** Fichas de texto en fila; salta de renglón si no caben en `max`. */
export function fichas(x, y, lista, { s = 14, color = C.gris, borde = C.linea, max = 1e4, relleno = 'none' } = {}) {
  let px = x, py = y, svg = '';
  for (const t of lista) {
    const w = ancho(t, { f: 'fuerte', s }) + s * 1.6;
    if (px + w > x + max) { px = x; py += s * 2.6; }
    svg += caja(px, py, w, s * 2.1, s * 1.05, relleno, `stroke="${borde}"`) + txt(px + w / 2, py + s * 1.42, t, { f: 'fuerte', s, c: color, a: 'middle' });
    px += w + 8;
  }
  return { svg, fin: py + s * 2.1 };
}

export const degradado = (id, colores, extra = 'x1="0" y1="0" x2="1" y2="0"') =>
  `<linearGradient id="${id}" ${extra}>${colores.map((c, i) => `<stop offset="${i / (colores.length - 1)}" stop-color="${c}"/>`).join('')}</linearGradient>`;
export const resplandor = (id, color, op = 0.55) =>
  `<radialGradient id="${id}"><stop offset="0" stop-color="${color}" stop-opacity="${op}"/><stop offset="1" stop-color="${color}" stop-opacity="0"/></radialGradient>`;

/** Envuelve el dibujo: esquinas redondeadas, fondo, estilos y respeto a «reducir movimiento». */
export function lienzo(w, h, dentro, { defs = '', css = '', r = 24, fondo = C.panel, titulo = '' } = {}) {
  const glifos = [...new Set([...dentro.matchAll(/href="#q(\d+)"/g)].map((m) => m[1]))].map((n) => `<path id="q${n}" d="${formas[n]}"/>`).join('');
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" role="img" aria-label="${titulo.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;')}">` +
    `<style>.o{transform-box:fill-box;transform-origin:center}${css}@media (prefers-reduced-motion:reduce){*{animation:none!important}}</style>` +
    `<defs><clipPath id="marco"><rect width="${w}" height="${h}" rx="${r}"/></clipPath>${glifos}${defs}</defs>` +
    `<g clip-path="url(#marco)">${fondo === 'none' ? '' : caja(0, 0, w, h, 0, fondo)}${dentro}</g>` +
    (fondo === 'none' ? '' : `<rect x="0.75" y="0.75" width="${w - 1.5}" height="${h - 1.5}" rx="${r}" fill="none" stroke="${C.linea}" stroke-width="1.5"/>`) +
    `</svg>\n`;
}
