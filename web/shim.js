// What WebAssembly cannot do itself, and nothing else: pass events in, draw what comes out, hold
// the socket. Every decision is made in Blood, in viewer/.

const canvas = document.querySelector('canvas')
const trouble = document.querySelector('#trouble')
const ink = canvas.getContext('2d', { alpha: false })
const utf8 = new TextEncoder()
const fromUtf8 = new TextDecoder()

// The faces of the interface, in the order of `viewer.Face`, and every font a picture may need.
const FACES = ['400 ', '500 ', '600 ', 'mono ']
const FONTS = ['Inter', 'SourceSerif', 'SourceSerif-Italic', 'GeistMono']
const KEYS = { Backspace: 8, Tab: 9, Enter: 10, Escape: 27, Delete: 127, ArrowUp: 0xf700, ArrowDown: 0xf701, ArrowLeft: 0xf702, ArrowRight: 0xf703 }
const CURSORS = ['default', 'pointer', 'grab', 'grabbing', 'crosshair']

let blood          // the module's exports
let page           // the number of the app in there
let socket
let density = 1
let frame = 0      // the refresh we asked for
let timer = 0
let cursor = 0
const images = new Map()
const colors = new Map()

const bytes = (at, length) => new Uint8Array(blood.memory.buffer, at >>> 0, length >>> 0)
const color = (rgba) => {
  let css = colors.get(rgba)
  if (!css) colors.set(rgba, css = '#' + (rgba >>> 0).toString(16).padStart(8, '0'))
  return css
}
const setFace = (face, size) => {
  ink.font = face === 3 ? `${size}px ui-monospace, Menlo, Consolas, "DejaVu Sans Mono", monospace` : `${FACES[face]}${size}px Inter, system-ui, sans-serif`
}
const rounded = (x, y, w, h, r) => {
  ink.beginPath()
  if (r > 0) ink.roundRect(x, y, w, h, r)
  else ink.rect(x, y, w, h)
}

let explored = false
const get = async (name) => {
  const answer = await fetch(name)
  if (!answer.ok) throw Error(`${name}: ${answer.status}`)
  return answer.arrayBuffer()
}
// Large fonts come late, or never: the page does not wait for them.
const later = (name) => get(`fonts/${name}`).then((file) => lend([utf8.encode(name), new Uint8Array(file)], (args) => call('page_font', page, ...args)), () => {})

const env = {
  env_begin(rgba) {
    ink.setTransform(density, 0, 0, density, 0, 0)
    ink.imageSmoothingQuality = 'medium'
    env.env_fill(0, 0, innerWidth, innerHeight, 0, rgba)
  },
  env_fill(x, y, w, h, r, rgba) {
    ink.fillStyle = color(rgba)
    if (r <= 0) return ink.fillRect(x, y, w, h)
    rounded(x, y, w, h, r)
    ink.fill()
  },
  env_edge(x, y, w, h, r, width, rgba) {
    ink.strokeStyle = color(rgba)
    ink.lineWidth = width
    rounded(x + width / 2, y + width / 2, w - width, h - width, r - width / 2)
    ink.stroke()
  },
  env_line(x0, y0, x1, y1, bend, width, dash, gap, rgba) {
    ink.strokeStyle = color(rgba)
    ink.lineWidth = width
    if (dash > 0) ink.setLineDash([dash, gap])
    ink.beginPath()
    ink.moveTo(x0, y0)
    if (bend) ink.bezierCurveTo(x0 + bend, y0, x1 - bend, y1, x1, y1)
    else ink.lineTo(x1, y1)
    ink.stroke()
    if (dash > 0) ink.setLineDash([])
  },
  env_text(at, length, x, y, size, face, rgba) {
    setFace(face, size)
    ink.fillStyle = color(rgba)
    ink.fillText(fromUtf8.decode(bytes(at, length)), x, y)
  },
  env_image(image, x, y, w, h, alpha) {
    const picture = images.get(image)
    if (!picture) return
    ink.globalAlpha = alpha
    ink.drawImage(picture, x, y, w, h)
    ink.globalAlpha = 1
  },
  env_clip(x, y, w, h) {
    ink.save()
    rounded(x, y, w, h, 0)
    ink.clip()
  },
  env_unclip() { ink.restore() },
  env_put(image, w, h, top, at, length) {
    let picture = images.get(image)
    if (!picture) {
      picture = new OffscreenCanvas(w, h)
      images.set(image, picture)
    }
    const pixels = new Uint8ClampedArray(blood.memory.buffer, at >>> 0, length >>> 0)
    picture.getContext('2d').putImageData(new ImageData(pixels, w), 0, top)
  },
  env_drop(image) { images.delete(image) },
  env_measure(face, code) {
    setFace(face, 100)
    return ink.measureText(String.fromCodePoint(code)).width / 100
  },
  env_cursor(next) {
    if (next !== cursor) canvas.style.cursor = CURSORS[cursor = next]
  },
  env_connect() {
    socket = new WebSocket(new URL('ws', location.href.replace(/^http/, 'ws')))
    socket.binaryType = 'arraybuffer'
    socket.onopen = () => {
      call('page_socket', page, true, performance.now())
      // `?explore` in the address: the explorer starts by itself, after so many milliseconds. Once
      // only: the key that starts it also ends it, and a page connects again when the server does.
      const wait = new URLSearchParams(location.search).get('explore')
      if (wait !== null && !explored) setTimeout(() => document.dispatchEvent(new KeyboardEvent('keydown', { key: 'e' })), Number(wait) || 1500)
      explored = true
    }
    socket.onclose = () => call('page_socket', page, false, performance.now())
    socket.onmessage = (e) => { if (e.data instanceof ArrayBuffer) lend([new Uint8Array(e.data)], (data) => call('page_message', page, ...data, performance.now())) }
  },
  env_send(at, length) { if (socket?.readyState === WebSocket.OPEN) socket.send(bytes(at, length).slice()) },
  env_wake(ms) {
    if (frame) return
    clearTimeout(timer)
    const ask = () => { frame = requestAnimationFrame((now) => { frame = 0; call('page_frame', page, now) }) }
    if (ms > 0) timer = setTimeout(ask, ms)
    else ask()
  },
  env_font: (script) => { later(`script-${script}`) },
  env_now: () => performance.now(),
}

