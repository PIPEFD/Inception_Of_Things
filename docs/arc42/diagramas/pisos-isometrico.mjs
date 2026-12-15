// Dibuja el diagrama "por pisos" como una imagen SVG en perspectiva isométrica.
//
// LikeC4 no hace este tipo de dibujo, así que se genera aparte. No usa ninguna
// librería: escribe el SVG a mano. Para cambiar un texto o añadir un piso basta
// con editar la lista PISOS de abajo.
//
// Uso: node pisos-isometrico.mjs <fichero-de-salida.svg>

import { writeFileSync } from 'node:fs'
import { ICONOS } from './iconos.mjs'

// ───────────── Contenido ─────────────
// De abajo (piso 1) a arriba (piso 7). Cada piso vive dentro del anterior.

const AMBAR = '#f0a94a'
const VERDE = '#4ade80'
const CIAN = '#67e8f9'

const PISOS = [
  {
    nombre: 'Ordenador x86',
    detalle: 'El del campus o el nuestro',
    icono: 'ordenador',
    color: VERDE,
  },
  {
    nombre: 'Máquina virtual Ubuntu x86',
    detalle: 'La creamos nosotros. Es la que pide el subject',
    nota: 'En Windows: el propio WSL2',
    icono: 'ubuntu',
    color: AMBAR,
  },
  {
    nombre: 'KVM y libvirt',
    detalle: 'Los instala Ansible. Permiten crear máquinas dentro',
    icono: 'chip',
    color: AMBAR,
  },
  {
    nombre: 'Máquina de Vagrant <login>S',
    detalle: 'La crea Vagrant · 192.168.56.110',
    icono: 'vagrant',
    color: AMBAR,
  },
  {
    nombre: 'K3s',
    detalle: 'Lo instala el script de p2/scripts',
    icono: 'k3s',
    color: AMBAR,
  },
  {
    nombre: 'Pod',
    detalle: 'Lo crea Kubernetes desde p2/confs',
    icono: 'kubernetes',
    color: AMBAR,
  },
  {
    nombre: 'Contenedor',
    detalle: 'La aplicación que responde. Lo arranca containerd',
    icono: 'containerd',
    color: CIAN,
  },
]

// ───────────── Medidas ─────────────

const ANCHO = 1180
const ALTO = 880
const CX = 380 // centro horizontal de la torre
const BASE_Y = 660 // altura del centro del piso 1
const SALTO = 76 // separación vertical entre pisos
const LADO_BASE = 330 // tamaño del piso 1
const MENGUA = 40 // cuánto encoge cada piso respecto al de abajo
const GROSOR = 10 // canto de cada placa
const COLUMNA_X = 736 // dónde empiezan los textos
const FUENTE = "ui-monospace, 'SF Mono', Menlo, Consolas, 'DejaVu Sans Mono', monospace"

const COS30 = Math.cos(Math.PI / 6)

const esc = t => t.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
const n = v => Number(v.toFixed(1))
const puntos = lista => lista.map(([x, y]) => `${n(x)},${n(y)}`).join(' ')

function geometria(i) {
  const lado = LADO_BASE - MENGUA * i
  const cy = BASE_Y - SALTO * i
  const mx = lado * COS30 // media anchura del rombo
  const my = lado * 0.5 // media altura del rombo
  return {
    lado, cy, mx, my,
    arriba: [CX, cy - my],
    derecha: [CX + mx, cy],
    abajo: [CX, cy + my],
    izquierda: [CX - mx, cy],
  }
}

// ───────────── Iconos ─────────────

