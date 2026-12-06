#!/usr/bin/perl -w
use strict;

use utf8; # -- 11Jun2026
use ScreenPoint::Core;
use ScreenPoint::Auctionline;
use ScreenPoint::M; # -- Pseudo Mason object
use Crypt::Lite;
use Getopt::Long;
my $this    = 'google_shopping_feed';
my $VERSION = 0.8005; # -- Algo-23

my @getopt_args = (
	'h',		# help
	'db=s',		# MySQL Shop Database
	'caller=s',	#
	'JOBID=s',	# Job number (optional)
	'quiet=s' ,     # (Optional) Silent mode
	'cat_ids=s',	#
	'cat_ids_excl=s', # -- Exclude these Cat-IDs, 15Oct2024
	'out=s',	# Output file, e.g. "/de/google-shopping.xml"
	'min_price=s',	# (Optional) minimum price
	'p_tag=s',	# Prismado Tracking Tag
	'debug' ,	# debug mode for development support
	'help' ,	#
	'v',		# Verbose mode
);

my %Options;
Getopt::Long::config("noignorecase", "bundling");
&Usage('') unless GetOptions(\%Options, @getopt_args);
&Usage('Help') if $Options{help};

$Options{caller} ||= 'N/A';
$Options{p_tag}  ||= 'pta-311061';
$Options{min_price} ||= 0; $Options{min_price} += 0;
$Options{out}    ||= 'de/google-shopping.xml';

my $WARN_COUNT = 0;
my $MAX_LEN_TITLE = 99;

$ENV{db_name} = $Options{db} || 'shop';
my $crypt = Crypt::Lite->new(encoding=>'hex8');
open(P, "/root/bin/data/$ENV{db_name}/pwe.txt") or print STDERR "ERR $!\n";
my $pwe = <P>; chomp $pwe;
close(P);
$ENV{db_pass} = $crypt->decrypt($pwe, $ENV{db_name});

print "mysql_enable_utf8mb4: ", $ENV{mysql_enable_utf8mb4} || 0, "\n"; # -- 09Jan2026
print "mysql_enable_utf8:    ", $ENV{mysql_enable_utf8}    || 0, "\n";

my $m = ScreenPoint::M->new();
my $C = ScreenPoint::Core->new( undef, $m, '', 'shell' );
my $A = ScreenPoint::Auctionline->new( $C );

print $C->now(2), "  Start V$VERSION, DB: $ENV{db_name}\n";

my $spirituosen_id = $C->query("select id from categories where label='Spirituosen'")->[0];

my $cat_ids = $Options{cat_ids} || $spirituosen_id;
my %excl_id = ();
if ($Options{cat_ids_excl}) {
	foreach (split /,/, $Options{cat_ids_excl}) {
		$excl_id{$_+0} = 1;
	}
}

$C->log(msg=>"Start (Cat IDs $cat_ids) (Caller: $Options{caller}), PID: $$", service=>$this, importance=>2) unless $Options{quiet};

print $C->now(2), "  Cat IDs: $cat_ids\n";

my $stmt = qq~
	select	distinct id, art_no, price, `description`
	from	vproducts
	where	cat_id IN ($cat_ids) and lang='de' AND campaign_id=0 AND
		(`count`>0 OR `condition` = 'OR') and (`condition` IS NULL or `condition` IN ('OR', 'SO'))
	order	by id desc
	limit 	8000
~;
my $sth = $C->{dbh}->prepare($stmt);
$sth->execute() or print STDERR "ERR $DBI::errstr\n";
my $rows = $sth->rows();

print $C->now(2), "  $rows rows\n";

# XXX open(F, ">$C->{CONFIG}->{DOCUMENT_ROOT}/$Options{out}");
open(F, ">:encoding(UTF-8)", "$C->{CONFIG}->{DOCUMENT_ROOT}/$Options{out}")
	or die "Kann Ausgabedatei nicht öffnen: $!";

