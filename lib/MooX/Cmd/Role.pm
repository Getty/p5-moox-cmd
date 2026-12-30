package MooX::Cmd::Role;
# ABSTRACT: The role behind MooX::Cmd commands
use strict;
use warnings;
our $VERSION = '1.003';

use Moo::Role;

use Carp;
use Module::Runtime qw/ use_module /;
use Regexp::Common;
use Module::Pluggable::Object;

use List::MoreUtils qw/first_index first_result/;
use Scalar::Util    qw/blessed/;
use Params::Util    qw/_ARRAY/;

=synopsis

=head2 Using the role with the behavior of MooX::Cmd

  package MyFoo;

  use Moo;
  with 'MooX::Cmd::Role';

  sub _build_command_execute_from_new { 1 }

  sub execute { }

  package main;

  my $cmd = MyFoo->new_with_cmd;

=head2 Using the role without executing immediately

  package MyFoo;

  use Moo;
  with 'MooX::Cmd::Role';

  sub _build_command_base { "MyFoo::Command" }

  sub _build_command_execute_from_new { 0 }

  sub execute { }

  package main;

  my $cmd = MyFoo->new_with_cmd;
  $cmd->command_chain_end->execute($cmd->command_args, $cmd->command_chain);

=head2 Spelling out the defaults and renaming execute

  package MyFoo;

  use Moo;
  with 'MooX::Cmd::Role';

  sub _build_command_base { "MyFoo::Command" }

  sub _build_command_execute_method_name { "run" }

  sub _build_command_execute_from_new { 0 }

  sub run { }

  package main;

  my $cmd = MyFoo->new_with_cmd;
  $cmd->command_chain_end->run;

=description

MooX::Cmd::Role does the work of L<MooX::Cmd>: it finds the command classes,
builds the chain of command objects for the words in C<@ARGV> and calls
C<execute> on the last one. Its builders can be overridden to change that.

Used directly, it does not execute from the constructor unless
C<_build_command_execute_from_new> returns true.

=attr command_args

ARRAY-REF of the arguments after the matched subcommand word, empty if there is none

=cut

has 'command_args' => (is => "ro");

=attr command_chain

ARRAY-REF of the command objects, the application first, the most specific
command last; all of them share it

=cut

has 'command_chain' => (is => "ro");

=attr command_chain_end

The most specific command object in the chain

=cut

has 'command_chain_end' => (is => "lazy");

sub _build_command_chain_end { $_[0]->command_chain->[-1] }

=attr command_name

The name of the matched subcommand as plain string, C<undef> for the most
specific command

=cut

has 'command_name' => (is => "ro");

=attr command_commands

HASH-REF of the subcommands: name to package

=cut

has 'command_commands' => (is => "lazy");

sub _build_command_commands
{
    my ($class, $params) = @_;
    # called on the class by the constructor, on the object by the lazy attribute
    defined $params->{command_base}
      or $params->{command_base} = blessed $class ? $class->command_base : $class->_build_command_base($params);
    my $base = $params->{command_base};

    # I have no clue why 'only' and 'except' seems to not fulfill what I need or are bugged in M::P - Getty
    my @cmd_plugins = grep {
        my $plug_class = _mkcommand($_, $base);
        index($plug_class, ":") == -1;
    } Module::Pluggable::Object->new(
        search_path => $base,
        require     => 0,
    )->plugins;

    my %cmds = map { _mkcommand($_, $base) => $_ } @cmd_plugins;
    scalar keys %cmds == scalar @cmd_plugins
      or croak "Can't compute unambiguous list of commands from '" . join("', '", @cmd_plugins) . "'";

    \%cmds;
}

=attr command_base

STRING package below which subcommands are searched, default C<CLASS::Cmd>

=cut

has command_base => (is => "lazy");

sub _build_command_base { (blessed $_[0] || $_[0]) . '::Cmd'; }

=attr command_execute_method_name

STRING name of the method to invoke to execute a command, default "execute"

=cut

has command_execute_method_name => (is => "lazy");

sub _build_command_execute_method_name { "execute" }

=attr command_execute_return_method_name

STRING name of the attribute for storing the return value of execute

=cut

has command_execute_return_method_name => (is => "lazy");

sub _build_command_execute_return_method_name { "execute_return" }

=attr command_creation_method_name

STRING name of constructor

=cut

has command_creation_method_name => (is => "lazy");

sub _build_command_creation_method_name { "new_with_cmd" }

=attr command_creation_chain_methods

ARRAY-REF names of methods to chain for creating object (from L</command_creation_method_name>)

=cut

has command_creation_chain_methods => (is => "lazy");

sub _build_command_creation_chain_methods { ['new_with_options', 'new'] }

=attr command_execute_from_new

BOOL true when constructor shall invoke L</command_execute_method_name>, false otherwise

=cut

has command_execute_from_new => (is => "lazy");

sub _build_command_execute_from_new { 0 }

=method new_with_cmd

Searches C<@ARGV> for commands, builds the command chain and returns the object of the class it is called on

=cut

sub new_with_cmd { goto &_initialize_from_cmd; }

sub _mkcommand
{
    my ($package, $base) = @_;
    my $bwc     = "${base}::";
    my $len_bwc = length($bwc);
    index($package, $bwc) == 0 and substr($package, 0, $len_bwc, "");
    lc($package);
}

my @private_init_params =
  qw(command_base command_execute_method_name command_execute_return_method_name command_creation_chain_methods command_execute_method_name);

my $required_method = sub {
    my ($tgt, $method) = @_;
    $tgt->can($method) or croak("You need an '$method' in " . (blessed $tgt || $tgt));
};

