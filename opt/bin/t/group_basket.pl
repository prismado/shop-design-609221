#!/usr/bin/perl -w
use strict;

use ScreenPoint::Core;
use ScreenPoint::Auctionline;
use ScreenPoint::M; # -- Pseudo Mason object
use open qw(:std :encoding(UTF-8));

$ENV{db_name} = $ENV{DB_NAME};
$ENV{db_host} = $ENV{DB_HOST};
$ENV{db_pass} = $ENV{DB_PASS};

my $PATH = `pwd`; chomp $PATH;
   $PATH =~ s/\/$//;
   $PATH =~ s/_systex//;
   $PATH =~ s/\/$//;

my $m = ScreenPoint::M->new();
my $C = ScreenPoint::Core->new( undef, $m, $PATH, 'shell' );
my $A = ScreenPoint::Auctionline->new( $C );

my $sid = $ARGV[0] + 0;

&t( sid => $sid );

sub t(%) {
	my %args = @_;

	# XXX my $res = $A->mirakl_accept_order_line();
	my $res = $A->group_basket(sid => $args{sid});

	foreach (sort keys %$res) {
		print sprintf('%-15s', $_), "= $res->{$_}\n";
	}
}

__END__

Created: 15Oct2026
