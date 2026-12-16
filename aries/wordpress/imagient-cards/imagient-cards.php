<?php
/**
 * Plugin Name: Imagient Cards
 * Description: Digital business cards for the Aries people: each person gets a page at /business-card/name-surname that a QR code on their printed card opens (through a short link, /c/CODE), with a "Save contact" button (vCard). From wp-admin: add or edit people, download their QR code and a print-ready card (90 × 55 mm, front and back).
 * Version: 1.1.2
 * Author: Imagient
 * Author URI: https://imagient.ro
 * Requires at least: 6.5
 * Requires PHP: 7.4
 * License: GPL-2.0-or-later
 * Text Domain: imagient-cards
 */

defined( 'ABSPATH' ) || exit;

define( 'IMAGIENT_CARDS_VERSION', '1.1.2' );
define( 'IMAGIENT_CARDS_DIR', plugin_dir_path( __FILE__ ) );
define( 'IMAGIENT_CARDS_URL', plugin_dir_url( __FILE__ ) );

/** The four companies: name, colour of the page, logo file, back of the printed card, their page on the site (the logo's link). */
function imagient_cards_companies() {
	return array(
		'group'     => array( 'name' => 'Aries Group', 'color' => '#135eac', 'logo' => 'aries-group.svg', 'back' => 'back-group.png', 'page' => '' ),
		'shipping'  => array( 'name' => 'Aries Shipping Agency', 'color' => '#3289a8', 'logo' => 'aries-shipping-agency.svg', 'back' => 'back-shipping.png', 'page' => 'aries-shipping-agency' ),
		'interlink' => array( 'name' => 'Aries Interlink', 'color' => '#26a8da', 'logo' => 'aries-interlink.svg', 'back' => 'back-interlink.png', 'page' => 'aries-interlink' ),
		'logistics' => array( 'name' => 'Aries Logistics', 'color' => '#40989c', 'logo' => 'aries-logistics.svg', 'back' => 'back-logistics.png', 'page' => 'aries-logistics' ),
	);
}

/** The fields of a person, stored as post meta _igc_<key>. */
function imagient_cards_fields() {
	return array(
		'first'    => 'First name',
		'last'     => 'Last name',
		'title'    => 'Job title',
		'company'  => 'Company',
		'phone'    => 'Mobile phone',
		'phone2'   => 'Second phone (optional)',
		'email'    => 'Email',
		'email2'   => 'Office email (optional)',
		'address'  => 'Address',
		'website'  => 'Website',
		'linkedin' => 'LinkedIn profile URL (optional)',
		'code'     => 'Short code (in the QR code)',
		'active'   => 'Active',
	);
}

/** One person as an array, or null. */
function imagient_cards_get( $post ) {
	$post = get_post( $post );
	if ( ! $post || 'ig_card' !== $post->post_type ) {
		return null;
	}
	$p = array( 'id' => $post->ID, 'status' => $post->post_status );
	foreach ( array_keys( imagient_cards_fields() ) as $k ) {
		$p[ $k ] = (string) get_post_meta( $post->ID, '_igc_' . $k, true );
	}
	$companies    = imagient_cards_companies();
	$p['company'] = isset( $companies[ $p['company'] ] ) ? $p['company'] : 'group';
	$p['co']      = $companies[ $p['company'] ];
	$p['name']    = trim( $p['first'] . ' ' . $p['last'] );
	$p['website'] = $p['website'] ? $p['website'] : home_url( '/' );
	$p['slug']    = 'publish' === $post->post_status ? $post->post_name : '';
	// the person's link, with their name; the QR holds a short one to it (/C/CODE), in capitals: a QR's
	// "alphanumeric" mode, fewer and bigger dots for the same size
	$p['url']     = $p['slug'] ? home_url( '/business-card/' . $p['slug'] ) : '';
	$p['vcf']     = $p['slug'] ? home_url( '/business-card/' . $p['slug'] . '.vcf' ) : '';
	$p['qr']      = $p['code'] ? strtoupper( home_url( '/C/' . $p['code'] ) ) : '';
	return $p;
}

/** The published person with this link name, or null. */
function imagient_cards_find_slug( $slug ) {
	$slug = sanitize_title( (string) $slug );
	if ( '' === $slug ) {
		return null;
	}
	$q = get_posts( array( 'post_type' => 'ig_card', 'post_status' => 'publish', 'numberposts' => 1, 'name' => $slug, 'fields' => 'ids' ) );
	return $q ? imagient_cards_get( $q[0] ) : null;
}

/** The person with this code (any case), published, or null. */
function imagient_cards_find( $code ) {
	$code = strtoupper( preg_replace( '/[^A-Za-z0-9\-]/', '', (string) $code ) );
	if ( '' === $code ) {
		return null;
	}
	$q = get_posts( array( 'post_type' => 'ig_card', 'post_status' => 'publish', 'numberposts' => 1, 'meta_key' => '_igc_code', 'meta_value' => $code, 'fields' => 'ids' ) ); // phpcs:ignore WordPress.DB.SlowDBQuery
	return $q ? imagient_cards_get( $q[0] ) : null;
}

