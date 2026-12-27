// MargayOS website, shared by every page. Everything here is extra: without it the pages still read and work.
// Each part runs only on the pages that have it.
(() => {
const root = document.documentElement, $ = (s, e = document) => e.querySelector(s), $$ = (s, e = document) => [...e.querySelectorAll(s)]
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches
const after = (ms, f) => setTimeout(f, ms)
const inView = (el, f, margin = '0px') => new IntersectionObserver(es => es.forEach(e => f(e.isIntersecting)), { rootMargin: margin }).observe(el)
const once = (el, f, margin = '-140px 0px') => { let done; inView(el, y => { if (y && !done) { done = 1; f() } }, margin) }

/* ---------- cats: they look at the mouse, blink and change mood ---------- */
const seen = new Set(), mouse = { x: innerWidth * .7, y: innerHeight * .5, at: -1e9 }
const turn = (c, x, y) => { if (c.closest('.hang')) { x = -x; y = -y }   // upside down
  c.style.setProperty('--ex', x.toFixed(1)); c.style.setProperty('--ey', y.toFixed(1)) }
function look(c, x, y) {
  const b = c.getBoundingClientRect(), dx = x - b.left - b.width / 2, dy = y - b.top - b.height * .75
  const d = Math.hypot(dx, dy) || 1, k = Math.min(1, d / b.width), wide = c.dataset.mood === 'curious'
  turn(c, dx / d * k * (wide ? 4.5 : 8), dy / d * k * (wide ? 2 : 3.5))
}
function blink(c) { if (!calm) { c.classList.add('blink'); after(120, () => c.classList.remove('blink')) } }
function mood(c, m) { if (c.dataset.mood === m) return; blink(c); after(calm ? 0 : 90, () => c.dataset.mood = m) }
const hop = c => { c.classList.remove('hop'); c.getBoundingClientRect(); c.classList.add('hop') }
const followers = $$('.cat.f')
$$('.cat').forEach(c => inView(c, y => y ? seen.add(c) : seen.delete(c)))
let due
addEventListener('pointermove', e => {
  Object.assign(mouse, { x: e.clientX, y: e.clientY, at: performance.now() })
  due ??= requestAnimationFrame(() => { due = null; followers.forEach(c => seen.has(c) && look(c, mouse.x, mouse.y)) })
}, { passive: true })
if (!calm) setInterval(() => {
  const open = [...seen].filter(c => !/asleep|happy|worried/.test(c.dataset.mood)), c = open[Math.random() * open.length | 0]
  if (c) blink(c)
  if (performance.now() - mouse.at > 4000) followers.forEach(c => seen.has(c) && turn(c, Math.random() * 14 - 7, Math.random() * 5 - 2.5))
}, 2300)

/* ---------- the menu on phones slides away when it is closed ---------- */
{ const m = $('#links'); let timer
  m?.addEventListener('beforetoggle', e => { clearTimeout(timer); const out = e.newState === 'closed'; m.classList.toggle('leaving', out); if (out) timer = after(400, () => m.classList.remove('leaving')) }) }

/* ---------- opening: the painting, spot by spot ---------- */
// The art comes in four sizes: 1 is 1920 pixels wide, made by make_spots.py. The screen gets the smallest one that looks sharp on it.
// A bigger window or a sharper screen fetches a bigger one, and the spots change to it while they move
const ART = [.75, 1, 1.5, 2], art = $('.art')
const phone = () => matchMedia('(max-width: 1040px)').matches
const zoom = () => { const w = art.clientWidth, h = art.clientHeight; return phone() ? Math.max(w, h) / 990 : Math.max(w / 1920, h / 1080) }   // page pixels for each pixel of size 1
const dots = () => Math.min(devicePixelRatio || 1, Math.sqrt(8.3e6 / (art.clientWidth * art.clientHeight || 1)))                                  // screen pixels for each page pixel; no more in all than 4K has
const still = () => { root.classList.add('still'); const n = $('.art noscript'); if (n) n.outerHTML = n.textContent }                             // the picture is fetched only when it is needed
let paint = () => {}, put, wanted = 0
const fetchArt = () => {
  const need = zoom() * dots() * .84, size = ART.find(a => a >= need) ?? 2   // up to a fifth too small doesn't show
  if (size <= wanted) return; wanted = size
  const s = document.createElement('script'); s.src = `art/spots-${size}.js`; s.onerror = () => put || still(); document.head.append(s)
}
window.SPOTS = s => {
  if (put) return put(s)
  const head = $('.opening'), cv = document.createElement('canvas')
  const gl = cv.getContext('webgl', { antialias: false, powerPreference: 'low-power' })
  if (!gl) return still()
  const shader = (type, src) => { const o = gl.createShader(type); gl.shaderSource(o, src); gl.compileShader(o); gl.attachShader(prog, o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) console.error(gl.getShaderInfoLog(o)) }
  const prog = gl.createProgram()
  shader(gl.VERTEX_SHADER, `precision highp float;
    attribute vec2 q; attribute vec4 b; attribute vec4 k;            // corner; place and size; atlas place, kind, seed
    uniform vec2 R, A; uniform vec3 F, P, W; uniform float T, N, S, K;  // screen, atlas; fit, pointer, wave; time, arrival, scroll, phone
    varying vec2 v; varying float o, a;
    float h(float x) { return fract(sin(x * 127.1) * 43758.5453); }
    void main() {
      float s = k.w, r = h(s + 1.3), z = h(s + 2.7); o = k.z;
      vec2 c = b.xy + b.zw * .5, C = vec2(1500., 575.);
      float body = 1. - smoothstep(.8, 1.2, length((c - C) / vec2(360., 330.)));
      vec2 d = (c - C) * body * .024 * (sin(T * 1.35) * .5 + .5);                                  // it breathes
      float loose = 1. - body;
      d += loose * vec2(sin(T * .45 + s * 6.3 + c.y * .006), cos(T * .38 + s * 4. + c.x * .005)) * (5. + 10. * (1. - c.x / 1920.));
      float turn = loose * sin(T * .4 + s * 9.) * .14;
      vec2 m = c - P.xy; float l = length(m) + .001, f = P.z * exp(-l * l / 24000.) * mix(1., .6, body);  // makes room for the mouse
      d += m / l * f * 95. + vec2(-m.y, m.x) / l * f * 34.; turn += f * (s - .5) * 3.;
      m = c - W.xy; l = length(m) + .001; f = (l - W.z * 1100.) / 95.; f = W.z < 0. ? 0. : exp(-f * f) * exp(-W.z * 1.8);  // a ring from each click
      d += m / l * f * 110.; turn += f * (r - .5) * 2.;
      f = max(0., (S - r * .45) / .55); f = K > .5 ? f * f : smoothstep(0., 1., f);                // blows away while you scroll; on phones it only gets faster
      d += vec2(-180. - z * 620., (s - .5) * 460. - 130.) * f; turn += f * (z - .5) * 5.;
      float p = clamp((N - r * .9) / 1.5, 0., 1.), w = pow(1. - p, 3.), g = w * (z > .5 ? 1.9 : -1.9);
      d += mat2(cos(g), sin(g), -sin(g), cos(g)) * vec2(-500. - z * 1000., (s - .5) * 1300.) * w;  // flies in
      a = smoothstep(0., .3, p); turn += w * (s - .5) * 9.;
      vec2 e = (q - .5) * b.zw * (1. - w * .5); e = mat2(cos(turn), sin(turn), -sin(turn), cos(turn)) * e;
      vec2 at = ((c + d + e) * F.x + F.yz) / R * 2. - 1.;
      gl_Position = vec4(at.x, -at.y, 0., 1.); v = (k.xy + q * b.zw) / A;
    }`)
  shader(gl.FRAGMENT_SHADER, `precision mediump float; varying vec2 v; varying float o, a; uniform sampler2D I; uniform vec3 L;
    void main() { vec4 t = texture2D(I, v); gl_FragColor = vec4(o > .5 ? L * max(t.r, max(t.g, t.b)) / .8 : t.rgb, t.a) * a; }`)
  gl.linkProgram(prog); if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) return still()
  gl.useProgram(prog)
  const bytes = Uint8Array.from(atob(s.d), c => c.charCodeAt(0)), u = new Uint16Array(bytes.buffer), buf = new Float32Array(s.n * 60)
  for (let i = 0, j = 0; i < s.n; i++) { const [x, y, w, h, au, av, kind] = u.subarray(i * 8), seed = Math.random()
    for (const [cx, cy] of [[0, 0], [1, 0], [0, 1], [0, 1], [1, 0], [1, 1]]) { buf.set([cx, cy, x, y, w, h, au, av, kind, seed], j); j += 10 } }
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, buf, gl.STATIC_DRAW)
  for (const [name, size, at] of [['q', 2, 0], ['b', 4, 2], ['k', 4, 6]]) { const l = gl.getAttribLocation(prog, name); gl.enableVertexAttribArray(l); gl.vertexAttribPointer(l, size, gl.FLOAT, false, 40, at * 4) }
  const U = n => gl.getUniformLocation(prog, n), un = Object.fromEntries([...'RAFPWTNSLK'].map(n => [n, U(n)]))
  gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); gl.uniform2f(un.A, s.w, s.h)

  let W, H, fit, from, to, gone = 0, time = 0, arrive = 0, prev = 0, visible = true, asked = 0, odd = 0
  const p = { x: 1500, y: 575, z: 0, tx: 1500, ty: 575, on: 0 }, wave = { x: 0, y: 0, t: -1 }
  const size = () => {
    W = art.clientWidth; H = art.clientHeight; const r = dots(), k = zoom(), top = art.getBoundingClientRect().top + scrollY
    cv.width = W * r; cv.height = H * r; gl.viewport(0, 0, cv.width, cv.height)
    // the same crop as the still picture has
    fit = phone() ? [k, (W - 990 * k) / 2 - 930 * k, (H - 990 * k) / 2 - 90 * k] : [k, W - 1920 * k, (H - 1080 * k) * .6];
    // where the page is scrolled to when the spots start to blow away, and when the last one has gone.
    // Phones have the text above the art, so there it starts later and goes on until the art has left the screen
    [from, to] = phone() ? [top - innerHeight * .3, top + H] : [H * .076, H * 1.026]; gl.uniform1f(un.K, phone() ? 1 : 0)
    fetchArt(); ask()
  }
  const ask = () => { asked ||= requestAnimationFrame(frame) }
  const frame = now => {
    asked = 0; if (!visible) { prev = 0; return }
    const dt = Math.min(.05, prev ? (now - prev) / 1000 : .016); prev = now; time += dt; arrive += dt
    const k = 1 - Math.exp(-dt * 10); p.x += (p.tx - p.x) * k; p.y += (p.ty - p.y) * k; p.z += (p.on - p.z) * (1 - Math.exp(-dt * 5))
    if (wave.t >= 0 && (wave.t += dt) > 3) wave.t = -1
    const was = gone; gone = Math.max(0, Math.min(1, (scrollY - from) / (to - from)))
    ask(); if (arrive > 3 && p.z < .02 && wave.t < 0 && gone === was && (odd ^= 1)) return   // half the frames while nothing much happens
    gl.uniform2f(un.R, W, H); gl.uniform3f(un.F, ...fit); gl.uniform3f(un.P, p.x, p.y, p.z); gl.uniform3f(un.W, wave.x, wave.y, wave.t)
    gl.uniform1f(un.T, time); gl.uniform1f(un.N, arrive); gl.uniform1f(un.S, gone)
    gl.clear(gl.COLOR_BUFFER_BIT); gl.drawArrays(gl.TRIANGLES, 0, s.n * 6)
  }
  const place = e => { const b = cv.getBoundingClientRect(); return [(e.clientX - b.left - fit[1]) / fit[0], (e.clientY - b.top - fit[2]) / fit[0]] }
  head.addEventListener('pointermove', e => { [p.tx, p.ty] = place(e); if (!p.on) { p.x = p.tx; p.y = p.ty } p.on = 1 }, { passive: true })
  head.addEventListener('pointerleave', () => p.on = 0)
  head.addEventListener('pointerdown', e => { if (!e.target.closest('a')) { [wave.x, wave.y] = place(e); wave.t = 0 } })
  paint = () => { const n = parseInt(getComputedStyle(root).getPropertyValue('--accent').trim().slice(1), 16); gl.uniform3f(un.L, (n >> 16) / 255, (n >> 8 & 255) / 255, (n & 255) / 255); ask() }
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture())
  for (const [a, b] of [['WRAP_S', 'CLAMP_TO_EDGE'], ['WRAP_T', 'CLAMP_TO_EDGE'], ['MIN_FILTER', 'LINEAR'], ['MAG_FILTER', 'LINEAR']]) gl.texParameteri(gl.TEXTURE_2D, gl['TEXTURE_' + a], gl[b])
  let shown = 0
  put = async s => {   // called once for each size that arrives
    const img = new Image(); img.src = s.i
    try { await img.decode() } catch { return shown || still() }
    if (s.s < shown) return   // a bigger one was faster
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img); cv.dataset.size = s.s
    if (shown) { shown = s.s; return ask() }
    shown = s.s; art.append(cv); root.classList.add('live'); size(); paint()
    const sharper = () => matchMedia(`(resolution: ${devicePixelRatio}dppx)`).addEventListener('change', () => { size(); sharper() }, { once: true }); sharper()   // moved to another screen
    const watch = new ResizeObserver(size); watch.observe(art); watch.observe(head); inView(head, y => { visible = y; y && ask() })
  }
  cv.addEventListener('webglcontextlost', () => { root.classList.remove('live'); still() }); put(s)
}
if (calm || navigator.connection?.saveData) still()
else if (art) { if (document.createElement('canvas').getContext('webgl')) fetchArt(); else still()
  after(2500, () => root.classList.contains('live') || still()) }

