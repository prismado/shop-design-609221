#!/usr/bin/perl -w

use utf8;
use strict;

opendir(D, 'ui_widgets/src');

while(my $f = readdir(D)) {
	next unless $f =~ /.+\.html$/;
	print "- $f\n";
	# Datei $f öffnen und nach <& {RELATIVER_PFAD} &> suchen.
	# Inhalt von Datei {RELATIVER_PFAD} einlesen und an die entsprechende Stelle einfügen.
	# Neue Datei innerhalb des Verzeichnisses 'ui_widgets/' speichern.
}

closedir(D);
