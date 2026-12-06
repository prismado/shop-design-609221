#!/usr/bin/perl -w
use strict;

###############################################################
#  detect_system_config.pl
#  Run as rootn in crontab!
#  custom/default/jobs/detect_system_config.pl --db <db_name>
#  Every 15 minutes is recommended 
###############################################################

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

print $C->now(2), "  Start ($ENV{db_name})\n";

my @required = qw(/root/bin/gits_site.sh /var/www/shop/_systex/run_jobs.pl);
my $autojobs = $C->get_system_autojobs(required => \@required);

open(F, ">$C->{CONFIG}->{DOCUMENT_ROOT}/images/temp/zz_trash_autojobs.txt");

print F "Created at " . $C->now(2), "\n\n";

open(CACHE, ">$C->{CONFIG}->{DOCUMENT_ROOT}/images/temp/zz_trash_crontab_c.txt");
foreach my $data (@{$autojobs->{h_lines}}) {
	foreach (sort keys %$data) {
		print "[ h_line ] -- $_ = \"$data->{$_}\"\n";
	}
	print "-------------------------------------------------------------\n";
	print CACHE "CMD XX_423823_YY $data->{CMD}\tH XX_423823_YY $data->{H}\tMIN XX_423823_YY $data->{MIN}\tWD XX_423823_YY $data->{WD}\n";
}
close(CACHE);

foreach (sort keys %{$autojobs}) {
	next if $_ eq 'crontab' or $_ eq 'crontab_2' or $_ eq 'cron';
	print "[ autojobs ] DN59: \"$_\" = $autojobs->{$_}\n";
	print F "$_ = $autojobs->{$_}\n";
}

print F "\n";

foreach (sort keys %{$autojobs->{cron}}) {
	print F "[ cron ] $_ = $autojobs->{cron}->{$_}\n";
}

close(F);

open(F, ">$C->{CONFIG}->{DOCUMENT_ROOT}/images/temp/zz_trash_crontab.txt");
print F $autojobs->{crontab};
close(F);

open(F, ">$C->{CONFIG}->{DOCUMENT_ROOT}/images/temp/zz_trash_crontab_2.txt");
foreach (@{ $autojobs->{x_lines}  }) {
	print "UU -- $_\n";
	print F "$_\n";
}
close(F);

# XXX open(F, ">$C->{CONFIG}->{DOCUMENT_ROOT}/images/temp/zz_trash_crontab_3.txt");
# XXX 	print F ${ $autojobs->{XX_mysql_temp} };
# XXX close(F);

__END__

Created: 28May2023

__METACLONING__