/* ---------- moods ---------- */
if ($('.stage')) { const box = $('.stage'), c = $('.cat', box), tabs = $$('.tabs button'); let own, shown
  const show = m => { box.dataset.on = m; mood(c, m); tabs.forEach(b => b.setAttribute('aria-pressed', b.dataset.m === m)) }
  tabs.forEach(b => b.addEventListener('click', () => { own = 1; show(b.dataset.m) }))
  inView(box, y => shown = y); once(box, () => box.classList.add('up'), '-140px 0px')
  if (!calm) { setInterval(() => { if (!own && shown) show(tabs[(tabs.findIndex(b => b.dataset.m === box.dataset.on) + 1) % tabs.length].dataset.m) }, 3600)
    setInterval(() => { if (shown && c.dataset.mood === 'looking' && performance.now() - mouse.at > 700) turn(c, Math.random() < .5 ? -8 : 8, 0) }, 650) }
}

/* ---------- the box ---------- */
if (!calm && $('.box')) { const b = $('.box'), play = () => { b.classList.remove('play'); b.getBoundingClientRect(); b.classList.add('play') }
  once(b, play); $('.crate').addEventListener('click', play) }

/* ---------- colours: the new one spreads from the dot you picked ---------- */
{ const now = getComputedStyle(root).getPropertyValue('--accent').trim(), dot = $$('.dots label').find(l => l.style.getPropertyValue('--d') === now); if (dot) $('input', dot).checked = true }
$$('.dots input').forEach(i => i.addEventListener('change', () => {
  const set = () => { const d = getComputedStyle(i.parentElement).getPropertyValue('--d').trim(); root.style.setProperty('--accent', d); paint(); try { sessionStorage.accent = d } catch {} }
  if (calm || !document.startViewTransition) return set()
  const b = i.parentElement.getBoundingClientRect(), x = b.left + b.width / 2, y = b.top + b.height / 2
  const r = Math.hypot(Math.max(x, innerWidth - x), Math.max(y, innerHeight - y))
  root.classList.add('spread'); const t = document.startViewTransition(set); t.finished.finally(() => root.classList.remove('spread'))
  t.ready.then(() => root.animate({ clipPath: [`circle(0 at ${x}px ${y}px)`, `circle(${r}px at ${x}px ${y}px)`] },
    { duration: 750, easing: 'cubic-bezier(.3,.6,.2,1)', pseudoElement: '::view-transition-new(root)' })).catch(() => {})
}))

