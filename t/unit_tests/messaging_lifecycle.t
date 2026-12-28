use strict;
use warnings;
use Test::More;
use FindBin;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use JSON::PP;

my $root = abs_path("$FindBin::Bin/../..");
my $util = "$root/languages/html5/util";
my $dir = abs_path(tempdir(CLEANUP => 1));
sub read_text {
    open my $fh, '<', $_[0] or die "$_[0]: $!";
    local $/;
    return <$fh>;
}
sub write_text {
    my ($path, $data) = @_;
    open my $fh, '>', $path or die "$path: $!";
    print {$fh} $data;
    close $fh or die "$path: $!";
}

my $source = read_text("$util/messaging_supervisor.py");
$source =~ s/__appconfig__/$dir\/appconfig.json/g;
write_text("$dir/messaging_supervisor.py", $source);
my $assembly = read_text("$root/languages/html5.json");
like($assembly, qr/"output"\s*:\s*"util\/messaging_supervisor\.py"/, 'supervisor emitted');
for my $worker (qw(wsserver udpserver keepalive)) {
    like(read_text("$util/msg-$worker.php"), qr/GENAPP_WORKER_LOCKDIR/, "$worker has per-run metadata");
}
for my $file (qw(ws_start.sh rc.genapp)) {
    is(system('bash', '-n', "$util/$file"), 0, "$file shell syntax");
}
unlike(read_text("$util/services.php"), qr/posix_kill|SIGKILL/, 'manual CLI never signals stored PIDs');
is(system('python3', '-m', 'py_compile', "$dir/messaging_supervisor.py"), 0, 'rendered Python syntax');

# Exercise only preflight failures in a private temporary directory.
my $config = { lockdir => $dir, messaging => {
    wsport => 30777, zmqport => 30778, udpport => 30779, tcpport => 30780, tcprport => 30781
} };
my $cli = "$dir/messaging_supervisor.py";
my $run = sub {
    my $expected = shift;
    my $pid = fork();
    die "fork: $!" unless defined $pid;
    if (!$pid) {
        open STDERR, '>', "$dir/diagnostic" or die $!;
        exec 'python3', $cli, @_ or die $!;
    }
    waitpid $pid, 0;
    my $code = $?;
    like(read_text("$dir/diagnostic"), $expected, "specific diagnostic for $_[0]");
    return $code;
};
my $state = "$dir/messaging-30778";
my $legacy = "$dir/msg-tcp-30778.lock";
write_text($legacy, "$$\n");
write_text("$dir/appconfig.json", encode_json($config));
local $ENV{GENAPP_TCP_BINARY} = "$dir/missing";
isnt($run->(qr/missing executable TCP worker/, 'foreground'), 0, 'missing TCP command fails before any worker is launched');
ok(!-S "$state/control.sock", 'failed launch cannot announce readiness');
SKIP: {
    skip 'Linux control socket', 2 unless $^O eq 'linux';
    is($run->(qr/^$/, 'stop'), 0, 'stop while idle is safe');
}
is(read_text($legacy), "$$\n", 'PID of unrelated process left untouched');
isnt($run->(qr/usage:/, 'bogus'), 0, 'unknown action fails');
$config->{messaging}{profile} = 'partial';
write_text("$dir/appconfig.json", encode_json($config));
isnt($run->(qr/unknown messaging profile/, 'foreground'), 0, 'ambiguous developer profile refused');
delete $config->{messaging}{profile};
write_text("$dir/appconfig.json", encode_json($config));
write_text("$state/control.sock", 'keep');
isnt($run->(qr/unexpected control path/, 'foreground'), 0, 'refuse unexpected control file type');
is(read_text("$state/control.sock"), 'keep', 'do not remove unknown state');
SKIP: {
    skip 'directory flock is a Linux deployment requirement', 2 unless $^O eq 'linux';
    open my $owner, '<', $state or die $!;
    flock($owner, 2) or die $!;
    isnt($run->(qr/already owned/, 'foreground'), 0, 'second owner refused before any cleanup');
    close $owner or die $!;
}
$config->{messaging}{tcpport} = 30777;
write_text("$dir/appconfig.json", encode_json($config));
isnt($run->(qr/ports must be distinct/, 'foreground'), 0, 'reject colliding TCP ports');
done_testing();
