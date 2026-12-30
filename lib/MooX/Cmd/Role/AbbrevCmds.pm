package MooX::Cmd::Role::AbbrevCmds;
# ABSTRACT: Text::Abbrev support role for MooX::Cmd
use strict;
use warnings;
our $VERSION = '1.004';

use Moo::Role;

use Carp qw(croak);

=synopsis

  #!/usr/bin/env perl
  package MyApp;
  use Moo;
  use MooX::Cmd with_abbrev_cmds => 1;

  sub execute {
    my ( $self, $args_ref ) = @_;
    print "no command in: @$args_ref\n";
  }

  package MyApp::Cmd::Format;
  use Moo;
  use MooX::Cmd;

  sub execute { print "formatting\n" }

  package MyApp::Cmd::Frobnicate;
  use Moo;
  use MooX::Cmd;

  sub execute { print "frobnicating\n" }

  package main;
  MyApp->new_with_cmd;

Saved as C<myapp>:

  $ perl myapp fro
  frobnicating
  $ perl myapp f
  no command in: f

=description

When this role is applied, the subcommands of a class can be called by any
unambiguous prefix. An ambiguous one, as C<f> above, is no command and stays an
argument. The role needs L<Text::Abbrev>, which comes with Perl.

It applies to the subcommands of one class: enable it in every class whose
subcommands should be abbreviated. L<MooX::Cmd::Role/command_commands> then
also lists the prefixes.

Without C<use MooX::Cmd>, apply the role after L<MooX::Cmd::Role>:

  package MyApp;
  use Moo;
  with 'MooX::Cmd::Role';
  with 'MooX::Cmd::Role::AbbrevCmds';

=seealso

L<MooX::Cmd>, L<Text::Abbrev>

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
