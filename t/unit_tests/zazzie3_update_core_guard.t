use strict;
use Cwd qw(abs_path);
use File::Basename qw(dirname);
use Digest::SHA qw(sha256_hex);
use warnings;

use File::Spec;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use FindBin;
use Test::More;

use lib File::Spec->catdir( $FindBin::Bin, '..', 'lib' );
use GenAppTest qw(read_file repo_root run_command);

my $repo_root = repo_root( File::Spec->catdir( $FindBin::Bin, '..' ) );
my $script = File::Spec->catfile( $repo_root, qw(tools zazzie3_update_genapp_core.sh) );
my ( $status, $output ) = run_command(
    cwd => $repo_root,
    cmd => [ 'bash', '-n', $script ],
);
is( $status, 0, 'Zazzie3 core update helper has valid shell syntax' ) or diag($output);

my $source = read_file($script);
like( $source, qr/--allow-branch-switch/, 'core update helper requires an explicit branch-switch option' );
like( $source, qr/Refusing to switch GenApp core branch/, 'core update helper refuses implicit server branch changes' );
like( $source, qr/--allow-nonstandard-target/, 'core update helper requires an explicit nonstandard-target option' );
like( $source, qr/Refusing a nonstandard Zazzie3 deployment target/, 'core update helper rejects implicit target changes' );
like( $source, qr/container_id_before=.*?docker inspect.*?container_id_after=.*?docker inspect/s, 'core update helper verifies container identity before and after deployment' );
like(
    $source,
    qr/flock -n -o -E "\$lock_conflict_status" "\$core_dir\/\.git\/zazzie3-update\.lock".*?bash -s/s,
    'core update helper holds one deployment lock without passing its descriptor to child services'
);
unlike( $source, qr/exec 9>.*?zazzie3-update\.lock/, 'core update helper does not expose the lock descriptor to generated services' );
like( $source, qr/remote_status=.*?Another Zazzie3 core update is already running/s, 'core update helper reports lock conflicts after the close-on-exec wrapper returns' );
like( $source, qr/GACPU stopped\. Do not repair, replace, or recreate the container/, 'core update helper makes failures terminal instead of authorizing repairs' );
like(
    $source,
    qr/find "\$module_handler_root" -mindepth 2 -maxdepth 2 -type f -name '\*\.php' -print0/,
    'core update helper limits PHP syntax checks to generated module-handler paths'
);
like( $source, qr/"\$php_bin" -l "\$module_handler"/, 'core update helper syntax-checks every generated module handler' );
like( $source, qr/Generated module handler has invalid PHP syntax:.*?exit 1/s, 'invalid generated PHP is a terminal deployment failure' );
like( $source, qr/module_handler_count == 0.*?exit 1/s, 'deployment fails when no generated module handlers are available to check' );
like(
    $source,
    qr/find "\$module_info_root" -mindepth 1 -maxdepth 1 -type f -name 'module_\*\.php' -print0/,
    'core update helper limits runtime JSON checks to generated module metadata files'
);
like( $source, qr/!is_object\(\$module_json\).*?json_last_error_msg/s, 'core update helper rejects module metadata that PHP cannot decode as an object' );
like( $source, qr/Generated module metadata does not decode at runtime:.*?exit 1/s, 'invalid runtime module JSON is a terminal deployment failure' );
like( $source, qr/module_info_count == 0.*?exit 1/s, 'deployment fails when no generated module metadata files are available to check' );
unlike( $source, qr/find\s+output(?:\/|"\s).*?-name '\*\.php'/, 'core update helper does not lint unrelated generated PHP trees' );
unlike( $source, qr/\bdocker\s+(?:stop|rm|run|rename|commit|restart|kill|pause|unpause|system\s+prune|container\s+prune)\b/, 'core update helper contains no Docker lifecycle or prune command' );

subtest 'offline deployment against a local Git origin' => sub {
    local $ENV{GIT_CONFIG_GLOBAL} = '/dev/null';
    local $ENV{GIT_CONFIG_NOSYSTEM} = 1;
    local $ENV{GIT_ALLOW_PROTOCOL} = 'file';
    local $ENV{GENAPP_ZAZZIE_CORE_BRANCH};
    delete $ENV{GENAPP_ZAZZIE_CORE_BRANCH};

    my ( $help_status, $help ) = run_command( cwd => $repo_root, cmd => [ 'bash', $script, '--help' ] );
    is( $help_status, 0, 'helper reports its defaults offline' );
    like( $help, qr/^  branch:\s+ui2-react$/m, 'default branch is ui2-react' );

    my $tmp = abs_path(tempdir( CLEANUP => 1 ));
    my $origin = "$tmp/origin";
    my $core = "$tmp/core";
    make_path("$origin/languages/html5/add/js", "$origin/languages/html5/js");
    for my $path (qw(js/dynamic_output.js add/js/ga.min.js)) {
        open my $fh, '>', "$origin/languages/html5/$path" or die $!;
        print {$fh} "ga.dynamicOutput\n";
        close $fh or die $!;
    }
    my $git = sub {
        my ( $cwd, @args ) = @_;
        my ( $code, $out ) = run_command( cwd => $cwd, cmd => [
            'git', '-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.test', @args,
        ] );
        die "git @args failed: $out" if $code;
        chomp $out;
        return $out;
    };
    $git->($origin, 'init', '-q', '-b', 'ui2-react');
    my $helper = "$repo_root/tools/zazzie3_overlay.py";
    my @pins = read_file($helper) =~ /^    "([\w.\/\-]+)",$/mg;
    is(scalar @pins, 23, 'the complete boot policy is covered');
    my $manifest = "$tmp/overlay.sha256";
    my $write = sub {
        my ($path, $bytes) = @_;
        make_path(dirname($path));
        open my $fh, '>', $path or die $!;
        print {$fh} $bytes;
        close $fh or die $!;
    };
    my $base_bytes = join '', map { sha256_hex("old\n") . "  $_\n" } @pins;
    $write->($manifest, $base_bytes);
    $write->("$origin/$_", "old\n") for @pins;
    $git->($origin, 'add', '.');
    $git->($origin, 'commit', '-qm', 'Deployed base');
    my $base = $git->($origin, 'rev-parse', 'HEAD');
    $git->($tmp, 'clone', '-q', $origin, $core);

    # This object exists in the checkout and would fast-forward the base.
    # It has never belonged to the deployment branch on origin.
    $git->($core, 'switch', '-qc', 'other');
    $git->($core, 'commit', '--allow-empty', '-qm', 'Unrelated local change');
    my $other = $git->($core, 'rev-parse', 'HEAD');
    my $js = 'languages/ui2/add/js/ui2.js';
    $write->("$origin/$js", "new\n");
    $git->($origin, 'commit', '-qam', 'Reviewed change');
    my $reviewed = $git->($origin, 'rev-parse', 'HEAD');
    $git->($origin, 'commit', '--allow-empty', '-qm', 'Later change');

    my ( $remote_script ) = $source =~ /<<'REMOTE'\n(.*?)\nREMOTE\n/s;
    defined $remote_script or die 'Missing deployment script';
    $remote_script =~ s{/opt/pin/overlay\.sha256}{$manifest}g;
    $remote_script = qq{overlay() { python3 "$helper" "\$\@" --manifest "$manifest"; }\n} . $remote_script;
    my $check = sub {
        my ($sha) = @_;
        return run_command( cwd => $tmp, cmd => [
            'bash', '-c', $remote_script, 'fixture', $core, $tmp, 'ui2-react', $sha, 'check', 0, '', 0,
        ] );
    };
    my ( $code, $out ) = $check->($reviewed);
    isnt( $code, 0, 'wrong checkout branch stops routine deployment' );
    is( $git->($core, 'branch', '--show-current'), 'other', 'refusal preserves current branch' );
    $git->($core, 'switch', '-q', 'ui2-react');
    ( $code, $out ) = $check->($other);
    isnt( $code, 0, 'locally present commit outside fetched branch is rejected' );
    is( $git->($core, 'rev-parse', 'HEAD'), $base, 'rejected commit leaves HEAD at base' );
    $write->($manifest, "");
    ( $code, $out ) = $check->($reviewed);
    isnt($code, 0, 'empty policy rejected before checkout');
    is($git->($core, 'rev-parse', 'HEAD'), $base, 'invalid pins leave HEAD unchanged');
    $write->($manifest, $base_bytes);
    ( $code, $out ) = $check->($reviewed);
    is( $code, 0, 'reviewed ancestor of fetched tip is accepted' ) or diag($out);
    is( $git->($core, 'rev-parse', 'HEAD'), $reviewed, 'fast-forward stops at the requested SHA' );
    my $expected = join '', map { sha256_hex($_ eq $js ? "new\n" : "old\n") . "  $_\n" } @pins;
    is(read_file($manifest), $expected, 'check-only updates pins for the reviewed commit');
    is(read_file("$manifest.$base"), $base_bytes, 'exact rollback copy preserved');
    my $overlay = sub {
        my (@args) = @_;
        return run_command(cwd => $core, cmd => ['python3', $helper, @args, '--manifest', $manifest]);
    };
    $write->("$core/$js", "unexpected\n");
    ($code, $out) = $overlay->('verify', $reviewed);
    isnt($code, 0, 'deployed drift rejected');
    is(read_file($manifest), $expected, 'drift cannot change trusted hashes');
    $git->($core, 'restore', '--', $js);
    ($code, $out) = $overlay->('restore', $base);
    isnt($code, 0, 'rollback requires matching checkout');
    $git->($core, 'switch', '--detach', $base);
    $write->("$manifest.$base", "corrupt\n");
    ($code, $out) = $overlay->('restore', $base);
    isnt($code, 0, 'corrupt backup rejected');
    is(read_file($manifest), $expected, 'failed rollback leaves pins unchanged');
    $write->("$manifest.$base", $base_bytes);
    ($code, $out) = $overlay->('restore', $base);
    is($code, 0, 'restore on matching checkout succeeds') or diag($out);
    is(read_file($manifest), $base_bytes, 'rollback restores original bytes');
};

done_testing();
