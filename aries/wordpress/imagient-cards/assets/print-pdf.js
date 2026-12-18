/**
 * Imagient Cards: the card for the print shop, made in the browser as a vector PDF in CMYK, as in the designer's
 * Illustrator file.
 *  - 90 × 55 mm trim with 3 mm bleed on each side: 96 × 61 mm pages, TrimBox and BleedBox set.
 *  - Page 1, the front: the company's logo from the artwork (assets/print/cards.pdf); the person's name, title and
 *    lines in Area (the site's own fonts, embedded, with the font's kerning and ligatures); the squares before the
 *    lines and the QR code, as wide as the logo. All of it vector.
 *  - Page 2, the back: the company's back from the artwork, as it is, its edges carried 3 mm out for the bleed.
 * Measures are in points, taken from the Illustrator file (origin: the bottom left corner of the trim).
 * Uses pdf-lib (the PDF) and fontkit (reads the fonts, lays the text out), in assets/vendor, MIT.
 */
(function () {
	'use strict';

	var P = window.PDFLib, BL = 3 * 72 / 25.4, TW = 255.118, TH = 155.906;
	var BLUE = [0.94, 0.68, 0, 0], BLACK = [0, 0, 0, 1];
	var L = {
		name: { x: 23.0459, y: 100.9248, size: 13 },
		title: { x: 23.0459, y: 89.7451, size: 7 },
		// the squares: the last line's sits on the bottom margin, the others above it, one pitch apart; a line's
		// baseline is half a point above the bottom of its square
		sq: { x: 23.118, w: 5.155, h: 6.163, bottom: 23.118, pitch: 11.7645, base: 0.4995 },
		line: { size: 7, x: 30.4336, xEmail: 31.3572 },
		qr: { x: 206.4, y: 23.118, size: 25.6 },
		right: 198.4 // text ends before this (8 pt from the logo and the QR code), or is made smaller to fit
	};

	async function bytes(url, what) {
		var r;
		try {
			r = await fetch(url, { credentials: 'same-origin' });
		} catch (e) {
			throw new Error('the ' + what + ' did not load');
		}
		if (!r.ok || /text\/html/.test(r.headers.get('content-type') || '')) {
			throw new Error('the ' + what + ' did not load (' + r.status + ')');
		}
		return r.arrayBuffer();
	}

	// A font, embedded as Illustrator does: a Type 1 font with its CFF program (FontFile3 /Type1C) and its own encoding
	// (codes 1, 2, 3… for the glyphs the card uses, by name), so the font's ligatures and alternates (fi, the
	// figures' +) and its kerning come out as in the design, in any PDF reader or RIP. The site's fonts are WOFF2:
	// fontkit unpacks them (and lays the text out); the CFF table is taken from there.
	function Font(doc, buf) {
		var f = window.fontkit.create(new Uint8Array(buf)), dir = f.directory, src = buf;
		if ('function' === typeof f._decompress) {
			f._decompress(); // a WOFF2
			src = f.stream.buffer;
		}
		var e = dir && dir.tables && dir.tables['CFF '];
		if (!e || e.transformVersion) {
			throw new Error('the font could not be read');
		}
		this.cff = new Uint8Array(src.buffer ? src.buffer : src, (src.byteOffset || 0) + e.offset, e.length).slice();
		this.fk = f;
		this.doc = doc;
		this.ref = doc.context.nextRef();
		this.codes = {};
		this.list = [];
	}

	// a line of text: its glyphs as codes of this font, with the kerning, in a TJ array; and its width at 1 pt
	Font.prototype.run = function (str) {
		var fk = this.fk, lay = fk.layout(str), k = 1000 / fk.unitsPerEm, self = this;
		var arr = P.PDFArray.withContext(this.doc.context), w = 0;
		lay.glyphs.forEach(function (g, i) {
			var code = self.codes[g.id];
			if (!code) {
				if (self.list.length >= 255) {
					throw new Error('too many different letters');
				}
				self.list.push(g);
				code = self.codes[g.id] = self.list.length;
			}
			arr.push(P.PDFHexString.of((code < 16 ? '0' : '') + code.toString(16)));
			var kern = lay.positions[i].xAdvance - g.advanceWidth;
			if (kern) {
				arr.push(P.PDFNumber.of(Math.round(-kern * k * 1000) / 1000));
			}
			w += lay.positions[i].xAdvance;
		});
		return { arr: arr, width: w / fk.unitsPerEm };
	};

	// the font's objects, once every line is written
	Font.prototype.write = function () {
		var c = this.doc.context, fk = this.fk, k = 1000 / fk.unitsPerEm, name = fk.postscriptName.replace(/[^\w.-]/g, '');
		var diff = [1], widths = [], cmap = [];
		this.list.forEach(function (g, i) {
			diff.push(P.PDFName.of(g.name));
			widths.push(Math.round(g.advanceWidth * k));
			var u = (g.codePoints || []).map(function (cp) {
				return ('000' + cp.toString(16)).slice(-4);
			}).join('');
			if (u) {
				cmap.push('<' + ((i + 1) < 16 ? '0' : '') + (i + 1).toString(16) + '> <' + u + '>');
			}
		});
		var bb = fk.bbox, os2 = fk['OS/2'] || {};
		var file = c.flateStream(this.cff, { Subtype: 'Type1C' });
		var desc = c.obj({
			Type: 'FontDescriptor', FontName: name, Flags: 32, ItalicAngle: 0, StemV: 80,
			FontBBox: [bb.minX * k, bb.minY * k, bb.maxX * k, bb.maxY * k].map(Math.round),
			Ascent: Math.round(fk.ascent * k), Descent: Math.round(fk.descent * k), CapHeight: Math.round((fk.capHeight || os2.capHeight || fk.ascent) * k),
			FontFile3: c.register(file)
		});
		var tu = c.flateStream('/CIDInit /ProcSet findresource begin 12 dict begin begincmap /CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def /CMapName /Adobe-Identity-UCS def /CMapType 2 def 1 begincodespacerange <01> <ff> endcodespacerange ' +
			cmap.length + ' beginbfchar ' + cmap.join(' ') + ' endbfchar endcmap CMapName currentdict /CMap defineresource pop end end');
		c.assign(this.ref, c.obj({
			Type: 'Font', Subtype: 'Type1', BaseFont: name, FirstChar: 1, LastChar: this.list.length, Widths: widths,
			Encoding: c.obj({ Type: 'Encoding', Differences: diff }), FontDescriptor: c.register(desc), ToUnicode: c.register(tu)
		}));
	};

	function text(page, font, key, str, x, y, size, color, max) {
		var r = font.run(str);
		if (r.width * size > max) {
			size = max / r.width; // a long name or line is made smaller, never cut
		}
		page.pushOperators(
			P.beginText(),
			P.setFontAndSize(key, size),
			P.setFillingCmykColor(color[0], color[1], color[2], color[3]),
			P.setTextMatrix(1, 0, 0, 1, BL + x, BL + y),
			P.PDFOperator.of(P.PDFOperatorNames.ShowTextAdjusted, [r.arr]),
			P.endText()
		);
	}

	// rectangles filled as one path, so there is no seam where they touch
	function rects(page, list, color) {
		var ops = [P.pushGraphicsState(), P.setFillingCmykColor(color[0], color[1], color[2], color[3])];
		list.forEach(function (r) {
			ops.push(P.rectangle(BL + r[0], BL + r[1], r[2], r[3]));
		});
		ops.push(P.fill(), P.popGraphicsState());
		page.pushOperators.apply(page, ops);
	}

	// the QR code: square modules, each row's dark runs as one rectangle
	function qrRects(text) {
		var qr;
		try {
			qr = window.qrcode(0, 'M');
			qr.addData(text, 'Alphanumeric');
			qr.make();
		} catch (e) {
			qr = window.qrcode(0, 'M');
			qr.addData(text, 'Byte');
			qr.make();
		}
		var n = qr.getModuleCount(), m = L.qr.size / n, out = [];
		for (var r = 0; r < n; r++) {
			for (var c = 0; c < n; c++) {
				if (qr.isDark(r, c)) {
					var c0 = c;
					while (c + 1 < n && qr.isDark(r, c + 1)) {
						c++;
					}
					out.push([L.qr.x + c0 * m, L.qr.y + (n - 1 - r) * m, (c - c0 + 1) * m, m]);
				}
			}
		}
		return out;
	}

	// a page of the artwork at the trim. With bleed, its edges are carried out over the 3 mm: a strip of 0.05 pt just
	// inside each edge of the artwork is stretched over that side and corner. The bands go first, a little under the
	// trim (so no hairline shows where they meet it), then the artwork itself over the trim, untouched
	function art(page, key, bleed) {
		var e = 0.05, i = 0.02, s = BL / e, ov = 0.5;
		// per axis: [start, length, scale, offset] of the band before the trim, the trim, and the band after it
		function axis(t, band) {
			return [[0, BL + ov, s, -s * i], band ? [BL - ov, t + 2 * ov, 1, BL] : [BL, t, 1, BL], [BL + t - ov, BL + ov, s, BL + t - s * (t - i - e)]];
		}
		var parts = [];
		if (bleed) {
			axis(TW, true).forEach(function (x, xi) {
				axis(TH, true).forEach(function (y, yi) {
					if (1 !== xi || 1 !== yi) {
						parts.push([x, y]);
					}
				});
			});
		}
		parts.push([axis(TW)[1], axis(TH)[1]]);
		parts.forEach(function (p) {
			var x = p[0], y = p[1];
			page.pushOperators(
				P.pushGraphicsState(),
				P.rectangle(x[0], y[0], x[1], y[1]),
				P.clip(),
				P.endPath(),
				P.concatTransformationMatrix(x[2], 0, 0, y[2], x[3], y[3]),
				P.drawObject(key),
				P.popGraphicsState()
			);
		});
	}

	function boxes(page) {
		page.setBleedBox(0, 0, TW + 2 * BL, TH + 2 * BL);
		page.setTrimBox(BL, BL, TW, TH);
	}

	async function make(d) {
		if (!P || !window.fontkit || !window.qrcode) {
			throw new Error('the PDF tools did not load');
		}
		var got = await Promise.all([bytes(d.art, 'card artwork'), bytes(d.fonts.regular, 'Area font'), bytes(d.fonts.bold, 'Area Bold font')]);
		var doc = await P.PDFDocument.create();
		var tpl = await P.PDFDocument.load(got[0]);
		var art2 = await doc.embedPages([tpl.getPage(4 + d.art_page), tpl.getPage(d.art_page)]);
		var reg = new Font(doc, got[1]), bold = new Font(doc, got[2]);
		var size = [TW + 2 * BL, TH + 2 * BL];

		// the front
		var f = doc.addPage(size);
		boxes(f);
		art(f, f.node.newXObject('Art', art2[0].ref), false);
		var kr = f.node.newFontDictionary('Area', reg.ref), kb = f.node.newFontDictionary('AreaBold', bold.ref);
		text(f, bold, kb, d.name, L.name.x, L.name.y, L.name.size, BLACK, L.right - L.name.x);
		if (d.title) {
			text(f, reg, kr, d.title, L.title.x, L.title.y, L.title.size, BLACK, L.right - L.title.x);
		}
		var sq = [], n = d.lines.length;
		d.lines.forEach(function (ln, i) {
			var b = L.sq.bottom + (n - 1 - i) * L.sq.pitch, x = 'email' === ln.type ? L.line.xEmail : L.line.x;
			sq.push([L.sq.x, b, L.sq.w, L.sq.h]);
			text(f, reg, kr, ln.text, x, b + L.sq.base, L.line.size, BLACK, L.right - x);
		});
		reg.write();
		bold.write();
		rects(f, sq, BLUE);
		rects(f, qrRects(d.qr), BLUE);

		// the back
		var b = doc.addPage(size);
		boxes(b);
		art(b, b.node.newXObject('Art', art2[1].ref), true);

		doc.setTitle(d.file);
		doc.setAuthor(d.company);
		doc.setCreator('Imagient Cards');
		doc.setProducer('Imagient Cards');
		return doc.save({ useObjectStreams: false });
	}

	window.igcCardPdf = make;
})();