function icono(nombre, x, y) {
  const t = `translate(${n(x - 12)} ${n(y - 12)})`
  if (nombre === 'ordenador') {
    return `<g transform="${t}" fill="none" stroke="#e8eef5" stroke-width="1.7" stroke-linejoin="round" stroke-linecap="round">` +
      `<rect x="3" y="4" width="18" height="12" rx="1.6"/><path d="M12 16v4M8.5 20h7"/></g>`
  }
  if (nombre === 'chip') {
    const patas = [9, 12, 15].map(p =>
      `M${p} 3v3M${p} 18v3M3 ${p}h3M18 ${p}h3`).join('')
    return `<g transform="${t}" fill="none" stroke="#e8eef5" stroke-width="1.6" stroke-linecap="round">` +
      `<rect x="6" y="6" width="12" height="12" rx="2"/><rect x="10" y="10" width="4" height="4" rx="0.6"/>` +
      `<path d="${patas}"/></g>`
  }
  return `<path transform="${t}" d="${ICONOS[nombre]}" fill="#e8eef5"/>`
}

// ───────────── Piezas del dibujo ─────────────

function placa(i) {
  const g = geometria(i)
  const { color } = PISOS[i]
  const baja = ([x, y]) => [x, y + GROSOR]
  const cantoIzq = [g.izquierda, g.abajo, baja(g.abajo), baja(g.izquierda)]
  const cantoDer = [g.abajo, g.derecha, baja(g.derecha), baja(g.abajo)]
  const cara = [g.arriba, g.derecha, g.abajo, g.izquierda]

  // Rótulo tumbado sobre el borde delantero izquierdo de la placa.
  const u = 34
  const rx = g.izquierda[0] + u
  const ry = g.izquierda[1] + u * (0.5 / COS30) - 9

  return `
  <g>
    <polygon points="${puntos(cantoIzq)}" fill="#060a0f" stroke="${color}" stroke-opacity="0.45" stroke-width="1"/>
    <polygon points="${puntos(cantoDer)}" fill="#0a1118" stroke="${color}" stroke-opacity="0.45" stroke-width="1"/>
    <polygon points="${puntos(cara)}" fill="none" stroke="${color}" stroke-width="5" stroke-opacity="0.22" filter="url(#brillo)"/>
    <polygon points="${puntos(cara)}" fill="url(#suelo)" stroke="${color}" stroke-width="1.4" stroke-linejoin="round"/>
    <text transform="translate(${n(rx)} ${n(ry)}) rotate(30) skewX(-30)" font-family="${FUENTE}" font-size="12" font-weight="700" fill="${color}" fill-opacity="0.9" letter-spacing="1.5">PISO ${i + 1}</text>
  </g>`
}

// Columnas de luz que cuelgan de un piso hasta el de abajo: dan la sensación
// de que cada placa flota sobre la anterior.
function columnas(i) {
  if (i === 0) return ''
  const g = geometria(i)
  return [g.abajo, g.izquierda].map(([x, y]) =>
    `<line x1="${n(x)}" y1="${n(y + GROSOR)}" x2="${n(x)}" y2="${n(y + SALTO)}" stroke="url(#columna)" stroke-width="2"/>`
  ).join('\n  ')
}

function insignia(i) {
  const g = geometria(i)
  const { color, icono: nombre } = PISOS[i]
  // En la placa más pequeña la insignia se acerca al vértice para no tapar el rótulo.
  const x = g.derecha[0] - (g.lado <= 100 ? 30 : 46)
  const y = g.cy
  return `
  <g>
    <line x1="${n(x + 26)}" y1="${n(y)}" x2="${COLUMNA_X - 14}" y2="${n(y)}" stroke="${color}" stroke-opacity="0.55" stroke-width="1" stroke-dasharray="2 5"/>
    <circle cx="${COLUMNA_X - 14}" cy="${n(y)}" r="2.5" fill="${color}"/>
    <rect x="${n(x - 22)}" y="${n(y - 22)}" width="44" height="44" rx="11" fill="none" stroke="${color}" stroke-width="5" stroke-opacity="0.25" filter="url(#brillo)"/>
    <rect x="${n(x - 22)}" y="${n(y - 22)}" width="44" height="44" rx="11" fill="#0c141c" stroke="${color}" stroke-width="1.6"/>
    ${icono(nombre, x, y)}
  </g>`
}

