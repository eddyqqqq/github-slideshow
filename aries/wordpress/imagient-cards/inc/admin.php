<?php
/**
 * wp-admin: the person's fields, the QR and print buttons, the list of people.
 */

defined( 'ABSPATH' ) || exit;

add_action( 'add_meta_boxes_ig_card', function () {
	add_meta_box( 'igc-details', 'Person', 'imagient_cards_box_details', 'ig_card', 'normal', 'high' );
	add_meta_box( 'igc-print', 'QR code and print', 'imagient_cards_box_print', 'ig_card', 'side', 'high' );
} );

// "Featured image" reads as the person's photo
add_filter( 'admin_post_thumbnail_html', function ( $html, $post_id ) {
	return 'ig_card' === get_post_type( $post_id ) ? '<p class="description">Photo on the person\'s page (optional, square works best). Without one, the page shows their initials.</p>' . $html : $html;
}, 10, 2 );
add_action( 'do_meta_boxes', function () {
	remove_meta_box( 'postimagediv', 'ig_card', 'side' );
	add_meta_box( 'postimagediv', 'Photo', 'post_thumbnail_meta_box', 'ig_card', 'side', 'low' );
} );

function imagient_cards_box_details( $post ) {
	$p = imagient_cards_get( $post );
	$is_new = 'auto-draft' === $post->post_status;
	wp_nonce_field( 'igc_save', 'igc_nonce' );
	$v = function ( $k, $default = '' ) use ( $p, $is_new ) {
		return $is_new && '' === $p[ $k ] ? $default : $p[ $k ];
	};
	$row = function ( $k, $label, $html ) {
		echo '<tr><th scope="row"><label for="igc-' . esc_attr( $k ) . '">' . esc_html( $label ) . '</label></th><td>' . $html . '</td></tr>'; // phpcs:ignore WordPress.Security.EscapeOutput
	};
	$input = function ( $k, $type = 'text', $default = '', $extra = '' ) use ( $v ) {
		return '<input class="regular-text" type="' . esc_attr( $type ) . '" id="igc-' . esc_attr( $k ) . '" name="igc[' . esc_attr( $k ) . ']" value="' . esc_attr( $v( $k, $default ) ) . '" ' . $extra . '>';
	};
	$f = imagient_cards_fields();
	echo '<table class="form-table" role="presentation"><tbody>';
	$row( 'first', $f['first'], $input( 'first', 'text', '', 'required' ) );
	$row( 'last', $f['last'], $input( 'last', 'text', '', 'required' ) );
	$row( 'title', $f['title'], $input( 'title' ) );
	$opts = '';
	foreach ( imagient_cards_companies() as $k => $c ) {
		$opts .= '<option value="' . esc_attr( $k ) . '"' . selected( $p['company'], $k, false ) . '>' . esc_html( $c['name'] ) . '</option>';
	}
	$row( 'company', $f['company'], '<select id="igc-company" name="igc[company]">' . $opts . '</select><p class="description">Sets the page colour, the logo on the page and the back of the printed card.</p>' );
	$row( 'phone', $f['phone'], $input( 'phone', 'tel', '+40 ' ) );
	$row( 'phone2', $f['phone2'], $input( 'phone2', 'tel' ) );
	$row( 'email', $f['email'], $input( 'email', 'email' ) );
	$row( 'email2', $f['email2'], $input( 'email2', 'email' ) );
	$row( 'address', $f['address'], $input( 'address', 'text', '175 Mamaia Blvd., 900565 Constanta, Romania' ) );
	$row( 'website', $f['website'], $input( 'website', 'url', home_url( '/' ) ) );
	$row( 'linkedin', $f['linkedin'], $input( 'linkedin', 'url' ) );
	$row( 'code', $f['code'], $input( 'code', 'text', '', 'maxlength="24" style="text-transform:uppercase;width:10em"' ) . '<p class="description">Letters, digits and "-". Left empty, it is made from the initials (DS, DS2…). Changing it later breaks the QR codes already printed.</p>' );
	$row( 'active', $f['active'], '<label><input type="checkbox" name="igc[active]" value="1"' . checked( $is_new || '1' === $p['active'], true, false ) . '> The page is on</label><p class="description">Off (someone who left): scanning their card opens the Contact page.</p>' );
	echo '</tbody></table>';
}