/* ---------- a bad update, and going back ---------- */
if ($('.undo')) { const s = $('.undo'), c = $('.cat', s), btn = $('button', s), word = $('.how', s), D = 2300
  const go = (el, frames) => { const a = $(el, s).animate(frames, { duration: D, fill: 'both' }); a.pause(); return a }
  const film = [
    go('.mug', [{ transform: 'none' }, { transform: 'none', offset: .1, easing: 'ease-out' }, { transform: 'translate(9px,0)', offset: .15 }, { transform: 'translate(9px,0)', offset: .27, easing: 'ease-out' },
      { transform: 'translate(20px,0)', offset: .32 }, { transform: 'translate(20px,0)', offset: .45, easing: 'ease-in' }, { transform: 'translate(62px,0) rotate(16deg)', offset: .55 },
      { transform: 'translate(84px,14px) rotate(58deg)', offset: .6, easing: 'ease-in' }, { transform: 'translate(104px,122px) rotate(190deg)', offset: .75, opacity: 1 }, { transform: 'translate(104px,122px) rotate(190deg)', offset: .751, opacity: 0 }, { transform: 'translate(104px,122px) rotate(190deg)', opacity: 0 }]),
    go('.paw', [{ transform: 'none' }, { transform: 'none', offset: .08, easing: 'ease-out' }, { transform: 'translate(9px,0)', offset: .15 }, { transform: 'translate(-8px,-4px)', offset: .21 }, { transform: 'translate(9px,0)', offset: .27, easing: 'ease-out' },
      { transform: 'translate(20px,0)', offset: .32 }, { transform: 'translate(4px,-4px)', offset: .39 }, { transform: 'translate(20px,0)', offset: .45, easing: 'ease-in' }, { transform: 'translate(62px,0)', offset: .55, easing: 'ease-in-out' }, { transform: 'none', offset: .8 }, { transform: 'none' }]),
    ...$$('.bits path', s).map((b, i) => { const x = [-58, -22, 20, 62][i], a = [-80, 40, -35, 110][i], a2 = go(`.bits path:nth-child(${i + 1})`, [{ opacity: 0, transform: 'none' }, { opacity: 0, transform: 'none', offset: .75 }, { opacity: 1, transform: 'none', offset: .752, easing: 'ease-out' },
      { opacity: 1, transform: `translate(${x * .6}px,-34px) rotate(${a * .6}deg)`, offset: .84, easing: 'ease-in' }, { opacity: 1, transform: `translate(${x}px,0) rotate(${a}deg)`, offset: .93 }, { opacity: 1, transform: `translate(${x}px,0) rotate(${a}deg)` }]); return a2 })]
  let broken = false, busy = false
  const run = back => {
    if (busy) return; busy = true; broken = !back; mood(c, 'awake'); btn.disabled = true
    film.forEach(a => { a.playbackRate = back ? -1.5 : 1; calm ? a.finish() : a.play() })
    const eyes = setInterval(() => { const m = $('.mug', s).getBoundingClientRect(); look(c, m.left + m.width / 2, m.top + m.height / 2) }, 60)
    film[0].finished.then(() => { clearInterval(eyes); busy = false; btn.disabled = false; turn(c, 0, 0); mood(c, back ? 'happy' : 'curious')
      btn.textContent = back ? 'Try another update' : 'Go back'; word.textContent = back ? 'Good as new.' : 'Oh no. That update broke something.' })
  }
  btn.addEventListener('click', () => run(broken)); once($('.scene', s), () => run(false), '-180px 0px')
}

