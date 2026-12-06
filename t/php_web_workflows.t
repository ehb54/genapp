use strict;
use warnings;
use File::Path qw(make_path);
use FindBin;
use IO::Select;
use POSIX qw(WNOHANG);
use JSON::PP qw(decode_json encode_json);
use MIME::Base64 qw(encode_base64 decode_base64);
use Test::More;
use URI;
use lib "$FindBin::Bin/lib";
use GenAppTest qw(generate_fixture_app php_executable read_file repo_root run_command);

my $php = php_executable() or plan skip_all => 'PHP is required';
my $gen = generate_fixture_app(repo_root => repo_root($FindBin::Bin),
    fixture_name => 'html5_language_overrides', genapp_args => ['-kl']);
is($gen->{status}, 0, 'generate the opted-in Settings fixture') or BAIL_OUT($gen->{output});
my $tmp = $gen->{temp_root};
my $web = "$gen->{app_dir}/output/html5";
my $ajax = "$web/ajax";
my $handlers = "$ajax/sys_config";
my $window = '00000000-0078-4000-8000-000000000078';

sub write_file {
    my ($path, $text) = @_;
    open my $fh, '>', $path or die "$path: $!";
    print {$fh} $text;
    close $fh or die "$path: $!";
}

# Supply deployment paths only in the generated disposable fixture.
my @scripts = qw(sys_pull sys_user_config sys_project sys_jobs2 sys_files
                 sys_file_manager_run sys_manageusers sys_userslist sys_captcha sys_jobmonitor
                 cached_results sys_register_backend sys_managejob);
for my $path ((map { "$handlers/$_.php" } @scripts),
              "$ajax/joblog.php", "$ajax/ga_db_lib.php", "$web/util/jobs_history_web.php") {
    my $s = read_file($path);
    $s =~ s{__docroot:html5__/html5_language_overrides}{$web}g;
    $s =~ s{__appconfig__}{$tmp/appconfig.json}g;
    write_file($path, $s);
}
write_file("$tmp/appconfig.json", encode_json({
    hostname => 'localhost',
    restricted => {admin => ['tester']},
    groups => {hidden => {userconfig => 1}, staff => {userconfig => 1},
               managed => {userconfig => 0}},
}));
make_path("$web/results/users", "$tmp/sessions", "$tmp/download");
my $bootstrap = "$tmp/session.php";
write_file($bootstrap, <<'PHP');
<?php
chdir(dirname($_SERVER['SCRIPT_FILENAME']));
// The account report also supports a distinct HTTP administration command.
$input = json_decode($argv[1], true);
if (basename($_SERVER['SCRIPT_FILENAME']) !== 'sys_manageusers.php' || isset($input['_cmd'])) {
    $_REQUEST = $input;
}
session_name('GENAPP_HTML5_LANGUAGE_OVERRIDES');
session_id('workflow-test');
PHP

my %vendor_diagnostics;
sub php_run {
    my (@args) = @_;
    my $log = "$tmp/php-diagnostics.log";
    unlink $log if -f $log;
    my ($rc, $out) = run_command(cwd => $ajax, cmd => [$php, '-d', 'display_errors=0',
        '-d', 'log_errors=1', '-d', "error_log=$log", '-d', "include_path=.:$ajax", '-d', 'error_reporting=-1',
        '-d', "session.save_path=$tmp/sessions", @args]);
    my @errors;
    for my $line (split /\n/, -f $log ? read_file($log) : '') {
        if ($line =~ /PHP Deprecated: (.*?) in .*?\/vendor\/(.*)$/) {
            $vendor_diagnostics{"$1 in $2"}++;
        } else {
            push @errors, $line;
        }
    }
    is_deeply(\@errors, [], 'no application diagnostics') or diag(join "\n", @errors);
    is($rc, 0, 'PHP process completed') or diag($out);
    return $out;
}

sub request {
    my ($path, $fields) = @_;
    my $out = php_run('-d', "auto_prepend_file=$bootstrap", $path,
        encode_json({_window => $window, _logon => 'tester', %$fields}));
    my $reply = eval { decode_json($out) };
    ok(defined $reply, 'handler returned JSON without PHP diagnostics') or diag($out);
    return $reply // {};
}

php_run('-r', q{session_name('GENAPP_HTML5_LANGUAGE_OVERRIDES'); session_id('workflow-test');
    session_start(); $_SESSION[$argv[1]]=['logon'=>'tester','project'=>'alpha'];}, $window);
my $files = "$handlers/sys_files.php";
is_deeply(request($files, {}), [], 'new account can open File Manager before its first job');
make_path("$web/results/users/tester/alpha");
is_deeply(request($files, {_spec => 'fc_cache', _spec_dir => encode_base64('./gone','')}),
    [], 'refreshing a vanished directory returns an empty listing');
