#!/usr/bin/env perl

use strict;
use warnings;
use Test::More;

use FindBin qw($Bin);
use lib "$Bin/lib";

use NoExecApp;

my @cases = (
    ['command class', [qw(x hallo)], [], [qw(NoExecApp NoExecApp::Cmd::x)]],
    [
        'nested command class', [qw(outer inner hallo)],
        [],                     [qw(NoExecApp NoExecApp::Cmd::outer NoExecApp::Cmd::outer::Cmd::inner)]
    ],
    ['plain class', [qw(plain hallo)], [command_execute_from_new => 0], [qw(NoExecApp NoExecApp::Cmd::plain)]],
);

for my $case (@cases)
{
    my ($name, $argv, $params, $chain) = @$case;

    subtest $name => sub {
        local @ARGV           = @$argv;
        local @NoExecApp::EXECUTED;

        my $app = eval { NoExecApp->new_with_cmd(@$params) };
        is($@, '', 'new_with_cmd does not die');
        isa_ok($app, 'NoExecApp') or return;
        is_deeply(\@NoExecApp::EXECUTED, [], 'nothing is executed');
        is_deeply([map { ref } @{$app->command_chain}], $chain, 'the chain is complete');
        is_deeply([@ARGV], ['hallo'], '@ARGV holds the arguments of the command');

        # a command class with its own new_with_cmd has no return value to copy up,
        # a plain class leaves execute_return alone
        is_deeply($app->execute_return, ($name eq 'plain class' ? undef : []), 'execute_return');

        is($app->command_chain_end->execute(\@ARGV, $app->command_chain), 'ran', 'command_chain_end->execute works');
        is_deeply(\@NoExecApp::EXECUTED, [$chain->[-1]], 'only the deepest command ran');
    };
}

done_testing;
