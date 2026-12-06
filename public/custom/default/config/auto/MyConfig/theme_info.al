#!/usr/bin/perl -w
package MyConfig;
use strict;

sub theme_info {
	my $self = shift;

	my $C = $self->{C};

	my $theme = $C->{CONFIG}->{theme};

	my @funcs = ();

	opendir(D, "$ENV{DOCUMENT_ROOT}/custom/$theme/config/auto/MyConfig") or print STDERR "ERR $!\n";
	while(my $f = readdir(D)) {
		next unless $f =~ /(.+)\.al$/;
		push(@funcs, "&bull; $1");
	}
	closedir(D);

	foreach (sort @funcs) {
		print "$_<br>";
	}

	# XXX my $C = $self->{C};

	# XXX my $result = $C->now(5) . " $arg asdf";
}

1;

__END__

__METACLONING__
