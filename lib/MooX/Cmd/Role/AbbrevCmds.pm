package MooX::Cmd::Role::AbbrevCmds;
# ABSTRACT: Text::Abbrev support role for MooX::Cmd
use strict;
use warnings;
our $VERSION = '1.002';

use Moo::Role;

use Carp qw(croak);

=description

When this role is applied, the subcommands of a class can be called by any
unambiguous prefix. For example, if your app has the commands C<frobnicate>
and C<format>, typing C<fro> will run C<frobnicate>. It needs L<Text::Abbrev>.

Enable it through L<MooX::Cmd> in every class whose subcommands should be
abbreviated:

  package MyApp;
  use Moo;
  use MooX::Cmd with_abbrev_cmds => 1;

Or apply the role explicitly:

  package MyApp;
  use Moo;
  with 'MooX::Cmd::Role';
  with 'MooX::Cmd::Role::AbbrevCmds';

=cut

requires "command_commands";

around _build_command_commands => sub {
    my $next     = shift;
    my $class    = shift;
    my $params   = shift;
    my $cmd_cmds = $class->$next($params, @_);

    eval { require Text::Abbrev; 1 }
      or croak "MooX::Cmd::Role::AbbrevCmds requires Text::Abbrev, please install it: $@";

    my %abbrevs  = Text::Abbrev::abbrev(keys %$cmd_cmds);
    my %cmd_cmds = map { $_ => $cmd_cmds->{$abbrevs{$_}} } keys %abbrevs;

    return \%cmd_cmds;
};

1;
