#!/usr/bin/perl -w
use strict;

use ScreenPoint::Core;
use ScreenPoint::Auctionline;
use ScreenPoint::M; # -- Pseudo Mason object
use Crypt::Lite;
use Getopt::Long;
use DBI;

my @getopt_args = (
	'h',		# help
	'JOBID=s',	# Assigned Job-ID
	'db=s',		# Shop Database
	'wait_min=s',	# Wait <s> minutes before reminding
	'debug=s' ,	# (Optional) debug mode for development support
	'quiet=s' ,	# (Optional) Silent mode
	'help' ,	#
	'v',		# Verbose mode
);

my %Options;
Getopt::Long::config("noignorecase", "bundling");
&Usage('Parameters') unless GetOptions(\%Options, @getopt_args);
&Usage('Help') if $Options{help};
$Options{JOBID} += 0;
$Options{wait_min} += 0;
$Options{wait_min} ||= 60;

$ENV{db_name} ||= $Options{db};
my $crypt = Crypt::Lite->new(encoding=>'hex8');
open(P, "/root/bin/data/$ENV{db_name}/pwe.txt") or print STDERR "ERR $!\n";
my $pwe = <P>; chomp $pwe;
close(P);
$ENV{db_pass} ||= $crypt->decrypt($pwe, $ENV{db_name});

my $m = ScreenPoint::M->new();
my $C = ScreenPoint::Core->new( undef, $m, '', 'shell' );
my $A = ScreenPoint::Auctionline->new($C);

$C->log(msg=>"Start <a href='adm_job.html?id=$Options{JOBID}'>Job-ID $Options{JOBID}</a>. Cleanup up basket entries older than $Options{wait_min} min",
	service=>'cleanup_baskets') unless $Options{quiet};

my $stmt = qq~SELECT COUNT(*) FROM basket where sid not in (select sid from orders) and TIMESTAMPDIFF(MINUTE,instime,NOW()) > $Options{wait_min}~;

my $count = $C->query($stmt)->[0];

if ($count > 0) {
	$C->log(msg=>"$count rows to cleanup", service=>'cleanup_baskets');

	$stmt = qq~DELETE FROM basket where sid not in (select sid from orders) and TIMESTAMPDIFF(MINUTE,instime,NOW()) > $Options{wait_min}~;

	$C->log(msg=>$stmt, service=>'cleanup_baskets') unless $Options{quiet};

	$C->{dbh}->do($stmt);
}
else {
	$C->log(msg=>'Nothing to cleanup', service=>'cleanup_baskets') unless $Options{quiet};
}

__END__

__METACLONING__

