#!/usr/bin/perl -w

use utf8;
use strict;

opendir(D, 'ui_widgets/src');

while(my $f = readdir(D)) {
	next unless $f =~ /.+\.html$/;
	print "- $f\n";

	open(my $IN, '<:encoding(UTF-8)', "ui_widgets/src/$f") or die "Kann ui_widgets/src/$f nicht lesen: $!";
	local $/ = undef;
	my $content = <$IN>;
	close($IN);

	# -- <& {RELATIVER_PFAD} &> durch den Inhalt der referenzierten Datei ersetzen (relativ zu
	#    ui_widgets/src/, z. B. "_include/_foo.html").
	$content =~ s{<&\s*(\S+?)\s*&>}{
		my $inc_file = "ui_widgets/src/$1";
		if (open(my $INC, '<:encoding(UTF-8)', $inc_file)) {
			local $/ = undef;
			my $inc_content = <$INC>;
			close($INC);
			$inc_content;
		}
		else {
			warn "W: Include '$1' fuer '$f' nicht gefunden ($inc_file)\n";
			"<& $1 &>";
		}
	}ge;

	open(my $OUT, '>:encoding(UTF-8)', "ui_widgets/$f") or die "Kann ui_widgets/$f nicht schreiben: $!";
	print $OUT $content;
	close($OUT);
}

closedir(D);
