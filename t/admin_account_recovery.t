use strict;
use warnings;
use File::Copy qw(copy);
use File::Spec;
use File::Temp qw(tempdir);
use FindBin;
use JSON::PP qw(decode_json);
use Test::More;
use lib File::Spec->catdir($FindBin::Bin, 'lib');
use GenAppTest qw(php_executable repo_root);

my $php = php_executable();
plan skip_all => 'CLI PHP is required' unless $php;
my $repo = repo_root($FindBin::Bin);
my $dir = tempdir(CLEANUP => 1);
my $helper = "$dir/ga_password_reset.php";
copy("$repo/languages/html5/sys/ga_password_reset.php", $helper) or die $!;
my $worker = "$repo/tools/account_recovery/recover.php";
my $launcher = "$repo/sbin/genapp-account-recovery";

sub write_file {
    my ($name, $text) = @_;
    open my $fh, '>', $name or die $!;
    print {$fh} $text;
    close $fh or die $!;
}

write_file("$dir/mail.php", <<'PHP');
<?php
function mymail($to, $subject, $body) {
    $GLOBALS['mail_to'] = $to;
    return $GLOBALS['scenario'] === 'mail-failed';
}
PHP

write_file("$dir/check.php", <<'PHP');
<?php
require $argv[1];
require $argv[2];
$scenario = $argv[3];
$account = 'fixture_admin';
$old = 'old@example.test';
$new = 'new@example.test';
$original = ['_id' => 'fixture', 'name' => $account, 'email' => $old, 'password' => 'stored-password-hash',
    'password_reset_hash' => 'old-reset-hash', 'password_reset_expires' => 1100,
    'groups' => ['original-group']];
$record = $original;
$mail_to = null;
$verification_to = null;
$asked = [];
$now = 1000;
$request = ['app' => 'fixture', 'operator' => 'alice', 'account' => $account,
    'email' => $new, 'id' => str_repeat('a', 32), 'action' => 'recover'];
$site = ['local_password_recovery' => true, 'ajax' => '/fixture/ajax',
    'operators' => ['alice' => [$account => $new]], 'external_identity_fields' => ['federated_subject']];
if ($scenario === 'preview') $request['action'] = 'preview';
if ($scenario === 'suspended') $record['suspended'] = true;
if ($scenario === 'external') $record['federated_subject'] = 'linked';
if ($scenario === 'pending-approval') $record['needsapproval'] = 'pending';
if ($scenario === 'wrong-operator') $request['operator'] = 'mallory';
if ($scenario === 'wrong-destination') $request['email'] = 'unapproved@example.test';
if ($scenario === 'policy-off') $site['local_password_recovery'] = false;
if (in_array($scenario, ['retry', 'retry-pending'])) {
    $request['action'] = 'retry';
    $record['email'] = $new;
    $record['emailchangeoperation'] = 'previous-fixture-operation';
    if ($scenario === 'retry') unset($record['password_reset_hash'], $record['password_reset_expires']);
}
function ga_db_date() { return $GLOBALS['now']; }
function ga_db_date_add_secs($time, $seconds) { return $time + $seconds; }
function ga_db_status($result) { return true; }
function ga_db_output($result) { return $result; }
function ga_db_findOne($collection, $app, $query) {
    return $GLOBALS['scenario'] === 'modern-driver' ? new ArrayObject($GLOBALS['record']) : $GLOBALS['record'];
}
class FixtureUpdateResult {
    private $matched;
    private $ack;
    function __construct($matched, $ack) { $this->matched = $matched; $this->ack = $ack; }
    function isAcknowledged() { return $this->ack; }
    function getMatchedCount() { return $this->matched; }
}
function ga_db_update($collection, $app, $query, $update) {
    global $record, $scenario;
    if ($scenario === 'modern-unacknowledged') return new FixtureUpdateResult(1, false);
    if ($scenario === 'modern-no-match') return new FixtureUpdateResult(0, true);
    if ($scenario === 'stale-write') $record['password_reset_hash'] = 'other-request';
    foreach ($query as $key => $test) {
        if (!is_array($test)) $test = ['$eq' => $test];
        if ((isset($test['$exists']) && $test['$exists'] !== array_key_exists($key, $record)) ||
            (array_key_exists('$eq', $test) && ($record[$key] ?? null) !== $test['$eq'])) {
            return ['n' => 0];
        }
    }
    foreach ($update['$set'] ?? [] as $key => $value) $record[$key] = $value;
    foreach ($update['$unset'] ?? [] as $key => $unused) unset($record[$key]);
    foreach ($update['$push'] ?? [] as $key => $value) $record[$key][] = $value;
    return $scenario === 'modern-driver' ? new FixtureUpdateResult(1, true) : ['n' => 1];
}
function authorize($req) {
    global $site, $scenario;
    if ($scenario === 'revoked') return null;
    return recovery_enrollment(['fixture' => $site], $req);
}
function fake_send_code($req, $code) {
    $GLOBALS['code'] = $code;
    $GLOBALS['verification_to'] = $req['email'];
    return $GLOBALS['scenario'] !== 'challenge-failed';
}
function answer($event) {
    global $scenario, $asked, $code, $record, $now;
    $asked[] = $event;
    if ($event === 'verify') return $scenario === 'wrong-code' ? 'incorrect' : $code;
    if ($event === 'confirm') {
        if ($scenario === 'cancel') return 'cancel';
        if ($scenario === 'expired') $now += 601;
        if ($scenario === 'changed-before-apply') $record['email'] = 'changed@example.test';
    }
    return 'yes';
}
$ask = 'answer';
$sendCode = 'fake_send_code';
if ($scenario === 'protocol') {
    $request = recovery_input();
    $ask = 'recovery_ask';
    $sendCode = function ($r, $code) use ($argv) {
        file_put_contents($argv[4], $code);
        return true;
    };
}
$allowed = recovery_enrollment(['fixture' => $site], $request);
$outcome = $allowed ? recovery_workflow($request, $site, 'authorize', $ask, $sendCode,
    function () { return $GLOBALS['now']; }) : 'denied';