function imagient_cards_box_print( $post ) {
	$p = imagient_cards_get( $post );
	if ( 'publish' !== $post->post_status || ! $p['code'] ) {
		echo '<p>Publish the person to get their link, QR code and print files.</p>';
		return;
	}
	$print = function ( $mm ) use ( $post ) {
		return wp_nonce_url( admin_url( 'admin-post.php?action=igc_print&post=' . $post->ID . '&qr=' . $mm ), 'igc_print_' . $post->ID );
	};
	echo '<p><a href="' . esc_url( $p['url'] ) . '" target="_blank" rel="noopener"><strong>' . esc_html( preg_replace( '#^https?://#', '', $p['url'] ) ) . '</strong></a>' . ( '1' !== $p['active'] ? ' <em>(off)</em>' : '' ) . '</p>';
	echo '<div id="igc-qr" data-qr="' . esc_attr( $p['qr'] ) . '" data-color="#135eac" data-name="' . esc_attr( sanitize_title( $p['name'] ) ) . '" style="width:150px;margin:8px 0 12px"></div>';
	echo '<p><a class="button button-primary" href="' . esc_url( $print( 12 ) ) . '" target="_blank">Print card – QR 12 mm</a></p>';
	echo '<p><a class="button" href="' . esc_url( $print( 10 ) ) . '" target="_blank">Print card – QR 10 mm</a></p>';
	echo '<p><button type="button" class="button" data-igc-download="svg">Download QR (SVG)</button> <button type="button" class="button" data-igc-download="png">PNG</button></p>';
	echo '<p><a href="' . esc_url( home_url( '/c/' . $p['code'] . '.vcf' ) ) . '">Contact file (.vcf)</a></p>';
	echo '<p class="description">The print page opens the browser\'s print window: choose <strong>Save as PDF</strong> for a 90 × 55 mm file, front and back.</p>';
}

