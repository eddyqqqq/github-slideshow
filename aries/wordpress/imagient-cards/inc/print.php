<?php
/**
 * The print page: the person's card for the print shop, as a PDF made in the browser (assets/print-pdf.js) from the
 * designer's artwork (assets/print/cards.pdf, made from the Illustrator file by tools/cards_print_template.py). The page
 * shows the PDF and downloads it.
 */

defined( 'ABSPATH' ) || exit;

add_action( 'admin_post_igc_print', function () {
	$id = isset( $_GET['post'] ) ? absint( $_GET['post'] ) : 0;
	check_admin_referer( 'igc_print_' . $id );
	if ( ! $id || ! current_user_can( 'edit_post', $id ) ) {
		wp_die( 'Not allowed.', 403 );
	}
	$p = imagient_cards_get( $id );
	if ( ! $p || ! $p['code'] ) {
		wp_die( 'This person has no card yet: publish them first.' );
	}
	imagient_cards_print_page( $p, ! empty( $_GET['download'] ) );
	exit;
} );

function imagient_cards_print_page( $p, $download = false ) {
	$v     = function ( $f ) {
		return esc_url( IMAGIENT_CARDS_URL . $f . '?v=' . IMAGIENT_CARDS_VERSION . '.' . filemtime( IMAGIENT_CARDS_DIR . $f ) );
	};
	$lines = array();
	foreach ( array( 'phone' => 'phone', 'phone2' => 'phone', 'email' => 'email', 'email2' => 'email', 'address' => 'address' ) as $k => $type ) {
		if ( $p[ $k ] ) {
			$lines[] = array( 'type' => $type, 'text' => $p[ $k ] );
		}
	}
	$file = sanitize_title( $p['name'] ) . '-card-print';
	$data = array(
		'name'     => $p['name'],
		'title'    => $p['title'],
		'lines'    => $lines,
		'qr'       => $p['qr'],
		'company'  => $p['co']['name'],
		// the artwork's pages: the backs, then the fronts' logos, in this order
		'art_page' => (int) array_search( $p['company'], array( 'group', 'shipping', 'interlink', 'logistics' ), true ),
		'art'      => $v( 'assets/print/cards.pdf' ),
		'fonts'    => array(
			'regular' => esc_url( get_theme_file_uri( 'assets/fonts/area-regular.woff2' ) ),
			'bold'    => esc_url( get_theme_file_uri( 'assets/fonts/area-bold.woff2' ) ),
		),
		'file'     => $file,
		'download' => (bool) $download,
	);
	?><!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title><?php echo esc_html( $file ); ?></title>
<style>
*{margin:0;padding:0;box-sizing:border-box}
html,body{height:100%}
body{display:flex;flex-direction:column;font:14px/1.5 system-ui,sans-serif;color:#1d2327;background:#e9edf2}
.bar{background:#fff;padding:14px 20px;border-bottom:1px solid #d7dde5;display:flex;gap:16px;align-items:center;flex-wrap:wrap}
.bar a.btn{background:#135eac;color:#fff;border-radius:6px;padding:8px 16px;text-decoration:none}.bar a.btn[aria-disabled=true]{opacity:.5;pointer-events:none}
.bar small{color:#56657a;flex-basis:100%}#st.err{color:#b32d2e}
iframe{flex:1;width:100%;border:0;background:#525659}
</style>
</head>
<body>
<div class="bar"><strong><?php echo esc_html( $p['name'] ); ?></strong>
	<a class="btn" id="dl" href="#" aria-disabled="true" download="<?php echo esc_attr( $file ); ?>.pdf">Download PDF for the print shop</a>
	<span id="st">Making the PDF…</span>
	<small>Ready to send to the print shop as it is: vector, CMYK, the fonts embedded; two pages, front and back, of 100 × 65 mm (the 90 × 55 mm card with 5 mm bleed on each side, as in the Illustrator file; trim box set).</small></div>
<iframe id="pv" title="The card, as a PDF"></iframe>
<script type="application/json" id="igc-card"><?php echo wp_json_encode( $data, JSON_HEX_TAG | JSON_HEX_AMP | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE ); ?></script>
<script src="<?php echo $v( 'assets/vendor/qrcode.js' ); // phpcs:ignore WordPress.Security.EscapeOutput -- escaped above ?>"></script>
<script src="<?php echo $v( 'assets/vendor/pdf-lib.min.js' ); // phpcs:ignore WordPress.Security.EscapeOutput ?>"></script>
<script src="<?php echo $v( 'assets/vendor/fontkit.min.js' ); // phpcs:ignore WordPress.Security.EscapeOutput ?>"></script>
<script src="<?php echo $v( 'assets/print-pdf.js' ); // phpcs:ignore WordPress.Security.EscapeOutput ?>"></script>
<script>
(function () {
	var d = JSON.parse(document.getElementById('igc-card').textContent), st = document.getElementById('st'), dl = document.getElementById('dl');
	function no(e) {
		st.className = 'err';
		st.textContent = 'The PDF could not be made: ' + (e && e.message ? e.message : String(e)) + '. Reload the page to try again.';
		if (window.console) { console.error(e); }
	}
	try {
		window.igcCardPdf(d).then(function (bytes) {
			var url = URL.createObjectURL(new Blob([bytes], { type: 'application/pdf' }));
			// shown here only where the browser has a PDF viewer; elsewhere the frame would download a second copy
			if (false !== navigator.pdfViewerEnabled) {
				document.getElementById('pv').src = url;
			} else {
				document.getElementById('pv').style.display = 'none';
			}
			dl.href = url;
			dl.removeAttribute('aria-disabled');
			st.textContent = '';
			if (d.download) { dl.click(); }
		}, no);
	} catch (e) { no(e); }
})();
</script>
</body>
</html>
	<?php
}