write_file("$web/results/users/tester/alpha/one.txt", "fixture\n");
my %download = (compression => 'tar', _base_directory => "$tmp/download",
    selectedfiles => [map { encode_base64($_,'') } ('./alpha/one.txt','./gone')]);
like(request("$handlers/sys_file_manager_run.php", \%download)->{error}, qr/missing|unreadable/,
    'one disappeared file fails the entire download');
$download{selectedfiles} = [encode_base64('./alpha','')];
my $archive = request("$handlers/sys_file_manager_run.php", \%download);
ok($archive->{outfiles} && -s $archive->{outfiles}[0], 'existing directory produces a nonempty archive');

my $filter = php_run('-r', <<'PHP', "$ajax/ga_filter.php");
require $argv[1];
$inputs = ["plain", "a'b\"c", "é <b>ß</b>", "a\0b", "x< y>z", [], null, false, true, 0, "0", 1.5, new stdClass()];
$actual = array_map('ga_filter_string', $inputs);
if (PHP_VERSION_ID < 80000 && $actual !== array_map(function($v) {
    return filter_var($v, FILTER_SANITIZE_STRING);
}, $inputs)) { exit(1); }
echo json_encode($actual);
PHP
is_deeply(decode_json($filter), ['plain','a&#39;b&#34;c',"\x{e9} \x{df}",'ab','xz',JSON::PP::false,'','','1','0','0','1.5',JSON::PP::false],
    'legacy string, quote, tag, NUL, Unicode and array filter semantics');

my $zero = php_run('-r', <<'PHP', "$ajax/ga_filter.php");
require $argv[1];
$module = (object)['fields'=>[(object)['id'=>'projectname','type'=>'text']]];
echo json_encode(ga_sanitize_validate($module, ['projectname'=>'0'], 'fixture'));
PHP
is(decode_json($zero)->{output}, 'success', 'the valid string zero survives regexp validation');