add_action( 'save_post_ig_card', function ( $post_id, $post ) {
	static $busy = false;
	if ( $busy ) {
		return;
	}
	if ( ! isset( $_POST['igc_nonce'] ) || ! wp_verify_nonce( sanitize_key( wp_unslash( $_POST['igc_nonce'] ) ), 'igc_save' ) ) {
		return;
	}
	if ( ( defined( 'DOING_AUTOSAVE' ) && DOING_AUTOSAVE ) || ! current_user_can( 'edit_post', $post_id ) ) {
		return;
	}
	$in  = isset( $_POST['igc'] ) && is_array( $_POST['igc'] ) ? wp_unslash( $_POST['igc'] ) : array(); // phpcs:ignore WordPress.Security.ValidatedSanitizedInput -- each field is sanitized below
	$get = function ( $k ) use ( $in ) {
		return isset( $in[ $k ] ) ? trim( (string) $in[ $k ] ) : '';
	};
	$val = array(
		'first'    => sanitize_text_field( $get( 'first' ) ),
		'last'     => sanitize_text_field( $get( 'last' ) ),
		'title'    => sanitize_text_field( $get( 'title' ) ),
		'company'  => array_key_exists( $get( 'company' ), imagient_cards_companies() ) ? $get( 'company' ) : 'group',
		'phone'    => preg_replace( '/[^0-9+ ()\-.]/', '', $get( 'phone' ) ),
		'phone2'   => preg_replace( '/[^0-9+ ()\-.]/', '', $get( 'phone2' ) ),
		'email'    => sanitize_email( $get( 'email' ) ),
		'email2'   => sanitize_email( $get( 'email2' ) ),
		'address'  => sanitize_text_field( $get( 'address' ) ),
		'website'  => esc_url_raw( $get( 'website' ) ),
		'linkedin' => esc_url_raw( $get( 'linkedin' ) ),
		'active'   => '1' === $get( 'active' ) ? '1' : '0',
	);
	if ( '+40' === trim( $val['phone'] ) ) {
		$val['phone'] = '';
	}
	// the code: typed, or the initials; unique among the people (DS, DS2, DS3…)
	$code = strtoupper( preg_replace( '/[^A-Za-z0-9\-]/', '', $get( 'code' ) ) );
	if ( '' === $code ) {
		$code = strtoupper( remove_accents( mb_substr( $val['first'], 0, 1 ) . mb_substr( $val['last'], 0, 1 ) ) );
		$code = preg_replace( '/[^A-Z0-9]/', '', $code );
		$code = '' !== $code ? $code : 'P' . $post_id;
	}
	$base = $code;
	for ( $n = 2; $n < 500; $n++ ) {
		$taken = get_posts( array( 'post_type' => 'ig_card', 'post_status' => 'any', 'numberposts' => 1, 'fields' => 'ids', 'exclude' => array( $post_id ), 'meta_key' => '_igc_code', 'meta_value' => $code ) ); // phpcs:ignore WordPress.DB.SlowDBQuery
		if ( ! $taken ) {
			break;
		}
		$code = $base . $n;
	}
	$val['code'] = substr( $code, 0, 24 );
	foreach ( $val as $k => $x ) {
		update_post_meta( $post_id, '_igc_' . $k, $x );
	}
	// the list shows the person's name
	$title = trim( $val['first'] . ' ' . $val['last'] );
	if ( $title && $title !== $post->post_title ) {
		$busy = true;
		wp_update_post( array( 'ID' => $post_id, 'post_title' => $title, 'post_name' => sanitize_title( $title ) ) );
	}
}, 10, 2 );

// the list of people
add_filter( 'manage_ig_card_posts_columns', function () {
	return array( 'cb' => '<input type="checkbox">', 'title' => 'Name', 'igc_company' => 'Company', 'igc_title' => 'Job title', 'igc_link' => 'Link', 'igc_active' => 'Page' );
} );
add_action( 'manage_ig_card_posts_custom_column', function ( $col, $id ) {
	$p = imagient_cards_get( $id );
	if ( 'igc_company' === $col ) {
		echo '<span style="display:inline-block;width:10px;height:10px;border-radius:2px;background:' . esc_attr( $p['co']['color'] ) . ';margin-right:6px"></span>' . esc_html( $p['co']['name'] );
	} elseif ( 'igc_title' === $col ) {
		echo esc_html( $p['title'] );
	} elseif ( 'igc_link' === $col && $p['code'] ) {
		echo '<a href="' . esc_url( $p['url'] ) . '" target="_blank" rel="noopener">/c/' . esc_html( $p['code'] ) . '</a>';
	} elseif ( 'igc_active' === $col ) {
		echo '1' === $p['active'] ? 'On' : '<em>Off</em>';
	}
}, 10, 2 );

add_action( 'admin_enqueue_scripts', function () {
	$s = get_current_screen();
	if ( ! $s || 'ig_card' !== $s->post_type || 'post' !== $s->base ) {
		return;
	}
	wp_enqueue_script( 'igc-qrcode', IMAGIENT_CARDS_URL . 'assets/vendor/qrcode.js', array(), '1.4.4', true );
	wp_enqueue_script( 'igc-cards', IMAGIENT_CARDS_URL . 'assets/cards.js', array( 'igc-qrcode' ), IMAGIENT_CARDS_VERSION . '.' . filemtime( IMAGIENT_CARDS_DIR . 'assets/cards.js' ), true );
} );
