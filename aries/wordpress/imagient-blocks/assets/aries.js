/*
 * Imagient Blocks — front-end runtime (Imagient · https://imagient.ro)
 *
 * Starts whatever is on the page: the Aries hero, the company scene, figure tiles, service cards, decorative
 * ribbons and the per-block animations (data-anim). GSAP + ScrollTrigger drive every scroll effect, Lenis
 * smooths the scroll. Setup below the first screen runs in idle slices so the page stays responsive while it
 * loads; ribbons redraw only while visible, and all drawing is batched on the GSAP ticker.
 */
// started by the guard printed in the page's head (imagient-blocks.php) once every script it needs has arrived
// Contact Form 7: once a form is sent, the page in its hidden field "redirect" (the thank-you page), if it has one
document.addEventListener('wpcf7mailsent', e => {
  const r = e.target && e.target.querySelector('input[name="redirect"]');
  if (r && r.value) location.href = r.value;
});
window.__igRun = () => {
  if (window.__igRan) return;
  window.__igRan = true;
  const $ = (s, c = document) => c.querySelector(s);
  const $$ = (s, c = document) => [...c.querySelectorAll(s)];
  const clamp01 = v => v < 0 ? 0 : v > 1 ? 1 : v;
  const f1 = v => (Math.round(v * 10) / 10).toString();
  const root = document.documentElement;
  const DATA = window.ARIES_SHAPES;
  if (!DATA) { root.classList.remove('pre'); return; }
  const RIB = DATA.ribbons;

  // polygon for a band between two edges, visible between fractions q0..q1 of its length (left to right)
  function bandD(xs, t, b, q1, dyT, dyB, q0 = 0) {
    const n = xs.length;
    q0 = clamp01(q0); q1 = clamp01(q1);
    if (q1 - q0 <= 0.0005) return 'M0 0Z';
    const span = xs[n - 1] - xs[0], xa = xs[0] + span * q0, xb = xs[0] + span * q1;
    const T = [], B = [];
    const at = (x, k, arr) => arr[k - 1] + (arr[k] - arr[k - 1]) * (x - xs[k - 1]) / (xs[k] - xs[k - 1]);
    let k = 0;
    while (k < n && xs[k] < xa) k++;
    if (k > 0 && k < n && xs[k] > xa) { T.push(f1(xa) + ' ' + f1(at(xa, k, t) + dyT)); B.push(f1(xa) + ' ' + f1(at(xa, k, b) + dyB)); }
    for (; k < n && xs[k] <= xb; k++) { T.push(f1(xs[k]) + ' ' + f1(t[k] + dyT)); B.push(f1(xs[k]) + ' ' + f1(b[k] + dyB)); }
    if (k < n && k > 0) { T.push(f1(xb) + ' ' + f1(at(xb, k, t) + dyT)); B.push(f1(xb) + ' ' + f1(at(xb, k, b) + dyB)); }
    if (T.length < 2) return 'M0 0Z';
    return 'M' + T.join('L') + 'L' + B.reverse().join('L') + 'Z';
  }

  /* ---------------- ribbons ----------------
     Every shape is scaled to the same width (the design files differ), so one ribbon can flow through several
     shapes. The SVG covers its whole box: shapes are never cut by a box, only by the screen. */
  const NS = 'http://www.w3.org/2000/svg';
  let uid = 0;
  class Ribbons {
    constructor(svg, keys, o = {}) {
      this.svg = svg; this.keys = keys.filter(k => RIB[k]);
      if (!this.keys.length) this.keys = ['group'];
      this.fill = o.fill || 0; this.over = o.over || 1; this.ay = o.ay || 0.5; this.place = o.place || null; this.rel = o.rel || null;
      this.fromEnd = !!o.fromEnd;   // a ribbon mirrored in CSS: drawn from its end, so on screen it still comes in from the left
      this.thickFn = o.thick || null; this.k = 1; this.thk = {};   // bands made thicker than drawn (a function of the screen)
      this.SW = Math.min(...this.keys.map(k => RIB[k].w));
      this.f = {}; let span = 0;
      this.keys.forEach(k => { const s = RIB[k], f = this.SW / s.w; this.f[k] = f; span = Math.max(span, (Math.max(...s.lo.b) - Math.min(...s.up.t)) * f); });
      this.span = span + 12;
      this.st = { q: 1, pan: 0.5, m: 0, mx: 0 };
      const id = 'rb' + (uid++);
      const mk = (tag, attrs, parent) => { const e = document.createElementNS(NS, tag); for (const a in attrs) e.setAttribute(a, attrs[a]); parent.appendChild(e); return e; };
      const defs = mk('defs', {}, svg);
      this.defs = defs;
      const grad = (gid, g) => { const e = mk('linearGradient', { id: gid, gradientUnits: 'userSpaceOnUse', x1: g.c[0], y1: g.c[1], x2: g.c[2], y2: g.c[3] }, defs); g.s.forEach(([off, a]) => mk('stop', { offset: off, 'stop-color': '#fff', 'stop-opacity': a }, e)); };
      this.gid = id;
      [...new Set(this.keys)].forEach(k => { grad(id + k + 'u', RIB[k].gu); grad(id + k + 'l', RIB[k].gl); });
      this.ga = mk('g', {}, svg); this.gb = mk('g', {}, svg);
      this.pu = mk('path', { d: 'M0 0Z' }, this.ga); this.pl = mk('path', { d: 'M0 0Z' }, this.ga);
      this.pu2 = mk('path', { d: 'M0 0Z' }, this.gb); this.pl2 = mk('path', { d: 'M0 0Z' }, this.gb);
      [this.pu, this.pl, this.pu2, this.pl2].forEach(p => this.fader(p, mk));
      svg.setAttribute('preserveAspectRatio', 'xMidYMid slice');
    }
    // a band that is being drawn in or leaving has soft ends instead of a straight cut: a mask whose gradient runs
    // along the band, clear where the band is cut and opaque a little further in
    fader(path, mk) {
      const id = 'rf' + (uid++), big = { x: -1e4, y: -1e4, width: 3e4, height: 3e4 };
      const g = mk('linearGradient', { id: id + 'g', gradientUnits: 'userSpaceOnUse', x1: 0, y1: 0, x2: 1, y2: 0 }, this.defs);
      path._fs = [0, 0, 1, 1, 0, 0].map(a => mk('stop', { offset: 0, 'stop-color': '#fff', 'stop-opacity': a }, g));
      path._fg = g;
      const m = mk('mask', Object.assign({ id, maskUnits: 'userSpaceOnUse' }, big), this.defs);
      mk('rect', Object.assign({ fill: `url(#${id}g)` }, big), m);
      path.setAttribute('mask', `url(#${id})`);
    }
    fade(path, xs, a, b) {
      // a, b: where the band starts and ends, as fractions of its length; the soft end grows to 20 % of it
      const F = 0.2, x0 = xs[0], x1 = xs[xs.length - 1];
      let tb = a + Math.min(F, a), tc = b - Math.min(F, 1 - b);
      if (tb > tc) tb = tc = (tb + tc) / 2;
      const off = [0, a, tb, tc, b, 1];
      path._fg.setAttribute('x1', f1(x0)); path._fg.setAttribute('x2', f1(x1));
      path._fs.forEach((st, i) => st.setAttribute('offset', off[i].toFixed(4)));
    }
    layout() {
      const r = this.svg.getBoundingClientRect();
      if (!r.width || !r.height) return;
      this.W = r.width; this.H = r.height;
      if (this.rel) this.place = this.rel(this.W, this.H);
      const k = this.thickFn ? this.thickFn() : 1;
      if (k !== this.k) { this.k = k; this.thk = {}; }
      this.s = this.place ? this.place.w * this.W / this.SW : Math.max(this.W * this.over / this.SW, (this.H * this.fill) / this.span);
      this.vbW = this.W / this.s; this.vbH = this.H / this.s;
      request(this);
    }
    // the shape with both bands k times as thick, each grown outwards from the line where they meet, so the ribbon
    // keeps its course and its place
    shape(key) {
      const sp = RIB[key];
      if (this.k === 1) return sp;
      if (this.thk[key]) return this.thk[key];
      const k = this.k, ux = sp.up.x, seam = sp.up.b, n = ux.length;
      const at = x => { if (x <= ux[0]) return seam[0]; if (x >= ux[n - 1]) return seam[n - 1]; let i = 1; while (ux[i] < x) i++; return seam[i - 1] + (seam[i] - seam[i - 1]) * (x - ux[i - 1]) / (ux[i] - ux[i - 1]); };
      const lm = sp.lo.x.map(at);
      return (this.thk[key] = Object.assign({}, sp, {
        up: { x: ux, t: sp.up.t.map((v, i) => seam[i] + (v - seam[i]) * k), b: seam },
        lo: { x: sp.lo.x, t: sp.lo.t.map((v, i) => lm[i] + (v - lm[i]) * k), b: sp.lo.b.map((v, i) => lm[i] + (v - lm[i]) * k) },
      }));
    }
    pair(key, q0, q1, g, pl, pu) {
      const sp = this.shape(key);
      if (g._k !== key) { g._k = key; g.setAttribute('transform', `scale(${this.f[key].toFixed(5)})`); pl.setAttribute('fill', `url(#${this.gid}${key}l)`); pu.setAttribute('fill', `url(#${this.gid}${key}u)`); }
      const lo0 = q0 <= 0 ? 0 : clamp01(q0 * 1.08), up0 = q0 <= 0 ? 0 : clamp01(q0 * 1.12 - 0.12);
      const lo1 = clamp01(q1 * 1.08), up1 = clamp01(q1 * 1.12 - 0.12);
      pl.setAttribute('d', bandD(sp.lo.x, sp.lo.t, sp.lo.b, lo1, 0, 0, lo0));
      pu.setAttribute('d', bandD(sp.up.x, sp.up.t, sp.up.b, up1, 0, 0, up0));
      this.fade(pl, sp.lo.x, lo0, lo1); this.fade(pu, sp.up.x, up0, up1);
    }
    render() {
      if (!this.s) return;
      if (!this.vis) { this.stale = true; return; }
      this.stale = false;
      const st = this.st, last = this.keys.length - 1, P = this.place;
      // ays: one vertical position per shape (the company scene), blended as the ribbon flows between them
      let ay = this.ay;
      if (this.ays) { const k = Math.max(0, Math.min(st.m, this.ays.length - 1)), i0 = Math.floor(k), i1 = Math.min(i0 + 1, this.ays.length - 1); ay = this.ays[i0] + (this.ays[i1] - this.ays[i0]) * (k - i0); }
      const vbX = P ? -P.x * this.vbW : (this.SW - this.vbW) * clamp01(st.pan + st.mx), vbY = P ? -P.y * this.vbH : -this.vbH * ay;
      this.svg.setAttribute('viewBox', `${f1(vbX)} ${f1(vbY)} ${f1(this.vbW)} ${f1(this.vbH)}`);
      const m = Math.max(0, Math.min(st.m, last));
      const i = Math.min(Math.floor(m), last), t = m - i;
      const ease = v => { v = clamp01(v); return v * v * (3 - 2 * v); };
      if (t < 0.001 || i >= last) {
        if (this.fromEnd) this.pair(this.keys[i], 1 - st.q, 1, this.ga, this.pl, this.pu); else this.pair(this.keys[i], 0, st.q, this.ga, this.pl, this.pu);
        this.pl2.setAttribute('d', 'M0 0Z'); this.pu2.setAttribute('d', 'M0 0Z');
      } else {
        // the current shape leaves to the right while the next one is drawn in behind it
        this.pair(this.keys[i], ease(t / 0.86), 1, this.ga, this.pl, this.pu);
        this.pair(this.keys[i + 1], 0, ease((t - 0.14) / 0.86), this.gb, this.pl2, this.pu2);
      }
    }
  }

  let request = c => c.render();

  /* ---------------- hero: the frame (two bands closed by a bar at each end) with the photo inside ---------------- */
  // Drawn in artboard units (FR.w × FR.h). The space between the bars (FR.bars) is the 1920 px screen: up to 1920 the
  // frame spans the screen and the bars sit just outside it; wider screens keep the 1920 size, centred, bars in view.
  const FR = DATA.frame;
  const heroEl = FR ? $('#hero.hero') : null;
  const hero = heroEl ? {
    el: heroEl, stage: $('.hero-stage', heroEl), svg: $('#heroSvg'), slot: $('#heroSlot'), top: $('#hTop'), bot: $('#hBot'),
    topG: $('#hTopG'), botG: $('#hBotG'), brL: $('#hBridgeL'), brR: $('#hBridgeR'), cutT: $('#hCutT'), cutB: $('#hCutB'), region: $('#hRegion'), zoom: $('#hZoom'), photo: $('#hPhoto'), wrap: $('#hImgWrap'),
    img: $('#hImg'), src: $('#heroSrc'),
    st: { dT: 1, dB: 1, io: 1, zi: 1, eT: 0, eB: 0, z: 1, p: 0, ld: 0 }, IMG: { w: 1500, h: 1020 }
  } : null;
  const yAt = (xs, ys, x) => { let k = 1; while (k < xs.length - 1 && xs[k] < x) k++; return ys[k - 1] + (ys[k] - ys[k - 1]) * (x - xs[k - 1]) / (xs[k] - xs[k - 1]); };
  const isLand = () => matchMedia('(min-aspect-ratio: 1/1) and (min-width: 760px)').matches;
  // the photo's subjects, in its pixels (1500 × 1020): the truck, the ship and the railway (a train along most of it)
  const SUBJ = { truck: [930, 330, 1050, 372], ship: [640, 505, 862, 560] }, RAIL = [380, 1490, 742, 790];
  // where the scrolled photo settles: the point P of the photo at the screen's centre and the scale s (units per pixel)
  // that cover the screen (hw × hh, half sizes) at rotation r (degrees); the smallest s that keeps every subject in view
  // with a margin, or, where none can, the placement that comes closest
  function endCamera(hw, hh, r, Hp) {
    const R = r * Math.PI / 180, c = Math.cos(R), n = Math.sin(R), sy = Hp / 1020;
    const toScreen = (P, k, x, y) => { const dx = x - P[0], dy = y * sy - P[1]; return [(dx * c - dy * n) * k, (dx * n + dy * c) * k]; };
    let best = null;
    for (let px = 420; px <= 1080; px += 12) for (let py = Hp * 0.3; py <= Hp * 0.7; py += Hp / 100) {
      let k = 0;
      [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(([a, b]) => {
        const vx = (a * hw * c + b * hh * n), vy = (-a * hw * n + b * hh * c);   // the screen corner in photo directions
        k = Math.max(k, vx > 0 ? vx / (1500 - px) : -vx / px, vy > 0 ? vy / (Hp - py) : -vy / py);
      });
      k *= 1.03;
      const P = [px, py], rx = Math.min(Math.max(px, RAIL[0] + 90), RAIL[1] - 90);
      const boxes = [SUBJ.truck, SUBJ.ship, [rx - 90, RAIL[2], rx + 90, RAIL[3]]];
      let slack = Infinity;
      boxes.forEach(([x0, y0, x1, y1]) => [[x0, y0], [x1, y0], [x0, y1], [x1, y1]].forEach(([x, y]) => {
        const [X, Y] = toScreen(P, k, x, y); slack = Math.min(slack, (hw - Math.abs(X)) / hw, (hh - Math.abs(Y)) / hh); }));
      const score = slack >= 0.06 ? 1000 - k : slack;
      if (!best || score > best.score) best = { score, P, s: k };
    }
    return { P: best.P, s: best.s };
  }
  // how much the photo must grow, along the scroll (k: 0 → 1), to keep covering all that shows between the parting
  // bands on the screen: sampled once per layout, then made to only ever grow, and smoothed, so the photo eases
  // larger instead of jumping when the bands uncover more of it
  function heroCoverage(Hp) {
    const N = 48, out = [], A = FR.a, B = FR.b, c0 = hero.cam0, c1 = hero.cam1, [sx, sy] = hero.S0;
    for (let j = 0; j <= N; j++) {
      const k = j / N, L = (a, b) => a + (b - a) * k, z = 1 + (hero.zEnd - 1) * k, eT = hero.eTmax * k, eB = hero.eBmax * k;
      const C = [L(c0.C[0], c1.C[0]), L(c0.C[1], c1.C[1])], P = [L(c0.P[0], c1.P[0]), L(c0.P[1], c1.P[1])], s0 = L(c0.s, c1.s);
      const R = L(c0.r, c1.r) * Math.PI / 180, co = Math.cos(R), si = Math.sin(R);
      const hw = hero.scrH[0] / z + 6, hh = hero.scrH[1] / z + 6;
      let need = s0;
      for (let i = 0; i <= 64; i++) {
        const x = sx - hw + 2 * hw * i / 64;
        // only the window between the bars holds the photo (a screen wider than 1920 also shows the page beyond them)
        if (x < FR.bars[0] || x > FR.bars[1]) continue;
        const y0 = Math.max(sy - hh, yAt(A.x, A.b, x) + eT - 5), y1 = Math.min(sy + hh, yAt(B.x, B.t, x) + eB + 5);
        if (y1 <= y0) continue;
        [y0, y1].forEach(y => { const dx = x - C[0], dy = y - C[1], u = dx * co + dy * si, v = -dx * si + dy * co;
          need = Math.max(need, u > 0 ? u / (1500 - P[0]) : -u / P[0], v > 0 ? v / (Hp - P[1]) : -v / P[1]); });
      }
      out.push(need > s0 * 1.0001 ? need * 1.03 / s0 : 1);   // at rest (nothing to cover beyond the frame): as designed
    }
    for (let j = 1; j <= N; j++) out[j] = Math.max(out[j], out[j - 1]);                       // only ever grows
    // smoothed with a window looking ahead: on a curve that only grows that stays at or above the need, without steps
    return out.map((v, j) => { let a = 0; for (let d = 0; d <= 6; d++) a += out[Math.min(N, j + d)]; return a / 7; });
  }
  function heroLayout() {
    if (!hero) return;
    const H = hero.stage.getBoundingClientRect(), S = hero.slot.getBoundingClientRect();
    if (!H.width || !S.height) return;
    const land = isLand(), A = FR.a, B = FR.b;
    // portrait: the photo a little smaller and further right, so the train, the ship and the truck all show in the part
    // of the window a phone sees (fitted on the frame; the designed placement is for landscape)
    const ph = land ? FR.photo : Object.assign({}, FR.photo, { k: 1.27, cx: 895, cy: 460 });
    // landscape: the slot is FR.h units tall (CSS), the middle between the bars at the screen's centre.
    // portrait: PORTRAIT_W units across the screen from PORTRAIT_X (the whole curve, the peak and the start of the
    // diagonal with the truck), centred in the slot's height
    const PORTRAIT_W = 1220, PORTRAIT_X = 300;   // width: same as the slot's height in CSS (portrait)
    const u = land ? S.height / FR.h : Math.min(S.height / FR.h, S.width / PORTRAIT_W);
    const vbX = land ? (FR.bars[0] + FR.bars[1]) / 2 - (S.left - H.left + S.width / 2) / u : PORTRAIT_X - (S.left - H.left) / u;
    const vbY = -(S.top - H.top + (land ? 0 : (S.height - FR.h * u) / 2)) / u;
    const vbW = H.width / u, vbH = H.height / u;
    hero.vb = [vbX, vbY, vbW, vbH];
    hero.svg.setAttribute('viewBox', `${f1(vbX)} ${f1(vbY)} ${f1(vbW)} ${f1(vbH)}`);
    // the screen while the hero is pinned and its centre (the zoom origin): a landscape hero taller than the screen pins
    // at its bottom; a phone's stage fills the large viewport (toolbars hidden), all of which can show
    const tallPin = land && H.height > innerHeight + 4;
    const sh = (tallPin ? innerHeight : H.height) / u, sy = tallPin ? vbY + vbH - sh : vbY;
    const scr = [vbX, sy, vbW, sh];
    hero.S0 = [vbX + vbW / 2, sy + sh / 2];
    // the photo in its own pixels (1500 wide): at rest at its designed place and size (k: units per pixel), rotated with
    // the bands; larger only if a different photo would leave a corner of the frame uncovered
    const Hp = 1500 * hero.IMG.h / hero.IMG.w;
    const rot = ph.rot * Math.PI / 180, RC = Math.cos(rot), RS = Math.sin(rot);
    const uv = (x, y) => { const dx = x - ph.cx, dy = y - ph.cy; return [Math.abs(dx * RC + dy * RS), Math.abs(-dx * RS + dy * RC)]; };
    let iw = 1500 * ph.k, ih = iw * Hp / 1500, grow = 1;
    const edgePts = [];
    A.x.forEach((x, i) => edgePts.push([x, A.b[i]])); B.x.forEach((x, i) => edgePts.push([x, B.t[i]]));
    // only the part of the window on screen has to be covered
    edgePts.filter(([x]) => x >= vbX - 20 && x <= vbX + vbW + 20).forEach(([x, y]) => { const [p, q] = uv(x, y); grow = Math.max(grow, 2.02 * p / iw, 2.02 * q / ih); });
    hero.img.setAttribute('x', 0); hero.img.setAttribute('y', 0);
    hero.img.setAttribute('width', 1500); hero.img.setAttribute('height', f1(Hp));
    hero.cam0 = { C: [ph.cx, ph.cy], r: ph.rot, s: ph.k * grow, P: [750, Hp / 2] };
    hero.Hp = Hp;
    // scrolled: the frame grows from the screen's centre, the bands leave it at the top and bottom
    hero.zEnd = Math.max(1.12, scr[2] / (FR.bars[1] - FR.bars[0]) * 1.04);
    hero.scrH = [scr[2] / 2, scr[3] / 2];
    const [cx, cy] = hero.S0, hw = scr[2] / 2 / hero.zEnd, hh = scr[3] / 2 / hero.zEnd;
    const xsIn = Array.from({ length: 41 }, (_, i) => cx - hw + 2 * hw * i / 40);
    hero.eTmax = (cy - hh - 40) - Math.max(...xsIn.map(x => yAt(A.x, A.b, x)));
    hero.eBmax = (cy + hh + 40) - Math.min(...xsIn.map(x => yAt(B.x, B.t, x)));
    // ... and the photo settles. On phones it is straightened a little, so the road with the truck, the river with the
    // ship and the railway all show (the meaning of the cover: every mode of transport), as little enlarged as can be
    // wide screens: it keeps its angle and grows from the screen's centre (the render makes it cover the screen);
    // phones: it settles straightened, framed so all three show
    if (land) {
      const c0 = hero.cam0, R0 = c0.r * Math.PI / 180, dx = cx - c0.C[0], dy = cy - c0.C[1];
      const P = [c0.P[0] + (dx * Math.cos(R0) + dy * Math.sin(R0)) / c0.s, c0.P[1] + (-dx * Math.sin(R0) + dy * Math.cos(R0)) / c0.s];
      hero.cam1 = { C: [cx, cy], r: c0.r, s: c0.s, P };
    } else hero.cam1 = Object.assign({ C: [cx, cy], r: ph.rot * 0.38 }, endCamera(hw, hh, ph.rot * 0.38, Hp));
    hero.cov = heroCoverage(Hp);
    heroRender();
  }
  // the designer's outline, exactly as drawn, split along the middle of its window into an upper and a lower half
  // (the halves overlap by a unit, so no seam shows where they meet); q: how much of each half is drawn, left to right
  const MX = FR ? FR.mid.map(p => p[0]) : [], MY = FR ? FR.mid.map(p => p[1]) : [];
  function halfCut(q, up) {
    const xr = MX[0] + (MX[MX.length - 1] - MX[0]) * clamp01(q);
    if (q <= 0.0005) return 'M0 0Z';
    const off = up ? 0.6 : -0.6, far = up ? -4000 : 5000, pts = [];
    pts.push(`${f1(xr)} ${f1(yAt(MX, MY, xr) + off)}`);
    for (let i = MX.length - 1; i >= 0; i--) if (MX[i] < xr) pts.push(`${f1(MX[i])} ${f1(MY[i] + off)}`);
    return `M${f1(MX[0])} ${far}L${f1(xr)} ${far}L` + pts.join('L') + 'Z';
  }
  function heroRender() {
    if (!hero || !hero.vb) return;
    const st = hero.st, A = FR.a, B = FR.b, e = hero;
    if (!e.top._d) { e.top.setAttribute('d', FR.path); e.bot.setAttribute('d', FR.path); e.top._d = 1; }
    e.cutT.setAttribute('d', halfCut(st.dT, true)); e.cutB.setAttribute('d', halfCut(st.dB, false));
    e.topG.setAttribute('transform', `translate(0 ${f1(st.eT)})`); e.botG.setAttribute('transform', `translate(0 ${f1(st.eB)})`);
    // as the halves part, each bar stretches between them (the bars are upright, so this is exact): the frame stays
    // one piece instead of breaking at the bars
    const yl = yAt(MX, MY, FR.bars[0] / 2), yr = yAt(MX, MY, (FR.bars[1] + FR.w) / 2), open = st.eB - st.eT > 0.5;
    // exactly on the bars' edges in the designer's path (left 0–44, right 1964–2008): a bridge any wider shows a step
    e.brL.setAttribute('d', open && st.dT > 0.02 ? `M0 ${f1(yl + st.eT - 1)}H44V${f1(yl + st.eB + 1)}H0Z` : 'M0 0Z');
    e.brR.setAttribute('d', open && st.dB > 0.999 ? `M1964 ${f1(yr + st.eT - 1)}H2008V${f1(yr + st.eB + 1)}H1964Z` : 'M0 0Z');
    // the photo shows inside the frame: under band a, over band b, between the bars
    // the window between the bands (they part on scroll), reaching a few units under them and the bars so no hairline
    // of page shows at its edges
    const G = 4, n = A.x.length - 1, m = B.x.length - 1;
    const top = A.x.map((x, k) => f1(x) + ' ' + f1(A.b[k] - G + st.eT));
    const bot = B.x.map((x, k) => f1(x) + ' ' + f1(B.t[k] + G + st.eB)).reverse();
    e.region.setAttribute('d', `M${f1(A.x[0] - G)} ${f1(A.b[0] - G + st.eT)}L` + top.join('L') + `L${f1(A.x[n] + G)} ${f1(A.b[n] - G + st.eT)}L${f1(B.x[m] + G)} ${f1(B.t[m] + G + st.eB)}L` + bot.join('L') + `L${f1(B.x[0] - G)} ${f1(B.t[0] + G + st.eB)}Z`);
    const [cx, cy] = e.S0, about = k => `translate(${f1(cx)} ${f1(cy)}) scale(${k.toFixed(4)}) translate(${f1(-cx)} ${f1(-cy)})`;
    e.zoom.setAttribute('transform', about(st.z));
    e.photo.setAttribute('transform', about(st.zi));
    // the photo moves from its place in the frame to where it settles on the screen (st.p: 0 → 1)
    const c0 = e.cam0, c1 = e.cam1 || c0, t = st.p, L = (a, b) => a + (b - a) * t;
    const C = [L(c0.C[0], c1.C[0]), L(c0.C[1], c1.C[1])], r = L(c0.r, c1.r), P = [L(c0.P[0], c1.P[0]), L(c0.P[1], c1.P[1])];
    let sc = L(c0.s, c1.s);
    // on the way it grows as the precomputed, smooth coverage curve says (heroCoverage)
    if (e.cov) { const q = clamp01(t) * (e.cov.length - 1), i = Math.min(Math.floor(q), e.cov.length - 2); sc *= e.cov[i] + (e.cov[i + 1] - e.cov[i]) * (q - i); }
    e.img.setAttribute('transform', `translate(${f1(C[0])} ${f1(C[1])}) rotate(${r.toFixed(3)}) scale(${sc.toFixed(5)}) translate(${f1(-P[0])} ${f1(-P[1])})`);
    e.wrap.style.opacity = st.io * st.ld;
  }

  if (hero && hero.src) {
    // the photo the browser chose from the srcset (format and size), already loading
    // once, when it has loaded (before that the <picture> may not have picked its source yet: setting the WebP first
    // and the AVIF later downloaded the photo twice and swapped it in view); then it fades in
    const useSrc = () => {
      if (hero.ready || !hero.src.naturalWidth) return;
      hero.ready = true;
      hero.img.setAttribute('href', hero.src.currentSrc || hero.src.src);
      hero.IMG = { w: hero.src.naturalWidth, h: hero.src.naturalHeight };
      heroLayout();
      if (window.gsap && typeof request === 'function') gsap.to(hero.st, { ld: 1, duration: 0.6, ease: 'power1.out', onUpdate: () => request(hero) }); else { hero.st.ld = 1; heroRender(); }
    };
    if (hero.src.complete) useSrc(); else hero.src.addEventListener('load', useSrc, { once: true });
  }

  /* ---------------- build the ribbons on the page ---------------- */
  const narrow = innerWidth < 700;
  const idEl = $('section.identity[data-shapes]');
  // the company scene right after the hero slides over its end; marked now, before the hero's pin wraps it (after
  // that the two are no longer siblings and '.hero + .identity' stops matching)
  if (idEl && heroEl && heroEl.nextElementSibling === idEl) idEl.classList.add('after-hero');
  const ribs = [];
  const add = r => { ribs.push(r); return r; };
  let identity = null;
  if (idEl) {
    let shapes = ['group', 'agency', 'interlink', 'logistics'];
    try { shapes = JSON.parse(idEl.dataset.shapes); } catch (e) {}
    // phones: each shape sized by the width, so the whole of it shows (sized by the height it was cut to a fragment)
    identity = add(new Ribbons($('[data-rib="identity"]', idEl), shapes, { over: narrow ? 1.2 : 1.08, fill: narrow ? 0 : 0.2, ay: narrow ? 0.54 : 0.56 }));
  }
  // tiles: each ribbon placed exactly as in the design, measured on the design file (fit of the SVG shape to the
  // tile, IoU 0.99): w = ribbon width / tile width, x = left edge / tile width, y = ribbon centre / tile height
  // (Logistics a little further right than measured: centred, its peak looked placed rather than passing through)
  const TILE_PLACE = { agencyT: { w: 1.545, x: -0.272, y: 0.508 }, interlinkT: { w: 2.966, x: -1.092, y: 0.433 }, logisticsT: { w: 3.217, x: -0.86, y: 0.722 } };
  const TILE_FROM_END = { interlinkT: 1 };   // mirrored in aries.css (it rises, as growth should)
  // a small tile (a quarter of the row) shows a slice of the ribbon a full-width tile would show, at the same size:
  // the slice that starts SMALL_AT of the way across (where the ribbon climbs), the same in every small tile
  const SMALL_AT = 0.38;
  const smallPlace = (k, svg) => (W, H) => { const P = TILE_PLACE[k] || { w: 1.4, x: -0.2, y: 0.5 }, row = svg.closest('[data-tiles]'), RW = row ? row.clientWidth : W * 4.27, R = RW / W, wide = row && row.querySelector('.tile.wide'), RH = wide ? wide.offsetHeight : RW * 160 / 488;
    return { w: P.w * R, x: (P.x - SMALL_AT) * R, y: P.y * RH / H + 0.13 }; };
  // phones: every tile is the width of the screen (two small tiles side by side), so the Shipping Agency wave, drawn for
  // a tile twice as wide, comes out half as thick as the other tiles' bands; there its bands are made as thick as
  // Interlink's and Logistics' (about 45 px at 390 px; measured: 22 px in the wide tile, 26 px in the small ones)
  const TILE_THICK_PHONE = { agencyT: { wide: 2, small: 1.73 } };
  const phone = matchMedia('(max-width: 760px)');
  const tileRibs = $$('[data-rib="tile"]').map(svg => { const k = svg.dataset.shape, small = svg.closest('.tile.small'), T = TILE_THICK_PHONE[k];
    return add(new Ribbons(svg, [k], { place: TILE_PLACE[k] || { w: 1.4, x: -0.2, y: 0.5 }, rel: small ? smallPlace(k, svg) : null, fromEnd: TILE_FROM_END[k],
      thick: T ? () => phone.matches ? (small ? T.small : T.wide) : 1 : null })); });
  const decorRibs = $$('[data-rib="decor"]').map(svg => {
    let place = { w: 1.1, x: -0.05, y: 0.55 };
    try { place = JSON.parse(svg.dataset.place); } catch (e) {}
    const r = add(new Ribbons(svg, [svg.dataset.shape || 'group'], { place }));
    r.panning = svg.dataset.pan === '1';
    return r;
  });

  const io = 'IntersectionObserver' in window ? new IntersectionObserver(es => es.forEach(e => {
    const r = e.target._rib; r.vis = e.isIntersecting; if (r.vis && r.stale) request(r);
  }), { rootMargin: '25% 0px' }) : null;
  ribs.forEach(r => { r.svg._rib = r; r.vis = !io; if (io) io.observe(r.svg); });

  // company scene: for each state, place the ribbon vertically so that, along the width of the texts, its edges
  // stay clear of the top block (logo or Group text) and of the bottom text, using the real shape at the pan
  // position where that state rests
  const N = identity ? identity.keys.length : 0;
  const TR = Array.from({ length: Math.max(0, N - 1) }, (_, k) => 0.5 + k * 1.1);   // transition k → k+1
  const AT = [0.08, ...TR.map(t => t + 0.65)];                                       // where each state rests
  const ID_T = N > 1 ? TR[N - 2] + 0.7 : 1;
  const ID_PAN = AT.map(t => 0.04 + 0.92 * t / ID_T);
  const interp = (xs, ys, x) => { let k = 1; while (k < xs.length - 1 && xs[k] < x) k++; const t = (x - xs[k - 1]) / (xs[k] - xs[k - 1]); return ys[k - 1] + (ys[k] - ys[k - 1]) * Math.min(1, Math.max(0, t)); };
  const topSt = idEl ? $$('.id-top .id-states > *', idEl) : [], footSt = idEl ? $$('.id-foot .id-states > *', idEl) : [];
  function identityBands() {
    if (!identity) return;
    const r = identity, sec = idEl.getBoundingClientRect(), H = sec.height, x0 = r.svg.getBoundingClientRect().left;
    if (!r.s || !H) return;
    const m = 18;
    r.ays = r.keys.map((key, k) => {
      if (!topSt[k] || !footSt[k]) return r.ay;
      const sp = RIB[key], f = r.f[key], s = r.s, vbX = (r.SW - r.vbW) * ID_PAN[k];
      const ed = (xs, ys, a, b, pick) => { let v = pick === 'max' ? -1e9 : 1e9;
        for (let sx = a; sx <= b; sx += 6) { const y = interp(xs, ys, (sx / s + vbX) / f) * f * s; v = pick === 'max' ? Math.max(v, y) : Math.min(v, y); }
        return v; };
      const tb = topSt[k].getBoundingClientRect(), fb = footSt[k].getBoundingClientRect();
      const lowB = ed(sp.lo.x, sp.lo.b, Math.max(0, fb.left - x0 - m), fb.right - x0 + m, 'max');
      const topT = ed(sp.up.x, sp.up.t, Math.max(0, tb.left - x0 - m), tb.right - x0 + m, 'min');
      const hi = (fb.top - sec.top - m - lowB) / H, lo = (tb.bottom - sec.top + m - topT) / H;
      // phones: the ribbon centred between the logo and the text below; wider screens: as designed (at least 0.55)
      const ay = lo > hi || narrow ? (lo + hi) / 2 : Math.min(Math.max(0.55, lo), hi);
      return Math.min(0.85, Math.max(0.15, ay));
    });
    request(r);
  }
  const layoutAll = () => { heroLayout(); ribs.forEach(r => r.layout()); identityBands(); };
  layoutAll();
  let rz; addEventListener('resize', () => { clearTimeout(rz); rz = setTimeout(layoutAll, 120); });

  /* ---------------- company scene states ---------------- */
  let COLS = ['#145fad', '#3189a9', '#2aa8da', '#41979c'];
  if (idEl) { try { COLS = JSON.parse(idEl.dataset.colors); } catch (e) {} }
  const tabs = idEl ? $$('.co-tabs button', idEl) : [];
  const markTab = k => tabs.forEach((t, i) => t.setAttribute('aria-current', String(i + 1 === k)));
  function showState(k) {
    [topSt, footSt].forEach(list => list.forEach((e, i) => { e.style.opacity = i === k ? 1 : 0; e.style.visibility = i === k ? 'visible' : 'hidden'; }));
    $('#idBg', idEl).style.background = COLS[k] || COLS[0];
    identity.st.m = k; identity.render(); markTab(k);
  }
  // which scene state a link points to: the tabs (data-co) and #anchors rendered by the scene
  const stateOf = a => {
    if (a.dataset.co !== undefined) return +a.dataset.co;
    const h = a.getAttribute('href') || '';
    if (!idEl || h.charAt(0) !== '#' || h.length < 2) return null;
    const t = document.getElementById(decodeURIComponent(h.slice(1)));
    if (t === idEl) return 0;
    return t && t.classList.contains('ig-anchor') ? +t.dataset.state : null;
  };

  /* ---------------- company pages: the page hero's photo, the menu, the accordion (all work without motion) ---------------- */
  const phEls = $$('.ig-phero');
  phEls.forEach(ph => {
    const src = $('.ig-phero__src img', ph), img = $('.ph-img', ph), box = $('.ph-wbox', ph);
    const [fx, fy] = (ph.dataset.focus || '50 50').split(' ').map(v => +v / 100), zoom = +ph.dataset.zoom || 1;
    // the photo covers the frame's window with room to drift (1.16 ×), its focus point where the editor set it
    ph._place = () => {
      if (!src || !src.naturalWidth) return;
      const b = box.getBBox(), ar = src.naturalWidth / src.naturalHeight, k = zoom * 1.16;
      let w = b.width * k, h = w / ar;
      if (h < b.height * k) { h = b.height * k; w = h * ar; }
      img.setAttribute('x', f1(b.x - (w - b.width) * fx)); img.setAttribute('y', f1(b.y - (h - b.height) * fy));
      img.setAttribute('width', f1(w)); img.setAttribute('height', f1(h)); img.setAttribute('preserveAspectRatio', 'none');
    };
    // set once the <picture> has loaded its source (format and size chosen by the browser), then shown
    const use = () => {
      if (ph._ready || !src.naturalWidth) return;
      ph._ready = true; img.setAttribute('href', src.currentSrc || src.src); ph._place(); img.classList.add('is-ready');
    };
    if (src) { if (src.complete) use(); else src.addEventListener('load', use, { once: true }); }
  });
  $$('.ig-menu').forEach(m => {
    const btn = $('.ig-menu__btn', m), panel = $('.ig-menu__panel', m);
    const set = open => {
      root.classList.toggle('menu-open', open);
      btn.setAttribute('aria-expanded', String(open)); btn.setAttribute('aria-label', open ? 'Close the menu' : 'Open the menu');
      panel.setAttribute('aria-hidden', String(!open));
      if (open) panel.removeAttribute('inert'); else panel.setAttribute('inert', '');
      const l = window.__igLenis; if (l) { if (open) l.stop(); else l.start(); }
      if (open) setTimeout(() => { const a = $('a', panel); if (a) a.focus({ preventScroll: true }); }, 450); else btn.focus({ preventScroll: true });
    };
    btn.addEventListener('click', () => set(btn.getAttribute('aria-expanded') !== 'true'));
    addEventListener('keydown', e => {
      if (!root.classList.contains('menu-open')) return;
      if (e.key === 'Escape') set(false);
      else if ([' ', 'PageDown', 'PageUp', 'ArrowDown', 'ArrowUp', 'Home', 'End'].includes(e.key) && !e.target.closest('input, textarea')) e.preventDefault();
    });
    panel.addEventListener('click', e => { if (e.target.closest('a')) set(false); });
  });
  /* ---- the header stays on screen: its logo and menu button turn white over dark backgrounds (whatever is drawn
         under each: a colour, a photo, a frame), the company's own logo shows over a company page's coloured section
         (the home page's company scene holds its own logos) ---- */
  const hdr = $('.ig-top');
  if (hdr) {
    const logoBox = $('.ig-logo', hdr), tpl = $('.ig-phero__logo');
    if (tpl && logoBox) { const co = document.createElement('span'); co.className = 'ig-top__co'; co.setAttribute('aria-hidden', 'true'); co.append(tpl.content.cloneNode(true)); logoBox.append(co); }
    const lum = c => { const m = c && c.match(/[\d.]+/g); if (!m || m.length < 3 || (m[3] !== undefined && +m[3] < 0.5)) return null; return (0.2126 * m[0] + 0.7152 * m[1] + 0.0722 * m[2]) / 255; };
    const faded = el => { for (let e = el; e && e !== document.body; e = e.parentElement) { const s = getComputedStyle(e); if (+s.opacity < 0.35 || s.visibility === 'hidden') return true; } return false; };
    const toneOf = el => {
      const tag = el.tagName.toLowerCase();
      if (/^(img|picture|video|canvas|image)$/.test(tag)) return 'dark';
      const s = getComputedStyle(el);
      if (el instanceof SVGElement) {
        if (/^(svg|g|defs|clippath|mask)$/.test(tag) || !s.fill || s.fill === 'none' || /url/.test(s.fill) || +s.fillOpacity < 0.5) return null;
        const L = lum(s.fill); return L === null ? null : L < 0.62 ? 'dark' : 'light';
      }
      if (s.backgroundImage && s.backgroundImage !== 'none') return 'dark';
      const L = lum(s.backgroundColor); return L === null ? null : L < 0.62 ? 'dark' : 'light';
    };
    // where the logo sits when the header is in place (on wider screens it may be sliding away: its shift is left out)
    const shiftY = () => { const t = getComputedStyle(hdr).transform; return t && t !== 'none' && window.DOMMatrix ? new DOMMatrix(t).m42 : 0; };
    const rectOf = el => { const r = el.getBoundingClientRect(), d = shiftY(); return { left: r.left, width: r.width, height: r.height, top: r.top - d, bottom: r.bottom - d }; };
    const under = el => { const r = rectOf(el); if (!r.width) return []; return document.elementsFromPoint(r.left + r.width / 2, Math.max(0, r.top + r.height / 2)).filter(e => !hdr.contains(e)); };
    const toneAt = list => { for (const e of list) { if (faded(e)) continue; const t = toneOf(e); if (t) return t; } return 'light'; };
    // the header stays on screen at every size; over the page's texts the logo steps aside on phones (the menu button
    // stays) and the whole header on wider screens, which comes back as soon as the page is scrolled up
    const phone = matchMedia('(max-width: 760px)');
    let lastY = scrollY, up = false;
    const headerTone = () => {
      if (root.classList.contains('menu-open')) { hdr.classList.remove('nav-off'); return; }
      const y = scrollY;
      if (y < lastY - 4) up = true; else if (y > lastY + 4) up = false;
      if (Math.abs(y - lastY) > 4) lastY = y;
      const ul = logoBox ? under(logoBox) : [];
      const inScene = ul.some(e => e.matches('.after-scene, .ig-phero.is-flooded') || !!e.closest('.ph-flood'));
      hdr.classList.toggle('co-on', inScene && !!$('.ig-top__co', hdr));
      hdr.classList.toggle('on-dark-l', inScene || toneAt(ul) === 'dark');
      hdr.classList.toggle('is-stuck', y > innerHeight * 0.4);
      // the logo holds the top of the page, the hero and a company page's scene and coloured section until the
      // section's content (its headline, then its ribbon) reaches it; further down it would sit on the page's texts
      let past = false;
      const sec = $('.after-scene');
      if (logoBox && sec) {
        const first = $('h1, h2, h3, h4, h5, h6, p, .wpcf7', sec);
        past = !!first && first.getBoundingClientRect().top < rectOf(logoBox).bottom + 16;
      }
      const off = y > 8 && (past || !ul.some(e => e.matches('.ig-phero, .after-scene')));
      if (phone.matches) { hdr.classList.remove('nav-off'); hdr.classList.toggle('logo-off', off); }
      else { hdr.classList.remove('logo-off'); hdr.classList.toggle('nav-off', off && !up && !document.body.classList.contains('home')); }   // (the home page's scrolls away)
    };
    let toneQ = 0, toneT = [];
    const queueTone = () => {
      if (!toneQ) toneQ = requestAnimationFrame(() => { toneQ = 0; headerTone(); });
      // scrubbed scenes settle after the scroll stops: look again then
      toneT.forEach(clearTimeout); toneT = [setTimeout(headerTone, 300), setTimeout(headerTone, 1000), setTimeout(headerTone, 2200)];
    };
    addEventListener('scroll', queueTone, { passive: true });
    addEventListener('resize', queueTone);
    if (phone.addEventListener) phone.addEventListener('change', queueTone);
    headerTone(); setTimeout(headerTone, 600);
  }

  // the services' wave (design/wave-line.svg) with its swell k: 1 as drawn, more a deeper wave (the hover ripple)
  // the wave's reveal: its mask's soft edge (18 % of its length) at p (0 hidden, 1.18 all shown)
  const waveShow = (wave, p) => { const st = wave._st || (wave._st = $$('stop', wave)); if (st.length < 2) return;
    st[0].setAttribute('offset', Math.max(0, Math.min(1, p - 0.18)).toFixed(4)); st[1].setAttribute('offset', Math.max(0, Math.min(1, p)).toFixed(4)); };
  const waveD = k => { const r = v => Math.round(v * 100) / 100; return `M0.2 14.47C93.3 ${r(14.47 + 40.26 * k)} 126.45 ${r(14.47 - 46.14 * k)} 211.2 14.47`; };
  // the Interlink zigzag (design/mark-zigzag.svg) with its depth k about its middle line
  const zigD = k => { const m = 17.79, y = v => Math.round((m + (v - m) * k) * 100) / 100; return `M0.18 ${y(35.04)}L88.68 ${y(0.54)}L170.18 ${y(35.04)}L251.68 ${y(0.54)}`; };
  // the Logistics peak (design/mark-peak.svg), the same way
  const peakD = k => { const m = 17.77, y = v => Math.round((m + (v - m) * k) * 100) / 100; return `M0.12 ${y(35.02)}L134.13 ${y(0.52)}L256.13 ${y(35.02)}`; };
  // the Aries Group arc (design/mark-arc.svg), the same way
  const arcD = k => { const m = 18.5, y = v => Math.round((m + (v - m) * k) * 100) / 100; return `M0.02 ${y(36.53)}C71.03 ${y(39.76)} 102.37 ${y(31.19)} 145.52 ${y(0.53)}L237.52 ${y(18.03)}`; };
  const markD = (svg, k) => ({ zigzag: zigD, peak: peakD, arc: arcD }[svg.dataset.mark] || waveD)(k);

  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;   // only drops Lenis' smooth scrolling
  if (!window.gsap || !window.ScrollTrigger) {
    root.classList.remove('pre');
    if (idEl) $$('a[href^="#"], [data-co]').forEach(a => { const k = stateOf(a); if (k === null) return; a.addEventListener('click', ev => { ev.preventDefault(); showState(k); idEl.scrollIntoView(); }); });
    return;
  }

  /* =====================================================================
     MOTION
     ===================================================================== */
  gsap.registerPlugin(ScrollTrigger);
  gsap.config({ nullTargetWarn: false });   // (a scene without a heading has no words to move)
  ScrollTrigger.config({ ignoreMobileResize: true, limitCallbacks: true, autoRefreshEvents: 'visibilitychange,DOMContentLoaded,resize' });   // (on load the page refreshes itself, only if its height changed: below)
  root.classList.add('anim');

  let lenis = null;
  if (window.Lenis && !reduce) {
    lenis = new Lenis({ lerp: 0.09 });
    lenis.on('scroll', ScrollTrigger.update);
    window.__igLenis = lenis;   // the menu stops the page's scroll while it is open
    gsap.ticker.add(t => lenis.raf(t * 1000));
    gsap.ticker.lagSmoothing(0);
  }
  const goTo = y => lenis ? lenis.scrollTo(y, { duration: 1.6 }) : scrollTo({ top: y, behavior: 'smooth' });

  const dirty = new Set();
  const touch = c => dirty.add(c);
  request = touch;
  gsap.ticker.add(() => { dirty.forEach(c => c === hero ? heroRender() : c.render()); dirty.clear(); });
  ScrollTrigger.addEventListener('refresh', layoutAll);

  function splitWords(el) {
    if (el._w) return el._w;
    // the words, and the line breaks written into the heading (kept: the design's lines)
    const words = [], walk = n => n.childNodes.forEach(c => c.nodeType === 3 ? words.push(...c.textContent.split(/\s+/).filter(Boolean)) : c.nodeName === 'BR' ? words.push('\n') : walk(c));
    walk(el);
    const sr = document.createElement('span'); sr.className = 'sr'; sr.textContent = el.textContent.trim();
    el.textContent = ''; el.appendChild(sr);
    words.forEach((w, i) => {
      if (w === '\n') { el.appendChild(document.createElement('br')); return; }
      const o = document.createElement('span'); o.className = 'w'; o.setAttribute('aria-hidden', 'true');
      const inner = document.createElement('span'); inner.className = 'wi'; inner.textContent = w;
      o.appendChild(inner); el.appendChild(o); if (i < words.length - 1) el.appendChild(document.createTextNode(' '));
    });
    return (el._w = $$('.wi', el));
  }
  // "split" on a container splits its headings; on a text block, the block itself
  const splitTargets = el => /^(H[1-6]|P)$/.test(el.tagName) ? [el] : $$('h1, h2, h3, h4, h5, h6', el);

  // split every headline now, before the first layout: later trigger setup then reads a clean layout
  $$('[data-anim="split"]').forEach(el => splitTargets(el).forEach(splitWords));
  if (hero) splitWords($('#sceneTwo h2'));
  if (idEl) splitWords($('.g-intro h2', idEl));

  /* ---- hero · opening: the bands draw in, the photo settles between them ---- */
  const H = () => touch(hero);
  if (hero) {
    const hs = hero.st;
    Object.assign(hs, { dT: 0, dB: 0, io: 0, zi: 1.14 });
    heroRender();
    gsap.timeline({ defaults: { onUpdate: H } })
      .to(hs, { dT: 1, duration: 1.5, ease: 'expo.inOut' }, 0.1)
      .to(hs, { dB: 1, duration: 1.5, ease: 'expo.inOut' }, 0.25)
      .to(hs, { io: 1, duration: 1.1, ease: 'power2.out' }, 0.55)
      .to(hs, { zi: 1, duration: 2.2, ease: 'expo.out' }, 0.55);

    /* ---- hero · scroll: the bands fly apart → the photo with its text → the gradient fills the screen ---- */
    const shade = $('#shade'), twoWords = splitWords($('#sceneTwo h2')), twoP = $('#sceneTwo p');
    const hsc = { e: 0 };
    // pinned from the top; on a landscape screen shorter than the hero, pinned at its bottom (the title in view)
    gsap.timeline({ scrollTrigger: { trigger: hero.el, start: () => isLand() && hero.el.offsetHeight > innerHeight + 4 ? 'bottom bottom' : 'top top', end: '+=270%', pin: true, scrub: 1.2, invalidateOnRefresh: true } })
      // smooth: the zoom and the parting move together on one gentle curve
      .to(hsc, { e: 1, duration: 0.8, ease: 'none', onUpdate: () => {
        const k = gsap.parseEase('sine.inOut')(hsc.e);
        hs.eT = hero.eTmax * k; hs.eB = hero.eBmax * k; hs.z = 1 + (hero.zEnd - 1) * k; hs.p = k; H(); } }, 0)
      .to('#heroTitle', { y: -40, opacity: 0, duration: 0.2, ease: 'power1.in' }, 0)   // gone before the lower band reaches it
      .to(shade, { opacity: 1, duration: 0.45, ease: 'none' }, 0.5)
      .fromTo(twoWords, { yPercent: 115 }, { yPercent: 0, duration: 0.4, stagger: 0.025, ease: 'power3.out' }, 0.62)
      .fromTo(twoP, { y: 24, opacity: 0 }, { y: 0, opacity: 1, duration: 0.35, ease: 'power2.out' }, 0.85)
      .to(twoWords, { yPercent: -115, duration: 0.3, stagger: 0.015, ease: 'power2.in' }, 1.42)
      .to(twoP, { y: -20, opacity: 0, duration: 0.25, ease: 'power2.in' }, 1.42)
      // the blue fills the screen as the text leaves, and the hero lets go as soon as it has (no empty blue screen)
      .to(shade, { '--a': '100%', '--b': '160%', duration: 0.42, ease: 'power1.inOut' }, 1.46)
      .to({}, { duration: 0.01 }, 1.88);
  }
  /* ---- page hero: opens as the home page's hero (the frame, split along the middle of its window, draws in from the
         left, upper half first; the photo fades in and settles from 1.14 ×). With blocks inside it, it is a scene: it
         holds while the frame closes (1: the lower band rises to the upper one, the title fades, the statement appears
         under the closed frame in dark type, then the colour floods out of the frame and the type turns white) or the
         colour spreads (2: out of both bands, soft-edged over the photo, until the screen is the frame's colour; the
         title and logo fade, the statement appears in white); then the page goes on ---- */
  phEls.forEach(ph => { try { heroScene(ph); } catch (err) { if (window.console) console.error('page hero', err); } });
  function heroScene(ph) {
    const svg = $('.ig-phero__svg', ph), vb = svg.viewBox.baseVal, W = vb.width, Hh = vb.height;
    const art = $('.ph-art', ph), photo = $('.ph-photo', ph), halves = [$('.ph-top', ph), $('.ph-bot', ph)], region = $('.ph-region', ph), cutT = $('.ph-cut-t', ph), cutB = $('.ph-cut-b', ph);
    const flood = $('.ph-flood', ph), scene = $('.ig-phero__scene', ph), title = $('.ig-phero__title', ph);
    // the frame's geometry, measured by the build (no browser measures the path: Safari is slow at it): per column across
    // the whole frame, its outer top and bottom (OT, OB) and the window's top and bottom (T, B; none at the bars)
    let GEO = null; try { GEO = JSON.parse(ph.dataset.geo || 'null'); } catch (e) {}
    if (!GEO || !GEO.x || GEO.x.length < 3) return;
    const X = GEO.x, OT = GEO.ot, OB = GEO.ob, K = X.length - 1;
    const WIN = X.map((x, k) => GEO.t[k] !== null && GEO.b[k] !== null), w0 = WIN.indexOf(true), w1 = WIN.lastIndexOf(true);
    if (w0 < 0) return;
    const T = X.map((x, k) => GEO.t[WIN[k] ? k : k < w0 ? w0 : w1]), B = X.map((x, k) => GEO.b[WIN[k] ? k : k < w0 ? w0 : w1]);
    // per column, how far it closes: the window's height there (at the bars, the height at the window's end), so every
    // column, the bars too, closes in step and all of them meet at the same moment
    const HGT = X.map((x, k) => B[k] - T[k]), M = X.map((x, k) => (T[k] + B[k]) / 2);
    const avgH = HGT.slice(w0, w1 + 1).reduce((a, v) => a + v, 0) / (w1 - w0 + 1);
    // the opening: the frame cut along the middle of its window, each half drawn in up to q (0 → 1) from the left; the
    // halves overlap by a unit (no seam)
    const MX = [-200, ...X, W + 200], MY = [M[0], ...M, M[K]];
    const half = (q, up) => {
      if (q <= 0.0005) return 'M0 0Z';
      const xr = MX[0] + (MX[MX.length - 1] - MX[0]) * clamp01(q), off = up ? 0.6 : -0.6, far = up ? -4000 : 5000, a = [`${f1(xr)} ${f1(yAt(MX, MY, xr) + off)}`];
      for (let k = MX.length - 1; k >= 0; k--) if (MX[k] < xr) a.push(`${f1(MX[k])} ${f1(MY[k] + off)}`);
      return `M${f1(MX[0])} ${far}L${f1(xr)} ${far}L` + a.join('L') + 'Z';
    };
    const P = (xs, ys) => xs.map((x, n) => `${f1(x)} ${f1(ys[n])}`).join('L');
    // closing (c: 0 → 1): the designer's outline itself, its points below the middle of the window raised by c × the
    // window's height there (the bars' too, by the height at the window's end): the shape stays exactly as drawn, the
    // bars keep their width, and every part closes in step
    const NS2 = 'http://www.w3.org/2000/svg';
    const dyn = document.createElementNS(NS2, 'path'); dyn.setAttribute('class', 'ph-frame'); dyn.setAttribute('fill-rule', 'evenodd'); dyn.setAttribute('d', 'M0 0Z');
    art.insertBefore(dyn, $('.ph-wbox', ph));
    const pairs = a => { const o = []; for (let n = 0; n + 1 < (a || []).length; n += 2) o.push([a[n], a[n + 1]]); return o; };
    const OUTL = pairs(GEO.o), WOUT = pairs(GEO.w);
    if (OUTL.length < 3 || WOUT.length < 3) return;
    const cx = x => Math.max(X[0], Math.min(X[K], x)), hAt = x => yAt(X, HGT, cx(x)), mAt = x => yAt(X, M, cx(x));
    // each point: x, y, whether it moves, how far, and the highest it may go (the window's top there for the window,
    // the frame's top for the outline), so no corner ever passes the edge above it
    // each column is pressed together from below, in proportion: the outline between the frame's top and bottom there
    // (so its bottom rises by the window's height), the window between its top and bottom (so it shuts); the top edges
    // stay, every point in between moves in step, nothing folds (the bars' upright ends included)
    const tAt = x => yAt(X, T, cx(x)), oAt = x => yAt(X, OT, cx(x)), obAt = x => yAt(X, OB, cx(x));
    const OL = OUTL.map(q => { const t = oAt(q[0]); return [q[0], q[1], t, hAt(q[0]) / Math.max(1, obAt(q[0]) - t)]; });
    const WL = WOUT.map(q => { const t = tAt(q[0]); return [q[0], q[1], t, 1]; });
    const poly = (pts, fn) => 'M' + pts.map(q => { const [x, y] = fn(q); return `${f1(x)} ${f1(y)}`; }).join('L') + 'Z';
    const shut = (q, c) => [q[0], q[1] <= q[2] ? q[1] : q[2] + (q[1] - q[2]) * Math.max(0, 1 - q[3] * c)];
    // (shut, the window's outline is left out: pressed onto a line it can leave a hairline crack along the frame)
    const frameD = c => poly(OL, q => shut(q, c)) + (c < 0.995 ? poly(WL, q => shut(q, c)) : '');
    const xL = X[w0], xR = X[w1];
    // the photo's window as it closes; a few units under the bands, so no hairline shows
    // the photo's window: the designer's own window outline (to its slanted ends, no gap at the bars), closing with the
    // frame; under the photo, the frame's colour in the same shape, so no hairline of white page can show while it shuts
    const windowD = c => c < 0.995 ? poly(WL, q => shut(q, c)) : 'M0 0Z';
    const under = document.createElementNS(NS2, 'path'); under.setAttribute('class', 'ph-frame ph-under'); under.setAttribute('d', 'M0 0Z');
    art.insertBefore(under, art.firstChild);
    // the flood: the closed frame itself growing (its upper points up, its lower points down, the bars outwards, all by
    // g) until it covers the hero: it starts as exactly the closed frame, nothing appears at once (a plain fill)
    const fl = document.createElementNS(NS2, 'path'); fl.setAttribute('class', 'ph-flood-fill'); fl.setAttribute('d', 'M0 0Z'); flood.appendChild(fl);
    // (opening evenly: its upper edge up and everything below it down by g, and the whole of it stretched sideways about
    // its middle in step, so the ends widen smoothly with the rest; spread: how much wider it must get to pass the screen)
    let spread = 0.2;
    const floodD = g => { const k = 1 + spread * Math.min(1, g / Math.max(1, gEnd));
      return poly(OL, q => { const [x, y] = shut(q, 1), up = y <= q[2] + 0.5; return [W / 2 + (x - W / 2) * k, up ? y - g : y + g]; }); };
    const LO = OL.map(q => shut(q, 1)[1]);
    const st = { dT: 0, dB: 0, io: 0, zi: 1.14, c: 0, w: 0 };
    let gEnd = 1;
    const render = () => {
      const closing = st.c > 0.0005;
      cutT.setAttribute('d', half(st.dT, true)); cutB.setAttribute('d', half(st.dB, false));
      halves.forEach(h => { h.style.display = closing ? 'none' : ''; });
      dyn.setAttribute('d', closing ? frameD(st.c) : 'M0 0Z');
      region.setAttribute('d', windowD(st.c));
      under.setAttribute('d', closing && st.c < 0.995 ? windowD(st.c) : 'M0 0Z');
      // the photo keeps its middle in the middle of the closing window (it is not cut off from below)
      const up = avgH * st.c / 2;
      photo.setAttribute('transform', `translate(0 ${f1(-up)}) translate(${f1(W / 2)} ${f1(Hh / 2)}) scale(${st.zi.toFixed(4)}) translate(${f1(-W / 2)} ${f1(-Hh / 2)})`);
      photo.style.opacity = st.io;
      fl.setAttribute('d', st.w > 0 ? floodD(gEnd * st.w) : 'M0 0Z');
      ph.classList.toggle('is-flooded', st.w > 0.97);   // the colour has filled it: the hero itself takes it, edge to edge
      ink();
    };
    // the scene's type turns white line by line as the colour's lower edge comes down to it (at every size the colour
    // and the type meet at a different moment: tied to the edge itself, the type is white as the colour arrives under
    // it, never dark over the colour nor white over the page still white below it)
    // (the colour's outline as drawn by floodD; its lower edge under a word: the lowest crossing of its outline, its
    // straight runs included, with the word's middle)
    const SH = OL.map(q => { const [x, y] = shut(q, 1); return [x, y, y <= q[2] + 0.5]; });
    let TXT = [];
    const ink = () => {
      if (!TXT.length) return;
      const g = gEnd * st.w, k = 1 + spread * Math.min(1, g / Math.max(1, gEnd));
      const P = st.w > 0 ? SH.map(([x, y, up]) => [W / 2 + (x - W / 2) * k, up ? y - g : y + g]) : null;
      const edgeAt = cx => { let e = -Infinity;
        for (let n = 0; n < P.length; n++) { const a = P[n], b = P[(n + 1) % P.length];
          if ((a[0] <= cx && b[0] >= cx) || (b[0] <= cx && a[0] >= cx)) e = Math.max(e, a[0] === b[0] ? Math.max(a[1], b[1]) : a[1] + (b[1] - a[1]) * (cx - a[0]) / (b[0] - a[0])); }
        return e; };
      TXT.forEach(t => {
        // white as soon as the colour reaches any part of the word (its ends or its middle): white as it comes under it
        const white = !!P && Math.max(edgeAt(t.x0 + 1), edgeAt((t.x0 + t.x1) / 2), edgeAt(t.x1 - 1)) >= t.y - t.lead;
        if (white !== t.white) { t.white = white; t.el.style.color = white ? '#fff' : ''; }
      });
    };
    // a scene plays only with its text (the blocks inside the hero)
    const active = !!(ph.dataset.scene && scene && scene.children.length);
    if (!active) {
      // no scene: the opening as it was (the whole frame draws in from the left, the photo settles, the title rises)
      st.zi = 1.16; render();
      gsap.timeline({ delay: 0.1, defaults: { onUpdate: render } })
        .to(st, { dT: 1, dB: 1, duration: 1.7, ease: 'expo.inOut' }, 0)
        .to(st, { io: 1, zi: 1, duration: 2, ease: 'expo.out' }, 0.6)
        .fromTo(splitWords(title), { yPercent: 135 }, { yPercent: 0, duration: 0.95, stagger: 0.06, ease: 'power3.out', onUpdate: null }, 1.05);
      gsap.fromTo(photo, { y: 0 }, { y: Hh * 0.05, ease: 'none', immediateRender: false, scrollTrigger: { trigger: ph, start: 'top top', end: 'bottom top', scrub: true } });
      return;
    }
    // with a scene: the home page's opening (the halves draw in one after the other, the photo fades in and settles)
    render();
    gsap.timeline({ defaults: { onUpdate: render } })
      .to(st, { dT: 1, duration: 1.5, ease: 'expo.inOut' }, 0.1)
      .to(st, { dB: 1, duration: 1.5, ease: 'expo.inOut' }, 0.25)
      .to(st, { io: 1, duration: 1.1, ease: 'power2.out' }, 0.55)
      .to(st, { zi: 1, duration: 2.2, ease: 'expo.out' }, 0.55);
    const words = $$('h1, h2, h3, h4', scene).flatMap(h => splitWords(h)), rest = $$(':scope > *', scene).filter(e => !/^H[1-4]$/.test(e.tagName));
    const unitPx = () => svg.getBoundingClientRect().width / W;   // pixels per unit of the frame
    // how far the flood's edges must move: past the hero's top and bottom, in the frame's units
    const size = () => { const r = ph.getBoundingClientRect(); return r.height / unitPx() + 300; };
    // the statement under the closed frame, its top a little below the frame's lowest point
    const place = () => { const u = unitPx(), lowest = Math.max(...LO), sv = svg.getBoundingClientRect(), pr = ph.getBoundingClientRect();
      scene.style.top = Math.round(sv.top - pr.top + lowest * u + Math.max(36, innerHeight * 0.06)) + 'px';
      // each text's top and its words' left and right, in the frame's units (its place in the layout: the entrances'
      // shifts left out)
      const st0 = scene.offsetTop, oy = sv.top - pr.top, ox = sv.left - pr.left;
      // (a heading split into words: each word, so each line turns white as the colour reaches it, not the lines below)
      TXT = $$('h1, h2, h3, h4, p, .wp-block-button', scene).filter(e => !e.parentElement.closest('h1, h2, h3, h4, p, .wp-block-button'))
        .flatMap(el => $$('.w', el).length ? $$('.w', el) : [el]).map(el => {
        let top = 0; for (let e = el; e && e !== scene; e = e.offsetParent) top += e.offsetTop;
        // (its visible words only: a split heading also holds a hidden copy for screen readers, as wide as the hero)
        let l = Infinity, r = -Infinity; const tw = document.createTreeWalker(el, NodeFilter.SHOW_TEXT);
        while (tw.nextNode()) { const n = tw.currentNode; if (!n.textContent.trim() || n.parentElement.closest('.sr')) continue;
          const rg = document.createRange(); rg.selectNodeContents(n); [...rg.getClientRects()].forEach(q => { if (q.width) { l = Math.min(l, q.left); r = Math.max(r, q.right); } }); }
        const er = el.getBoundingClientRect(); if (l === Infinity) { l = er.left; r = er.right; }
        const left = l - pr.left, right = r - pr.left;
        return { el, y: vb.y + (st0 + top - oy) / u, x0: vb.x + (left - ox) / u, x1: vb.x + (right - ox) / u, lead: 14 / u, white: null };
      });
      TXT.forEach(t => { t.el.style.color = ''; });
      ink(); };
    place(); ScrollTrigger.addEventListener('refreshInit', place);
    // pinned while it plays: the frame closes as the title fades (as the home page's), the statement rises under it in
    // dark type, then the colour floods out of the closed frame over the screen and the type turns white
    const tl = gsap.timeline({ defaults: { onUpdate: render }, scrollTrigger: { trigger: ph, start: 'top top', end: () => '+=' + Math.round(tl.duration() * 100) + '%', pin: true, scrub: 1.2, invalidateOnRefresh: true,
      onRefresh: () => { gEnd = size(); spread = Math.max(0, innerWidth / unitPx() / W - 1) + 0.2; render(); } } });
    gEnd = size(); spread = Math.max(0, innerWidth / unitPx() / W - 1) + 0.2;
    // the home page's pacing (its hero holds for 2.7 screens): the frame closes as the title fades, the statement rises
    // under it, the colour floods out and the type turns white, a short hold, the words leave, then the section below
    // comes over the last 55 % of a screen (1 unit of the timeline = 1 screen of scroll)
    const out = 1.4, gone = out + 0.3 + 0.012 * words.length;
    // (from its shown state: read at load, while the page is still being set up, its start was hidden)
    tl.fromTo(title, { y: 0, opacity: 1 }, { y: -40, opacity: 0, duration: 0.2, ease: 'power1.in', onUpdate: null, immediateRender: false }, 0)
      .to(st, { c: 1, duration: 0.55, ease: 'power2.inOut' }, 0)
      .fromTo(words, { yPercent: 115 }, { yPercent: 0, duration: 0.4, stagger: 0.025, ease: 'power3.out', onUpdate: null }, 0.4)
      .fromTo(rest, { y: 24, opacity: 0 }, { y: 0, opacity: 1, duration: 0.3, ease: 'power2.out', onUpdate: null }, 0.62)
      // the colour floods out at once and evenly (eased in, it hung at the closed frame for a moment, then rushed), and
      // the type turns white only once the colour is under it (before, white type over the page still white below the
      // colour's edge seemed to vanish: the contact lines, low on the screen, most of all)
      .to(st, { w: 1, duration: 0.45, ease: 'power1.out' }, 0.85)
      .to(words, { yPercent: -115, duration: 0.3, stagger: 0.012, ease: 'power2.in', onUpdate: null }, out)
      .to(rest, { y: -20, opacity: 0, duration: 0.25, ease: 'power2.in', onUpdate: null }, out)
      .to({}, { duration: 0.01, onUpdate: null }, gone + 0.3);
    // the section below slides over the scene's end (55 % of a screen, 80 % on phones), but never over its words before
    // they have left: on a tall phone, or with a long scene low on the screen (the contact page's lines), it would
    // cover them while they still show and they would vanish at once. Its overlap is cut to what leaves them room.
    const fitNext = () => {
      const next = (ph.parentElement.classList.contains('pin-spacer') ? ph.parentElement : ph).nextElementSibling;
      if (!next) return;
      next.style.marginTop = '';
      const want = -parseFloat(getComputedStyle(next).marginTop) || 0;
      if (want <= 0) return;
      const bottom = scene.offsetTop + scene.offsetHeight + 32;
      const room = ph.offsetHeight + (tl.duration() - gone) * innerHeight - bottom;
      if (room < want) next.style.marginTop = -Math.max(0, Math.round(room)) + 'px';
    };
    fitNext(); ScrollTrigger.addEventListener('refreshInit', fitNext);
    // the scene's words follow the scroll smoothly, a little behind it; on a fast flick (a phone's momentum scroll)
    // the section below, which moves with the page itself, could still reach them before they leave. So the scene
    // also fades with the page itself as that section comes up to it: on a calm scroll its words have long left by
    // then and this changes nothing, on a fast one they fade just before being covered instead of vanishing at once
    const nextEl = (ph.parentElement.classList.contains('pin-spacer') ? ph.parentElement : ph).nextElementSibling;
    if (nextEl) {
      const low = () => Math.round(scene.offsetTop + scene.offsetHeight + Math.max(40, innerHeight * 0.05));   // (gone a little before it is reached)
      gsap.fromTo(scene, { opacity: 1 }, { opacity: 0, ease: 'none', immediateRender: false,
        scrollTrigger: { trigger: nextEl, start: () => 'top ' + (low() + Math.round(innerHeight * 0.22)) + 'px', end: () => 'top ' + low() + 'px', scrub: true, invalidateOnRefresh: true } });
    }
  }
  root.classList.remove('pre');

  /* ---- everything below is set up in idle slices ---- */
  const tasks = [];
  let tasksDone = false;
  const later = fn => tasks.push(fn);
  const idle = cb => ('requestIdleCallback' in window) ? requestIdleCallback(cb, { timeout: 250 }) : setTimeout(cb, 16);
  function runLater(done) {
    const slice = () => {
      const t0 = performance.now();
      while (tasks.length && performance.now() - t0 < 12) tasks.shift()();
      if (tasks.length) idle(slice); else { tasksDone = true; done(); }
    };
    idle(slice);
  }

  /* ---- company scene: arrives with the scroll, then pins; one ribbon pair flows through every shape while
         colour, logo and text change ---- */
  let idST = null;
  if (identity) later(() => {
    const r = identity, R = () => touch(r), bg = $('#idBg', idEl);
    r.st.q = 0; r.st.m = 0; r.st.pan = 0; r.render();
    gsap.to(r.st, { q: 1, pan: 0.04, ease: 'none', onUpdate: R, scrollTrigger: { trigger: idEl, start: 'top bottom', end: 'top top', scrub: 0.8 } });
    if (idEl.classList.contains('after-hero')) gsap.to(bg, { opacity: 1, ease: 'none', scrollTrigger: { trigger: idEl, start: 'top 32%', end: 'top 21%', scrub: true } });
    gsap.from(splitWords($('.g-intro h2', idEl)), { yPercent: 115, ease: 'none', stagger: 0.05, scrollTrigger: { trigger: idEl, start: 'top 98%', end: 'top 40%', scrub: 0.6 } });
    gsap.from([$('.g-intro p', idEl), $('.g-foot p', idEl)], { y: 36, opacity: 0, ease: 'none', stagger: 0.3, scrollTrigger: { trigger: idEl, start: 'top 75%', end: 'top 10%', scrub: 0.6 } });

    let on = -1;
    const tl = gsap.timeline({ scrollTrigger: { trigger: idEl, start: 'top top', end: '+=' + Math.round(85 * N) + '%', pin: true, scrub: 0.8,
      onUpdate: () => { const t = tl.time(); let k = 0; TR.forEach((x, i) => { if (t >= x + 0.3) k = i + 1; }); if (k !== on) { on = k; markTab(k); } } } });
    idST = tl.scrollTrigger;
    tl.fromTo(r.st, { pan: 0.04 }, { pan: 0.96, duration: ID_T, ease: 'none', onUpdate: R }, 0);
    for (let k = 1; k < N; k++) {
      const at = TR[k - 1];
      tl.to(r.st, { m: k, duration: 0.75, ease: 'none', onUpdate: R }, at)
        .to(bg, { backgroundColor: COLS[k] || COLS[0], duration: 0.55, ease: 'power1.inOut' }, at + 0.1)
        .to([topSt[k - 1], footSt[k - 1]], { autoAlpha: 0, y: -30, duration: 0.28, ease: 'power2.in' }, at)
        .set([topSt[k], footSt[k]], { autoAlpha: 1 }, at + 0.3)
        .fromTo([...topSt[k].children, ...footSt[k].children], { y: 40, opacity: 0 }, { y: 0, opacity: 1, duration: 0.45, stagger: 0.05, ease: 'power3.out' }, at + 0.3);
    }
    if (TR.length) tl.fromTo($('.co-tabs', idEl), { autoAlpha: 0, y: -12 }, { autoAlpha: 1, y: 0, duration: 0.35, ease: 'power2.out' }, TR[0] + 0.3);
    tl.to({}, { duration: 0.01 }, ID_T);
  });
  // links into the scene jump to a state; other #links scroll smoothly
  $$('a[href^="#"], [data-co]').forEach(a => a.addEventListener('click', ev => {
    const k = stateOf(a);
    if (k !== null) { ev.preventDefault(); if (idST) goTo(idST.start + (idST.end - idST.start) * AT[k] / ID_T); return; }
    const h = a.getAttribute('href');
    const t = h && h.length > 1 ? document.getElementById(decodeURIComponent(h.slice(1))) : null;
    if (t) { ev.preventDefault(); lenis ? lenis.scrollTo(t, { duration: 1.6 }) : t.scrollIntoView({ behavior: 'smooth' }); }
  }));

  /* ---- block animations chosen in the editor (all scrubbed with the scroll, nothing pops in) ---- */
  // as on the home page, the section after the page hero's scene slides over the scene's end (no long scroll on an
  // empty colour); it is its colour throughout, so no strip of page can show where they meet on any phone
  $$('.ig-phero.has-scene').forEach(ph => {
    const next = (ph.parentElement.classList.contains('pin-spacer') ? ph.parentElement : ph).nextElementSibling;   // (a pinned hero sits in a spacer)
    if (next) next.classList.add('after-scene');
  });
  const atEnd = el => el.getBoundingClientRect().bottom + scrollY > document.documentElement.scrollHeight - innerHeight * 0.4;
  $$('[data-anim="split"]').forEach(el => later(() => {
    const last = atEnd(el);   // near the very end of the page: finish by the time the page ends
    splitTargets(el).forEach(h => {
      if (h.closest('.after-scene') || h.closest('.ig-phero')) return;   // in a scene of its own (company pages, below)
      // already on the first screen at load (a short page hero on phones): play once, so it never rests half revealed
      if (scrollY < 10 && h.getBoundingClientRect().top < innerHeight * 0.94) {
        gsap.from(splitWords(h), { yPercent: 115, duration: 1.1, ease: 'power3.out', stagger: 0.05, delay: 0.9 });
        return;
      }
      gsap.from(splitWords(h), { yPercent: 115, ease: 'none', stagger: 0.04,
        scrollTrigger: { trigger: h, start: last ? 'top bottom' : 'top 92%', end: last ? 'bottom bottom' : 'top 58%', scrub: 0.6 } });
    });
  }));
  $$('[data-anim="fade-up"]').filter(el => !el.closest('.after-scene') && !el.closest('.ig-phero')).forEach((el, i) => later(() => {
    if (scrollY < 10 && el.getBoundingClientRect().top < innerHeight * 0.9) { gsap.from(el, { y: 40, opacity: 0, duration: 1, ease: 'power3.out', delay: 1.2 + i * 0.15 }); return; }
    gsap.from(el, { y: 40, opacity: 0, ease: 'none',
      scrollTrigger: { trigger: el, start: atEnd(el) ? 'top bottom' : 'top 94%', end: atEnd(el) ? 'bottom bottom' : 'top 66%', scrub: 0.6 } });
  }));
  $$('[data-anim="scale-in"]').forEach(el => later(() => gsap.from(el, { scale: 0.94, opacity: 0, ease: 'none',
    scrollTrigger: { trigger: el, start: 'top 94%', end: 'top 64%', scrub: 0.6 } })));
  // count: every number in the block counts from 0 when it comes into view, and again on the next visit
  const fmt = (v, like) => { const r = Math.round(v); return like.indexOf(',') > -1 ? r.toLocaleString('en-US') : like.indexOf('.') > -1 && like.split('.')[1].length === 3 ? r.toLocaleString('de-DE') : String(r); };
  function counter(trigger, nodes) {
    const figs = nodes.map((node, j) => {
      const m = node.textContent.match(/\d[\d.,]*/); if (!m) return null;
      return { node, raw: node.textContent, num: m[0], to: parseInt(m[0].replace(/\D/g, ''), 10), o: { v: 0 }, late: j * 0.15 };
    }).filter(Boolean);
    const set = (f, v) => { f.node.textContent = f.raw.replace(f.num, fmt(v, f.num)); };
    figs.forEach(f => set(f, 0));
    ScrollTrigger.create({ trigger, start: 'top 85%',
      onEnter: () => figs.forEach(f => { gsap.killTweensOf(f.o); f.o.v = 0; gsap.to(f.o, { v: f.to, duration: 1.1, delay: f.late, ease: 'power2.out', onUpdate: () => set(f, f.o.v) }); }),
      onLeaveBack: () => figs.forEach(f => { gsap.killTweensOf(f.o); f.o.v = 0; set(f, 0); }) });
  }
  const textNodes = el => { const w = document.createTreeWalker(el, NodeFilter.SHOW_TEXT, { acceptNode: n => /\d/.test(n.textContent) ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_SKIP }); const out = []; while (w.nextNode()) out.push(w.currentNode); return out; };
  $$('[data-anim="count"]').forEach(el => later(() => counter(el, textNodes(el))));

  /* ---- ribbons in tiles and decorative ribbons: they draw in along their length with the scroll ---- */
  [...tileRibs, ...decorRibs.filter(r => !r.svg.closest('.after-scene'))].forEach(r => later(() => {   // (after a scene: below)
    const box = r.svg.parentElement;
    r.st.q = 0; r.render();
    if (scrollY < 10 && box.getBoundingClientRect().top < innerHeight * 0.5) { gsap.to(r.st, { q: 1, duration: 2.2, delay: 0.5, ease: 'power2.inOut', onUpdate: () => touch(r) }); return; }
    gsap.to(r.st, { q: 1, ease: 'none', onUpdate: () => touch(r), scrollTrigger: { trigger: box, start: 'top 92%', end: 'top 45%', scrub: 0.8 } });
    if (r.panning) gsap.fromTo(r.place, { x: r.place.x + 0.08 }, { x: r.place.x - 0.08, ease: 'none', onUpdate: () => touch(r), scrollTrigger: { trigger: box, start: 'top bottom', end: 'bottom top', scrub: 1 } });
  }));

  /* ---- figure tiles: rise in, label and caption fade up; the figures stay as written (they do not count up) ---- */
  $$('[data-tiles] .tile').forEach((t, i) => later(() => {
    gsap.from(t, { y: 70, opacity: 0, ease: 'none', scrollTrigger: { trigger: t, start: `top ${100 - (i % 2) * 3}%`, end: `top ${76 - (i % 2) * 3}%`, scrub: 0.6 } });
    // the label with the tile; each caption as its figure comes into view (low in a tall tile, it was done before it
    // showed on large screens)
    const lbl = $('.lbl', t);
    if (lbl && lbl.textContent.trim()) gsap.from(lbl, { y: 24, opacity: 0, ease: 'none', scrollTrigger: { trigger: t, start: 'top 85%', end: 'top 55%', scrub: 0.6 } });
    $$('.nums > div', t).forEach(f => {
      const cap = $('small', f);
      if (cap) gsap.from(cap, { y: 24, opacity: 0, ease: 'none', scrollTrigger: { trigger: f, start: 'top 96%', end: 'top 70%', scrub: 0.6 } });
    });
  }));

  /* ---- service cards: the section pins and the row slides sideways with the scroll ---- */
  // the statement just above the cards (its title and link) stays on screen with them: both go into one block that
  // pins, fitted to the screen (the cards' height follows what the statement leaves)
  $$('section.cards').forEach(sec => {
    const prev = sec.previousElementSibling;
    if (!prev || !prev.matches('.ig-section') || !$('.ig-statement', prev)) return;
    const box = document.createElement('div');
    box.className = 'cards-pin';
    sec.before(box); box.append(prev, sec);
  });
  const fitCards = () => $$('.cards-pin').forEach(box => {
    box.style.setProperty('--cards-h', Math.max(220, innerHeight - box.firstElementChild.offsetHeight - Math.max(60, innerHeight * 0.12)) + 'px');   // with some air above and below
  });
  fitCards();
  $$('section.cards').forEach(sec => later(() => {
    const track = $('.cards-track', sec), cards = $$('.card', track), pinEl = sec.closest('.cards-pin') || sec;
    const dist = () => Math.max(0, track.offsetWidth - root.clientWidth);
    const hz = gsap.to(track, { x: () => -dist(), ease: 'none',
      scrollTrigger: { trigger: pinEl, start: () => pinEl === sec ? 'center center' : 'top top', end: () => '+=' + dist(), pin: true, scrub: 0.8, invalidateOnRefresh: true, onRefreshInit: fitCards } });
    // swipe and drag: a sideways move on the cards scrolls the page by as much (the row follows the scroll), with a
    // little momentum on release; a sideways trackpad scroll does the same
    const st = hz.scrollTrigger, by = d => { const y = Math.min(st.end, Math.max(st.start, (lenis ? lenis.targetScroll : scrollY) + d)); lenis ? lenis.scrollTo(y, { immediate: true }) : scrollTo(0, y); };
    let drag = null, moved = false;
    track.addEventListener('pointerdown', e => { if (e.button) return; drag = { x: e.clientX, y: e.clientY, t: performance.now(), v: 0, side: null }; moved = false; });
    addEventListener('pointermove', e => {
      if (!drag) return;
      const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
      if (drag.side === null && Math.hypot(dx, dy) > 6) drag.side = Math.abs(dx) > Math.abs(dy);
      if (!drag.side) return;
      const now = performance.now(); drag.v = dx / Math.max(1, now - drag.t); drag.t = now;
      drag.x = e.clientX; drag.y = e.clientY; moved = true; by(-dx);
    });
    addEventListener('pointerup', () => {
      if (drag && drag.side && Math.abs(drag.v) > 0.3) { const o = { v: -drag.v * 16 }; gsap.to(o, { v: 0, duration: 0.7, ease: 'power2.out', onUpdate: () => by(o.v) }); }
      drag = null;
    });
    track.addEventListener('click', e => { if (moved) { e.preventDefault(); e.stopPropagation(); } }, true);   // a drag is not a click on a card's link
    track.addEventListener('dragstart', e => e.preventDefault());
    track.addEventListener('wheel', e => { if (Math.abs(e.deltaX) > Math.abs(e.deltaY)) { e.preventDefault(); by(e.deltaX); } }, { passive: false });
    const vw = root.clientWidth;
    cards.forEach((c, i) => {
      const pi = $('.pi', c), h3 = $('h3', c);
      // the blue shape opens once as the card arrives and then stays as designed; the photo under it never moves
      const first = c.getBoundingClientRect().left < vw * 0.85;
      gsap.set(c, { '--o': 0 });
      const tl = gsap.timeline({ scrollTrigger: first ? { trigger: c, start: 'top 88%', once: true } : { trigger: c, containerAnimation: hz, start: 'left 80%', once: true } });
      if (first) tl.from(c, { y: 50, opacity: 0, duration: 0.9, ease: 'power3.out' }, i * 0.1);
      tl.to(c, { '--o': 1, duration: 1.3, ease: 'expo.inOut' }, first ? 0.2 + i * 0.1 : 0);
      // hover: the cut eases open a little, the photo and title follow
      c.addEventListener('pointerenter', e => {
        if (e.pointerType !== 'mouse') return;
        gsap.to(c, { '--h': 1, duration: 1.1, ease: 'power3.out', overwrite: 'auto' });
        gsap.to(pi, { scale: 1.04, duration: 1.4, ease: 'power2.out', overwrite: 'auto' });
        gsap.to(h3, { x: 6, duration: 1.1, ease: 'power3.out', overwrite: 'auto' });
      });
      c.addEventListener('pointerleave', e => {
        if (e.pointerType !== 'mouse') return;
        gsap.to(c, { '--h': 0, duration: 1.1, ease: 'power3.out', overwrite: 'auto' });
        gsap.to(pi, { scale: 1, duration: 1.2, ease: 'power2.out', overwrite: 'auto' });
        gsap.to(h3, { x: 0, duration: 1, ease: 'power3.out', overwrite: 'auto' });
      });
    });
  }));

  /* ---- company pages: covers drift with the scroll; the gradient stays as set ---- */
  $$('.ig-cover.is-parallax .ig-cover__media img').forEach(img => later(() => {
    gsap.fromTo(img, { yPercent: -4 }, { yPercent: 4, ease: 'none', scrollTrigger: { trigger: img.closest('.ig-cover'), start: 'top bottom', end: 'bottom top', scrub: true } });
  }));
  /* ---- the section after the page hero's scene, timed as the home page's company scene after its hero ---- */
  // a ribbon between a statement and its texts sits half way between them, on every screen: measured drawn in full
  const centreRibbon = (sec, r) => {
    const h = $('.ig-page-statement', sec), n = $('.ig-page-notes', sec);
    if (!r || !r.place || !h || !n || !r.s) return;
    const q = r.st.q, vis = r.vis; r.st.q = 1; r.vis = true; r.render();
    n.style.marginTop = '';
    let g = r.ga.getBoundingClientRect(), hb = h.getBoundingClientRect().bottom, nt = n.getBoundingClientRect().top;
    // the gap between the statement and the texts holds the ribbon with air above and below (grows if it must)
    const air = innerWidth >= 760 ? Math.max(72, innerHeight * 0.1) : Math.max(32, innerHeight * 0.05), need = g.height + 2 * air;
    if (nt - hb < need) {
      n.style.marginTop = (parseFloat(getComputedStyle(n).marginTop) + need - (nt - hb)) + 'px'; nt = n.getBoundingClientRect().top;
      r.layout(); r.vis = true; r.render(); g = r.ga.getBoundingClientRect();   // the section grew: the ribbon's box with it
    }
    if (g.height) { r.place.y += ((hb + nt) / 2 - (g.top + g.height / 2)) / r.H; r.render(); g = r.ga.getBoundingClientRect(); }
    sec._ribMid = (hb + nt) / 2 - sec.getBoundingClientRect().top;   // where the ribbon sits in its section (its draw-in follows it)
    r.st.q = q; r.vis = vis; r.render();
  };
  $$('.after-scene').forEach(sec => later(() => {
    const r = decorRibs.find(x => sec.contains(x.svg));
    centreRibbon(sec, r);
    ScrollTrigger.addEventListener('refreshInit', () => { r && r.layout(); centreRibbon(sec, r); });
    // the ribbon draws in from left to right while it crosses the screen: from the moment it starts to come up from
    // the bottom until its middle is a third of the way down (tied to the section's top, it sits so low that it was
    // mostly drawn before it showed); the headline rises word by word, then the texts one after another
    const mid = () => sec._ribMid || sec.offsetHeight / 2;
    if (r) { r.st.q = 0; r.render(); gsap.to(r.st, { q: 1, ease: 'none', onUpdate: () => touch(r), scrollTrigger: { trigger: sec, start: () => `top+=${Math.round(mid())} 112%`, end: () => `top+=${Math.round(mid())} 34%`, scrub: 0.8, invalidateOnRefresh: true } }); }
    const hd = $('.ig-page-statement', sec);
    if (hd) gsap.from(splitWords(hd), { yPercent: 115, ease: 'none', stagger: 0.05, scrollTrigger: { trigger: sec, start: 'top 98%', end: 'top 40%', scrub: 0.6 } });
    // its other headings set to rise word by word (the contact form's title …), each as it comes into view
    $$('[data-anim="split"]', sec).forEach(x => splitTargets(x).forEach(h => { if (h === hd) return;
      gsap.from(splitWords(h), { yPercent: 115, ease: 'none', stagger: 0.04, scrollTrigger: { trigger: h, start: 'top 92%', end: 'top 58%', scrub: 0.6 } }); }));
    // and its fade-ups (fields, texts)
    $$('[data-anim="fade-up"]', sec).filter(x => !x.closest('.ig-page-notes')).forEach(x => gsap.from(x, { y: 40, opacity: 0, ease: 'none', scrollTrigger: { trigger: x, start: 'top 94%', end: 'top 66%', scrub: 0.6 } }));
    const ps = $$('.ig-page-notes > *', sec);
    // the texts under the ribbon sit low in the section: each comes in as it rises into the screen (tied to the
    // section's top they finished while still below it, on phones most of all)
    ps.forEach(p => gsap.from(p, { y: 40, opacity: 0, ease: 'none', scrollTrigger: { trigger: p, start: 'top 94%', end: 'top 64%', scrub: 0.6 } }));
  }));

  /* ---- the facility (Interlink): its list of services and its texts come in as the services' titles and texts do ---- */
  $$('.ig-page-list > li').forEach(li => later(() => gsap.from(li, { y: 32, opacity: 0, ease: 'none', scrollTrigger: { trigger: li, start: 'top 94%', end: 'top 68%', scrub: 0.6 } })));
  $$('.ig-page-facility .ig-page-notes > *').forEach(p => later(() => gsap.from(p, { y: 32, opacity: 0, ease: 'none', scrollTrigger: { trigger: p, start: 'top 94%', end: 'top 66%', scrub: 0.6 } })));
  // its photo opens from the bottom up with the scroll while the picture inside settles from a little closer
  $$('.ig-page-facility__img').forEach(f => later(() => {
    const im = $('img', f), st = { trigger: f, start: 'top 92%', end: 'top 48%', scrub: 0.6 };
    gsap.fromTo(f, { clipPath: 'inset(100% 0% 0% 0% round 6px)' }, { clipPath: 'inset(0% 0% 0% 0% round 6px)', ease: 'none', scrollTrigger: st });
    if (im) gsap.fromTo(im, { scale: 1.18 }, { scale: 1, ease: 'none', scrollTrigger: { ...st, end: 'top 30%' } });
  }));

  /* ---- services: each row comes in as the home page's blocks do, with the scroll; its wave appears from left to
         right behind a soft edge, as the home page's shapes draw in, over a long stretch of the scroll; under the
         pointer it ripples ---- */
  // on phones a row is tall (its photo, the title, the text, the mark last): timed by the row's top, the entrances
  // would end before its lower parts are on screen, so there each part comes in as it reaches the screen
  const svcPhone = matchMedia('(max-width: 760px)').matches;
  $$('.ig-svc__row').forEach(row => later(() => {
    const wave = $('.ig-svc__wave', row), path = wave && $('path', wave), text = $('.ig-svc__text', row), title = $('.ig-svc__title', row), fig = $('.ig-svc__img', row);
    const at = (el, start, end, scrub = 0.6) => ({ trigger: svcPhone ? el : row, start: 'top ' + start, end: 'top ' + end, scrub });
    if (fig && svcPhone) gsap.from(fig, { scale: 0.94, opacity: 0, ease: 'none', scrollTrigger: at(fig, '94%', '64%') });
    gsap.from(title, { y: 40, opacity: 0, ease: 'none', scrollTrigger: svcPhone ? at(title, '96%', '72%') : at(row, '94%', '66%') });
    if (text) gsap.from(text, { y: 40, opacity: 0, ease: 'none', scrollTrigger: svcPhone ? at(text, '96%', '70%') : at(row, '91%', '62%') });
    if (!path) return;
    const o = { p: 0 }; waveShow(wave, 0);
    gsap.to(o, { p: 1.18, ease: 'none', onUpdate: () => waveShow(wave, o.p), scrollTrigger: svcPhone ? at(wave, '95%', '55%', 1) : at(row, '95%', '45%', 1) });
    path._wv = { k: 1 };
    const ripple = (k, d) => gsap.to(path._wv, { k, duration: d, ease: 'elastic.out(1, 0.45)', overwrite: 'auto', onUpdate: () => path.setAttribute('d', markD(wave, path._wv.k)) });
    row.addEventListener('pointerenter', e => { if (e.pointerType === 'mouse') ripple(1.6, 0.9); });
    row.addEventListener('pointerleave', e => { if (e.pointerType === 'mouse') ripple(1, 1.1); });
  }));

  // one sorted refresh once everything exists, and again (debounced) when fonts or late resources settle
  let rf = 0, lastH = 0;
  const again = force => { clearTimeout(rf); rf = setTimeout(() => {
    const h = document.body.scrollHeight;
    if (!force && h === lastH) return;
    ScrollTrigger.sort(); ScrollTrigger.refresh(); lastH = document.body.scrollHeight;
  }, 120); };
  runLater(() => again(true));
  if (document.fonts && document.fonts.ready) document.fonts.ready.then(() => tasksDone && again());
  addEventListener('load', () => tasksDone && again());
  // the page's height changing later (a photo that loads when it nears the screen) moves everything below it: the
  // triggers are measured again, or the entrances further down would run before their texts are on screen
  if ('ResizeObserver' in window) new ResizeObserver(() => tasksDone && again()).observe(document.body);
};
