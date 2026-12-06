#!/usr/bin/perl -w
package MyConfig;
use strict;

sub foo {
	my $self = shift;

	my $C = $self->{C};

	print STDERR "[MyConfig] ----- foo ...\n";

	print STDERR "[MyConfig] ", $C->now(5), "\n";
}

1;

__END__

__METACLONING__
