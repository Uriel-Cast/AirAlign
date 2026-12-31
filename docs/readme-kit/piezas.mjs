// Piezas de README que comparten estilo: portada, botones, presentación, rejillas y cierre.
// Regla de calma: en cada imagen se mueve una sola cosa a la vez.
import { C, ancho, caja, circulo, degradado, fichas, foto, lienzo, mover, parrafo, resplandor, trazo, txt } from './base.mjs';

/** Resplandores quietos de fondo. */
export const luces = (w, h) => circulo(w * 0.9, h * 0.1, Math.max(w, 420) * 0.42, 'url(#luzA)') + circulo(0, h, Math.max(w, 420) * 0.36, 'url(#luzB)');
export const defsLuces = (a, b) => resplandor('luzA', a, 0.2) + resplandor('luzB', b, 0.14);

/** Un borde que pasa de tarjeta en tarjeta: la `i` de `n`, con `seg` segundos cada una. */
export function anillo(x, y, w, h, r, color, i, n, seg = 3) {
  return caja(x, y, w, h, r, 'none', `class="an" opacity="0" stroke="${color}" stroke-width="2.5" style="animation-delay:${i * seg}s"`);
}
export function cssAnillo(n, seg = 3) {
  const parte = 100 / n, funde = Math.min(3, parte / 4);
  return `.an,.salta{animation:an ${n * seg}s linear infinite}.salta{animation-name:salta}` +
    `@keyframes an{0%{opacity:0}${funde}%,${(parte - funde).toFixed(2)}%{opacity:1}${parte.toFixed(2)}%,100%{opacity:0}}` +
    `@keyframes salta{0%,${parte.toFixed(2)}%,100%{transform:scale(1)}${(parte / 3).toFixed(2)}%{transform:scale(1.18)}${(parte * 0.66).toFixed(2)}%{transform:scale(.96)}}`;
}

/** Un teléfono de ancho `w` centrado en (0, 0). `razon` es alto/ancho de la captura. */
export function telefono(ruta, w, id, razon) {
  const h = Math.round(w * razon), x = -w / 2, y = -h / 2;
  return caja(x - 5, y - 5, w + 10, h + 10, w * 0.17 + 4, '#05060a', 'stroke="#55586a" stroke-width="2"') +
    `<clipPath id="${id}">${caja(x, y, w, h, w * 0.15, '#000')}</clipPath><image href="${foto(ruta)}" x="${x}" y="${y}" width="${w}" height="${h}" preserveAspectRatio="xMidYMid slice" clip-path="url(#${id})"/>`;
}

function abanico(rutas, cx, cy, razon) {
  const lado = (i, dx, giro) => mover(cx + dx, cy + 18, telefono(rutas[i], 128, `t${i}`, razon), `rotate(${giro})`);
  return lado(0, -116, -7) + lado(2, 116, 7) + mover(cx, cy, telefono(rutas[1], 152, 't1', razon));
}

/** Portada: nombre, lema, fichas y tres teléfonos. */
export function portada(d, m) {
  const w = m ? 420 : 880;
  const x = m ? 210 : 44, a = m ? 'middle' : 'start', max = m ? 360 : 380;
  let y = m ? 46 : 62, s = '';
  if (d.icono) { s += d.icono(m ? 210 - 30 : 44, y - 22, 60); y += 96; } else y += 24;
  s += txt(x, y, d.nombre, { f: 'titulo', s: m ? 50 : 60, a, ls: -1.4 });
  y += m ? 46 : 52;
  const sl = m ? 25 : 28;
  d.lema.forEach((linea, i) => { s += txt(x, y + i * sl * 1.2, linea, { f: 'titulo', s: sl, a, c: i === d.lema.length - 1 ? 'url(#lema)' : C.tinta, ls: -0.4 }); });
  y += (d.lema.length - 1) * sl * 1.2 + 34;
  const p = parrafo(x, y, d.bajada, max, { s: 17, a, c: C.gris });
  s += p.svg;
  y = p.fin + 24;
  // Las fichas se centran en celular renglón por renglón.
  const renglones = [[]];
  let usado = 0;
  for (const t of d.fichas) {
    const wf = ancho(t, { f: 'fuerte', s: 13 }) + 21;
    if (usado && usado + wf > max) { renglones.push([]); usado = 0; }
    renglones.at(-1).push(t);
    usado += wf + 8;
  }
  for (const r of renglones) {
    const total = r.reduce((n, t) => n + ancho(t, { f: 'fuerte', s: 13 }) + 29, -8);
    const f = fichas(m ? 210 - total / 2 : x, y, r, { s: 13, color: C.tinta, borde: d.tono });
    s += f.svg;
    y = f.fin + 8;
  }
  let h;
  if (m) { h = Math.round(y + 22 + 152 * d.razon + 56); s += abanico(d.pantallas, 210, y + 30 + (152 * d.razon) / 2, d.razon); }
  else { h = Math.max(460, Math.round(y + 40)); s += abanico(d.pantallas, 660, h / 2 - 6, d.razon); }
  return lienzo(w, h, luces(w, h) + s, {
    defs: defsLuces(d.tono, d.otro) + degradado('lema', [d.tono, d.otro]),
    titulo: `${d.nombre}. ${d.lema.join(' ')} ${d.bajada}`,
  });
}

