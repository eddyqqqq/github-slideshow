<?php
/**
 * The print page: the person's card, front and back, at 90 × 55 mm, for the browser's "Save as PDF".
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
	$mm = isset( $_GET['qr'] ) && '10' === $_GET['qr'] ? 10 : 12;
	imagient_cards_print_page( $p, $mm, ! empty( $_GET['download'] ) );
	exit;
} );

function imagient_cards_print_page( $p, $mm, $download = false ) {
	$font  = function ( $w ) {
		return esc_url( get_theme_file_uri( 'assets/fonts/area-' . $w . '.woff2' ) );
	};
	// the card's design is measured in pixels at 300 dpi (1063 × 650 for 90 × 55 mm), written here in mm; the QR sits
	// right, its bottom level with the address line
	$q     = (int) round( $mm / 25.4 * 300 );
	$u     = function ( $px ) {
		return round( $px * 90 / 1063, 3 ) . 'mm'; // phpcs:ignore -- a number
	};
	$qx    = 967 - $q;
	$qy    = 560 - $q;
	$lines = array_filter( array( $p['phone'], $p['phone2'], $p['email'], $p['email2'], $p['address'] ) );
	$back  = IMAGIENT_CARDS_URL . 'assets/backs/' . $p['co']['back'];
	$file  = sanitize_title( $p['name'] ) . '-card-qr' . $mm . 'mm';
	?><!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title><?php echo esc_html( $file ); ?></title>
<style>
@font-face{font-family:Area;src:url(<?php echo $font( 'regular' ); // phpcs:ignore ?>) format('woff2');font-weight:400}
@page{size:90mm 55mm;margin:0}
*{margin:0;padding:0;box-sizing:border-box}
html{-webkit-print-color-adjust:exact;print-color-adjust:exact}
body{font-family:Area,sans-serif;color:#111;background:#e9edf2}
.bar{font:14px/1.5 system-ui,sans-serif;background:#fff;padding:14px 20px;border-bottom:1px solid #d7dde5;display:flex;gap:16px;align-items:center;flex-wrap:wrap}
.bar button{font:inherit;background:#135eac;color:#fff;border:1px solid #135eac;border-radius:6px;padding:8px 16px;cursor:pointer}.bar button.alt{background:#fff;color:#135eac}.bar button:disabled{opacity:.6;cursor:wait}.bar small{color:#56657a;flex-basis:100%}
.pages{display:flex;flex-wrap:wrap;gap:24px;padding:24px}
.pg{position:relative;width:90mm;height:55mm;overflow:hidden;background:#fff;break-inside:avoid}
.logo{position:absolute;left:<?php echo $u( 860 ); ?>;top:<?php echo $u( 96 ); ?>}.logo svg{display:block;width:<?php echo $u( 107 ); ?>;height:auto}.logo .s{fill:#005DAC}.logo .t{fill:#000}
.who{position:absolute;left:<?php echo $u( 97 ); ?>;top:<?php echo $u( 176 ); ?>;width:<?php echo $u( 740 ); ?>}
.nm{font-size:<?php echo $u( 55 ); ?>;letter-spacing:-.01em;line-height:1.1;white-space:nowrap}.tt{font-size:<?php echo $u( 29 ); ?>;margin-top:<?php echo $u( 12 ); ?>}
.ct{position:absolute;left:<?php echo $u( 97 ); ?>;bottom:<?php echo $u( 84 ); ?>;width:<?php echo $u( $qx - 97 - 24 ); ?>;list-style:none;font-size:<?php echo $u( 29 ); ?>;line-height:<?php echo $u( 50 ); ?>}
.ct li{white-space:nowrap}.ct i{display:inline-block;width:<?php echo $u( 22 ); ?>;height:<?php echo $u( 22 ); ?>;background:#135eac;margin:0 <?php echo $u( 12 ); ?> -.1mm 0}
.qr{position:absolute;left:<?php echo $u( $qx ); ?>;top:<?php echo $u( $qy ); ?>;width:<?php echo $u( $q ); ?>;height:<?php echo $u( $q ); ?>}.qr svg{display:block;width:100%;height:100%}
@media screen{.pg{zoom:2;box-shadow:0 2px 8px rgba(0,0,0,.15)}}
.back{background:url(<?php echo esc_url( $back ); ?>) center/cover no-repeat}
@media print{body{background:none}.bar{display:none}.pages{display:block;padding:0}.pg{break-after:page}}
</style>
</head>
<body data-back="<?php echo esc_url( $back ); ?>">
<div class="bar"><strong><?php echo esc_html( $p['name'] ); ?></strong> · QR <?php echo (int) $mm; ?> mm · 90 × 55 mm, front and back
	<button type="button" onclick="igcPrintPdf(this)">Download PDF for the print shop</button>
	<button type="button" class="alt" onclick="print()">Print here</button>
	<small>The PDF is ready to send: 96 × 61 mm pages (the 90 × 55 mm card with 3 mm bleed on each side, trim box set), front and back. "Print here" is for an office printer, at 90 × 55 mm.</small></div>
<div class="pages">
	<div class="pg">
		<div class="logo"><?php echo imagient_cards_logo( $p['co']['logo'] ); // phpcs:ignore WordPress.Security.EscapeOutput -- our own logo file ?></div>
		<div class="who"><div class="nm" id="nm"><?php echo esc_html( $p['name'] ); ?></div><?php if ( $p['title'] ) : ?><div class="tt"><?php echo esc_html( $p['title'] ); ?></div><?php endif; ?></div>
		<ul class="ct" id="ct"><?php foreach ( $lines as $l ) : ?><li><i></i><?php echo esc_html( $l ); ?></li><?php endforeach; ?></ul>
		<div class="qr" id="igc-qr" data-qr="<?php echo esc_attr( $p['qr'] ); ?>" data-color="#135eac"></div>
	</div>
	<div class="pg back"></div>
</div>
<script src="<?php echo esc_url( IMAGIENT_CARDS_URL . 'assets/vendor/qrcode.js' ); ?>"></script>
<script src="<?php echo esc_url( IMAGIENT_CARDS_URL . 'assets/cards.js?v=' . IMAGIENT_CARDS_VERSION . '.' . filemtime( IMAGIENT_CARDS_DIR . 'assets/cards.js' ) ); ?>"></script>
<script src="<?php echo esc_url( IMAGIENT_CARDS_URL . 'assets/print-pdf.js?v=' . IMAGIENT_CARDS_VERSION . '.' . filemtime( IMAGIENT_CARDS_DIR . 'assets/print-pdf.js' ) ); ?>"></script>
<script>
// a long name or line is made smaller to fit, never cut
document.fonts.ready.then(function () {
	function fit(el, max) { var s = parseFloat(getComputedStyle(el).fontSize); while (el.scrollWidth > max && s > 4) { s -= 0.25; el.style.fontSize = s + 'px'; } }
	var nm = document.getElementById('nm'); fit(nm, nm.parentNode.clientWidth);
	var ct = document.getElementById('ct'), max = ct.clientWidth;
	ct.querySelectorAll('li').forEach(function (li) { fit(li, max); });
	<?php if ( $download ) : ?>igcPrintPdf(document.querySelector('.bar button'));<?php endif; ?>
});
</script>
</body>
</html>
	<?php
}
