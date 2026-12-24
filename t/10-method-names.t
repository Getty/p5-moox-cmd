#!/usr/bin/env perl

use strict;
use warnings;
use Test::More;

use MooX::Cmd::Tester;    # before the application, to catch its exit

use FindBin qw($Bin);
use lib "$Bin/lib";

use GoApp;
use ResultApp;
use StdApp;

sub run_app
{
    my ($command, %params) = @_;
    local @ARGV = ($command);
    local @GoApp::EXECUTED;
    my $app = eval { GoApp->new_with_cmd(%params) };
    return ($app, $@, [@GoApp::EXECUTED]);
}

subtest 'a plain command class needs only the method which is called' => sub {
    for my $command (qw(onlygo both))
    {
        my ($app, $error, $executed) = run_app($command);
        is($error, '', "$command: no error");
        is_deeply($executed,            ['go'], "$command: go ran");
        is_deeply($app->execute_return, ['go'], "$command: its return value");
    }

    my $rv = test_cmd_ok(GoApp => ['onlygo']);
    is_deeply($rv->execute_rv, ['go'], 'the tester');
};

subtest 'the method is checked when the command is not run by new_with_cmd' => sub {
    my ($app, $error, $executed) = run_app('onlygo', command_execute_from_new => 0);
    is($error, '', 'only go: no error');
    is_deeply($executed, [], 'nothing ran');

    ($app, $error) = run_app('onlyexecute', command_execute_from_new => 0);
    is($error, '', 'only execute: still accepted, for a script which calls it itself');
    is($app->command_chain_end->execute, 'execute', 'and can call it');
};

subtest 'a plain command class without the method' => sub {
    my (undef, $error) = run_app('neither');
    like($error, qr/You need an 'go' in GoApp::Cmd::neither/, 'neither: the method which is missing');

    (undef, $error) = run_app('onlyexecute');
    like($error, qr/You need an 'go' in GoApp::Cmd::onlyexecute/, 'only execute, run by new_with_cmd');
};

subtest 'a plain command class without execute stops before the application is built' => sub {
    local @ARGV = ('noexecute');
    local $StdApp::BUILT = 0;
    my $app = eval { StdApp->new_with_cmd };
    like($@, qr/You need an 'execute' in StdApp::Cmd::noexecute/, 'the method which is missing');
    is($StdApp::BUILT, 0, 'the constructor of the application did not run');
};

subtest 'test_cmd reads execute_rv through a wrapped execute_return' => sub {
    my $rv = test_cmd_ok(StdApp => []);
    is_deeply($rv->execute_rv, ['wrapped', 'app'], 'execute_rv');
};

subtest 'test_cmd reads execute_rv under a renamed execute_return_method_name' => sub {
    for my $case (['app', []], ['plain', ['plain']], ['command', ['command']])
    {
        my ($returned, $argv) = @$case;
        my $rv = test_cmd_ok(ResultApp => $argv);
        is_deeply($rv->execute_rv,  [$returned], "$returned: execute_rv");
        is_deeply($rv->cmd->result, [$returned], "$returned: the renamed accessor");
    }
};

done_testing;
