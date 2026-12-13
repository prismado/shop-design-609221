#!/usr/bin/perl -w
use strict;

use ScreenPoint::Core;
use ScreenPoint::Auctionline;
use ScreenPoint::M; # -- Pseudo Mason object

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

# &t(line_id => '1234-X', x_order_id => '87654321-A');
&t(line_id => '332768440_869462', x_order_id => '01132_332768440-A');

sub t(%) {
	my %args = @_;

	my $res = $A->mirakl_accept_order_line(
		line_id    => $args{line_id},
		x_order_id => $args{x_order_id}
	);

	foreach (sort keys %$res) {
		print sprintf('%-15s', $_), "= $res->{$_}\n";
	}
}

__END__

Created: 15Oct2026
