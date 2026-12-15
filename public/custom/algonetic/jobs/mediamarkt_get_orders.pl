#!/usr/bin/perl -w

# -- mediamarkt_get_orders

use strict;
use warnings;
use utf8;
use open ':std', ':encoding(UTF-8)';

use ScreenPoint::Core;
use ScreenPoint::Auctionline;
use ScreenPoint::M; # -- Pseudo Mason object
use Crypt::Lite;
use Getopt::Long;
use DBI;
use POSIX qw(strftime);
use JSON::PP qw(decode_json);
use File::Copy;

my $VERSION = 1.612131;

my @getopt_args = (
	'h',		# help
	'JOBID=s',	# Assigned Job-ID
	'db=s',		# MySQL Shop Database
	'api_token=s',
	'api_endpoint=s',
	'shop_id=s',
	'debug=s',
	'quiet=s' ,	# (Optional) Silent mode
	'v',		# Verbose mode
);

my %Options;
Getopt::Long::config("noignorecase", "bundling");
&Usage('Parameters') unless GetOptions(\%Options, @getopt_args);
$Options{JOBID} += 0;
$Options{debug} //= 0;

$ENV{db_name} = $Options{db} || 'db_shop';
my $crypt = Crypt::Lite->new(encoding=>'hex8');
open(P, "/root/bin/data/$ENV{db_name}/pwe.txt") or print STDERR "ERR $!\n";
my $pwe = <P>; chomp $pwe;
close(P);
$ENV{db_pass} = $crypt->decrypt($pwe, $ENV{db_name});

my $m = ScreenPoint::M->new();
my $C = ScreenPoint::Core->new( undef, $m, '', 'shell' );
my $A = ScreenPoint::Auctionline->new($C);

my $START_TIME = strftime('%Y-%m-%dT%H%%3A%M%%3A00Z', gmtime(time() - 21600)); # -- 6 hrs
my $END_TIME   = strftime('%Y-%m-%dT%H%%3A%M%%3A00Z', gmtime(time() +  7200));
my $API_KEY    = $Options{api_token};
my $API_EP     = $Options{api_endpoint};
my $SHOP_ID    = $Options{shop_id} + 0;

unless ($Options{quiet}) {
	foreach (sort keys %Options) {
		$C->log(msg => "[Option] - $_ = $Options{$_}", service => 'mediamarkt_get_orders');
	}
}

print $C->now(12), " - Time Range: $START_TIME - $END_TIME\n";

my $cmd = qq~curl -s -X GET "$API_EP?order_ids=&order_references_for_customer=&order_references_for_seller=&order_state_codes=&channel_codes=&only_null_channel=false&start_date=$START_TIME&end_date=$END_TIME&start_update_date=$START_TIME&end_update_date=$END_TIME&payment_workflow=PAY_ON_ACCEPTANCE&fulfillment_center_code=&shop_id=$SHOP_ID&max=100" -H "Authorization: $API_KEY"~;

my $UUID           = $C->get_generic_uuid()->{UUID_LONG};
my $TEMP_JSON_FILE = "$C->{CONFIG}->{DOCUMENT_ROOT}/_systex/data/import/edi/TEMP_ORDP_$UUID\_raw.json";

if ($ENV{NODE_ENV} eq 'development') {
	$TEMP_JSON_FILE='/var/www/html/_systex/data/import/edi/TEMP_ORDP_99998_raw.json';
}
else {
	system("$cmd >$TEMP_JSON_FILE") && print STDERR "Error E610101 $! $cmd\n";
}

open my $fh, '<:raw', $TEMP_JSON_FILE or die "Datei '$TEMP_JSON_FILE' kann nicht geöffnet werden: $!";
local $/;
my $json_text = <$fh>;
close $fh;

my $data = decode_json($json_text);
die "Kein Array 'orders' gefunden!\n" unless ref($data->{orders}) eq 'ARRAY';

my $errors = 0;

