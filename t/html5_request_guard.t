use strict;
use warnings;
use File::Temp qw(tempdir);
use FindBin;
use Test::More;
use lib "$FindBin::Bin/lib";
use GenAppTest qw(php_executable repo_root run_command read_file);

my $php = php_executable() or plan skip_all => 'PHP required';
my $root = repo_root($FindBin::Bin);
my $tmp = tempdir(CLEANUP => 1);
sub write_file {
    my ($path, $body) = @_;
    open my $fh, '>', "$tmp/$path" or die $!;
    print {$fh} $body;
    close $fh or die $!;
}
write_file('request_guard.php', read_file("$root/languages/html5/sys/request_guard.php"));
write_file('mail.php', <<'PHP');
<?php
function error_mail($event) {
    $GLOBALS['mail'][] = $event;
    return false;
}
PHP
write_file('check.php', <<'PHP');
<?php
require 'request_guard.php';
function check($condition, $label) {
    if (!$condition) {
        fwrite(STDERR, "Failed: $label\n");
        exit(1);
    }
}
function request($status, $count, $contains, $server = [], $session = [], $files = [], $params = []) {
    global $mail;
    $mail = [];
    $_SERVER = $server + ['REQUEST_METHOD' => 'GET'];
    $_GET = $_REQUEST = $params;
    $_POST = [];
    $_FILES = $files;
    session_start();
    $_SESSION = $session + ['count' => 1];
    ob_start();
    $rejected = ga_reject_invalid_request('demo/handler');
    $body = ob_get_clean();
    check(count($mail) === $count, "mail count for $contains");
    if (!$status) {
        check(!$rejected && $body === '' && session_status() === PHP_SESSION_ACTIVE, 'valid input');
        session_write_close();
        return;
    }
    $json = json_decode($body, true);
    check($rejected && http_response_code() === $status, "status for $contains");
    check($json['_status'] === 'failed' && strpos($json['error'], $contains) !== false, $contains);
    check(!$count || strpos($mail[0], $contains) !== false, 'mail reason');
    check(session_status() !== PHP_SESSION_ACTIVE, 'session released');
}
foreach ([44, 10000] as $size) {
    ini_set('error_log', __DIR__ . "/burst-$size.log");
    for ($i = 0; $i < $size; ++$i) {
        request(400, 0, 'Empty request');
    }
    check(count(file("burst-$size.log")) === $size, "log count $size");
}
ini_set('error_log', __DIR__ . '/events.log');
request(400, 0, 'Empty request', [], ['w' => ['logon' => '']]);
request(400, 1, 'Empty request', [], ['' => ['logon' => ''], 'w' => ['logon' => 'private-user']]);
request(400, 1, 'Empty request', [], ['unknown' => 'private-value']);
request(400, 1, 'Empty request', ['REQUEST_METHOD' => 'HEAD']);
request(400, 1, 'Empty request', ['HTTP_TRANSFER_ENCODING' => 'chunked']);
request(400, 1, 'Empty request', ['QUERY_STRING' => 'private-query']);
request(400, 1, 'No usable', ['CONTENT_LENGTH' => '1']);
$post = ['REQUEST_METHOD' => 'POST'];
request(400, 1, 'Empty request', $post);
request(400, 1, 'No usable', $post + ['CONTENT_LENGTH' => '1024']);
request(413, 1, 'post_max_size', $post + ['CONTENT_LENGTH' => '1025'], [], [], ['a' => '1']);
request(0, 0, 'valid', [], [], [], ['a' => '1']);
foreach ([1 => [413, 'upload_max_filesize'], 2 => [413, 'form size'], 3 => [400, 'part'],
          6 => [500, 'temporary'], 7 => [500, 'write'], 8 => [500, 'extension']] as $code => $expected) {
    [$status, $why] = $expected;
    request($status, 1, $why, $post, [], [['name' => 'private-file', 'error' => [0, [$code]]]]);
    $mail = [];
    ga_report_upload_failure('demo/handler', $code);
    check(count($mail) === 1 && http_response_code() === $status && strpos($mail[0], $why) !== false, $why);
}
request(500, 1, 'write', $post, [], [['error' => [7, 1]]]);
request(400, 1, 'Missing request fields', [], [], [['error' => 0]]);
check(!ga_anonymous_empty_get(), 'inactive session');
check(strpos(file_get_contents('events.log'), 'private-') === false, 'log privacy');
echo "OK\n";
PHP
my ($status, $out) = run_command(cwd => $tmp, cmd => [
    $php, '-d', 'post_max_size=1K', '-d', "session.save_path=$tmp",
    '-d', 'session.gc_probability=0', 'check.php'
]);
is($status, 0, 'request classification, notifications and response contracts') or diag $out;
is($out, "OK\n", 'no unexpected PHP output');
for my $n (44, 10000) {
    next unless -f "$tmp/burst-$n.log";
    my $log = read_file("$tmp/burst-$n.log");
    is(scalar(() = $log =~ /GenApp demo\/handler HTTP 400 Empty request/g), $n, "$n logged rejections");
}
done_testing();