my $call_required_method = sub {
    my ($tgt, $method, @args) = @_;
    my $m = $required_method->($tgt, $method);
    return $m->($tgt, @args);
};

my $call_optional_method = sub {
    my ($tgt, $method, @args) = @_;
    my $m = $tgt->can($method) or return;
    return $m->($tgt, @args);
};

my $call_indirect_method = sub {
    my ($tgt, $name_getter, @args) = @_;
    my $g = $call_required_method->($tgt, $name_getter);
    my $m = $required_method->($tgt, $g);
    return $m->($tgt, @args);
};

# the name of the parent, for a command class which has none of its own
my $ask_for_method_name = sub {
    my ($class, $cmd, $params) = @_;
    my ($name, $error);
    {
        local $@ = q{};
        eval { $name = $class->_build_command_execute_method_name($params); 1 } or $error = $@;
    }
    return $name unless defined $error;
    croak($error) if ref $error;
    chomp $error;
    croak("Can't ask $class for the execute method name of $cmd before it is constructed: "
          . "set it with 'use MooX::Cmd execute_method_name => ...', or with a "
          . "_build_command_execute_method_name which works on the class. The builder died: $error");
};

## no critic qw(ProhibitExcessComplexity)
sub _initialize_from_cmd
{
    my ($class, %params) = @_;

    my @args = @ARGV;

    my (@used_args, $cmd, $cmd_name, $cmd_name_index);

    my %cmd_create_params = %params;
    delete @cmd_create_params{qw(command_commands), @private_init_params};

    defined $params{command_commands} or $params{command_commands} = $class->_build_command_commands(\%params);
    if (($cmd_name_index = first_index { $cmd = $params{command_commands}->{$_} } @args) >= 0)
    {
        @used_args = splice @args, 0, $cmd_name_index;
        shift @args;    # be careful about relics
        defined $params{command_base} or $params{command_base} = $class->_build_command_base(\%params);
        $cmd_name = _mkcommand($cmd, $params{command_base});

        use_module($cmd);
        defined $cmd_create_params{command_execute_method_name}
          or $cmd_create_params{command_execute_method_name} =
          $call_optional_method->($cmd, "_build_command_execute_method_name", \%cmd_create_params);
        defined $cmd_create_params{command_execute_method_name}
          or $cmd_create_params{command_execute_method_name} = "execute";
        my $method = $cmd_create_params{command_execute_method_name};
        # a class which has no say of its own and no execute either runs under
        # the method of its parent; asked of the class, the parent does not exist yet
        if (!$cmd->can("_build_command_execute_method_name") && !$cmd->can($method))
        {
            $method = $params{command_execute_method_name} || $ask_for_method_name->($class, $cmd, \%params);
            $cmd->can($method)
              or croak("You need an '$method' in $cmd: add that method, or set another name in $class "
                  . "with 'use MooX::Cmd execute_method_name => ...'");
        }
        $required_method->($cmd, $method);
    }
    else
    {
        @used_args = @args;
        @args      = ();
    }

    defined $params{command_creation_chain_methods}
      or $params{command_creation_chain_methods} = $class->_build_command_creation_chain_methods(\%params);
    my @creation_chain =
      _ARRAY($params{command_creation_chain_methods})
      ? @{$params{command_creation_chain_methods}}
      : ($params{command_creation_chain_methods});
    (my $creation_method = first_result { defined $_ and $class->can($_) } @creation_chain)
      or croak "Can't find a creation method on $class";

    ## no critic qw(RequireLocalizedPunctuationVars)
    @ARGV                 = @used_args;
    $params{command_args} = [@args];
    $params{command_name} = $cmd_name;
    defined $params{command_chain} or $params{command_chain} = [];
    my $self = $creation_method->($class, %params);
    push @{$self->command_chain}, $self;

    if ($cmd)
    {
        @ARGV = @args;
        my ($creation_method, $creation_method_name, $cmd_plugin);
        $cmd->can("_build_command_creation_method_name")
          and $creation_method_name = $cmd->_build_command_creation_method_name(\%params);
        $creation_method_name and $creation_method = $cmd->can($creation_method_name);
        if ($creation_method)
        {
            @cmd_create_params{qw(command_chain)} = @$self{qw(command_chain)};
            $cmd_plugin = $creation_method->($cmd, %cmd_create_params);
            my $return = $call_indirect_method->($cmd_plugin, "command_execute_return_method_name");
            $return and $self->{$self->command_execute_return_method_name} = [@$return];
        }
        else
        {
            ($creation_method = first_result { defined $_ and $cmd->can($_) } @creation_chain)
              or croak "Can't find a creation method on " . $cmd;
            $cmd_plugin = $creation_method->($cmd);
            push @{$self->command_chain}, $cmd_plugin;

            my $cemn     = $cmd_plugin->can("command_execute_method_name");
            my $exec_fun = $cemn ? $cemn->($cmd_plugin) : $self->command_execute_method_name();
            # a plain class follows its parent, a class with the role decides itself
            my $decider = $cmd_plugin->can("command_execute_from_new") ? $cmd_plugin : $self;
            $decider->command_execute_from_new
              and $self->{$self->command_execute_return_method_name} =
              [$call_required_method->($cmd_plugin, $exec_fun, \@ARGV, $self->command_chain)];
        }
    }
    else
    {
        $self->command_execute_from_new
          and $self->{$self->command_execute_return_method_name} =
          [$call_indirect_method->($self, "command_execute_method_name", \@ARGV, $self->command_chain)];
    }

    return $self;
}

=method execute_return

returns the content of $self->{execute_return}

=cut

# XXX should be an r/w attribute - can be renamed on loading ...
sub execute_return { $_[0]->{execute_return} }

1;
