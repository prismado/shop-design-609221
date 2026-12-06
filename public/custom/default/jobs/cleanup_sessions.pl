#!/usr/bin/perl -w
use strict;

use ScreenPoint::Core;
use ScreenPoint::M; # -- Pseudo Mason object
use Crypt::Lite;
use Getopt::Long;
use DBI;

my @getopt_args = (
	'h',		# help
	'JOBID=s',	# Assigned Job-ID
	'db=s',		# Shop Database
	'wait_hour=s',	# Wait <s> minutes before reminding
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
$Options{wait_hour} += 0;
$Options{wait_hour} ||= 16;

$ENV{db_name} ||= $Options{db};
my $crypt = Crypt::Lite->new(encoding=>'hex8');
open(P, "/root/bin/data/$ENV{db_name}/pwe.txt") or print STDERR "ERR $!\n";
my $pwe = <P>; chomp $pwe;
close(P);
$ENV{db_pass} ||= $crypt->decrypt($pwe, $ENV{db_name});

my $m = ScreenPoint::M->new();
my $C = ScreenPoint::Core->new( undef, $m, '', 'shell' );

$C->log(msg=>"Start <a href='adm_job.html?id=$Options{JOBID}'>Job-ID $Options{JOBID}</a>. Cleanup up basket entries older than $Options{wait_hour} hours",
	service=>'cleanup_sessions') unless $Options{quiet};

my $stmt = qq~SELECT COUNT(*) FROM session
		WHERE tstamp < NOW() - INTERVAL $Options{wait_hour} HOUR AND (`key`='promo_pos' or `key` LIKE '\_uuid%' OR `key`='_current_lang' OR `key`='_prod_sort')~;

my $count = $C->query($stmt)->[0];

if ($count > 0) {
	$C->log(msg=>"$count rows to cleanup", service=>'cleanup_sessions');

	my $stmt = qq~DELETE FROM session
		WHERE tstamp < NOW() - INTERVAL $Options{wait_hour} HOUR AND (`key`='promo_pos' or `key` LIKE '\_uuid%' OR `key`='_current_lang' OR `key`='_prod_sort')~;

	$C->log(msg=>$stmt, service=>'cleanup_sessions') unless $Options{quiet};

	my $errstr = '';
	$C->{dbh}->do($stmt) or ($errstr = $DBI::errstr) ;

	if ($errstr) {
		$C->log(msg=>"ERROR $errstr", importance=>1, service=>'cleanup_sessions');
	}
}
else {
	$C->log(msg=>'Nothing to cleanup', service=>'cleanup_sessions') unless $Options{quiet};
}

my $errstr = '';
$C->{dbh}->do('OPTIMIZE TABLE session') or ($errstr = $DBI::errstr);
if ($errstr) {
	$C->log(msg=>"ERROR $errstr", importance=>1, service=>'cleanup_sessions');
}

__END__

__METACLONING__

DELETE FROM session WHERE tstamp < NOW() - INTERVAL 16 HOUR AND (`key`='promo_pos' or `key` LIKE '\_uuid%' OR `key`='_current_lang' OR `key`='_prod_sort');
