<?php
/**
 * The public side: the person's page at /c/CODE and the contact file at /c/CODE.vcf.
 */

defined( 'ABSPATH' ) || exit;

/** An inline logo from assets/logos (our own files). */
function imagient_cards_logo( $file, $class = '' ) {
	$path = IMAGIENT_CARDS_DIR . 'assets/logos/' . basename( $file );
	$svg  = is_readable( $path ) ? file_get_contents( $path ) : ''; // phpcs:ignore WordPress.WP.AlternativeFunctions
	return $class ? preg_replace( '/<svg\b/', '<svg class="' . esc_attr( $class ) . '"', $svg, 1 ) : $svg;
}

/** The text of a vCard 3.0 for a person. */
function imagient_cards_vcard( $p ) {
	$e   = function ( $s ) {
		return str_replace( array( '\\', "\r\n", "\n", ',', ';' ), array( '\\\\', '\\n', '\\n', '\\,', '\\;' ), (string) $s );
	};
	$tel = function ( $s ) {
		return preg_replace( '/[^0-9+]/', '', (string) $s );
	};
	$l   = array( 'BEGIN:VCARD', 'VERSION:3.0' );
	$l[] = 'N:' . $e( $p['last'] ) . ';' . $e( $p['first'] ) . ';;;';
	$l[] = 'FN:' . $e( $p['name'] );
	$l[] = 'ORG:' . $e( $p['co']['name'] );
	if ( $p['title'] ) {
		$l[] = 'TITLE:' . $e( $p['title'] );
	}
	if ( $p['phone'] ) {
		$l[] = 'TEL;TYPE=CELL,VOICE:' . $tel( $p['phone'] );
	}
	if ( $p['phone2'] ) {
		$l[] = 'TEL;TYPE=WORK,VOICE:' . $tel( $p['phone2'] );
	}
	if ( $p['email'] ) {
		$l[] = 'EMAIL;TYPE=INTERNET,WORK:' . $e( $p['email'] );
	}
	if ( $p['email2'] ) {
		$l[] = 'EMAIL;TYPE=INTERNET,WORK:' . $e( $p['email2'] );
	}
	if ( $p['address'] ) {
		$l[] = 'ADR;TYPE=WORK:;;' . $e( $p['address'] ) . ';;;;';
	}
	$l[] = 'URL:' . $e( $p['website'] );
	if ( $p['linkedin'] ) {
		$l[] = 'X-SOCIALPROFILE;TYPE=linkedin:' . $e( $p['linkedin'] );
	}
	$l[] = 'END:VCARD';
	return implode( "\r\n", $l ) . "\r\n";
}

// served before WordPress looks for a template (and before its canonical redirect)
add_action( 'template_redirect', function () {
	$code = (string) get_query_var( 'igc' );
	$slug = (string) get_query_var( 'igc_slug' );
	if ( '' === $code && '' === $slug ) {
		return;
	}
	$p = '' !== $slug ? imagient_cards_find_slug( $slug ) : imagient_cards_find( $code );
	if ( ! $p || '1' !== $p['active'] ) {
		// a card no longer in use (someone who left): the company's contact page
		$contact = get_page_by_path( 'contact' );
		wp_safe_redirect( $contact ? get_permalink( $contact ) : home_url( '/' ), 302 );
		exit;
	}
	do_action( 'litespeed_control_set_nocache', 'imagient card' );
	nocache_headers();
	header( 'X-Robots-Tag: noindex, nofollow' );
	// the QR's short link: on to the page with the person's name (302: the name, and so the link, can change)
	if ( '' === $slug && ! get_query_var( 'igc_vcf' ) ) {
		wp_safe_redirect( $p['url'], 302 );
		exit;
	}
	if ( get_query_var( 'igc_vcf' ) ) {
		$file = sanitize_title( $p['name'] ) ? sanitize_title( $p['name'] ) : 'contact';
		header( 'Content-Type: text/vcard; charset=utf-8' );
		header( 'Content-Disposition: attachment; filename="' . $file . '.vcf"' );
		echo imagient_cards_vcard( $p ); // phpcs:ignore WordPress.Security.EscapeOutput -- a vCard, escaped for its own format
		exit;
	}
	status_header( 200 );
	imagient_cards_page( $p );
	exit;
}, 1 );

