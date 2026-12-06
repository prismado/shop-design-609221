#!/usr/bin/perl -w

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
# XX use POSIX qw(strftime);

my @getopt_args = (
	'h',		# help
	'JOBID=s',	# Assigned Job-ID
	'db=s',		# MySQL Shop Database
	'merchant_id=s',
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

my $MERCHANT_ID = $Options{merchant_id} + 0;

$C->log(msg => "Start MERCHANT_ID $MERCHANT_ID" , service => 'mediamarkt_shipment') unless $Options{quiet};

my $sth = $C->{dbh}->prepare(qq~
	select	order_id, xval AS x_order_id
	from	orders_details
	where	xkey='x_order_id' and xval like '%$MERCHANT_ID\_%'
	order	by id desc
	limit	500
~);
$sth->execute();

$C->log(msg => ($sth->rows()) . " EDI Orders from MERCHANT $MERCHANT_ID", service => 'mediamarkt_shipment') unless $Options{quiet};

while(my $r = $sth->fetch()) {
	my ($order_id, $x_order_id) = @{$r};
	my ($dn_already_cr, $cr_at, $uid, $src, $xval) = @{$C->query(qq~ # -- 104 = Delivery Note created (Lieferschein)
		select	id, created_at, uid, src, xval from orders_status
		where	order_id=$order_id and status_id=104 order by id desc limit 1
	~)};
	next unless $dn_already_cr;

	# -- Order Status-ID 229 = EDI Dispatch Notification transmitted
	my $already_proc = $C->query("select id from orders_status where order_id=$order_id and status_id=229 limit 1")->[0];
	next if $already_proc;

	# -- Order Status-ID 251 = Zugestellt
	my $already_delivered = $C->query("select id from orders_status where order_id=$order_id and status_id=251 limit 1")->[0];
	next if $already_delivered;

	my $odata = $A->get_order($order_id);
	$C->log(msg => "N611011: OID $order_id / X-OID $x_order_id, DHL # $odata->{dhl_shipmentTrackingNumber}, $xval",
			service => 'mediamarkt_shipment');

	my $res_put_track = $A->mirakl_put_tracking(
		x_order_id  => $x_order_id,
		tracking_no => $odata->{dhl_shipmentTrackingNumber}
	);
	if ($res_put_track->{rc} == 0) {
		my $res = $A->mirakl_put_shipment(x_order_id => $x_order_id);
		if ($res->{rc}) {
			$C->log(msg => "Error E611011-87: RC $res->{rc}, O-ID $order_id", service => 'mediamarkt_shipment');
			foreach (sort keys %$res) {
				$C->log(msg => "[res - mirakl_put_shipment] - $_ = $res->{$_}", service => 'mediamarkt_shipment');
			}
		}
		else {
			$A->set_order_status($order_id, 229, 'EDI Dispatch Notification transmitted', 'mediamarkt_shipment');
			$C->log(msg => "N611011-90: Shipment okay for O-ID $order_id", service => 'mediamarkt_shipment');
		}
	}
}

sub Usage($) {
	print "Wrong usage: $_[0]\n";
	exit(1);
}

__END__

Created: 01Nov2026

Test it:
/var/www/html/custom/algonetic/jobs/mediamarkt_shipment.pl --db $DB_NAME --merchant_id 1132
