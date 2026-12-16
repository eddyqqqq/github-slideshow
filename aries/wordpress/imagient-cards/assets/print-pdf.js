/* Imagient Cards: the print shop's PDF, made in the browser from the print page.
   Two pages (front, back) of 96 × 61 mm: the 90 × 55 mm card with 3 mm of bleed on every side, its TrimBox set to
   the card. The front is drawn at 1200 dpi from the page's own layout (so it is the same card, long names made
   smaller included), the back at the 300 dpi of its artwork, its edges carried out into the bleed. */
(function () {
	'use strict';

	var MM = 72 / 25.4, TRIM_W = 90, TRIM_H = 55, BLEED = 3;
	var enc = new TextEncoder();

	// an image, tried twice (the second time past any cache) before giving up with a message that names it
	function loadImg(src, what, again) {
		return new Promise(function (ok, no) {
			var i = new Image();
			i.decoding = 'sync';
			i.onload = function () { ok(i); };
			i.onerror = function () {
				if (again || /^(data|blob):/.test(src)) {
					no(new Error('the ' + what + ' did not load'));
				} else {
					loadImg(src + (src.indexOf('?') < 0 ? '?' : '&') + 'r=' + Date.now(), what, true).then(ok, no);
				}
			};
			i.src = src;
		});
	}
	// an SVG as an image: well-formed for an image (one xmlns), from a blob, else from a data URL
	async function svgImg(svg, what) {
		svg = svg.replace(/(<svg\b[^>]*?)\s+xmlns="[^"]*"/, '$1').replace(/<svg\b/, '<svg xmlns="http://www.w3.org/2000/svg"');
		var url = URL.createObjectURL(new Blob([svg], { type: 'image/svg+xml' }));
		try {
			return await loadImg(url, what);
		} catch (e) {
			return loadImg('data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg), what);
		} finally {
			setTimeout(function () { URL.revokeObjectURL(url); }, 2000);
		}
	}

	/** The front: every part placed where the page shows it, at the scale of the canvas. */
	async function front(dpi) {
		var pg = document.querySelector('.pg'), R = pg.getBoundingClientRect();
		var px = dpi / 25.4, b = BLEED * px, W = Math.round((TRIM_W + 2 * BLEED) * px), H = Math.round((TRIM_H + 2 * BLEED) * px);
		var s = TRIM_W * px / R.width; // screen px of the page (zoomed or not) to canvas px
		var cv = document.createElement('canvas');
		cv.width = W;
		cv.height = H;
		var g = cv.getContext('2d');
		g.fillStyle = '#fff';
		g.fillRect(0, 0, W, H);
		var at = function (r) { return { x: b + (r.left - R.left) * s, y: b + (r.top - R.top) * s, w: r.width * s, h: r.height * s }; };

		// logo and QR: their SVG, coloured as on the page
		var lg = document.querySelector('.logo svg');
		var lsvg = lg.outerHTML.replace(/(<svg[^>]*>)/, '$1<style>.s{fill:#005DAC}.t{fill:#000}</style>');
		var r = at(lg.getBoundingClientRect());
		g.drawImage(await svgImg(lsvg, 'logo'), r.x, r.y, r.w, r.h);
		var qb = document.getElementById('igc-qr');
		r = at(qb.getBoundingClientRect());
		g.drawImage(await svgImg(window.igcQrSvg(qb.dataset.qr, qb.dataset.color || '#135eac', 0), 'QR code'), r.x, r.y, r.w, r.h);

		// the squares before the contact lines
		g.fillStyle = '#135eac';
		document.querySelectorAll('.ct i').forEach(function (el) {
			var q = at(el.getBoundingClientRect());
			g.fillRect(q.x, q.y, q.w, q.h);
		});

		// the text: each piece at its place on the page, on the font's baseline
		var k = s * R.width / pg.offsetWidth; // css px (font sizes) to canvas px
		g.fillStyle = '#111';
		g.textBaseline = 'alphabetic';
		document.querySelectorAll('.nm, .tt, .ct li').forEach(function (el) {
			var cs = getComputedStyle(el), node = [].find.call(el.childNodes, function (n) { return 3 === n.nodeType && n.textContent.trim(); });
			if (!node) {
				return;
			}
			var rg = document.createRange();
			rg.selectNodeContents(node);
			var rr = rg.getClientRects()[0];
			g.font = cs.fontWeight + ' ' + parseFloat(cs.fontSize) * k + 'px ' + cs.fontFamily;
			if ('letterSpacing' in g) {
				g.letterSpacing = ('normal' === cs.letterSpacing ? 0 : parseFloat(cs.letterSpacing) * k) + 'px';
			}
			var m = g.measureText(node.textContent), q = at(rr);
			g.fillText(node.textContent, q.x, q.y + m.fontBoundingBoxAscent);
		});
		return cv;
	}

	/** The back: the artwork (90 × 55 mm at 300 dpi), its last rows and columns stretched out into the bleed. */
	async function back(src) {
		var img = await loadImg(src, 'back of the card'), w = img.naturalWidth, h = img.naturalHeight, px = w / TRIM_W, b = Math.round(BLEED * px);
		var cv = document.createElement('canvas');
		cv.width = w + 2 * b;
		cv.height = h + 2 * b;
		var g = cv.getContext('2d');
		g.imageSmoothingEnabled = false;
		g.drawImage(img, b, b);
		g.drawImage(img, 0, 0, 1, h, 0, b, b, h);             // left
		g.drawImage(img, w - 1, 0, 1, h, w + b, b, b, h);     // right
		g.drawImage(img, 0, 0, w, 1, b, 0, w, b);             // top
		g.drawImage(img, 0, h - 1, w, 1, b, h + b, w, b);     // bottom
		g.drawImage(img, 0, 0, 1, 1, 0, 0, b, b);             // corners
		g.drawImage(img, w - 1, 0, 1, 1, w + b, 0, b, b);
		g.drawImage(img, 0, h - 1, 1, 1, 0, h + b, b, b);
		g.drawImage(img, w - 1, h - 1, 1, 1, w + b, h + b, b, b);
		return cv;
	}

	/** A canvas's pixels as RGB, compressed for the PDF (FlateDecode) where the browser can. */
	async function rgb(cv) {
		var d = cv.getContext('2d').getImageData(0, 0, cv.width, cv.height).data, out = new Uint8Array(cv.width * cv.height * 3);
		for (var i = 0, j = 0; i < d.length; i += 4) {
			out[j++] = d[i];
			out[j++] = d[i + 1];
			out[j++] = d[i + 2];
		}
		if ('undefined' === typeof CompressionStream) {
			return { data: out, flate: false };
		}
		var z = await new Response(new Blob([out]).stream().pipeThrough(new CompressionStream('deflate'))).arrayBuffer();
		return { data: new Uint8Array(z), flate: true };
	}

	/** A PDF of one image per page, each filling a 96 × 61 mm page whose TrimBox is the 90 × 55 mm card. */
	function pdf(pages, title) {
		var parts = [], len = 0, offs = [];
		var put = function (x) { var u = 'string' === typeof x ? enc.encode(x) : x; parts.push(u); len += u.length; };
		var obj = function (n, body, stream) {
			offs[n] = len;
			put(n + ' 0 obj\n' + body);
			if (stream) {
				put('\nstream\n');
				put(stream);
				put('\nendstream');
			}
			put('\nendobj\n');
		};
		var f = function (v) { return (Math.round(v * 1000) / 1000).toString(); };
		var W = (TRIM_W + 2 * BLEED) * MM, H = (TRIM_H + 2 * BLEED) * MM, b = BLEED * MM;
		put('%PDF-1.4\n%âãÏÓ\n');
		var n = pages.length, kids = [];
		for (var i = 0; i < n; i++) {
			kids.push((3 + i * 3) + ' 0 R');
		}
		obj(1, '<< /Type /Catalog /Pages 2 0 R >>');
		obj(2, '<< /Type /Pages /Count ' + n + ' /Kids [' + kids.join(' ') + '] >>');
		pages.forEach(function (p, i) {
			var o = 3 + i * 3, box = '[0 0 ' + f(W) + ' ' + f(H) + ']';
			obj(o, '<< /Type /Page /Parent 2 0 R /MediaBox ' + box + ' /BleedBox ' + box + ' /TrimBox [' + f(b) + ' ' + f(b) + ' ' + f(W - b) + ' ' + f(H - b) + '] /Resources << /XObject << /Im' + i + ' ' + (o + 2) + ' 0 R >> >> /Contents ' + (o + 1) + ' 0 R >>');
			var c = enc.encode('q ' + f(W) + ' 0 0 ' + f(H) + ' 0 0 cm /Im' + i + ' Do Q');
			obj(o + 1, '<< /Length ' + c.length + ' >>', c);
			obj(o + 2, '<< /Type /XObject /Subtype /Image /Width ' + p.w + ' /Height ' + p.h + ' /ColorSpace /DeviceRGB /BitsPerComponent 8' + (p.flate ? ' /Filter /FlateDecode' : '') + ' /Length ' + p.data.length + ' >>', p.data);
		});
		var info = 3 + n * 3;
		obj(info, '<< /Title (' + title.replace(/[()\\]/g, '') + ') /Producer (Imagient Cards) >>');
		var xref = len;
		put('xref\n0 ' + (info + 1) + '\n0000000000 65535 f \n');
		for (var j = 1; j <= info; j++) {
			put(('0000000000' + offs[j]).slice(-10) + ' 00000 n \n');
		}
		put('trailer\n<< /Size ' + (info + 1) + ' /Root 1 0 R /Info ' + info + ' 0 R >>\nstartxref\n' + xref + '\n%%EOF\n');
		return new Blob(parts, { type: 'application/pdf' });
	}

	async function make() {
		await document.fonts.ready;
		var fc = await front(1200), bc = await back(document.body.dataset.back);
		var a = await rgb(fc), z = await rgb(bc);
		return pdf([
			{ w: fc.width, h: fc.height, data: a.data, flate: a.flate },
			{ w: bc.width, h: bc.height, data: z.data, flate: z.flate },
		], document.title);
	}

	window.igcPrintPdf = async function (btn) {
		var label = btn ? btn.textContent : '';
		if (btn) {
			btn.disabled = true;
			btn.textContent = 'Making the PDF…';
		}
		try {
			var blob = await make(), a = document.createElement('a');
			a.href = URL.createObjectURL(blob);
			a.download = document.title + '-print-3mm-bleed.pdf';
			document.body.appendChild(a);
			a.click();
			setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 4000);
		} catch (e) {
			alert('The PDF could not be made: ' + (e && e.message ? e.message : String(e)) + '. Try again, or in Chrome.');
			if (window.console) {
				console.error(e);
			}
		} finally {
			if (btn) {
				btn.disabled = false;
				btn.textContent = label;
			}
		}
	};
})();
