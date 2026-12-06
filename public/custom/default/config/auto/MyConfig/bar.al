#!/usr/bin/perl -w
package MyConfig;
use strict;

sub bar {
	my $self = shift;
	my $arg = shift;

	my $C = $self->{C};

	my $result = $C->now(5) . " arg was $arg asdf";

	\$result;
}

1;

__END__

__METACLONING__