add_action( 'init', function () {
	register_post_type( 'ig_card', array(
		'labels'              => array(
			'name'          => 'Business cards',
			'singular_name' => 'Business card',
			'add_new'       => 'Add person',
			'add_new_item'  => 'Add person',
			'edit_item'     => 'Edit person',
			'all_items'     => 'All people',
			'search_items'  => 'Search people',
			'not_found'     => 'No people yet',
			'menu_name'     => 'Business cards',
		),
		'public'              => false,
		'publicly_queryable'  => false,
		'exclude_from_search' => true,
		'show_ui'             => true,
		'show_in_menu'        => true,
		'show_in_rest'        => false,
		'menu_position'       => 26,
		'menu_icon'           => 'dashicons-id',
		'supports'            => false,
		'rewrite'             => false,
	) );
	// /business-card/name-surname (the page) and its .vcf (the contact file)
	add_rewrite_rule( '^business-card/([a-z0-9\-]+)\.vcf$', 'index.php?igc_slug=$matches[1]&igc_vcf=1', 'top' );
	add_rewrite_rule( '^business-card/([a-z0-9\-]+)/?$', 'index.php?igc_slug=$matches[1]', 'top' );
	// /c/CODE, the QR's short link (its capitals land here too), sends on to the page; /c/CODE.vcf still works
	add_rewrite_rule( '^[cC]/([A-Za-z0-9\-]{1,24})\.vcf$', 'index.php?igc=$matches[1]&igc_vcf=1', 'top' );
	add_rewrite_rule( '^[cC]/([A-Za-z0-9\-]{1,24})/?$', 'index.php?igc=$matches[1]', 'top' );
} );

add_filter( 'query_vars', function ( $v ) {
	$v[] = 'igc';
	$v[] = 'igc_vcf';
	$v[] = 'igc_slug';
	return $v;
} );

register_activation_hook( __FILE__, function () {
	do_action( 'init' );
	flush_rewrite_rules();
} );
register_deactivation_hook( __FILE__, 'flush_rewrite_rules' );

// the rules are flushed once more when the plugin's version changes (an update by Imagient Deploy runs no activation)
add_action( 'init', function () {
	if ( get_option( 'imagient_cards_rules' ) !== IMAGIENT_CARDS_VERSION ) {
		flush_rewrite_rules();
		update_option( 'imagient_cards_rules', IMAGIENT_CARDS_VERSION );
	}
}, 99 );

// people to add once: a seed.json put in the plugin's folder (kept out of the repository) is read on the next admin
// page, each person whose code is not taken yet is added, and the file is deleted
add_action( 'admin_init', function () {
	$file = IMAGIENT_CARDS_DIR . 'seed.json';
	if ( ! is_readable( $file ) || ! current_user_can( 'edit_posts' ) ) {
		return;
	}
	$people = json_decode( (string) file_get_contents( $file ), true ); // phpcs:ignore WordPress.WP.AlternativeFunctions
	wp_delete_file( $file );
	if ( ! is_array( $people ) ) {
		return;
	}
	$keys = array_keys( imagient_cards_fields() );
	foreach ( $people as $x ) {
		$code = strtoupper( preg_replace( '/[^A-Za-z0-9\-]/', '', (string) ( $x['code'] ?? '' ) ) );
		if ( '' === $code || empty( $x['first'] ) || get_posts( array( 'post_type' => 'ig_card', 'post_status' => 'any', 'numberposts' => 1, 'fields' => 'ids', 'meta_key' => '_igc_code', 'meta_value' => $code ) ) ) { // phpcs:ignore WordPress.DB.SlowDBQuery
			continue;
		}
		$name = trim( $x['first'] . ' ' . ( $x['last'] ?? '' ) );
		$id   = wp_insert_post( array( 'post_type' => 'ig_card', 'post_status' => 'publish', 'post_title' => $name, 'post_name' => sanitize_title( $name ) ) );
		if ( ! $id || is_wp_error( $id ) ) {
			continue;
		}
		$x = array_merge( array( 'address' => '175 Mamaia Blvd., 900565 Constanta, Romania', 'website' => home_url( '/' ), 'active' => '1' ), $x, array( 'code' => $code ) );
		foreach ( $keys as $k ) {
			if ( isset( $x[ $k ] ) ) {
				update_post_meta( $id, '_igc_' . $k, sanitize_text_field( (string) $x[ $k ] ) );
			}
		}
	}
} );

require IMAGIENT_CARDS_DIR . 'inc/front.php';
if ( is_admin() ) {
	require IMAGIENT_CARDS_DIR . 'inc/admin.php';
}
require IMAGIENT_CARDS_DIR . 'inc/print.php';
