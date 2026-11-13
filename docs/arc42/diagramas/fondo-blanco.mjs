// Pone fondo blanco opaco a los PNG que exporta LikeC4.
//
// Por qué existe: LikeC4 exporta con fondo transparente. En el modo oscuro de
// GitHub el fondo pasa a ser casi negro y los textos oscuros de los diagramas
// dejan de leerse. Con fondo blanco se ven igual en los dos modos.
//
// No usa ninguna librería: solo lo que trae Node (zlib).
// Uso: node fondo-blanco.mjs <carpeta-con-png>

import { readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { inflateSync, deflateSync, crc32 } from 'node:zlib'

const FIRMA = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])

function leerTrozos(png) {
  const trozos = []
  let pos = 8
  while (pos < png.length) {
    const largo = png.readUInt32BE(pos)
    const tipo = png.toString('ascii', pos + 4, pos + 8)
    trozos.push({ tipo, datos: png.subarray(pos + 8, pos + 8 + largo) })
    pos += 12 + largo
  }
  return trozos
}

function trozo(tipo, datos) {
  const cabecera = Buffer.alloc(8)
  cabecera.writeUInt32BE(datos.length, 0)
  cabecera.write(tipo, 4, 'ascii')
  const suma = Buffer.alloc(4)
  suma.writeUInt32BE(crc32(Buffer.concat([cabecera.subarray(4), datos])) >>> 0, 0)
  return Buffer.concat([cabecera, datos, suma])
}

function paeth(a, b, c) {
  const p = a + b - c
  const pa = Math.abs(p - a)
  const pb = Math.abs(p - b)
  const pc = Math.abs(p - c)
  if (pa <= pb && pa <= pc) return a
  return pb <= pc ? b : c
}

function aplanar(ruta) {
  const png = readFileSync(ruta)
  if (!png.subarray(0, 8).equals(FIRMA)) throw new Error(`${ruta}: no es un PNG`)

  const trozos = leerTrozos(png)
  const ihdr = trozos.find(t => t.tipo === 'IHDR').datos
  const ancho = ihdr.readUInt32BE(0)
  const alto = ihdr.readUInt32BE(4)
  const [profundidad, tipoColor, , , entrelazado] = ihdr.subarray(8, 13)

  if (tipoColor === 2) return 'ya era opaco'
  if (profundidad !== 8 || tipoColor !== 6 || entrelazado !== 0) {
    throw new Error(`${ruta}: formato de PNG no previsto (profundidad ${profundidad}, color ${tipoColor})`)
  }

  const crudo = inflateSync(Buffer.concat(trozos.filter(t => t.tipo === 'IDAT').map(t => t.datos)))
  const bpp = 4
  const paso = ancho * bpp
  const actual = Buffer.alloc(paso)
  let anterior = Buffer.alloc(paso)
  const salida = Buffer.alloc(alto * (1 + ancho * 3))

  for (let y = 0; y < alto; y++) {
    const inicio = y * (paso + 1)
    const filtro = crudo[inicio]
    for (let x = 0; x < paso; x++) {
      const valor = crudo[inicio + 1 + x]
      const izq = x >= bpp ? actual[x - bpp] : 0
      const arriba = anterior[x]
      const diag = x >= bpp ? anterior[x - bpp] : 0
      let v
      switch (filtro) {
        case 0: v = valor; break
        case 1: v = valor + izq; break
        case 2: v = valor + arriba; break
        case 3: v = valor + ((izq + arriba) >> 1); break
        case 4: v = valor + paeth(izq, arriba, diag); break
        default: throw new Error(`${ruta}: filtro PNG desconocido ${filtro}`)
      }
      actual[x] = v & 0xff
    }
    // Mezcla cada píxel con blanco según su transparencia.
    const fila = y * (1 + ancho * 3)
    salida[fila] = 0
    for (let x = 0; x < ancho; x++) {
      const a = actual[x * 4 + 3] / 255
      for (let c = 0; c < 3; c++) {
        salida[fila + 1 + x * 3 + c] = Math.round(actual[x * 4 + c] * a + 255 * (1 - a))
      }
    }
    actual.copy(anterior)
  }

  const nuevoIhdr = Buffer.from(ihdr)
  nuevoIhdr[9] = 2 // RGB sin transparencia
  writeFileSync(ruta, Buffer.concat([
    FIRMA,
    trozo('IHDR', nuevoIhdr),
    trozo('IDAT', deflateSync(salida, { level: 9 })),
    trozo('IEND', Buffer.alloc(0)),
  ]))
  return `${ancho}x${alto}`
}

const carpeta = process.argv[2]
if (!carpeta) {
  console.error('Uso: node fondo-blanco.mjs <carpeta-con-png>')
  process.exit(1)
}

const ficheros = readdirSync(carpeta).filter(f => f.endsWith('.png')).sort()
if (ficheros.length === 0) {
  console.error(`No hay ningún PNG en ${carpeta}`)
  process.exit(1)
}
for (const f of ficheros) {
  console.log(`${f}: ${aplanar(join(carpeta, f))}`)
}