/** Botón de enlace: en celular, icono arriba. `icono(x, y)` dibuja en 24 px. */
export function boton(etiqueta, relleno, icono, m, { tinta = '#fff' } = {}) {
  const [w, h] = m ? [130, 66] : [232, 50];
  let s = caja(1, 1, w - 2, h - 2, m ? 18 : 24, relleno, 'stroke="#ffffff33" stroke-width="1.5"');
  if (m) s += icono(w / 2, 24, tinta) + txt(w / 2, 55, etiqueta, { f: 'titulo', s: 13.5, c: tinta, a: 'middle' });
  else {
    const total = 34 + ancho(etiqueta, { f: 'titulo', s: 17 }), x = (w - total) / 2;
    s += icono(x + 12, 25, tinta) + txt(x + 34, 31, etiqueta, { f: 'titulo', s: 17, c: tinta });
  }
  return lienzo(w, h, s, { fondo: 'none', r: 0, titulo: etiqueta });
}

export const ICONOS = {
  jugar: (x, y, c) => `<path d="M${x - 7} ${y - 10}L${x + 10} ${y}L${x - 7} ${y + 10}Z" fill="${c}"/>`,
  lista: (x, y, c) => trazo(`M${x - 3} ${y - 8}h13M${x - 3} ${y}h13M${x - 3} ${y + 8}h13M${x - 10} ${y - 8}h.1M${x - 10} ${y}h.1M${x - 10} ${y + 8}h.1`, c, 2.6),
  codigo: (x, y, c) => trazo(`M${x - 5} ${y - 8}L${x - 12} ${y}L${x - 5} ${y + 8}M${x + 5} ${y - 8}L${x + 12} ${y}L${x + 5} ${y + 8}`, c, 2.6),
};

/** Un párrafo grande; lo que va entre [corchetes] se resalta con una raya que se dibuja una vez. */
export function presentacion(texto, tonos, m) {
  const w = m ? 420 : 880;
  const s = m ? 24 : 31, margen = m ? 26 : 56, max = w - margen * 2;
  const alto = s * 1.72, espacio = s * 0.27;
  const normal = { f: 'medio', s }, fuerte = { f: 'titulo', s };
  let x = 0, y = margen + s, n = 0, palabras = '', rayas = '';
  for (const [, dato, colaDato, suelta] of texto.matchAll(/\[([^\]]+)\]([.,:;]?)|(\S+)/g)) {
    const t = dato ?? suelta, cola = colaDato ?? '';
    const o = dato ? fuerte : normal;
    const wt = ancho(t, o), wc = cola ? ancho(cola, normal) : 0;
    if (x && x + wt + wc > max) { x = 0; y += alto; }
    const px = margen + x;
    if (dato) {
      const color = tonos[n % tonos.length];
      palabras += txt(px, y, t, { ...o, c: color });
      const yr = y + s * 0.3;
      rayas += trazo(`M${px} ${yr + 2}C${px + wt * 0.3} ${yr - 3} ${px + wt * 0.62} ${yr + 4} ${px + wt} ${yr - 2}`, color, m ? 4 : 5,
        `class="raya" pathLength="100" stroke-dasharray="100 100" style="animation-delay:${(n * 0.45).toFixed(2)}s" opacity=".55"`);
      n++;
    } else palabras += txt(px, y, t, { ...o, c: C.tinta });
    if (cola) palabras += txt(px + wt, y, cola, { ...normal, c: C.tinta });
    x += wt + wc + espacio;
  }
  const h = Math.round(y + s * 0.5 + margen);
  return lienzo(w, h, luces(w, h) + rayas + palabras, {
    r: 28, defs: defsLuces(tonos[1] ?? tonos[0], tonos[0]),
    css: '.raya{animation:raya 1.1s ease-out backwards}@keyframes raya{from{stroke-dashoffset:100}to{stroke-dashoffset:0}}',
    titulo: texto.replace(/[[\]]/g, ''),
  });
}