/** The company's colour, darkened only as much as white text on it needs to read well (contrast 4.5:1). */
function imagient_cards_ink( $hex ) {
	$rgb = array_map( 'hexdec', str_split( ltrim( $hex, '#' ), 2 ) );
	$lum = function ( $c ) {
		$l = array_map( function ( $v ) {
			$v /= 255;
			return $v <= 0.03928 ? $v / 12.92 : pow( ( $v + 0.055 ) / 1.055, 2.4 );
		}, $c );
		return 0.2126 * $l[0] + 0.7152 * $l[1] + 0.0722 * $l[2];
	};
	for ( $i = 0; $i < 30 && 1.05 / ( $lum( $rgb ) + 0.05 ) < 4.5; $i++ ) {
		$rgb = array_map( function ( $v ) {
			return $v * 0.96;
		}, $rgb );
	}
	return vsprintf( '#%02x%02x%02x', array_map( 'round', $rgb ) );
}

/** The person's page: a phone-first card in the company's colour. */
function imagient_cards_page( $p ) {
	$c     = $p['co']['color'];
	$d     = imagient_cards_ink( $c );
	$font  = function ( $w ) {
		return esc_url( get_theme_file_uri( 'assets/fonts/area-' . $w . '.woff2' ) );
	};
	$tel   = function ( $s ) {
		return 'tel:' . preg_replace( '/[^0-9+]/', '', $s );
	};
	$map   = 'https://www.google.com/maps/search/?api=1&query=' . rawurlencode( $p['address'] );
	// the company's ribbon, as on the site (assets/ribbons, made by the build from the site's shapes)
	$rib   = IMAGIENT_CARDS_DIR . 'assets/ribbons/' . $p['company'] . '.svg';
	$rib   = is_readable( $rib ) ? file_get_contents( $rib ) : ''; // phpcs:ignore WordPress.WP.AlternativeFunctions
	$rib   = preg_replace( '/<svg\b/', '<svg aria-hidden="true"', $rib, 1 );
	$ic    = array(
		'call' => 'M6.6 10.8a15.1 15.1 0 0 0 6.6 6.6l2.2-2.2c.3-.3.7-.4 1-.2 1.1.4 2.3.6 3.6.6.6 0 1 .4 1 1V20c0 .6-.4 1-1 1A17 17 0 0 1 3 4c0-.6.4-1 1-1h3.5c.6 0 1 .4 1 1 0 1.3.2 2.5.6 3.6.1.3 0 .7-.2 1z',
		'mail' => 'M20 4H4a2 2 0 0 0-2 2v12c0 1.1.9 2 2 2h16a2 2 0 0 0 2-2V6a2 2 0 0 0-2-2zm0 4-8 5-8-5V6l8 5 8-5z',
		'web'  => 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm6.9 6h-3a15.7 15.7 0 0 0-1.4-3.6A8 8 0 0 1 18.9 8zM12 4c.8 1.2 1.5 2.5 1.9 4h-3.8c.4-1.4 1.1-2.8 1.9-4zM4.3 14a8.2 8.2 0 0 1 0-4h3.4a16.5 16.5 0 0 0 0 4zm.8 2h3c.3 1.3.8 2.5 1.4 3.6A8 8 0 0 1 5.1 16zm3-8h-3a8 8 0 0 1 4.4-3.6C8.9 5.5 8.4 6.7 8.1 8zM12 20c-.8-1.2-1.5-2.5-1.9-4h3.8c-.4 1.4-1.1 2.8-1.9 4zm2.3-6H9.7a14.7 14.7 0 0 1 0-4h4.6a14.7 14.7 0 0 1 0 4zm.3 5.6c.6-1.1 1.1-2.3 1.4-3.6h3a8 8 0 0 1-4.4 3.6zm1.7-5.6a16.5 16.5 0 0 0 0-4h3.4a8.2 8.2 0 0 1 0 4z',
		'pin'  => 'M12 2a7 7 0 0 0-7 7c0 5.3 7 13 7 13s7-7.7 7-13a7 7 0 0 0-7-7zm0 9.5a2.5 2.5 0 1 1 0-5 2.5 2.5 0 0 1 0 5z',
		'save' => 'M15 12a4 4 0 1 0-4-4 4 4 0 0 0 4 4zm-9-2V7H4v3H1v2h3v3h2v-3h3v-2zm9 4c-2.7 0-8 1.3-8 4v2h16v-2c0-2.7-5.3-4-8-4z',
		'in'   => 'M19 3a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM8.3 18.3V10H5.7v8.3zM7 8.8a1.5 1.5 0 1 0 0-3 1.5 1.5 0 0 0 0 3zm11.3 9.5v-4.6c0-2.4-1.3-3.6-3.1-3.6a2.7 2.7 0 0 0-2.4 1.3V10h-2.5v8.3h2.5V14c0-1.1.2-2.2 1.6-2.2s1.4 1.3 1.4 2.3v4.2z',
	);
	$i     = function ( $k ) use ( $ic ) {
		return '<svg viewBox="0 0 24 24" width="22" height="22" fill="currentColor" aria-hidden="true"><path d="' . $ic[ $k ] . '"/></svg>';
	};
	$vcf   = $p['vcf'];
	// the logo opens the company's page on the site (the Group's: the home page)
	$cpage = $p['co']['page'] ? get_page_by_path( $p['co']['page'] ) : null;
	$home  = $cpage ? get_permalink( $cpage ) : home_url( '/' );
	?><!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<script>document.documentElement.className+=' js'</script>
<meta name="robots" content="noindex, nofollow">
<meta name="theme-color" content="<?php echo esc_attr( $c ); ?>">
<title><?php echo esc_html( $p['name'] . ' – ' . $p['co']['name'] ); ?></title>
<link rel="icon" href="<?php echo esc_url( get_site_icon_url( 64 ) ); ?>">
<style>
@font-face{font-family:Area;src:url(<?php echo $font( 'regular' ); // phpcs:ignore ?>) format('woff2');font-weight:400;font-display:swap}
@font-face{font-family:Area;src:url(<?php echo $font( 'semibold' ); // phpcs:ignore ?>) format('woff2');font-weight:600;font-display:swap}
:root{--c:<?php echo esc_attr( $c ); ?>;--d:<?php echo esc_attr( $d ); ?>;--t:<?php echo esc_attr( $c ); ?>1a}
*{margin:0;padding:0;box-sizing:border-box}
body{font-family:Area,system-ui,sans-serif;background:#f3f6f9;color:#0f1b2a;-webkit-font-smoothing:antialiased}
a{color:inherit;text-decoration:none}
.top{position:relative;background:var(--c);height:clamp(300px,64vw,340px);overflow:hidden}
.in{position:relative;z-index:2;max-width:480px;margin:0 auto;padding:34px 28px 0}
.top .lg{width:54px;height:auto;display:block}.lk{display:inline-block}
.wrap{position:relative;max-width:480px;margin:0 auto;padding-bottom:28px}
.top .lg-group path[fill="#005DAC"]{fill:#fff}.top .lg-group path[fill="white"]{fill:var(--c)}.top .lg-group path:not([fill]),.top .lg-group path[fill="black"]{fill:#fff}
.band{position:absolute;left:0;bottom:84px;width:100%;height:clamp(84px,24vw,170px)}.band svg{display:block;width:100%;height:100%}
/* the ribbon comes in from the left, with a soft front, as on the site's home page; then the logo, the card, the
   list. Only once the page is on screen (html.go, set by the script at the end): opened from the iPhone's code
   scanner, the page loads in a sheet that is still sliding up. The mask is on a div around the SVG: Safari does
   not always animate one on an <svg> itself */
@media (prefers-reduced-motion:no-preference){
.js .band{-webkit-mask-image:linear-gradient(90deg,#000 0,#000 40%,transparent 60%);mask-image:linear-gradient(90deg,#000 0,#000 40%,transparent 60%);-webkit-mask-size:250% 100%;mask-size:250% 100%;-webkit-mask-repeat:no-repeat;mask-repeat:no-repeat;-webkit-mask-position:100% 0;mask-position:100% 0}
.js .top .lg,.js .card,.js .list,.js .ft{opacity:0}
.go .band{animation:igc-in 1.8s cubic-bezier(.3,.6,.2,1) .1s forwards}
.go .top .lg{animation:igc-up .7s ease-out both}
.go .card{animation:igc-up .7s cubic-bezier(.2,.7,.2,1) .3s both}.go .list{animation:igc-up .7s cubic-bezier(.2,.7,.2,1) .45s both}.go .ft{animation:igc-up .7s ease-out .6s both}
}
@keyframes igc-in{from{-webkit-mask-position:100% 0;mask-position:100% 0}to{-webkit-mask-position:0 0;mask-position:0 0}}
@keyframes igc-up{from{opacity:0;transform:translateY(18px)}to{opacity:1;transform:none}}
.card{position:relative;margin:-70px 16px 0;background:#fff;border-radius:6px;padding:24px 22px 22px;box-shadow:0 10px 30px rgba(15,40,70,.12);z-index:3}
h1{font-weight:600;font-size:clamp(26px,7.4vw,32px);line-height:1.1;letter-spacing:-.02em;overflow-wrap:anywhere}
.tt{color:#56657a;font-size:16px;margin-top:6px}.co{color:var(--d);font-size:15px;font-weight:600;margin-top:4px}
.save{display:flex;gap:10px;align-items:center;justify-content:center;margin-top:20px;background:var(--d);color:#fff;border-radius:3px;height:54px;font-size:18px;font-weight:600}
.save:active{opacity:.85}
.row{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin-top:12px}
.row a{display:flex;flex-direction:column;align-items:center;gap:6px;padding:12px 0;border-radius:3px;background:var(--t);color:var(--d);font-size:12px}
.list{margin:16px 16px 0;background:#fff;border-radius:6px;padding:6px 18px}
.list a{display:flex;gap:14px;align-items:center;padding:14px 0;border-bottom:1px solid #e8edf3;font-size:15px;color:#22324a;word-break:break-word}
.list a:last-child{border:0}.list i{flex:none;width:11px;height:11px;background:var(--c)}
/* the slogan as in the site's footer: the Group's blue, SemiBold */
.ft{padding:26px 28px 6px}.ft b{display:block;color:#145fad;font-weight:600;font-size:28px;line-height:1.1;letter-spacing:-.02em;margin-bottom:6px}.ft a{font-size:14px;color:#56657a}
.by{display:block;margin-top:22px;text-align:right;font-size:12px;color:#8995a6}.by a{font-size:12px;color:inherit;text-decoration:underline;text-underline-offset:2px}
</style>
</head>
<body>
<div class="top">
	<div class="in"><a class="lk" href="<?php echo esc_url( $home ); ?>" aria-label="<?php echo esc_attr( $p['co']['name'] ); ?>"><?php echo imagient_cards_logo( $p['co']['logo'], 'lg' . ( 'group' === $p['company'] ? ' lg-group' : '' ) ); // phpcs:ignore WordPress.Security.EscapeOutput -- our own logo file ?></a></div>
	<div class="band"><?php echo $rib; // phpcs:ignore WordPress.Security.EscapeOutput -- our own file ?></div>
</div>
<div class="wrap">
	<div class="card">
		<h1><?php echo esc_html( $p['name'] ); ?></h1>
		<?php if ( $p['title'] ) : ?><div class="tt"><?php echo esc_html( $p['title'] ); ?></div><?php endif; ?>
		<div class="co"><?php echo esc_html( $p['co']['name'] ); ?></div>
		<a class="save" href="<?php echo esc_url( $vcf ); ?>"><?php echo $i( 'save' ); // phpcs:ignore ?>Save contact</a>
		<div class="row">
			<?php if ( $p['phone'] ) : ?><a href="<?php echo esc_url( $tel( $p['phone'] ), array( 'tel' ) ); ?>"><?php echo $i( 'call' ); // phpcs:ignore ?>Call</a><?php endif; ?>
			<?php if ( $p['email'] ) : ?><a href="<?php echo esc_url( 'mailto:' . $p['email'], array( 'mailto' ) ); ?>"><?php echo $i( 'mail' ); // phpcs:ignore ?>Email</a><?php endif; ?>
			<a href="<?php echo esc_url( $home ); ?>"><?php echo $i( 'web' ); // phpcs:ignore ?>Website</a>
			<?php if ( $p['address'] ) : ?><a href="<?php echo esc_url( $map ); ?>" target="_blank" rel="noopener"><?php echo $i( 'pin' ); // phpcs:ignore ?>Map</a><?php endif; ?>
		</div>
	</div>
	<div class="list">
		<?php if ( $p['phone'] ) : ?><a href="<?php echo esc_url( $tel( $p['phone'] ), array( 'tel' ) ); ?>"><i></i><?php echo esc_html( $p['phone'] ); ?></a><?php endif; ?>
		<?php if ( $p['phone2'] ) : ?><a href="<?php echo esc_url( $tel( $p['phone2'] ), array( 'tel' ) ); ?>"><i></i><?php echo esc_html( $p['phone2'] ); ?></a><?php endif; ?>
		<?php if ( $p['email'] ) : ?><a href="<?php echo esc_url( 'mailto:' . $p['email'], array( 'mailto' ) ); ?>"><i></i><?php echo esc_html( $p['email'] ); ?></a><?php endif; ?>
		<?php if ( $p['email2'] ) : ?><a href="<?php echo esc_url( 'mailto:' . $p['email2'], array( 'mailto' ) ); ?>"><i></i><?php echo esc_html( $p['email2'] ); ?></a><?php endif; ?>
		<?php if ( $p['address'] ) : ?><a href="<?php echo esc_url( $map ); ?>" target="_blank" rel="noopener"><i></i><?php echo esc_html( $p['address'] ); ?></a><?php endif; ?>
		<?php if ( $p['linkedin'] ) : ?><a href="<?php echo esc_url( $p['linkedin'] ); ?>" target="_blank" rel="noopener"><i></i>LinkedIn</a><?php endif; ?>
	</div>
	<div class="ft"><b>Where possibilities arise</b><a href="<?php echo esc_url( $home ); ?>"><?php echo esc_html( wp_parse_url( home_url(), PHP_URL_HOST ) ); ?></a><span class="by">made by <a href="https://imagient.com/" target="_blank" rel="noreferrer noopener">imagient</a></span></div>
</div>
<script>
// the animations start once the page is on screen and has settled: half a second after it loads, or after it comes to
// the front; in any case after 3 s
(function () {
	var h = document.documentElement, done = false;
	function go() { if (!done) { done = true; requestAnimationFrame(function () { h.className += ' go'; }); } }
	function arm() {
		if ('hidden' === document.visibilityState) {
			document.addEventListener('visibilitychange', function v() { if ('visible' === document.visibilityState) { document.removeEventListener('visibilitychange', v); setTimeout(go, 350); } });
		} else {
			setTimeout(go, 500);
		}
	}
	if ('complete' === document.readyState) { arm(); } else { addEventListener('load', arm); }
	// back on the page from the browser's history: the animation once more
	addEventListener('pageshow', function (e) {
		if (e.persisted) { h.className = h.className.replace(/\s*\bgo\b/g, ''); done = false; setTimeout(go, 300); }
	});
	setTimeout(go, 3000);
})();
</script>
</body>
</html>
	<?php
}
