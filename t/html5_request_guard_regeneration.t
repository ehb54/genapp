use strict;
use warnings;
use File::Temp qw(tempdir);
use FindBin;
use JSON::PP qw(decode_json encode_json);
use Test::More;
use lib "$FindBin::Bin/lib";
use GenAppTest qw(copy_tree php_executable read_file repo_root run_command);

my $php = php_executable() or plan skip_all => 'PHP required';
my $repo = repo_root($FindBin::Bin);
my $tmp = tempdir(CLEANUP => 1);
my $app = "$tmp/action_button";
copy_tree("$repo/t/fixtures/apps/action_button", $app);
sub write_file {
    my ($path, $body) = @_;
    open my $fh, '>', $path or die "$path: $!";
    print {$fh} $body;
    close $fh or die $!;
}
my $menu = decode_json(read_file("$app/menu.json"));
push @{$menu->{menu}[0]{modules}}, {id => 'licensed', label => 'Licensed'};
write_file("$app/menu.json", encode_json($menu));
my $mod = decode_json(read_file("$app/modules/action_demo.json"));
$mod->{moduleid} = 'licensed';
$mod->{prefix} = 'license';
write_file("$app/modules/licensed.json", encode_json($mod));

my $web = "$app/output/html5";
my $ajax = "$web/ajax";
my @handlers = qw(demo/action_demo demo/licensed sys/uploader);
my $check = <<'PHP';
$_SERVER['REQUEST_METHOD'] = $argv[2];
if ($argv[3]) {
    session_name('GENAPP_ACTION_BUTTON');
    session_start();
    $_SESSION['other-window'] = ['logon' => 'fixture'];
    session_write_close();
}
$_REQUEST = $_FILES = $_GET = $_POST = [];
register_shutdown_function(function () {
    echo "\n", http_response_code(), " ", $GLOBALS['sent'] ?? 0;
});
require $argv[1];
PHP
for my $round (1, 2) {
    my ($status, $out) = run_command(cwd => $app, env => {GENAPP => $repo},
        cmd => ["$repo/bin/genapp", '--language', 'html5']);
    is($status, 0, "generation $round") or BAIL_OUT($out);
    ok(-f "$ajax/request_guard.php", "generated guard $round") or BAIL_OUT('missing guard');
    like(read_file("$ajax/request_guard.php"), qr/function ga_reject_invalid_request/, 'guard regenerated');
    write_file("$ajax/mail.php", '<?php function error_mail($message) { $GLOBALS["sent"] = ($GLOBALS["sent"] ?? 0) + 1; return false; }');
    for my $handler (@handlers) {
        my $file = "$ajax/$handler.php";
        my $body = read_file($file);
        like($body, qr/ga_reject_invalid_request\('\Q$handler\E'\)/, "$handler calls guard");
        like($body, qr/\/\/ modulejson/, 'licensed template selected') if $handler eq 'demo/licensed';
        $body =~ s{__docroot:html5__/action_button}{$web}g;
        write_file($file, $body);
        for my $case (['GET', 0], ['GET', 1], ['POST', 0]) {
            my ($method, $logged_in) = @$case;
            my ($exit, $output) = run_command(cwd => $tmp, cmd => [
                $php, '-d', "session.save_path=$tmp", '-d', "error_log=$tmp/events",
                '-r', $check, $file, $method, $logged_in]);
            is($exit, 0, "$handler $method executes") or diag $output;
            my ($json, $result) = split /\n/, $output;
            is($result, $method eq 'GET' && !$logged_in ? '400 0' : '400 1', "$handler $method session=$logged_in status and mail");
            is(eval { decode_json($json)->{_status} }, 'failed', 'failed JSON') or diag $output;
        }
        write_file($file, 'stale handler') if $round == 1;
    }
    write_file("$ajax/request_guard.php", 'stale helper') if $round == 1;
}
done_testing();