/** Tarjetas con icono, título y texto. El borde y el icono pasan por turnos. */
export function rejilla(items, m, { columnas = 2 } = {}) {
  const w = m ? 420 : 880, cols = m ? 1 : columnas, gap = 12;
  const cw = (w - gap * (cols - 1)) / cols;
  const medidas = items.map((it) => {
    const titulo = parrafo(0, 0, it.titulo, cw - 104, { s: 19, f: 'titulo', c: C.tinta, alto: 1.2 });
    const texto = parrafo(0, 0, it.texto, cw - 104, { s: 15, c: C.gris });
    return 30 + titulo.n * 22.8 + texto.n * 21.75 + 26;
  });
  let y = 0, s = '';
  for (let f = 0; f * cols < items.length; f++) {
    const fila = items.slice(f * cols, f * cols + cols);
    const ch = Math.max(104, ...medidas.slice(f * cols, f * cols + cols));
    fila.forEach((it, c) => {
      const i = f * cols + c, x = c * (cw + gap);
      s += caja(x + 0.75, y + 0.75, cw - 1.5, ch - 1.5, 20, C.panel, `stroke="${C.linea}" stroke-width="1.5"`);
      s += circulo(x + 46, y + 46, 27, it.color, 'opacity=".16"') +
        mover(x + 46, y + 46, `<g class="salta" style="animation-delay:${i * 3}s">${it.icono(0, 0, it.color)}</g>`);
      const titulo = parrafo(x + 86, y + 37, it.titulo, cw - 104, { s: 19, f: 'titulo', c: C.tinta, alto: 1.2 });
      s += titulo.svg + parrafo(x + 86, titulo.fin + 26, it.texto, cw - 104, { s: 15, c: C.gris }).svg;
      s += anillo(x + 1.5, y + 1.5, cw - 3, ch - 3, 19, it.color, i, items.length);
    });
    y += ch + gap;
  }
  return lienzo(w, Math.round(y - gap), s, {
    fondo: 'none', r: 0, css: cssAnillo(items.length),
    titulo: items.map((it) => `${it.titulo}. ${it.texto}`).join(' '),
  });
}