/* ---------- laser ---------- */
if ($('.games')) { const s = $('.games'), dot = $('.laser', s), c = $('.cat', s); let on, inside, x = 0, y = 0, t = 0
  const step = () => {
    if (!on) return; const w = s.clientWidth, h = s.clientHeight; t += .016
    const gx = inside ? inside[0] : w * (.5 + .4 * Math.sin(t * .83)), gy = inside ? inside[1] : h * (.42 + .3 * Math.sin(t * 1.9 + 1))
    x += (gx - x) * (inside ? .35 : .06); y += (gy - y) * (inside ? .35 : .06); dot.style.transform = `translate(${x}px,${y}px)`
    const b = s.getBoundingClientRect(); look(c, b.left + x, b.top + y); requestAnimationFrame(step)
  }
  s.addEventListener('pointermove', e => { const b = s.getBoundingClientRect(); inside = [e.clientX - b.left, e.clientY - b.top] }, { passive: true })
  s.addEventListener('pointerleave', () => inside = null); s.addEventListener('pointerdown', () => hop(c))
  if (!calm) inView(s, v => { if (v && !on) { on = true; step() } on = v })
}

/* ---------- apps: the same sum as in the installer, and a cat that eats them ---------- */
if ($('.pick')) { const s = $('#apps'), ticks = $$('input', s), out = $('.total b', s), text = $('.sumtext', s), c = $('.cat', s), BASE = 4200; let at = 4.9, timer
  const gb = mb => mb < 1000 ? mb + ' MB' : (mb / 1000).toFixed(1) + ' GB'
  const add = fed => {
    const on = ticks.filter(t => t.checked), mb = on.reduce((n, t) => n + +t.dataset.mb, 0), all = (BASE + mb) / 1000
    text.textContent = `${on.length} apps ticked, up to ${gb(mb)}.` + (all > 15 ? ' That is a lot: the installer warns above 15 GB.' : '')
    s.style.setProperty('--fat', Math.min(1.7, 1 + Math.max(0, all - 4.9) / 24).toFixed(3))
    const from = at, start = performance.now(), move = now => { const k = calm ? 1 : Math.min(1, (now - start) / 450); at = from + (all - from) * (1 - (1 - k) ** 3); out.textContent = at.toFixed(1); if (k < 1) requestAnimationFrame(move) }
    requestAnimationFrame(move); clearTimeout(timer)
    if (fed) { mood(c, 'happy'); hop(c); timer = after(900, () => mood(c, all > 15 ? 'asleep' : 'awake')) }
  }
  ticks.forEach(t => t.addEventListener('change', () => add(true))); add()
}

