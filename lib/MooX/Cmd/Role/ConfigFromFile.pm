package MooX::Cmd::Role::ConfigFromFile;
# ABSTRACT: MooX::ConfigFromFile support role for MooX::Cmd
use strict;
use warnings;
our $VERSION = '1.003';

use Moo::Role;

=description

Extends the config prefixes of L<MooX::ConfigFromFile::Role> with the
command names of the chain, so that each command can have its own
configuration file.

Enable via L<MooX::Cmd>:

  package MyApp;
  use Moo;
  use MooX::Cmd with_config_from_file => 1;

This composes both L<MooX::ConfigFromFile::Role> and this role into that
class; say it in every class that reads a config file. For a script called
C<myapp>, the class C<MyApp> reads files like F<myapp.json>, and the command
C<greet> reads F<myapp.json> and F<myapp-greet.json>, for example from the
F<etc> directory next to the directory of the script.

=seealso

L<MooX::ConfigFromFile>

=cut

requires "config_prefixes";

around _build_config_prefixes => sub {
    my $next     = shift;
    my $class    = shift;
    my $params   = shift;
    my $cfg_pfxs = $class->$next($params, @_);

    ref $params->{command_chain} eq "ARRAY"
      and push @{$cfg_pfxs},
      grep { defined $_ } map { $_->command_name } grep { $_->can("command_name") } @{$params->{command_chain}};

    return $cfg_pfxs;
};

1;