my $time_now_ch = $C->now(3);
print F qq~<rss version="2.0" xmlns:g="http://base.google.com/ns/1.0">
	<channel>
		<title>$C->{CONFIG}->{HTTP_HOST}</title>
		<description>Produkte von $C->{CONFIG}->{HTTP_HOST} von $time_now_ch / V$VERSION</description>
		<link>https://$C->{CONFIG}->{HTTP_HOST}</link>
		<language>de-ch</language>
~;

my $invis1 = chr(30); # hex 1E

my $default_cat_id           = $C->get_property('google_shopping_categ_default'   , '_global', 'sys'); + 0;
my $default_cat_id_tablet    = $C->get_property('google_shopping_categ_tablet'    , '_global', 'sys'); + 0;
my $default_cat_id_display   = $C->get_property('google_shopping_categ_display'   , '_global', 'sys'); + 0;
my $default_cat_id_printer_1 = $C->get_property('google_shopping_categ_printer_1' , '_global', 'sys'); + 0;
my $default_cat_id_phone_1   = $C->get_property('google_shopping_categ_phone_1'   , '_global', 'sys'); + 0;
my $count = 0;

OUTER: while(my $r = $sth->fetch()) {
	my ($id, $art_no, $price, $description) = @{$r};
	my $GTIN = $A->get_feature_by_key($id, 'GTIN') + 0;
	next unless $GTIN;

	my $d = $A->get_product($id);

	if ($Options{min_price} && $d->{price_orig_incl_vat} < $Options{min_price}) {
		print $C->now(2), "  ----- Skipping Prod-ID $id: $d->{price_orig_incl_vat} is too low\n";
		next;
	}

	foreach my $c_id (split /,/, $d->{cat_ids}) {
		foreach (keys %excl_id) {
			if ($c_id == $_) {
				print $C->now(2), "  ----- Exclude $c_id!\n";
				next OUTER;
			}
		}
	}

	my $ad_im   = $A->get_ad_image(id=>$id); # -- 03Dec2024

	my $cat_id = (split /,/, $d->{cat_ids})[0];
	my ($super_cat_id, $super_cat_label) = $C->get_super_cat( $cat_id );
	    $super_cat_label =~ tr/A-Z/a-z/;

	my $breadcrumb = $A->get_breadcrumb_3( $d->{cat_ids}, 'de' );
	my @categ_nav = ();
	push(@categ_nav, 'Home [Startseite]');
	foreach (@{$breadcrumb}) {
		my ($cat_id, $label) = split /\t/;
		next if $label eq 'Neuheiten' or $label eq 'Käse';
	}

	my $title = $d->{title};
	if (length( $d->{title} ) > $MAX_LEN_TITLE) {
		my $len = length( $d->{title} );
		$C->log(msg=>"WARN: Long title ($len) at Prod ID $id / Art No $art_no", service=>$this, importance=>1);
		$title = $A->shorten_title($d->{title}, $MAX_LEN_TITLE);
		$WARN_COUNT++;
	}

	print $C->now(2), "  $id $art_no $d->{title} - $super_cat_label -- CHF $d->{price_orig_incl_vat}\n";

	$d->{Kategorie} ||= $d->{title};
	$d->{Kategorie} =~ s/\&/\&amp;/g;
	$description =~ s/\&/\&amp;/g;
	$description =~ s/\<//g;
	$description =~ s/\>//g;
	$description =~ tr/[\[\]]/ /;
	$description =~ tr/\!/\./;
	$description =~ s/$invis1//g;
	$title       =~ s/\&/\&amp;/g;

	# -- Google's weird censhorship
	$title         =~ tr/\!//d;
	# $title       =~ s/(Acer|Dell|Fujitsu|HP|Lenovo) /Laptop /;
	# $description =~ s/(Acer|Dell|Fujitsu|HP|Intel|Lenovo) /Laptop /;

	my $sale_price = $d->{price_orig_incl_vat} != $d->{price_incl_vat} ? "$d->{price_incl_vat} CHF" : '';

	my $product_type = $C->query("select label from categories where id=$cat_id and lang='de'")->[0];

	my $google_product_category = $default_cat_id;
	   $google_product_category = $default_cat_id_tablet    if $d->{title} =~ /tablet/i or $d->{title} =~ /\biPad\b/;
	   $google_product_category = $default_cat_id_display   if $super_cat_label =~ /monitor/i;
	   $google_product_category = $default_cat_id_phone_1   if $d->{title} =~ /phone/i;
	   $google_product_category = $default_cat_id_printer_1 if $d->{title} =~ /drucker/i;

	&add_item(
		id             => $id,
		title          => $C->trim($title),
		description    => $description,
		brand          => $d->{brand} || 'Auctionline',
		gtin           => $GTIN,
		product_type   => $product_type, # -- Category
		link           => "https://$C->{CONFIG}->{HTTP_HOST}/product/$d->{title_enc}/$id~$Options{p_tag}",
		image_link     => $ad_im->{url},
		custom_label_0 => $product_type,
		availability   => 'in_stock',
		price          => "$d->{price_orig_incl_vat} CHF",
		condition      => ($d->{extra} == 1 or $d->{extra} > 3) ? 'new' : 'refurbished', # -- new / used / refurbished
		sale_price     => $sale_price,
		google_product_category => $google_product_category,
		shipping => { country => 'CH', price => '0 CHF' }
	);

	$count++;
}