if ($scenario === 'protocol') recovery_event('result', ['outcome' => $outcome]);
echo json_encode(['outcome' => $outcome, 'email' => $record['email'], 'hash_changed' =>
    isset($record['password_reset_hash']) && $record['password_reset_hash'] !== 'old-reset-hash',
    'old_pending' => ($record['password_reset_hash'] ?? '') === 'old-reset-hash',
    'pending' => isset($record['password_reset_hash']), 'password_preserved' => $record['password'] === $original['password'],
    'groups_preserved' => $record['groups'] === $original['groups'], 'previous' => $record['previousemail'] ?? [],
    'mail_to' => $mail_to, 'verification_to' => $verification_to, 'asked' => $asked]) . "\n";
PHP

my %expected = (
    'modern-driver' => 'submitted', 'modern-unacknowledged' => 'changed', 'modern-no-match' => 'changed',
    preview => 'previewed', success => 'submitted', retry => 'submitted', 'retry-pending' => 'pending',
    external => 'ineligible', suspended => 'ineligible', 'pending-approval' => 'ineligible',
    'wrong-operator' => 'denied', 'wrong-destination' => 'denied', 'policy-off' => 'denied',
    'wrong-code' => 'verification-failed', expired => 'denied', revoked => 'denied',
    cancel => 'cancelled', 'changed-before-apply' => 'changed', 'stale-write' => 'changed',
    'challenge-failed' => 'challenge-failed', 'mail-failed' => 'retry-required',
);
for my $case (sort keys %expected) {
    open my $fh, '-|', $php, "$dir/check.php", $worker, $helper, $case or die $!;
    my @lines = <$fh>;
    close $fh or BAIL_OUT("recovery fixture $case failed");
    my $r = decode_json(pop @lines);
    is($r->{outcome}, $expected{$case}, "$case outcome");
    ok($r->{password_preserved} && $r->{groups_preserved}, "$case preserves current credentials and groups");
    unlike(join('', @lines), qr/example\.test|stored-password-hash|old-reset-hash|[0-9a-f]{24}/,
        "$case preview contains no addresses, codes or hashes");
    if ($r->{outcome} eq 'submitted' || $case eq 'mail-failed') {
        is($r->{mail_to}, 'new@example.test', "$case reset addressed to verified mailbox");
        is($r->{verification_to}, $r->{mail_to}, "$case verified the destination");
        ok(!$r->{old_pending}, "$case invalidated old reset");
        is(!!$r->{pending}, $case eq 'mail-failed' ? '' : 1, "$case pending reset reflects mail outcome");
        is_deeply($r->{previous}, $case eq 'retry' ? [] : ['old@example.test'], "$case email history");
    } else {
        ok(!defined $r->{mail_to}, "$case never submits reset mail");
        if ($case !~ /^(changed-before-apply|retry-pending)$/) {
            is($r->{email}, 'old@example.test', "$case preserves the original registered address");
        }
    }
}