# =========================================================================================
# =========================================================================================
foreach my $order_ref (@{ $data->{orders} }) {
# =========================================================================================
# =========================================================================================

    # Bestellung in eine eigene Hash-Variable kopieren
    my %order = %{$order_ref};

    my $customer = $order{customer} // {};
    my $channel  = $order{channel}  // {};

    print "\n";
    print "=" x 80, "\n";
    print "BESTELLUNG $order{order_id} - V0.8003\n";
    print "=" x 80, "\n";

	my $now13 = $C->now(13); # -- 08Dec2026

	open my $report_fh, '>:encoding(UTF-8)', "/tmp/zz_trash_$order{order_id}_$now13\.txt"
		or die "Kann Datei nicht öffnen: $!";

	printf {$report_fh} "%-31s %s\n", 'x_process_time_start', $C->now(2); # -- 07Dec2026
	printf {$report_fh} "\n";

	foreach (sort keys %order) {
		next unless defined $order{$_};
		next if $order{$_} =~ /^HASH/ or $order{$_} =~ /^ARRAY/;
		printf {$report_fh} "%-31s %s\n", $_, $order{$_} // '-';
	}
	printf {$report_fh} "\n";

	foreach (sort keys %{$customer}) {
		printf {$report_fh} "%-31s %s\n", $_, $customer->{$_} // '-';
	}

    printf "Bestellnummer:    %s\n", $order{order_id} // '-';
    printf "Bestellstatus:    %s\n", $order{order_state} // '-';
    printf "Erstellt am:      %s\n", $order{created_date} // '-';
    printf "Shop:             %s\n", $channel->{label} // '-';
    printf "Zahlungsart:      %s\n", $order{payment_type} // '-';
    printf "Gesamtpreis:      %.2f %s\n", $order{total_price} // 0, $order{currency_iso_code} // 'CHF';
    print "\n";
    print "KUNDE\n";
    print "-" x 60, "\n";

    printf "Kunden-ID:        %s\n", $customer->{customer_id} // '-';
    printf "Vorname:          %s\n", $customer->{firstname} // '-';
    printf "Nachname:         %s\n", $customer->{lastname} // '-';
    printf "E-Mail:           %s\n", $order{customer_notification_email} // "mms-cust-$$\@eshop.pub";

    my $address = $customer->{shipping_address} // {};

    printf "Strasse:          %s\n", $address->{street_1} // '-';
	if ($address->{street_2}) {
    printf "Strasse (2):      %s\n", $address->{street_2} // '';
	}
    printf "PLZ / Ort:        %s %s\n", $address->{zip_code} // '-', $address->{city} // '-';
    printf "Telefon:          %s\n", $address->{phone} // '-';

    print "\n";
    print "BESTELLPOSITIONEN\n";
    print "-" x 60, "\n";

	if ($order{order_state} =~ /^WAITING_.+/) {
		print $C->now(12), " X-Order-ID $order{order_id} noch nicht bereit: Status $order{order_state}\n";
		$C->log(msg => "W610111: EDI Order-ID $order{order_id} need to be accepted ($order{order_state})",
			service => 'mediamarkt_get_orders', importance => $order{order_state} eq 'WAITING_ACCEPTANCE' ? 1 : 0);

		next unless $order{order_state} eq 'WAITING_ACCEPTANCE'; # -- 13Dec2026

		foreach my $line (@{ $order{order_lines} // [] }) {
			printf "TO ACCEPT: order_line_id: %s\n", $line->{order_line_id} // 0;
			my $res_accept = $A->mirakl_accept_order_line(
				line_id => $line->{order_line_id}, x_order_id => $order{order_id}
			); # -- 15Oct2026
			$C->log(msg => "N610150-142: Accepted $order{order_id}: RC $res_accept->{rc} $res_accept->{msg}",
				service => 'mediamarkt_get_orders');
		}
		close $report_fh;
		sleep 2;
		next;
	}

	my ($known, $already_cr, $known_order_id) = @{$C->query(
		"SELECT id, created_at, order_id FROM orders_status WHERE status_id=226 AND xval like '%$order{order_id}%' limit 1")};
	if ($known) {
		print $C->now(12), " WARN W610101: Bereits verarbeitet um $already_cr als Order-ID $known_order_id\n";
		close $report_fh;
		$errors++;
		sleep 1;
		next;
	}

	my $xcid = $customer->{customer_id} || ($C->now(9) . '-' . int(rand(999_999_999))); # -- External Customer-ID

	my $cr_cust = &create_customer(
		data       => $customer,
		uname      => "edi-2\-$xcid",
		email      => "edi-2\-$xcid\@eshop.pub",
		email_orig => $order{customer_notification_email}
	);

	if ($Options{debug}) {
		foreach (sort keys %$cr_cust) {
			print "[Create Customer] - $_ = $cr_cust->{$_}\n";
		}
	}

	my $cur_email = $C->query("select email from users where id=$cr_cust->{uid}")->[0];

	if ($cur_email eq "edi-2\-$xcid\@eshop.pub") {
		# -- Unveränderte, auto-generierte E-Mail-Strktur. Kann abweichen, falls Admin oder Kunde diese irgendwann geändert hätte.
		my $random_number = int(rand(9_999)) + 1;
		$A->set_user_property(property => 'email', user_id => $cr_cust->{uid},
			value => "NoReply.edi-cust-2\-$cr_cust->{uid}\-$random_number\@eshop.pub");
		$cur_email = "NoReply.edi-cust-2\-$cr_cust->{uid}\-$random_number\@eshop.pub";
	}

	my @X_ITEMS = my @ERRORS = ();
	foreach my $line (@{ $order{order_lines} // [] }) {
		my $res_stock_qty = $A->mirakl_get_stock_quantity(x_sku => $line->{offer_id}); # -- 08Nov2026

		printf {$report_fh} "$line->{quantity} x $line->{offer_sku}: CHF $line->{price_unit} - " .
										"order_line_id $line->{order_line_id}\n";

		printf "Produkt:          %s\n", $line->{product_title} // '-';
		printf "Prismado SKU:     %s\n", $line->{offer_sku} || $line->{product_shop_sku} || '-';
		printf "Prism Shop SKU:   %s\n", $line->{product_shop_sku} || '-';
		printf "MIRAKL SKU:       %s\n", $line->{offer_id} // '-';
		printf "MIRAKL Stock qty: %s\n", $res_stock_qty->{api_data}->{quantity} unless $res_stock_qty->{rc};
		printf "Artikelnummer:    %s\n", $line->{product_sku} // '-';
		printf "Menge:            %s\n", $line->{quantity} // 0;
		printf "Einzelpreis:      %.2f %s\n", $line->{price_unit} // 0, $order{currency_iso_code} // 'CHF';
		printf "Order Line ID:    %s\n", $line->{order_line_id} // 0;
		printf "Positionsstatus:  %s\n", $line->{order_line_state} // '-';
		print "-" x 40, "\n";

		# -- "offer_sku" hat Prio! // 20Oct2026
		my $product_shop_sku = $line->{offer_sku} || $line->{product_shop_sku} || '';

		my $prod_id = (split /C/, $product_shop_sku)[0] || 0;
		   $prod_id = 0 unless $prod_id =~ /^\d/; # -- Argument "MM-1169-EXZELLENT" isn't numeric

		my ($exists, $stock_count) = @{$C->query("select id, `count` from products where id=$prod_id")};
		unless ($exists) {
			# XXX my $second_try_sku = $line->{product_shop_sku} // 0;
			my $second_try_sku = $product_shop_sku // 0;
			print $C->now(12), " - Error E610201: Prod-ID $prod_id NOT found! - 2nd try: $second_try_sku\n";
			$prod_id = (split /C/, $second_try_sku)[0] // 0; # -- 30Oct2026
			print $C->now(12), " - W610310: Prod-ID is now $prod_id\n";
			# -- Oh no......... // 31Oct026
			if ($second_try_sku =~ /^MM-(\d+)/) {
				$prod_id = $1 // 0;
			}
			print $C->now(12), " - Error E610310: No SKU/Prod-ID so far. Probably $prod_id ?\n";
		}

		unless ($res_stock_qty->{rc}) { # -- 08Nov2026
			$A->set_product_stock_quantity(
				prod_id  => $prod_id,
				count    => $res_stock_qty->{api_data}->{quantity},
				location => 'edi_2'
			);
		}

		my $article_info = $A->get_product_v2(id => $prod_id); # -- 29Oct2026
		   $article_info->{price_incl_vat} //= 0;

		$A->set_product_detail($prod_id, 'x_sku_2', $line->{offer_id}, {dtype => 4}) if $line->{offer_id}; # -- 08Nov2026

		if ($line->{price_unit} != $article_info->{price_incl_vat}) {
			# -- Artikel-Preisabweichung Externer Marktplatz vs Shop
			my $errmsg = "Error E610292: $order{order_id} Preisabw. SKU/Prod-ID $prod_id: " .
							"$order{currency_iso_code} $line->{price_unit} vs $article_info->{price_incl_vat}";
			# $C->log(msg => $errmsg, importance => 1, service => 'mediamarkt_get_orders');
			# print STDERR $C->now(12), " - $errmsg\n";
			print        $C->now(12), " - $errmsg\n";
			push(@ERRORS, $errmsg);
			sleep 2;
		}

		my %X_ITEM = (prod_id => $prod_id, qty => $line->{quantity});
		push(@X_ITEMS, \%X_ITEM);
	}
	print "\n";

	my %odat = (
		uid          => $cr_cust->{uid},
		edi_order_id => $order{order_id},
		items        => \@X_ITEMS
	);

	my $res_order = &create_order(data => \%odat);

	foreach my $err (@ERRORS) {
		$A->set_order_status($res_order->{order_id}, 950, "<span style='color:red'>$err</span>", 'mediamarkt_get_orders');
	}

	foreach (sort keys %$res_order) {
		print '[create_order] - ' . sprintf('%-20s', $_) . "= $res_order->{$_}\n";
	}

	unless ($res_order->{order_id} > 0) {
		close $report_fh;
		print STDERR "Error 610171-220: Could not create order for UID $cr_cust->{uid}, RC $res_order->{order_id}, Customer-ID $xcid\n";
		sleep 1;
		next;
	}

	# XX temp --------------------------------------- 17Oct2026
	if ($cur_email =~ /^NoReply.+\@eshop.pub$/) {
		sleep 1;
		my $wait_cycle = my $status_sent = 0;
		while(1) { # -- Status-ID 211 = Bestellbestätigung gesendet an Kunde
			$status_sent = $C->query("select id from orders_status where status_id=211 and order_id=$res_order->{order_id}")->[0];
			print $C->now(12), " ................ O-ID $res_order->{order_id}: status_sent is $status_sent\n";
			last if $status_sent || ++$wait_cycle > 5;
			sleep 5;
		}
		if ($status_sent) {
			$A->set_user_property(property => 'email', user_id => $cr_cust->{uid}, value => $order{customer_notification_email});
			$C->{dbh}->do("delete from users_details where user_id=$cr_cust->{uid} and xkey='email_orig'");
			$C->{dbh}->do("delete from log where service='mediamarkt_get_orders' and action like 'W610111% Order-ID%$order{order_id}%'");
		}
	}
	# /XX temp ---------------------------------------

	printf {$report_fh} "\n";
	printf {$report_fh} "%-31s %s\n", 'x_process_time_end', $C->now(2); # -- 07Dec2026

	close $report_fh;
}

unlink $TEMP_JSON_FILE unless $errors;

printf "Anzahl Bestellungen: %d\n", scalar @{ $data->{orders} };
printf "Error(s):            %d\n", $errors;

# ---------------------------------------------------------------------------------
sub create_customer(%) {
# ---------------------------------------------------------------------------------
	my %args = @_;

	my %res = ();

	my $cstmr_data = $args{data};

	if ($Options{debug}) {
		foreach (sort keys %{$cstmr_data->{shipping_address}}) {
			print "X - [shipping_address] - $_ = ", ($cstmr_data->{shipping_address}->{$_} // '-'), "\n";
		}
	}

	$res{uid} = $C->query("select id from users where uname='$args{uname}'")->[0];

	if ($res{uid}) {
		print $C->now(12), " - W610151: User already created as UID $res{uid}\n";
		return \%res;
	}

	my %cust_data = ();

	$cust_data{uname}           = $args{uname};
	$cust_data{cust_email}      = $args{email}; # -- "cust_email" = mandatory
	$cust_data{lang}            = (split /\_/, $cstmr_data->{locale})[0];
	$cust_data{cust_name}       = $cstmr_data->{firstname};
	$cust_data{cust_surname}    = $cstmr_data->{lastname};
	$cust_data{cust_company}    = $cstmr_data->{shipping_address}->{company} // '';
	$cust_data{cust_d_add_name} = $cstmr_data->{shipping_address}->{firstname} // ''; # -- 04Nov2026
	$cust_data{cust_d_add_surname}=$cstmr_data->{shipping_address}->{lastname} // ''; # -- 04Nov2026
	$cust_data{cust_d_add_company}=$cstmr_data->{shipping_address}->{company}  // ''; # -- 04Nov2026
	$cust_data{cust_street}     = $cstmr_data->{shipping_address}->{street_1} // '-';
	$cust_data{cust_d_add_info} = $cstmr_data->{shipping_address}->{street_2} // '';
	$cust_data{cust_zip}        = $cstmr_data->{shipping_address}->{zip_code} // '-';
	$cust_data{cust_city}       = $cstmr_data->{shipping_address}->{city} // '-';
	$cust_data{cust_phone}      = $cstmr_data->{shipping_address}->{phone} // '+41 79 999 99 99';
	$cust_data{x_customer_id}   = $cstmr_data->{customer_id};
	$cust_data{x_civility}      = $cstmr_data->{civility} // '';
	$cust_data{x_email_orig}    = $args{email_orig};
	$cust_data{cust_gender}     = 2 if $cust_data{x_civility} eq 'MS'; # -- 2=female
	$cust_data{cust_gender}     = 1 if $cust_data{x_civility} eq 'M';  # -- 1=male

	if ($Options{debug}) {
		foreach (sort keys %cust_data) {
			print "[cust_data] - $_ = $cust_data{$_}\n";
		}
	}

	($res{rc}, $res{msg}) = $A->create_user(\%cust_data);

	$res{uid} = $A->{uid};

	$C->{dbh}->do("update users set newsletter=0 where id=$res{uid}");

	return \%res;
}

# ---------------------------------------------------------------------------------
sub create_order(%) {
# ---------------------------------------------------------------------------------
	my %args = @_;

	my $odat = $args{data};

	my $edi_order_no = $odat->{edi_order_id};
	my $temp_sid     = $C->newSID();
	my @TEMPXX       = ();
	my @STATUS_INFOS = (); # -- 07Nov2026

	foreach my $itm (@{ $odat->{items} } ) {
		my $prdinf = $A->get_product_v2(id => $itm->{prod_id}, public => 1);
		push(@TEMPXX, { prod_id => $itm->{prod_id}, qty => $itm->{qty} });
		my $get_stock = $A->get_product_stock_quantities(prod_id => $itm->{prod_id}); # -- 07Nov2026
		my $stock_edi_2 = $get_stock->{edi_ref_id_2} // 0;
		my $status_info_2 = $stock_edi_2 ? "- EDI-2-Lager: $stock_edi_2 Stk" : '';
		push(@STATUS_INFOS, "Hauptbestand SKU $itm->{prod_id}: $get_stock->{count} Stk $status_info_2");
	}

	my $bask = $A->fill_virtual_basket(ids => \@TEMPXX, sid => $temp_sid);

	# ----------------------------------------------------------------------------------- 07Nov2026
	my $final_check_rc = 0;
	{
		local *STDERR;
		open(STDERR, '>', '/dev/null');
		$final_check_rc = $A->final_order_checks($temp_sid);
	}
	my $check_errstr = $final_check_rc ? $A->{final_order_checks__msg} : '';
	$C->saveSessData('skip_final_order_checks', 1); # -- Ab jetzt forciert Bestellung generieren
	# ---------------------------------------------------------------------------------- /07Nov2026

	my $cr_ord = $A->create_order(
		sid     => $temp_sid,
		uid     => $odat->{uid},
		remarks => "***** Media Markt Order # $odat->{edi_order_id} *****",
		attach  => { order_id => $odat->{edi_order_id} }
	);

	unless ($cr_ord->{order_id} > 0) {
		print STDERR $C->now(12), " - Could not create order for X-OID $edi_order_no\n";
		return $cr_ord;
	}

	print $C->now(12), " - Order-ID $cr_ord->{order_id} erstellt\n";

	$A->set_order_status($cr_ord->{order_id}, 226, "EDI Order Nr. {{$odat->{edi_order_id}}}", 'mediamarkt_get_orders');
	$A->set_order_status($cr_ord->{order_id}, 500, $check_errstr, 'mediamarkt_get_orders') if $check_errstr; # -- 07Nov2026
	foreach (@STATUS_INFOS) {
		$A->set_order_status($cr_ord->{order_id}, 800, $_, 'mediamarkt_get_orders');
	}

	$C->{dbh}->do(qq~update orders set `remarks` = '{"edi_partner_id":2}' where id=$cr_ord->{order_id}~);

	$A->set_order_detail($cr_ord->{order_id}, 'checkout_zahlungsart_select', 'edi'); # -- 17Oct2026

	my $out_dir = "$C->{CONFIG}->{DOCUMENT_ROOT}/_systex/data/import/edi";
	copy $TEMP_JSON_FILE, "$out_dir/ORDP_2_$odat->{edi_order_id}.json" or print STDERR "Err E610171-329 $!\n";

	return $cr_ord;
}

__END__

Created: 10Oct2026
Updated: 08Dec2026

/var/www/html/custom/algonetic/jobs/mediamarkt_get_orders.pl --api_token "7b94ff01-ff05-4a4c-bdfc-3638123fbcf3" --shop_id 13366 --db $DB_NAME --api_endpoint "https://mediamarktsaturn.mirakl.net/api/orders" --debug 0


============================================================
BESTELLUNG
============================================================
Bestellnummer:    01132_332261296-A
Bestellstatus:    SHIPPING
Erstellt am:      2026-10-10T09:13:52Z
Shop:             mediamarkt.ch
Zahlungsart:      TWINT
Währung:          CHF
Gesamtpreis:      399.00 CHF

------------------------------------------------------------
KUNDE
------------------------------------------------------------
Kunden-ID:        608044713
Vorname:          Vanessa
Nachname:         Meier
Strasse:          Industriestrasse 3
PLZ / Ort:        6312 Steinhausen

------------------------------------------------------------
BESTELLPOSITIONEN
------------------------------------------------------------
Produkt:          ThinkPad X13 Yoga Gen 2
Prismado SKU:     1631C51
Artikelnummer:    185855961
Menge:            1
Einzelpreis:      399.00 CHF
Positionsstatus:  SHIPPING
----------------------------------------

Anzahl Bestellungen: 1


===============================================================================
# -- OR21 - Accept or refuse order lines
===============================================================================

API_KEY="7b94...bcf3"
SHOP_ID=13366

ORDER_ID="01132_332574939-A"
ORDER_LINE_ID="332574939_534556"

curl -i -X PUT \
  "https://mediamarktsaturn.mirakl.net/api/orders/$ORDER_ID/accept?shop_id=13366" \
  -H "Authorization: $API_KEY" \
  -H 'Content-Type: application/json' \
  -d '{
    "order_lines": [
      { "accepted": true, "id": "'"$ORDER_LINE_ID"'" }
    ]
  }'

https://developer.mirakl.com/content/product/mmp/rest/seller/openapi3/orders/or21
