#!/usr/bin/perl -w
use strict;

use ScreenPoint::Core;
use ScreenPoint::Auctionline;
use ScreenPoint::M; # -- Pseudo Mason object
use Crypt::Lite;
use Getopt::Long;
use DBI;

my @getopt_args = (
	'JOBID=s',	# Assigned Job-ID
	'db=s',		# Shop Database
	'debug=s' ,	# (Optional) debug mode for development support
	'quiet=s'
);

my %Options;
Getopt::Long::config("noignorecase", "bundling");
&Usage('Parameters') unless GetOptions(\%Options, @getopt_args);
$Options{JOBID} += 0;

$ENV{db_name} ||= $Options{db};
my $crypt = Crypt::Lite->new(encoding=>'hex8');
open(P, "/root/bin/data/$ENV{db_name}/pwe.txt") or print STDERR "ERR $!\n";
my $pwe = <P>; chomp $pwe;
close(P);
$ENV{db_pass} ||= $crypt->decrypt($pwe, $ENV{db_name});

my $m = ScreenPoint::M->new();
my $C = ScreenPoint::Core->new( undef, $m, '', 'shell' );
my $A = ScreenPoint::Auctionline->new($C);

&do_cleanup(clause=>q~orders_details WHERE xkey IN ('campaign_count', 'discount_perc') AND xval='0'~);
&do_cleanup(clause=>q~orders_details WHERE length(xval)=0~);
&do_cleanup(clause=>q~orders_details WHERE xkey='discount_amount' and xval='0.00'~);
&do_cleanup(clause=>q~orders_details WHERE xkey='pay_cost' and xval='0.00'~);
&do_cleanup(clause=>q~orders_details WHERE xkey='ship_free_as_of'~);

&do_cleanup(clause=>q~users_details  WHERE users_details.user_id not in (SELECT users.id from users)~);
&do_cleanup(clause=>q~users_details  WHERE xkey IN ('dept_s', 'dept_d', 'dept_b') and xval=''~); # -- 29Aug2026

sub do_cleanup(%) {
	my %args = @_;
	unless ($args{clause} =~ /\bWHERE\b/i) {
		print STDERR "Error\n";
		return;
	}
	my $count = $C->query(qq~SELECT COUNT(*) FROM $args{clause}~)->[0];
	print $C->now(12), " - $args{clause} ----- $count rows\n";
	if ($count > 0) {
		my $stmt = qq~DELETE FROM $args{clause}~;
		my $table = (split / /, $args{clause})[0];
		print $C->now(12), " - [$table] - $stmt\n";
		$C->{dbh}->do($stmt) or print STDERR "Error 506-211 $DBI::errstr\n";
		sleep 2;
		my $errstr = '';
		$C->{dbh}->do("OPTIMIZE TABLE $table") or ($errstr = $DBI::errstr);
		print STDERR "Error E608291 $errstr\n" if $errstr;
	}
}

sub Usage($) {
	print STDERR "Usage: $0 --db \$DB_NAME\n";
	print STDERR "$_[0]\n";
	exit(0);
}

__END__

__METACLONING__

Created: 25Jan2025
