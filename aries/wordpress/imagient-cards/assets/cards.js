/* Imagient Cards: the QR code of a person, drawn to match the card (soft square dots, rounded eyes, Aries blue).
   Used on the person's edit screen (preview + download) and on the print page. Needs qrcode.js (qrcode-generator). */
(function () {
	'use strict';

	/** The SVG of a QR code for text, in color; margin = white modules around it (0 on the card, 2 for a download). */
	function igcQrSvg(text, color, margin) {
		margin = margin || 0;
		var qr;
		try {
			qr = qrcode(0, 'M');
			qr.addData(text, 'Alphanumeric');
			qr.make();
		} catch (e) {
			qr = qrcode(0, 'M');
			qr.addData(text, 'Byte');
			qr.make();
		}
		var n = qr.getModuleCount(), s = n + 2 * margin, out = [];
		function eye(r, c) {
			return r < 7 && c < 7 || r < 7 && c >= n - 7 || r >= n - 7 && c < 7;
		}
		out.push('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ' + s + ' ' + s + '" width="' + s * 10 + '" height="' + s * 10 + '" shape-rendering="geometricPrecision">');
		if (margin) {
			out.push('<rect width="' + s + '" height="' + s + '" fill="#fff"/>');
		}
		out.push('<g fill="' + color + '">');
		for (var r = 0; r < n; r++) {
			for (var c = 0; c < n; c++) {
				if (!eye(r, c) && qr.isDark(r, c)) {
					out.push('<rect x="' + (c + margin + 0.06) + '" y="' + (r + margin + 0.06) + '" width=".88" height=".88" rx=".32"/>');
				}
			}
		}
		[[0, 0], [0, n - 7], [n - 7, 0]].forEach(function (e) {
			var x = e[1] + margin, y = e[0] + margin;
			out.push('<rect x="' + (x + 0.5) + '" y="' + (y + 0.5) + '" width="6" height="6" rx="1.9" fill="none" stroke="' + color + '" stroke-width="1"/>');
			out.push('<rect x="' + (x + 2) + '" y="' + (y + 2) + '" width="3" height="3" rx=".9"/>');
		});
		out.push('</g></svg>');
		return out.join('');
	}
	window.igcQrSvg = igcQrSvg;

	function save(blob, name) {
		var a = document.createElement('a');
		a.href = URL.createObjectURL(blob);
		a.download = name;
		document.body.appendChild(a);
		a.click();
		setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
	}

	function init() {
		var box = document.getElementById('igc-qr');
		if (!box || !box.dataset.qr) {
			return;
		}
		var text = box.dataset.qr, color = box.dataset.color || '#135eac', name = (box.dataset.name || 'card') + '-qr';
		box.innerHTML = igcQrSvg(text, color, 0);
		var svg = box.querySelector('svg');
		svg.removeAttribute('width');
		svg.removeAttribute('height');

		document.querySelectorAll('[data-igc-download]').forEach(function (b) {
			b.addEventListener('click', function () {
				var file = igcQrSvg(text, color, 2);
				if ('svg' === b.dataset.igcDownload) {
					save(new Blob([file], { type: 'image/svg+xml' }), name + '.svg');
					return;
				}
				// PNG: about 1200 px, sharp enough for any print size of a QR
				var img = new Image(), url = URL.createObjectURL(new Blob([file], { type: 'image/svg+xml' }));
				img.onload = function () {
					var px = 1200, cv = document.createElement('canvas');
					cv.width = cv.height = px;
					var g = cv.getContext('2d');
					g.fillStyle = '#fff';
					g.fillRect(0, 0, px, px);
					g.drawImage(img, 0, 0, px, px);
					URL.revokeObjectURL(url);
					cv.toBlob(function (blob) { save(blob, name + '.png'); }, 'image/png');
				};
				img.src = url;
			});
		});
	}

	if ('loading' === document.readyState) {
		document.addEventListener('DOMContentLoaded', init);
	} else {
		init();
	}
})();
