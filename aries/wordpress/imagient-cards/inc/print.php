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
	imagient_cards_print_page( $p, $mm );
	exit;
} );

function imagient_cards_print_page( $p, $mm ) {
	$font  = function ( $w ) {
		return esc_url( get_theme_file_uri( 'assets/fonts/area-' . $w . '.woff2' ) );
	};
	// the card is drawn at 300 dpi (1063 × 650 px) and scaled to 90 × 55 mm; the QR sits right, its bottom level
	// with the address line
	$q     = (int) round( $mm / 25.4 * 300 );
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
.bar button{font:inherit;background:#135eac;color:#fff;border:0;border-radius:6px;padding:8px 16px;cursor:pointer}
.pages{display:flex;flex-wrap:wrap;gap:24px;padding:24px}
.pg{position:relative;width:90mm;height:55mm;overflow:hidden;background:#fff;box-shadow:0 4px 16px rgba(0,0,0,.15);zoom:2}
.front{position:absolute;left:0;top:0;width:1063px;height:650px;transform:scale(<?php echo esc_attr( 90 / 25.4 * 96 / 1063 ); ?>);transform-origin:0 0}
.logo{position:absolute;left:860px;top:96px}.logo svg{display:block;width:107px;height:188px}
.who{position:absolute;left:97px;top:176px;max-width:740px}
.nm{font-size:55px;letter-spacing:-.4px;line-height:1.1;white-space:nowrap}.tt{font-size:29px;margin-top:12px}
.ct{position:absolute;left:97px;bottom:84px;list-style:none;font-size:29px;line-height:50px;max-width:<?php echo (int) ( $qx - 97 - 24 ); ?>px}
.ct li{white-space:nowrap}.ct i{display:inline-block;width:22px;height:22px;background:#135eac;margin:0 12px -1px 0}
.qr{position:absolute;left:<?php echo (int) $qx; ?>px;top:<?php echo (int) $qy; ?>px;width:<?php echo (int) $q; ?>px;height:<?php echo (int) $q; ?>px}.qr svg{display:block;width:100%;height:100%}
.back{background:url(<?php echo esc_url( $back ); ?>) center/cover no-repeat}
@media print{body{background:none}.bar{display:none}.pages{display:block;padding:0}.pg{zoom:1;box-shadow:none;break-after:page;page-break-after:always}}
</style>
</head>
<body>
<div class="bar"><strong><?php echo esc_html( $p['name'] ); ?></strong> · QR <?php echo (int) $mm; ?> mm · 90 × 55 mm, front and back
	<button type="button" onclick="print()">Save as PDF / Print</button>
	<span>In the print window: Destination <b>Save as PDF</b>, Margins <b>None</b>, <b>Background graphics</b> on.</span></div>
<div class="pages">
	<div class="pg"><div class="front">
		<div class="logo"><?php echo imagient_cards_logo( 'aries-group.svg' ); // phpcs:ignore WordPress.Security.EscapeOutput -- our own logo file ?></div>
		<div class="who"><div class="nm" id="nm"><?php echo esc_html( $p['name'] ); ?></div><?php if ( $p['title'] ) : ?><div class="tt"><?php echo esc_html( $p['title'] ); ?></div><?php endif; ?></div>
		<ul class="ct" id="ct"><?php foreach ( $lines as $l ) : ?><li><i></i><?php echo esc_html( $l ); ?></li><?php endforeach; ?></ul>
		<div class="qr" id="igc-qr" data-qr="<?php echo esc_attr( $p['qr'] ); ?>" data-color="#135eac"></div>
	</div></div>
	<div class="pg back"></div>
</div>
<script src="<?php echo esc_url( IMAGIENT_CARDS_URL . 'assets/vendor/qrcode.js' ); ?>"></script>
<script src="<?php echo esc_url( IMAGIENT_CARDS_URL . 'assets/cards.js?v=' . IMAGIENT_CARDS_VERSION . '.' . filemtime( IMAGIENT_CARDS_DIR . 'assets/cards.js' ) ); ?>"></script>
<script>
// a long name or line is made smaller to fit, never cut
document.fonts.ready.then(function () {
	function fit(el, max) { var s = parseFloat(getComputedStyle(el).fontSize); while (el.scrollWidth > max && s > 12) { s -= 1; el.style.fontSize = s + 'px'; } }
	fit(document.getElementById('nm'), 740);
	var ct = document.getElementById('ct'), max = ct.clientWidth || <?php echo (int) ( $qx - 97 - 24 ); ?>;
	ct.querySelectorAll('li').forEach(function (li) { fit(li, max); });
});
</script>
</body>
</html>
	<?php
}
