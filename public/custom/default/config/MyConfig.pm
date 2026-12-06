package MyConfig;

use Exporter;
use AutoLoader;
@ISA = qw(Exporter AutoLoader);

use strict;
########################################################################
# Config
########################################################################
our $VERSION = '1.00.00';
$| = 1;

sub new {
	my $type = shift;
	my $self = {};
	$self->{C} = shift; # -- Object handle of Core

	bless $self, $type;
}

sub config__default {
	my %foo = (
		aa => 'xx',
		bb => 'yxx'
	);
	\%foo;
}

sub cgi_object {
	# XXX my $q = CGI->new();
	# XXX $q;
}

# XXX sub current_comp { }

# XXX sub title { 'shell'; }

1;

__END__

__METACLONING__