/* ---------- the cats at the top of the other pages ---------- */
if (!calm) { const c = $('.trick [data-mood=looking]'); if (c) setInterval(() => { if (seen.has(c) && performance.now() - mouse.at > 900) turn(c, Math.random() < .5 ? -8 : 8, 0) }, 750) }
if ($('.key')) { const c = $('.trick .cat'), keys = $$('.key'), press = (k, on) => { k.classList.toggle('down', on); if (on) { const b = k.getBoundingClientRect(); look(c, b.left + b.width / 2, b.top + 200) } }
  for (const [name, on] of [['keydown', true], ['keyup', false]]) addEventListener(name, e => { const k = keys.find(k => k.dataset.k === e.key.toLowerCase()); if (k) press(k, on) })
  if (!calm) setInterval(() => { if (!seen.has(c) || performance.now() - mouse.at < 900) return; const k = keys[Math.random() * keys.length | 0]; press(k, true); after(130, () => press(k, false)) }, 420) }

/* ---------- guides: the part you are reading ---------- */
{ const links = $$('.toc a'), heads = links.map(a => document.getElementById(a.hash.slice(1))); let wait
  if (innerWidth <= 900) $('.toc')?.removeAttribute('open')
  const mark = () => { wait = 0; const at = Math.max(0, heads.findLastIndex(h => h.getBoundingClientRect().top < innerHeight * .3)); links.forEach((a, i) => a.classList.toggle('here', i === at)) }
  if (links.length) { addEventListener('scroll', () => { wait ||= requestAnimationFrame(mark) }, { passive: true }); mark() } }

/* ---------- petting ---------- */
if ($('.pet')) { const b = $('.pet'), c = $('.cat', b), word = $('.purr'), rest = c.dataset.mood; let n = 0, timer
  b.addEventListener('click', e => {
    mood(c, 'happy'); clearTimeout(timer); timer = after(2600, () => { mood(c, rest); c.classList.remove('purring') })
    if (word) word.textContent = 'Pu' + 'r'.repeat(Math.min(28, 3 + n++ * 2)) + '.'
    if (calm) return
    c.classList.add('purring'); navigator.vibrate?.([30, 40, 30, 40, 30, 40, 30])
    const r = b.getBoundingClientRect(), h = document.createElement('i'); h.className = 'heart'
    h.style.left = (e.detail ? e.clientX - r.left : r.width / 2) + 'px'; h.style.top = (e.detail ? e.clientY - r.top : 40) + 'px'; h.style.setProperty('--to', (Math.random() * 80 - 40) + 'px')
    b.append(h); after(1300, () => h.remove())
  })
}
})()
