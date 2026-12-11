#!/usr/bin/perl -w

package ScreenPoint::Core;
use strict;
use utf8;

sub slurp_file_unicode {
	my $self = shift;

	my $file = shift;
	my $args = shift || '';

	my %par = ();
	foreach (split /,/, $args) {
		my ($key, $val) = split /=/;
		$par{$key} = $val;
	}
	$par{unlink} ||= 0;

	if ($par{debug}) {
		print STDERR "Going to slurp \"$file\" ...\n";
		foreach (sort keys %par) {
			print STDERR "[par ] $_ = $par{$_}\n";
		}
	}

	local $/ = undef;

	my $errstr = my $data = '';

	open(IN, '<:encoding(UTF-8)', $file) or ($errstr = $!);

	if ($errstr) {
		print STDERR "ERROR [slurp_file] $file $errstr\n";
	}
	else {
		$data = <IN>;
		close(IN);
		unlink $file if $par{unlink} == 1;
		if ($par{encode_amp}) {
			$data =~ s/&/&amp;/g;
		}
	}

	\$data;
}

1;

__END__

Created: 11Dec2026