// Calls Blood. If it ever stops on a mistake, say so instead of freezing.
function call(name, ...args) {
  if (!blood) return
  try {
    return blood[name](...args)
  } catch (error) {
    const record = new DataView(blood.memory.buffer, blood.__blood_last_trap_ptr() >>> 0, 16)
    fail(`${error} (${name}, trap ${record.getUint32(0, true)} at ${record.getUint32(4, true)} in ${record.getUint32(8, true)})`)
  }
}

function fail(why) {
  blood = undefined
  trouble.hidden = false
  trouble.textContent = `The viewer stopped. Reload the page to go on.\n${why}`
  console.error(why)
}

// Copies byte arrays into Blood's memory for one call.
function lend(arrays, use) {
  if (!blood) return
  const held = arrays.map((a) => [blood.blood_alloc(Math.max(a.length, 1), 16) >>> 0, a.length])
  held.forEach(([at], i) => bytes(at, arrays[i].length).set(arrays[i]))
  use(held.flat())
  if (blood) held.forEach(([at, length]) => blood.blood_free(at, Math.max(length, 1)))
}

function resize() {
  density = devicePixelRatio || 1
  canvas.width = Math.round(innerWidth * density)
  canvas.height = Math.round(innerHeight * density)
}

const mods = (e) => (e.shiftKey ? 1 : 0) | (e.ctrlKey ? 2 : 0) | (e.altKey ? 4 : 0) | (e.metaKey ? 8 : 0)
const pointer = (kind) => (e) => {
  if (kind === 1) canvas.setPointerCapture(e.pointerId)
  call('page_pointer', page, kind, e.pointerId, e.pointerType === 'touch', e.button, e.clientX, e.clientY, mods(e), performance.now())
}
const key = (down) => (e) => {
  const code = e.key.length <= 2 && [...e.key].length === 1 ? e.key.codePointAt(0) : KEYS[e.key]
  if (code && call('page_key', page, down, code, mods(e))) e.preventDefault()
}

function listen() {
  const on = (target, name, act) => target.addEventListener(name, act, { passive: false })
  on(canvas, 'pointermove', pointer(0))
  on(canvas, 'pointerdown', pointer(1))
  on(canvas, 'pointerup', pointer(2))
  on(canvas, 'pointercancel', pointer(3))
  on(canvas, 'pointerleave', pointer(4))
  on(canvas, 'contextmenu', (e) => e.preventDefault())
  on(canvas, 'wheel', (e) => {
    e.preventDefault()
    call('page_wheel', page, e.clientX, e.clientY, e.deltaX, e.deltaY, e.deltaMode === 1, e.wheelDeltaY || 0, mods(e), performance.now())
  })
  // Safari reports a trackpad pinch in its own way; make it look like everybody else's.
  let scale = 1
  on(document, 'gesturestart', (e) => { e.preventDefault(); scale = 1 })
  on(document, 'gesturechange', (e) => {
    e.preventDefault()
    call('page_wheel', page, e.clientX, e.clientY, 0, -100 * Math.log(e.scale / scale), false, 0, 2, performance.now())
    scale = e.scale
  })
  on(document, 'keydown', key(true))
  on(document, 'keyup', key(false))
  on(window, 'blur', () => call('page_key', page, false, 32, 0))
  on(document, 'paste', (e) => lend([utf8.encode(e.clipboardData.getData('text'))], (text) => call('page_paste', page, ...text)))
  on(window, 'resize', () => { resize(); call('page_resize', page, innerWidth, innerHeight, density) })
}

async function start() {
  const [code, ...fonts] = await Promise.all(['viewer.wasm', ...FONTS.map((name) => `fonts/${name}.ttf`)].map(get))
  document.fonts.add(await new FontFace('Inter', fonts[0], { weight: '100 900' }).load())
  blood = (await WebAssembly.instantiate(code, { env })).instance.exports
  resize()
  page = blood.page_open(innerWidth, innerHeight, density)
  FONTS.forEach((name, i) => lend([utf8.encode(`${name}.ttf`), new Uint8Array(fonts[i])], (args) => call('page_font', page, ...args)))
  listen()
  canvas.focus()
  later('NotoColorEmoji.ttf')
}

start().catch((error) => fail(error))