print F q~
	</channel>
</rss>~;

close(F);

$C->log(msg=>"Completed. $count of $rows products (Cat IDs $cat_ids), $WARN_COUNT warnings, (Caller: $Options{caller}), PID: $$",
	service=>$this, importance=>2);

print $C->now(2), "  Generated: $C->{CONFIG}->{DOCUMENT_ROOT}/$Options{out}\n";


###################################################################################
sub add_item(%) {
###################################################################################
	my %args = @_;

	my $identifier_exists = $args{gtin} ? 'true' : 'false';

	my $mobile_link = (split /\~/, $args{link})[0];
	# -- <g:mobile_link>$mobile_link</g:mobile_link>

	my @more_imgs = ();
	foreach (@{ $A->get_product_extra_images( $args{id} ) }) {
		push(@more_imgs, qq~
	<g:additional_image_link>
		https://$C->{CONFIG}->{HTTP_HOST}/$_\_large.jpg
	</g:additional_image_link>~);
	}

	my $more_images = join '', @more_imgs;

	(my $g_desc = $args{description}) =~ s/[\n\r]/ /g;

	# -- Optional and to be used with extreme caution: <g:mobile_link>$args{link}</g:mobile_link>
	# -- Optional: <g:gender /> | <g:size /> | <g:size_system /> | <g:material /> for clothes

	$g_desc = $C->toUTF( $g_desc ); # -- 09Jan2026

	print F qq~
<item>
	<g:id>$args{id}</g:id>
	<g:title>$args{title}</g:title>
	<description>$g_desc</description>
	<product_type>$args{product_type}</product_type>
	<google_product_category>$args{google_product_category}</google_product_category>
	<return_policy_label></return_policy_label>
	<g:link>$args{link}</g:link>
	<g:image_link>$args{image_link}</g:image_link>$more_images
	<g:condition>$args{condition}</g:condition>
	<g:availability>in stock</g:availability>
	<g:gtin>$args{gtin}</g:gtin>
	<g:price>$args{price}</g:price>
	<g:sale_price>$args{sale_price}</g:sale_price>
	<g:brand>$args{brand}</g:brand>
	<g:identifier_exists>$identifier_exists</g:identifier_exists>
	<g:color />
	<g:custom_label_0>$args{custom_label_0}</g:custom_label_0>
	<g:custom_label_1></g:custom_label_1>
	<g:shipping>
		<g:country>CH</g:country>
		<g:price>$args{shipping}->{price}</g:price>
	</g:shipping>
</item>~;
}


######################################################################################
sub Usage($) {
######################################################################################
	print "$_[0]\n";
	print "Usage\n";
	print "$0 --db <db_name>\n";
	exit(0);
}

__END__

 417 = Liköre & Spirituosen
 421 = Wein
1671 = Gin
2220 = Tequila
1926 = Whiskey
2933 = Liköre
2107 = Wodka
2605 = Rum
505761 = Absinth

https://support.google.com/merchants/answer/7052112?hl=de
http://www.google.com/basepages/producttype/taxonomy-with-ids.de-DE.xls
