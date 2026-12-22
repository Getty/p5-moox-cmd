# MooX::Cmd

Turn a tree of [Moo](https://metacpan.org/pod/Moo) classes into a command line application with nested subcommands.

[![CPAN version](https://img.shields.io/cpan/v/MooX-Cmd.svg)](https://metacpan.org/pod/MooX::Cmd)
[![CI](https://github.com/Getty/p5-moox-cmd/actions/workflows/ci.yml/badge.svg)](https://github.com/Getty/p5-moox-cmd/actions/workflows/ci.yml)
[![License](https://img.shields.io/cpan/l/MooX-Cmd.svg)](https://dev.perl.org/licenses/)

- Nested subcommands, discovered from your package names
- Every parent command object is reachable from the running one
- Per-command options with MooX::Options
- Per-command config files with MooX::ConfigFromFile
- Abbreviated commands: `myapp gr` for `myapp greet`
- A test helper that captures output, return values and exit code

## Quick start

```
bin/myapp
lib/MyApp.pm                        # myapp
lib/MyApp/Cmd/greet.pm              # myapp greet
lib/MyApp/Cmd/greet/Cmd/twice.pm    # myapp greet twice
```

**bin/myapp**

```perl
#!/usr/bin/env perl
use FindBin qw( $Bin );
use lib "$Bin/../lib";
use MyApp;

MyApp->new_with_cmd;
```

**lib/MyApp.pm**

```perl
package MyApp;
use Moo;
use MooX::Cmd;    # always after "use Moo"

sub execute { print "Try: myapp greet NAME\n" }

1;
```

**lib/MyApp/Cmd/greet.pm**

```perl
package MyApp::Cmd::greet;
use Moo;
use MooX::Cmd;

has greeting => ( is => 'ro', default => 'Hello' );

sub execute {
  my ( $self, $args, $chain ) = @_;
  print $self->greeting, ", @$args!\n";
}

1;
```

**lib/MyApp/Cmd/greet/Cmd/twice.pm**

```perl
package MyApp::Cmd::greet::Cmd::twice;
use Moo;
use MooX::Cmd;

sub execute {
  my ( $self, $args, $chain ) = @_;
  print $chain->[1]->greeting, ", @$args!\n" for 1 .. 2;
}

1;
```

```
$ perl bin/myapp
Try: myapp greet NAME
$ perl bin/myapp greet World
Hello, World!
$ perl bin/myapp greet twice World
Hello, World!
Hello, World!
```

## How it works

- The package name is the command name: `MyApp::Cmd::greet` is `greet`, lowercased.
- Every class along the path is instantiated, only the deepest command runs `execute`.
- `$args` holds the remaining arguments, `$chain` the objects from the application to `$self`.
- What `execute` returns is kept as an array reference in the application's `execute_return`.

## Options

This and the two sections below each build on the quick start.
[MooX::Options](https://metacpan.org/pod/MooX::Options) gives every command its own options, written after its command word.
`$args` of the running command still contains the option words given to it.

```perl
# lib/MyApp.pm
use MooX::Options;
option shout => ( is => 'ro', doc => 'Greet loudly' );

# lib/MyApp/Cmd/greet.pm, instead of the print line
my $text = $self->greeting . ", @$args!\n";
print $chain->[0]->shout ? uc $text : $text;
```

```
$ perl bin/myapp --shout greet World
HELLO, WORLD!
```

## Config files

With [MooX::ConfigFromFile](https://metacpan.org/pod/MooX::ConfigFromFile), add `etc/myapp-greet.json` (script name
and command path) containing `{ "greeting": "Moin" }`.

```perl
# lib/MyApp/Cmd/greet.pm
use MooX::Cmd with_config_from_file => 1;
```

```
$ perl bin/myapp greet World
Moin, World!
```

## Abbreviated commands

Any unambiguous prefix of a class's subcommands works (uses [Text::Abbrev](https://metacpan.org/pod/Text::Abbrev)).

```perl
# lib/MyApp.pm
use MooX::Cmd with_abbrev_cmds => 1;
```

```
$ perl bin/myapp gr World
Hello, World!
```

## Testing

[MooX::Cmd::Tester](https://metacpan.org/pod/MooX::Cmd::Tester) runs your application in process. Save as `t/myapp.t`
and run `prove -l t/`:

```perl
use strict;
use warnings;
use Test::More;
use MooX::Cmd::Tester;    # before your application, so that exit is caught
use MyApp;

my $rv = test_cmd_ok( MyApp => [qw( greet twice World )] );

is( $rv->stdout, "Hello, World!\n" x 2, 'greets twice' );
is( $rv->exit_code, 0, 'success' );

done_testing;
```

## Install

```
cpanm MooX::Cmd
```

Needs Perl 5.12. The optional features also need `MooX::Options`, `MooX::ConfigFromFile` or `Text::Abbrev`.

## Documentation

- [MooX::Cmd](https://metacpan.org/pod/MooX::Cmd): usage and import options
- [MooX::Cmd::Role](https://metacpan.org/pod/MooX::Cmd::Role): attributes and builders
- [MooX::Cmd::Tester](https://metacpan.org/pod/MooX::Cmd::Tester): testing
- Optional roles: [AbbrevCmds](https://metacpan.org/pod/MooX::Cmd::Role::AbbrevCmds),
  [ConfigFromFile](https://metacpan.org/pod/MooX::Cmd::Role::ConfigFromFile)

## Contributing

Pull requests are welcome on [GitHub](https://github.com/Getty/p5-moox-cmd); run `prove -lr t/` and `prove -lr xt/`.

## Credits

Jens Rehsack co-maintained MooX::Cmd from 2013 to 2017, with major contributions to the role, the tester and the tests.
Thanks to Lukas Mai (mauke) and Toby Inkster (tobyink) for advice, and to Celogeek for the MooX::Options integration.

## License

Free software under the same terms as Perl 5 itself.
