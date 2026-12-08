use strict;

use Test::More;

use lib 't';

use SL::Form;
use SL::LXDebug;
use SL::Locale;
use SL::LxOfficeConf;

use SL::Template::LaTeX;
use SL::Template::OpenDocument;

# Das Escaping hängt an den Zeichentabellen aus locale/<land>/special_chars,
# nicht an einer Datenbank — hier also ohne Support::TestSetup::login().
SL::LxOfficeConf->read;

our ($lxdebug, $form, $locale);
$lxdebug = $::lxdebug = LXDebug->new(target => LXDebug::STDERR_TARGET);
$lxdebug->disable_sub_tracing;
$form   = $::form   = Form->new('');
$locale = $::locale = Locale->new('de');

my %content_types = (longdescription => 'html', notes => 'html');

sub latex {
  my ($content, $variable) = @_;

  my $template = SL::Template::LaTeX->new(
    file_name              => 'invoice.tex',
    form                   => $form,
    variable_content_types => { %content_types },
  );

  return $template->format_string($content, $variable);
}

sub opendocument {
  my ($content, $variable) = @_;

  my $template = SL::Template::OpenDocument->new(
    file_name              => 'invoice.odt',
    form                   => $form,
    variable_content_types => { %content_types },
  );
  $template->{tag_stack}          = [];
  $template->{current_text_style} = 'Standard';

  return $template->format_string($content, $variable);
}

# HTML-Felder: Markup kann als echtes Tag oder escapt im Datensatz stehen,
# Letzteres speichert der Editor, wenn Markup als Klartext eingegeben wurde.
is(latex('<b>fett</b>', 'longdescription'), '\textbf{fett}',
   'LaTeX: echtes Tag wird gefettet');
is(latex('&lt;b&gt;fett&lt;/b&gt;', 'longdescription'), '\textbf{fett}',
   'LaTeX: escaptes Tag wird gefettet');
is(latex('a&lt;br /&gt;b', 'longdescription'), 'a\newline b',
   'LaTeX: escaptes Zeilenende wird übernommen');
is(latex('<ul><li>punkt</li></ul>', 'longdescription'), '\begin{itemize} \item punkt \end{itemize}',
   'LaTeX: echte Liste wird übernommen');
is(latex('&lt;ul&gt;&lt;li&gt;punkt&lt;/li&gt;&lt;/ul&gt;', 'longdescription'), '\begin{itemize} \item punkt \end{itemize}',
   'LaTeX: escapte Liste wird übernommen');

# Doppelt Escaptes und Entities, die kein Markup sind, dürfen nicht zu Markup
# werden.
is(latex('&amp;lt;b&amp;gt;text', 'longdescription'), '\&lt;b\&gt;text',
   'LaTeX: doppelt escaptes Tag bleibt Text');
is(latex('a &lt; b und c &gt; d', 'longdescription'), 'a $<$ b und c $>$ d',
   'LaTeX: Vergleichszeichen bleiben Text');

# Textfelder werden nicht als Markup behandelt; echtes Tag landet über die
# Escape-Tabelle immer noch als \textbf{} im TeX.
is(latex('<b>fett</b>', 'description'), '\textbf{fett}',
   'LaTeX: Textfeld mit echtem Tag');
is(latex('&lt;b&gt;fett&lt;/b&gt;', 'description'), '\\&lt;b\\&gt;fett\\&lt;/b\\&gt;',
   'LaTeX: escaptes Tag in einem Textfeld bleibt Text');

is(opendocument('<b>fett</b>', 'longdescription'),
   '<text:span text:style-name="TKIVITENDOBOLD">fett</text:span>',
   'OpenDocument: echtes Tag wird gefettet');
is(opendocument('&lt;b&gt;fett&lt;/b&gt;', 'longdescription'),
   '<text:span text:style-name="TKIVITENDOBOLD">fett</text:span>',
   'OpenDocument: escaptes Tag wird gefettet');

done_testing();