function rotulo(i) {
  const g = geometria(i)
  const p = PISOS[i]
  const y = g.cy
  const lineas = [
    `<text x="${COLUMNA_X}" y="${n(y - 3)}" font-family="${FUENTE}" font-size="16" font-weight="700" fill="#f4f7fa">` +
      `<tspan fill="${p.color}" font-size="12" letter-spacing="1.5">PISO ${i + 1}</tspan>` +
      `<tspan dx="10">${esc(p.nombre)}</tspan></text>`,
    `<text x="${COLUMNA_X}" y="${n(y + 16)}" font-family="${FUENTE}" font-size="12.5" fill="#8fa3b8">${esc(p.detalle)}</text>`,
  ]
  if (p.nota) {
    const ancho = p.nota.length * 7.3 + 20
    lineas.push(
      `<rect x="${COLUMNA_X}" y="${n(y + 24)}" width="${n(ancho)}" height="20" rx="5" fill="#0b1a20" stroke="${CIAN}" stroke-opacity="0.7" stroke-width="1"/>`,
      `<text x="${COLUMNA_X + 10}" y="${n(y + 38)}" font-family="${FUENTE}" font-size="12" fill="${CIAN}">${esc(p.nota)}</text>`,
    )
  }
  return lineas.join('\n  ')
}

// ───────────── Montaje ─────────────

const indices = PISOS.map((_, i) => i)
const cima = geometria(PISOS.length - 1)
const suelo = geometria(0)

const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${ANCHO} ${ALTO}" width="${ANCHO}" height="${ALTO}" role="img" aria-labelledby="titulo descripcion">
  <title id="titulo">Por pisos: del ordenador al contenedor</title>
  <desc id="descripcion">Siete placas apiladas. De abajo arriba: ${PISOS.map(p => esc(p.nombre)).join(', ')}. Cada una vive dentro de la anterior.</desc>
  <defs>
    <pattern id="puntos" width="26" height="26" patternUnits="userSpaceOnUse">
      <circle cx="1.2" cy="1.2" r="1.2" fill="#1b2733"/>
    </pattern>
    <linearGradient id="suelo" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#16212c" stop-opacity="0.96"/>
      <stop offset="1" stop-color="#0b1219" stop-opacity="0.96"/>
    </linearGradient>
    <linearGradient id="columna" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#9cc3ff" stop-opacity="0.75"/>
      <stop offset="1" stop-color="#9cc3ff" stop-opacity="0.05"/>
    </linearGradient>
    <filter id="brillo" x="-30%" y="-30%" width="160%" height="160%">
      <feGaussianBlur stdDeviation="5"/>
    </filter>
    <marker id="punta" viewBox="0 0 10 10" refX="5" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
      <path d="M0 0L10 5L0 10z" fill="#5d7388"/>
    </marker>
  </defs>

  <rect width="${ANCHO}" height="${ALTO}" rx="14" fill="#070b10"/>
  <rect width="${ANCHO}" height="${ALTO}" rx="14" fill="url(#puntos)"/>

  <text x="44" y="56" font-family="${FUENTE}" font-size="21" font-weight="700" fill="#f4f7fa">Por pisos: del ordenador al contenedor</text>
  <text x="44" y="80" font-family="${FUENTE}" font-size="13" fill="#8fa3b8">Una aplicación de p2. Cada piso vive dentro del de abajo.</text>

  <line x1="58" y1="${n(suelo.cy)}" x2="58" y2="${n(cima.cy)}" stroke="#5d7388" stroke-width="1.2" marker-end="url(#punta)"/>
  <text transform="translate(46 ${n((suelo.cy + cima.cy) / 2)}) rotate(-90)" text-anchor="middle" font-family="${FUENTE}" font-size="12" fill="#5d7388" letter-spacing="1">más adentro</text>

  ${indices.map(i => columnas(i) + placa(i)).join('\n')}
  ${indices.map(insignia).join('\n')}
  ${indices.map(rotulo).join('\n  ')}
</svg>
`

const salida = process.argv[2]
if (!salida) {
  console.error('Uso: node pisos-isometrico.mjs <fichero-de-salida.svg>')
  process.exit(1)
}
writeFileSync(salida, svg)
console.log(`${salida}: ${PISOS.length} pisos`)
