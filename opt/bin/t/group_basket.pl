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

	my $res = $A->group_basket(
		sid   => $args{sid},
		debug => 1
	);

	foreach (sort keys %$res) {
		print sprintf('%-15s', $_), "= $res->{$_}\n";
	}

	foreach (sort keys %{$res->{memo}}) {
		# XX print sprintf('%-15s', $_), "= $res->{memo}->{$_}\n";
	}
}

__END__

Created: 15Oct2026