/** Pasos con captura: tres columnas en pantalla ancha, una fila por paso en celular. */
export function pasos(items, m, { color, razon }) {
  const w = m ? 420 : 880, gap = 12;
  const n = items.length;
  let s = '', y = 0;
  if (m) {
    const iw = 148, ih = Math.round(iw * razon);
    items.forEach((it, i) => {
      const ch = ih + 16;
      const titulo = parrafo(20, 0, it.titulo, 214, { s: 20, f: 'titulo', c: C.tinta, alto: 1.2 });
      const texto = parrafo(20, 0, it.texto, 214, { s: 15, c: C.gris });
      const bloque = titulo.n * 24 + texto.n * 21.75 + 8;
      const arriba = y + (ch - bloque) / 2 + 18;
      s += caja(0.75, y + 0.75, w - 1.5, ch - 1.5, 20, C.ficha, `stroke="${C.linea}" stroke-width="1.5"`);
      const t2 = parrafo(20, arriba, it.titulo, 214, { s: 20, f: 'titulo', c: C.tinta, alto: 1.2 });
      s += t2.svg + parrafo(20, t2.fin + 28, it.texto, 214, { s: 15, c: C.gris }).svg;
      s += `<image href="${foto(it.img)}" x="${w - iw - 16}" y="${y + 8}" width="${iw}" height="${ih}"/>`;
      s += anillo(1.5, y + 1.5, w - 3, ch - 3, 19, color, i, n);
      y += ch + gap;
    });
  } else {
    const cols = 3, cw = (w - gap * 2) / cols, iw = 236, ih = Math.round(iw * razon);
    for (let f = 0; f * cols < n; f++) {
      const fila = items.slice(f * cols, f * cols + cols);
      const alto = Math.max(...fila.map((it) => parrafo(0, 0, it.titulo, cw - 36, { s: 20, f: 'titulo', alto: 1.2 }).n * 24 + parrafo(0, 0, it.texto, cw - 36, { s: 15 }).n * 21.75));
      const ch = Math.round(alto + 56 + ih + 10);
      fila.forEach((it, c) => {
        const i = f * cols + c, x = c * (cw + gap);
        s += caja(x + 0.75, y + 0.75, cw - 1.5, ch - 1.5, 20, C.ficha, `stroke="${C.linea}" stroke-width="1.5"`);
        const titulo = parrafo(x + 18, y + 36, it.titulo, cw - 36, { s: 20, f: 'titulo', c: C.tinta, alto: 1.2 });
        s += titulo.svg + parrafo(x + 18, titulo.fin + 28, it.texto, cw - 36, { s: 15, c: C.gris }).svg;
        s += `<image href="${foto(it.img)}" x="${x + (cw - iw) / 2}" y="${y + ch - ih - 10}" width="${iw}" height="${ih}"/>`;
        s += anillo(x + 1.5, y + 1.5, cw - 3, ch - 3, 19, color, i, n);
      });
      y += ch + gap;
    }
  }
  return lienzo(w, Math.round(y - gap), s, {
    fondo: 'none', r: 0, css: cssAnillo(n),
    titulo: items.map((it, i) => `${i + 1}. ${it.titulo}. ${it.texto}`).join(' '),
  });
}

/** Teléfonos quietos en fila, con su pie. */
export function galeria(items, m, { razon, columnasMovil = items.length }) {
  const w = m ? 420 : 880, cols = m ? columnasMovil : items.length;
  const cw = w / cols, iw = Math.min(188, cw - (m ? 24 : 36)), ih = iw * razon;
  const paso = ih + 62;
  const filas = Math.ceil(items.length / cols);
  const h = Math.round(filas * paso + 14);
  let s = '';
  items.forEach((it, i) => {
    const cx = (i % cols) * cw + cw / 2, y = Math.floor(i / cols) * paso + 18;
    s += mover(cx, y + ih / 2, telefono(it.img, iw, `g${i}`, razon));
    s += txt(cx, y + ih + 32, it.titulo, { f: 'titulo', s: m && cols > 2 ? 13 : 17, a: 'middle' });
  });
  return lienzo(w, h, luces(w, h) + s, { defs: defsLuces(C.violeta, C.naranja), titulo: items.map((it) => it.alt ?? it.titulo).join('. ') });
}

/** Cierre con una llamada a la acción. */
export function cierre({ titulo, sub, accion, tono, otro }, m) {
  const w = m ? 420 : 880, cx = w / 2, s = m ? 29 : 38;
  const lineas = parrafo(cx, 0, titulo, w - 60, { s, f: 'titulo', c: C.tinta, a: 'middle', alto: 1.15 }).n;
  const yb = 66 + (lineas - 1) * s * 1.15;
  const sub2 = parrafo(cx, yb + 38, sub, w - 60, { s: 16, c: C.gris, a: 'middle' });
  const y = sub2.fin + 24;
  const wb = ancho(accion, { f: 'titulo', s: 19 }) + 74, h = Math.round(y + 52 + 34);
  return lienzo(w, h, luces(w, h) + parrafo(cx, 66, titulo, w - 60, { s, f: 'titulo', c: C.tinta, a: 'middle', alto: 1.15 }).svg + sub2.svg +
    caja(cx - wb / 2, y, wb, 52, 26, 'url(#accion)') + txt(cx - 11, y + 33, accion, { f: 'titulo', s: 19, c: '#160d08', a: 'middle' }) +
    trazo(`M${cx + wb / 2 - 36} ${y + 26}h13m-5-5l5 5-5 5`, '#160d08', 2.6), {
    defs: defsLuces(tono, otro) + degradado('accion', [tono, otro]),
    titulo: `${titulo} ${sub} ${accion}`,
  });
}