write_file("$dir/host.py", <<'PYTHON');
import importlib.machinery
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import Mock, patch

php, worker, helper, fixture, launcher = sys.argv[1:]
del sys.argv[1:]
loader = importlib.machinery.SourceFileLoader("recovery_host", launcher)
spec = importlib.util.spec_from_loader(loader.name, loader)
host = importlib.util.module_from_spec(spec)
loader.exec_module(host)

class HostTests(unittest.TestCase):
    def test_disposable_mailbox_round_trip(self):
        mailbox = Path(fixture).with_name("verification.mail")
        target = dict(app="fixture", account="fixture_admin", operator="alice", email="new@example.test",
                      id="a" * 32, action="recover")
        policy = {"fixture": {"container": "fixture", "operators": {"alice": {"fixture_admin": target["email"]}}}}
        with subprocess.Popen([php, fixture, worker, helper, "protocol", str(mailbox)],
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as process:
            with patch.object(host, "read_policy", return_value=policy), patch.object(host, "audit") as audit, \
                 patch.object(host, "confirm", return_value=True), patch.object(host, "hidden_code", mailbox.read_text):
                self.assertEqual(host.exchange(process, target), 0)
                self.assertEqual([call.args[0] for call in audit.call_args_list],
                                 ["challenge-authorized", "apply-authorized", "submitted"])
            receipt = json.loads(process.stdout.readline())
            self.assertEqual(receipt["mail_to"], target["email"])
            self.assertTrue(receipt["hash_changed"] and receipt["password_preserved"] and receipt["groups_preserved"])
            self.assertFalse(receipt["old_pending"])
            self.assertEqual(process.wait(timeout=5), 0)

    def test_audit_uses_dedicated_state_directory(self):
        self.assertEqual(host.AUDIT, Path("/var/lib/genapp-account-recovery/audit.jsonl"))
        with patch.object(host, "protected", side_effect=host.RecoveryError("unsafe parent")) as check, \
             patch.object(host.os, "open") as open_log:
            with self.assertRaises(host.RecoveryError):
                host.audit("start", {})
            check.assert_called_once_with(host.AUDIT.parent)
            open_log.assert_not_called()

    def test_enrollment(self):
        policy = {"sample": {"container": "fixture", "operators": {"alice": {"tester": "new@example.test"}}}}
        target = ("sample", "alice", "tester", "new@example.test")
        self.assertEqual(host.enrollment(policy, *target), "fixture")
        for i in range(4):
            changed = list(target)
            changed[i] = "other"
            with self.assertRaises(host.RecoveryError):
                host.enrollment(policy, *changed)

    def test_non_root_entry_refused(self):
        with patch.object(host.os, "geteuid", return_value=1234), self.assertRaises(host.RecoveryError):
            host.ssh_operator()

    def test_confirmation_precedes_apply(self):
        request = dict(app="sample", account="tester", operator="alice", email="new@example.test")
        events = iter([{"event":"confirm"}, {"event":"result","outcome":"cancelled"}])
        with patch.object(host, "receive", side_effect=lambda _: next(events)), \
             patch.object(host, "confirm", return_value=False), patch.object(host, "send") as send, \
             patch.object(host, "audit") as audit:
            self.assertEqual(host.exchange(Mock(), request), 0)
            self.assertEqual(send.call_args.args[1], "cancel")
            self.assertEqual(audit.call_args.args[0], "cancelled")

unittest.main()
PYTHON
is(system('python3', '-IB', "$dir/host.py", $php, $worker, $helper, "$dir/check.php", $launcher),
    0, 'host authorization, cancellation and disposable mailbox round trip');
done_testing();