# Exercise the strings actually used by the templates. Some build commands for
# optional services, so render only their string literals, without dispatching.
subtest 'migrated PHP interpolations' => sub {
    my $short_handler = q{$('#button').click(function(e){e.preventDefault();e.returnValue=false;toggle('edit','Ada','42','panel');});};
    my $group_handler = q{$('#button').click(function(e){e.preventDefault();e.returnValue=false;toggle('edit','Ada','42','panel','staff');});};
    my %expected = (
        'abaco/abacolib' => ['genapp_dev_App', 'tools-demo'],
        'openstack/os_cluster' => ['sample-run-', "checking for ready n1 loopback time waiting 0s\n"],
        'openstack/os_delete' => ['sample-run-'],
        'seedmelab/syncfilesdirs' => [q{put 'data/file.dat' 'remote'}],
        (map { ("sys/$_" => ['2_']) } qw(sys_login sys_login_globus sys_login_google)),
        'sys/sys_manageusers' => ['_usermanage_edit_Ada', $short_handler,
            '_usermanage_edit_Ada', $group_handler, '_usermanage_edit_Ada', $group_handler],
        'sys/sys_file_manager_run' => ['__application___tester_'],
        'sys/sys_user_config' => ['Changing email address to new@example.invalid. '],
        'util/jobrun' => ['/jobs/_cmds_42', '/jobs/_stdout_', 'jobrun: exec done, logfile: /jobs/_stdout_', '/jobs/_stdout_'],
        'util/msg-keepalive' => ['msg_keepalive: interval 0s sending ZMQ host:'],
    );
    my $bindings = <<'PHP';
$dhtag='dev_'; $appname='App'; $menu='tools'; $mod='demo'; $project='sample';
$v='n1'; $os_ip=['n1'=>'loopback']; $os_ready_time_waiting=0; $keepalive=0;
$fs='data/'; $value='file.dat'; $dest='remote'; $ext=2; $cmd='edit'; $name='Ada';
$id='button'; $usecmd='toggle'; $uid='42'; $manageid='panel'; $users_group='staff';
$logon='tester'; $email1='new@example.invalid'; $logdir='/jobs/';
PHP
    for my $file (sort keys %expected) {
        my @literals;
        for my $line (split /\n/, read_file("$gen->{repo_root}/languages/html5/$file.php")) {
            next if $line =~ m{^\s*(?:#|//)};
            for my $literal ($line =~ /("(?:[^"\\]|\\.)*")/g) {
                push @literals, $literal if $literal =~ /(?:\{\$\w+\}|\$\{\w+\})/;
            }
        }
        my $code = $bindings . ($file eq 'util/jobrun' ? "\$id='42';" : '')
            . 'echo json_encode([' . join(',', @literals) . ']);';
        is_deeply(decode_json(php_run('-r', $code)), $expected{$file}, "$file renders expected text");
    }
};

subtest 'changed Thrift autoloader and string offset' => sub {
    # A mapped class and an unmapped callback use the actual registered loader.
    my $lib = "$gen->{repo_root}/languages/html5/add/airavata/lib/Thrift";
    make_path("$tmp/packages");
    write_file("$tmp/packages/Example.php", '<?php class WorkflowMappedExample {}');
    my $out = php_run('-r', <<'PHP', $lib, $tmp);
require $argv[1].'/autoload.php';
$GLOBALS['THRIFT_ROOT']=$argv[2];
$GLOBALS['THRIFT_AUTOLOAD']['workflowmappedexample']='Example.php';
$misses=[];
$GLOBALS['AUTOLOAD_HOOKS'][]=function($name) use (&$misses) { $misses[]=$name; };
$mapped=class_exists('WorkflowMappedExample');
$unmapped=class_exists('WorkflowUnmappedExample');
foreach (['StringFunc/TStringFunc','StringFunc/Core','Factory/TStringFuncFactory','Transport/TTransport','Transport/THttpClient'] as $file) {
    require $argv[1].'/'.$file.'.php';
}
class WorkflowHttpClient extends Thrift\Transport\THttpClient {
    public function path() { return $this->uri_; }
}
$paths=[];
foreach (['','0','relative','/absolute'] as $uri) {
    $paths[]=(new WorkflowHttpClient('localhost',80,$uri))->path();
}
echo json_encode([$mapped,$unmapped,$misses,$paths]);
PHP
    is_deeply(decode_json($out), [JSON::PP::true,JSON::PP::false,['WorkflowUnmappedExample'],
        ['', '/0', '/relative', '/absolute']], 'mapped class, fallback hook and normalized URI');
};

# Compare application-facing API results to the same oracle on both versions.
# Each failure is independent and includes its actual exception and source line.
subtest 'bundled clients used by SASSIE-web' => sub {
    require IO::Socket::INET;
    my $server = IO::Socket::INET->new(LocalAddr=>'127.0.0.1', LocalPort=>0,
        Listen=>4, Proto=>'tcp') or die "listen on loopback: $!";
    my $url = 'http://127.0.0.1:' . $server->sockport . '/test';
    my $pid = fork() // die "fork HTTP fixture: $!";
    if (!$pid) {
        $SIG{PIPE}='IGNORE';
        alarm 30;
        while (my $client=$server->accept()) {
            while (my $line=<$client>) { last if $line =~ /^\r?\n$/; }
            print {$client} "HTTP/1.1 200 OK\r\nContent-Length: 7\r\nConnection: close\r\n\r\nfixture";
            close $client;
        }
        POSIX::_exit(0);
    }
    close $server;
    my $out = php_run('-r', <<'PHP', "$web/vendor/autoload.php", $url);
require $argv[1];
function probe($call) {
    // PHP 7 may warn and still return the expected value. Retain both facts.
    $diagnostics=[];
    set_error_handler(function($level,$msg,$file,$line) use (&$diagnostics) {
        $diagnostics[$msg]=basename($file).':'.$line;
        return true;
    });
    try { $result=['value'=>$call()]; }
    catch (Throwable $e) {
        $result=['exception'=>get_class($e).': '.$e->getMessage().' at '.basename($e->getFile()).':'.$e->getLine()];
    } finally { restore_error_handler(); }
    $result['diagnostics']=(object)$diagnostics;
    return $result;
}
$url=$argv[2];
$r['Guzzle 3 HTTP response body']=probe(function() use ($url) {
    return (string)(new Guzzle\Http\Client())->get($url)->send()->getBody();
});
$r['Guzzle 6 HTTP response body']=probe(function() use ($url) {
    return (string)(new GuzzleHttp\Client())->get($url,['timeout'=>4])->getBody();
});
$r['Google service query string']=probe(function() {
    $s=new Google_Service_Oauth2(new Google_Client());
    $url=$s->userinfo->createRequestUri('userinfo',['fields'=>['type'=>'string','location'=>'query','value'=>'id']]);
    return parse_url($url,PHP_URL_QUERY);
});
foreach (['scalar'=>7,'fulfilled'=>new GuzzleHttp\Promise\FulfilledPromise('seven')] as $shape=>$input) {
    $p=[$input];
    $r["all/$shape"]=probe(function() use ($p) { return GuzzleHttp\Promise\all($p)->wait(); });
    $r["some/$shape"]=probe(function() use ($p) { return GuzzleHttp\Promise\some(1,$p)->wait(); });
    $r["settle/$shape"]=probe(function() use ($p) { return GuzzleHttp\Promise\settle($p)->wait(); });
}
echo json_encode($r);
PHP
    kill 'TERM',$pid;
    waitpid($pid,0);
    my $results=decode_json($out);
    my %expected=('Guzzle 3 HTTP response body'=>'fixture','Guzzle 6 HTTP response body'=>'fixture',
        'Google service query string'=>'fields=id');
    for my $shape (qw(scalar fulfilled)) {
        my $value = $shape eq 'scalar' ? 7 : 'seven';
        $expected{"all/$shape"}=$expected{"some/$shape"}=[$value];
        $expected{"settle/$shape"}=[{state=>'fulfilled',value=>$value}];
    }
    for my $case (sort keys %expected) {
        my $r=$results->{$case};
        note("$case diagnostics: ".encode_json($r->{diagnostics})) if keys %{$r->{diagnostics}};
        is_deeply($r->{value}, $expected{$case}, $case) or diag($r->{exception}//'wrong return value');
    }
};

subtest 'saved cached-result links' => sub {
    # Supply only the cache cursor; run the generated parser, sorter and viewer.
    my $dir = "$tmp/cache-view";
    make_path($dir);
    write_file("$dir/rows.php", <<'PHP');
<?php
function ga_db_open() { return true; }
function ga_db_status($r) { return $r; }
function ga_db_output($r) { return $r; }
function ga_db_find($collection, $app, $query) {
    return json_decode(file_get_contents(__DIR__.'/rows.json'), true);
}
PHP
    write_file("$web/etc/module_cachefixture.php", <<'PHP');
<?php
$GLOBALS['modulejson']['cachefixture']=(object)['fields'=>[
    (object)['role'=>'input','label'=>'X','specifiedproject'=>'x']
]];
PHP
    my $viewer = read_file("$handlers/cached_results.php");
    $viewer =~ s{\Q$ajax/ga_db_lib.php\E}{$dir/rows.php} or die 'missing cache DB boundary';
    write_file("$dir/view.php", $viewer);
    my $fields = {_uuid => $window, module => 'cachefixture'};
    write_file("$dir/rows.json", encode_json([
        {menu => 'tools', module => 'cachefixture', project => 'x2', jobid => 'job-two'},
        {menu => 'tools', module => 'cachefixture', project => 'x0', jobid => 'job-zero'},
    ]));
    my $reply = request("$dir/view.php", $fields);
    my @links;
    my @hrefs;
    for my $row (($reply->{outhtml} // '') =~ m{<tr>(.*?)</tr>}gs) {
        next if $row =~ /<th>/;
        my ($cell, $href) = $row =~ m{^<td>([^<]*)</td><td><a href=([^> ]+)>view</a></td>$};
        ok(defined $href, 'cached row contains its parsed cell and view link') or next;
        push @hrefs, $href;
        my %query = URI->new($href)->query_form;
        push @links, [$cell, $query{_switch}];
    }
    is_deeply(\@links, [
        ['0', 'tools/cachefixture/x0/job-zero'],
        ['2', 'tools/cachefixture/x2/job-two'],
    ], 'sorted cells, including zero, reopen their own saved job targets');
    is_deeply(\@hrefs, [
        '?_switch=tools%2Fcachefixture%2Fx0%2Fjob-zero',
        '?_switch=tools%2Fcachefixture%2Fx2%2Fjob-two',
    ], 'literal links preserve the PHP 7 query route and encoding');

    write_file("$dir/rows.json", '[]');
    is(request("$dir/view.php", $fields)->{outhtml}, 'No previously stored results available',
        'empty cache keeps its existing message');
};

subtest 'generated workflows on disposable MongoDB' => sub {
    my $port = $ENV{GENAPP_TEST_MONGO_PORT};
    plan skip_all => 'set GENAPP_TEST_MONGO_PORT to enable the loopback integration fixture' unless $port;
    die 'invalid loopback port' unless $port =~ /^\d+$/ && $port > 0 && $port < 65536;
    my $database = 'genapp_workflow_' . $$ . '_' . int(rand(1_000_000_000));
    my $db = "$ajax/ga_db_lib.php";
    my $s = read_file($db);
    $s =~ s/"html5_language_overrides"/"$database"/g;
    $s =~ s{new MongoDB\\Client\(\s*\)}{new MongoDB\\Client("mongodb://127.0.0.1:$port")} or die 'unexpected fixture MongoDB configuration';
    write_file($db, $s);
    my $query = sub {
        my ($code, @args) = @_;
        my $out = php_run('-r', 'require $argv[1]; ga_db_open(true); $db=$ga_db_mongo->{$argv[2]}; ' . $code, $db, $database, @args);
        return $out eq '' ? undef : decode_json($out);
    };
    $query->(<<'PHP');
$db->users->insertMany([
 ['name'=>'tester','email'=>'tester@example.invalid','groups'=>['hidden','managed','staff'],'visible'=>'on',
  'project'=>[(object)['0'=>[]],(object)['123'=>[]],(object)['alpha'=>[]]]],
 ['name'=>'zero','email'=>'zero@example.invalid'],
 ['name'=>'single','email'=>'one@example.invalid','project'=>[(object)['one'=>[]]]]
]);
$t = new MongoDB\BSON\UTCDateTime(1700000000123);
$end = new MongoDB\BSON\UTCDateTime(1700000060623);
foreach (['finished'=>['started','finished'], 'cancelled'=>'cancelled', 'stale'=>['running'],
          'empty'=>[], 'missing'=>null] as $id=>$history) {
    $job = ['_id'=>$id,'user'=>'tester','module'=>'demo','menu'=>'tools','project'=>'alpha',
            'directory'=>$id,'start'=>$t,'end'=>$end,'duration'=>60.5,'when'=>[$t,$end]];
    if ($history !== null) { $job['status']=$history; }
    $db->jobs->insertOne($job);
}
PHP
    subtest 'positional database arguments and return values' => sub {
        my $values=$query->(<<'PHP');
function output_of($reply) {
    if (!ga_db_status($reply)) { throw new RuntimeException($reply['error'] ?? 'database operation failed'); }
    return ga_db_output($reply);
}
$c='argument_fixture';
$r['insert']=output_of(ga_db_insert($c,'',['_id'=>'a','rank'=>1]));
$r['save new']=output_of(ga_db_save($c,$argv[2],['_id'=>'b','rank'=>3]));
$r['save existing']=output_of(ga_db_save($c,'',['_id'=>'a','rank'=>2]))->getModifiedCount();
$r['count']=output_of(ga_db_count($c,'',[]));
$r['findOne']= (array) output_of(ga_db_findOne($c,'',[],['_id'=>0,'rank'=>1],['sort'=>['rank'=>-1]]));
$cursor=output_of(ga_db_find($c,'',[],['_id'=>1],['sort'=>['rank'=>-1],'skip'=>1,'limit'=>1]));
$r['find']=array_map(function($doc){return $doc['_id'];},$cursor->toArray());
$r['update']=output_of(ga_db_update($c,'',['_id'=>'b'],['$set'=>['rank'=>4]]))->getMatchedCount();
$r['distinct']=output_of(ga_db_distinct($c,'','rank',[]));
sort($r['distinct']);
$r['remove']=output_of(ga_db_remove($c,'',['_id'=>'a'],['justOne'=>true]))->getDeletedCount();
$r['remaining']=$db->$c->count([]);
try {
    $reply=ga_db_command($argv[2],['ping'=>1]);
    $r['command']=(float) output_of($reply)->toArray()[0]->ok;
} catch (Throwable $e) { $r['command']=get_class($e).': '.$e->getMessage(); }
echo json_encode($r);
PHP
        my %expected=('insert'=>'a','save new'=>'b','save existing'=>1,'count'=>2,
            'findOne'=>{rank=>3},'find'=>['a'],'update'=>1,'distinct'=>[2,4],
            'remove'=>1,'remaining'=>1,'command'=>1);
        is_deeply($values->{$_},$expected{$_},"database $_") for sort keys %expected;
    };
    my $weight=$query->(<<'PHP');
require 'joblog.php';
$GLOBALS['logon']='weighted-test-user';
$db->joblock->insertMany([['user'=>'weighted-test-user','jobweight'=>2],
                          ['user'=>'weighted-test-user','jobweight'=>3],
                          ['user'=>'another-user','jobweight'=>7]]);
try { $weight=totalweight(); }
catch (Throwable $e) { $weight=get_class($e).': '.$e->getMessage(); }
echo json_encode($weight);
PHP
    is($weight,5,'weighted-job admission totals only this user\'s outstanding work');
    my $lock=$query->(<<'PHP');
require 'joblog.php';
$dir='/fixture/01';
$absent=clearprojectlock($dir);
$notice=$GLOBALS['lastnotice'];
$db->joblock->insertOne(['name'=>$dir]);
$removed=clearprojectlock($dir);
echo json_encode([$absent,$notice,$removed,$db->joblock->count(['name'=>$dir])]);
PHP
    is_deeply($lock,[JSON::PP::false,"Project '01' is not locked. ",JSON::PP::true,0],
        'clearprojectlock passes a variable to end() and preserves the final numeric-looking component');
    my $pull = sub { request("$handlers/sys_pull.php", shift) };
    my $save = sub { request("$handlers/sys_user_config.php", shift) };
    my $settings = $pull->({project=>'0', xsedeproject=>'0', next_job_environment=>'0', aihelperpreference=>'0'});
    is_deeply($settings->{project}, ['0','123','alpha','no_project_specified'], 'numeric project names survive BSON and retain default');
    is_deeply($settings->{xsedeproject}, [], 'missing ACCESS list');
    my $native_client = $s;
    $native_client =~ s{(new MongoDB\\Client\("mongodb://127[.]0[.]0[.]1:\d+")\)}{$1, [], ['typeMap' => ['root'=>'array', 'document'=>'array', 'array'=>'array']])}
        or die 'cannot select the native array fixture';
    write_file($db, $native_client);
    is_deeply($pull->({project=>'0'})->{project}, $settings->{project}, 'native and BSON lists have the same project names');
    write_file($db, $s);
    ok(!$settings->{error}, 'pull accepts both Settings selectors');
    is(request("$handlers/sys_project.php", {_project=>'0'})->{_project}, '0', 'numeric project selects through registered identity');
    ok(!$save->({_settings_scope=>'settings',next_job_environment=>'on',aihelperpreference=>'off'})->{error}, 'save two preferences');
    ok(!$save->({_settings_scope=>'project',newproject=>'on',aihelperpreference=>'on','newproject-newprojectname'=>'01','newproject-newprojectdesc'=>'fixture'})->{error}, 'create distinct numeric-looking project');
    my $again = $pull->({next_job_environment=>'0',aihelperpreference=>'0',visible=>'0'});
    is_deeply([@$again{qw(next_job_environment aihelperpreference visible)}], ['on','off','on'], 'project-only save preserves diagnostics, visibility and AI preference');
    my $read_groups = sub { $query->(q{echo json_encode($db->users->findOne(['name'=>'tester'])['groups']);}) };
    is_deeply($read_groups->(), ['hidden','managed','staff'], 'partial saves preserve all memberships');
    ok(!$save->({_settings_scope=>'settings',visible=>'off',_setgroup_groups_staff=>'off',
                 _setgroup_groups_managed=>'off',next_job_environment=>'off'})->{error}, 'clear editable controls');
    is_deeply($read_groups->(), ['hidden','managed'], 'hidden and server-managed groups survive');
    is($pull->({next_job_environment=>'0'})->{next_job_environment}, '', 'disarm survives a session reopen');
    ok(!$save->({visible=>'on',_setgroup_groups_staff=>'on'})->{error}, 'legacy Settings save');
    is_deeply($read_groups->(), ['managed','staff'], 'legacy checkboxes retain server-managed groups');
    my $sorted = $query->(q{echo json_encode(ga_db_output(ga_db_findOne('users','',[],[],['sort'=>['name'=>-1]]))['name']);});
    is($sorted, 'zero', 'findOne forwards named sort options');

    my $grid = request("$handlers/sys_jobs2.php", {});
    like(encode_json($grid), qr/2023 Nov 14 22:13:20 UTC/, 'grid start time truncates fractional BSON seconds');
    like(encode_json($grid), qr/2023 Nov 14 22:14:20 UTC/, 'grid end time truncates fractional BSON seconds');
    my $tree=request("$handlers/sys_jobs2.php",{_tree=>'2023-11-14:demo'});
    like(encode_json($tree),qr/22:13:20 UTC/, 'tree groups the same fractional start time');
    my %color = map { $_->{id} => $_->{cells}[2]{value} } @{$grid->{jobgrid}{outerwrapper}{innerwrapper}{rows} || []};
    is(scalar(keys %color), 5, 'Job Manager returns every synthetic row');
    like($color{stale}, qr/green/, 'active status receives active row color');
    unlike($color{$_}, qr/green|red/, "$_ row has no active color") for qw(finished cancelled missing empty);
    for my $page (qw(sys_userslist sys_manageusers)) {
        my $html = request("$handlers/$page.php", {_uuid=>$window})->{sysuserreport} // '';
        like($html, qr/single.*tester.*zero/s, "$page sorts users with zero, one and several projects");
    }
    my $report = request("$web/util/jobs_history_web.php", {_uuid=>$window,input1=>'2023-11-14',input2=>'2023-11-14'})->{jobshisreport} // '';
    like($report, qr/finished/, 'date-window report includes finished jobs');
    like($report, qr/cancelled/, 'date-window report includes cancelled jobs');
    like($report, qr/failed/, 'date-window report identifies stale jobs');
    like($report, qr/unknown/, 'empty and absent histories have predictable labels');
    my ($header, $total) = $report =~ m{<tr>(.*?)</tr><tr>(.*?)</tr>}s;
    my @labels = ($header // '') =~ m{<th>(.*?)</th>}g;
    my @counts = ($total // '') =~ m{<td>\s*(.*?)</td>}g;
    my %totals;
    @totals{@labels} = @counts;
    is_deeply([@totals{qw(finished cancelled failed unknown)}], [1,1,1,2], 'Job History totals match the five records in the date window');
    my $outside = request("$web/util/jobs_history_web.php", {_uuid=>$window,input1=>'2023-11-15',input2=>'2023-11-15'});
    unlike($outside->{jobshisreport}, qr/<th>finished<\/th>/, 'following day excludes all fixture jobs');

    SKIP: {
        skip 'Imagick is required for the generated CAPTCHA', 2 unless php_run('-r', 'echo extension_loaded("imagick");');
        my $challenge = request("$handlers/sys_captcha.php", {});
        is(substr(decode_base64($challenge->{captcha} // ''), 0, 8), "\x89PNG\r\n\x1a\n", 'CAPTCHA returns a PNG');
        is($query->("echo \$db->captcha->count(['window'=>'$window']);"), 1, 'challenge is stored for the correct window');
    }
    SKIP: {
        skip 'Linux and PHP ZeroMQ are required for Job Monitor', 2
            unless $^O eq 'linux' && php_run('-r', 'echo extension_loaded("zmq");');
        my $receiver = <<'PHP';
$pull = (new ZMQContext())->getSocket(ZMQ::SOCKET_PULL);
$pull->bind('tcp://127.0.0.1:*');
echo parse_url($pull->getSockOpt(ZMQ::SOCKOPT_LAST_ENDPOINT), PHP_URL_PORT), "\n";
flush();
$pull->setSockOpt(ZMQ::SOCKOPT_RCVTIMEO, 10000);
echo $pull->recv(), "\n";
PHP
        my $listener = open my $frames, '-|', $php, '-r', $receiver;
        defined $listener or die "start monitor receiver: $!";
        my $ready = IO::Select->new($frames);
        unless ($ready->can_read(10)) { kill 'KILL', $listener; close $frames; die 'monitor receiver timed out'; }
        my $port = <$frames> // '';
        chomp $port;
        die "receiver did not bind" unless $port =~ /^\d+$/;
        my $config = decode_json(read_file("$tmp/appconfig.json"));
        $config->{messaging} = {zmqhostip => '127.0.0.1', zmqport => 0+$port};
        $config->{resources} = {local => ''};
        write_file("$tmp/appconfig.json", encode_json($config));
        my $pid = fork() // die "fork monitor: $!";
        if (!$pid) {
            open STDERR, '>', "$tmp/monitor.log" or die $!;
            open STDOUT, '>&', STDERR or die $!;
            exec $php, '-d', 'error_reporting=-1', '-d', 'display_errors=stderr',
                "$handlers/sys_jobmonitor.php", encode_json({_logon=>'tester',_uuid=>$window,interval=>5,plot_format=>'plotly'});
            die "start Job Monitor: $!";
        }
        my $message = $ready->can_read(15) ? <$frames> : '';
        kill 'TERM', $listener;
        close $frames;
        kill 'TERM', $pid;
        my $reaped;
        for (1..20) {
            $reaped = waitpid($pid, WNOHANG);
            last if $reaped;
            select undef, undef, undef, 0.05;
        }
        if (!$reaped) {
            kill 'KILL', $pid;
            waitpid($pid, 0);
        }
        my $frame = eval { decode_json($message // '') } || {};
        ok($frame->{jobhistory} && ($frame->{monitordata} // '') =~ /Last refreshed/,
            'Job Monitor publishes a dated live sample and plot payload') or diag(read_file("$tmp/monitor.log"));
        my @errors = grep { !/Deprecated: .* in .*\/vendor\// } split /\n/, read_file("$tmp/monitor.log");
        is_deeply(\@errors, [], 'monitor emitted no application diagnostics');
    }
    subtest 'registered address in verification notice' => sub {
        # Capture delivery only; execute the generated handler and real DB update.
        make_path("$tmp/registration/sys");
        write_file("$tmp/registration/mail.php", <<'PHP');
<?php
function admin_mail($subject,$body) { file_put_contents(dirname(__FILE__).'/receipt.json', json_encode([$subject,$body])); }
PHP
        my $registration="$tmp/registration/sys/verify.php";
        write_file($registration,read_file("$handlers/sys_register_backend.php"));
        my $id=$query->(q{$r=$db->users->insertOne(['name'=>'registration-fixture','email'=>'new@example.invalid','needsemailverification'=>'pending']); echo json_encode((string)$r->getInsertedId());});
        my $reply=php_run('-d',"auto_prepend_file=$bootstrap",$registration,encode_json({_r=>$id}));
        like($reply,qr/successfully verified/,'verification handler accepted its pending record');
        my $receipt=decode_json(read_file("$tmp/registration/receipt.json"));
        like($receipt->[0],qr/\[new user verified\] new\@example\.invalid$/,'verified account email is in the subject');
        like($receipt->[1],qr/Email: new\@example\.invalid/,'verified account email is in the body');
        is($query->(q{echo json_encode($db->users->findOne(['name'=>'registration-fixture'])['needsemailverification']);}),
            'verified','verification was persisted');
    };
    subtest 'Job Manager cancellation releases only the owned project lock' => sub {
        plan skip_all => 'PHP ZeroMQ required for job messaging'
            unless php_run('-r', 'echo extension_loaded("zmq");');

        # Drain real cancellation notifications. The synthetic running records
        # have no PIDs or worker, so only the generated handler can unlock them.
        my $listener = open my $ready, '-|', $php, '-r', q{
            $pull = (new ZMQContext())->getSocket(ZMQ::SOCKET_PULL);
            $pull->bind('tcp://127.0.0.1:*');
            echo parse_url($pull->getSockOpt(ZMQ::SOCKOPT_LAST_ENDPOINT), PHP_URL_PORT), "\n";
            flush();
            while ($pull->recv() !== false) {}
        };
        defined $listener or die "start cancellation receiver: $!";
        my $port = <$ready> // die 'missing cancellation receiver port';
        chomp $port;
        my $config = decode_json(read_file("$tmp/appconfig.json"));
        $config->{messaging} = {zmqhostip => '127.0.0.1', zmqport => 0+$port};
        $config->{resources} = {local => ''};
        write_file("$tmp/appconfig.json", encode_json($config));

        # The generated mail helper loads PEAR on inclusion; these jobs never send mail.
        write_file("$ajax/Mail.php", "<?php\n");
        my $user_window = 'single-cancellation-window';
        php_run('-r', q{session_name('GENAPP_HTML5_LANGUAGE_OVERRIDES'); session_id('workflow-test');
            session_start(); $_SESSION[$argv[1]]=['logon'=>'single','project'=>'beta'];}, $user_window);
        my $target_id = $query->(<<'PHP');
$db->users->updateOne(['name'=>'zero'], ['$set'=>['manageid'=>'cancel-test']]);
foreach ([['single','alpha'],['single','beta'],['zero','alpha']] as $pair) {
    list($owner,$project) = $pair;
    $id = "$owner-$project";
    $dir = "/fixture/$owner/$project";
    $db->joblock->insertOne(['_id'=>$id,'user'=>$owner,'name'=>$dir,'jobweight'=>1]);
    $db->jobs->insertOne(['_id'=>$id,'user'=>$owner,'project'=>$project,'directory'=>$dir,
        'status'=>['started','running'],'start'=>new MongoDB\BSON\UTCDateTime()]);
    $db->running->insertOne(['_id'=>$id,'user'=>$owner,'pid'=>[]]);
}
echo json_encode((string)$db->users->findOne(['name'=>'zero'])['_id']);
PHP
        my $state = sub {
            return $query->(q{
                $id=$argv[3];
                echo json_encode(['lock'=>$db->joblock->findOne(['_id'=>$id]),
                    'running'=>$db->running->findOne(['_id'=>$id]),
                    'status'=>$db->jobs->findOne(['_id'=>$id])['status']]);
            }, shift);
        };
        my $cancel = sub {
            return request("$handlers/sys_managejob.php", {
                _cmd=>'jobcancel', _window=>$user_window, _logon=>'single', _jid=>shift
            });
        };
        my $other_project = $state->('single-beta');
        my $other_owner = $state->('zero-alpha');
        is($cancel->('single-alpha')->{success}, 'true', 'owner cancelled own job');
        my $cleared = {lock=>undef, running=>undef, status=>[qw(started running cancelled)]};
        is_deeply($state->('single-alpha'), $cleared, 'handler cleared the target project lock');
        is_deeply($state->('single-beta'), $other_project, 'same owner, different project untouched');
        is_deeply($state->('zero-alpha'), $other_owner, 'different owner, same project name untouched');

        is($cancel->('zero-alpha')->{success}, 'false', 'owner scope rejects unrelated job');
        is_deeply($state->('zero-alpha'), $other_owner, 'unrelated active job and lock intact');
        $query->(q{$db->running->deleteOne(['_id'=>'zero-alpha']);});
        my $inactive = $state->('zero-alpha');
        is($cancel->('zero-alpha')->{success}, 'false', 'fallback also enforces owner scope');
        is_deeply($state->('zero-alpha'), $inactive, 'fallback preserves unrelated job and lock');
        $query->(q{$db->running->insertOne(['_id'=>'zero-alpha','user'=>'zero','pid'=>[]]);});
        my $admin = request("$handlers/sys_manageusers.php", {_cmd=>'jobcancel',
            _jid=>'zero-alpha', _id=>$target_id, _name=>'zero', _manageid=>'cancel-test'});
        is($admin->{success}, 'true', 'verified administrator cancelled for selected owner');
        is_deeply($state->('zero-alpha'), $cleared, 'administrator cleared only selected owner target');
        is_deeply($state->('single-beta'), $other_project, 'control survives administrator cleanup');
        $query->(q{$db->running->deleteOne(['_id'=>'single-beta']);});
        is($cancel->('single-beta')->{success}, 'true', 'owned non-running fallback preserved');
        is_deeply($state->('single-beta')->{lock}, $other_project->{lock}, 'fallback leaves lock alone');
        kill 'TERM', $listener;
        close $ready;
    };
    $query->('$db->drop();');
};
note('Bundled dependency deprecation: ' . $_) for sort keys %vendor_diagnostics;
done_testing();
