use strict;
use warnings;

use File::Temp qw(tempdir);
use FindBin;
use IO::Socket::INET;
use JSON::PP qw(encode_json decode_json);
use MIME::Base64 qw(encode_base64);
use POSIX ();
use Test::More;
use lib "$FindBin::Bin/lib";
use GenAppTest qw(php_executable read_file repo_root run_command);

my $php = php_executable() or plan skip_all => 'PHP is required';
my $root = repo_root($FindBin::Bin);
my $tmp = tempdir(CLEANUP => 1);
my $listener = IO::Socket::INET->new(
    LocalAddr => '127.0.0.1', LocalPort => 0, Listen => 4, Proto => 'tcp',
) or die "listen for fixture SMTP: $!";

sub write_file {
    my ($path, $text) = @_;
    open my $fh, '>', $path or die "open $path: $!";
    print {$fh} $text or die "write $path: $!";
    close $fh or die "close $path: $!";
}

write_file("$tmp/config.json", encode_json({ mail => {
    from => 'example.test', admin => 'admin@example.test',
    smtp => { host => '127.0.0.1', port => $listener->sockport,
              user => '', password => '', auth => 0, tls => 0 },
}}));
my $helper = read_file("$root/languages/html5/sys/mail.php");
$helper =~ s{__docroot:html5__}{$root/languages/html5}g;
$helper =~ s{__application__}{add}g;  # Use the tracked vendor tree under html5/add.
$helper =~ s{__appconfig__}{$tmp/config.json}g;
write_file("$tmp/smtp-helper.php", $helper);
# The helper includes PEAR at load time. Direct SMTP uses the real bundled PHPMailer.
write_file("$tmp/Mail.php", "<?php\n");

sub capture_session {
    my ($socket, $inbox) = @_;
    $socket->autoflush(1);
    print {$socket} "220 localhost ESMTP\r\n";
    my @recipients;
    while (my $line = <$socket>) {
        if ($line =~ /^RCPT TO:<([^>]+)>/i) {
            push @recipients, $1;
        } elsif ($line =~ /^DATA\r?\n$/i) {
            print {$socket} "354 Send message\r\n";
            my $message = '';
            while (defined(my $part = <$socket>)) {
                last if $part eq ".\r\n";
                $part =~ s/^\.\././;
                $message .= $part;
            }
            print {$inbox} encode_json({ to => [@recipients], data => $message }), "\n";
            @recipients = ();
        } elsif ($line =~ /^QUIT/i) {
            print {$socket} "221 Bye\r\n";
            last;
        }
        print {$socket} "250 OK\r\n";
    }
}

my $pid = fork() // die "fork fixture SMTP: $!";
if (!$pid) {
    $SIG{PIPE} = 'IGNORE';
    alarm 30;
    open my $inbox, '>', "$tmp/inbox" or POSIX::_exit(1);
    $inbox->autoflush(1);
    while (my $client = $listener->accept()) {
        capture_session($client, $inbox);
        close $client;
    }
    POSIX::_exit(0);
}
close $listener;

my $send = <<'PHP';
require 'smtp-helper.php';
$attachment = [['name' => 'account.txt', 'data' => 'user attachment']];
if (mymail_attach('old@example.test', 'User notice', 'user body', [], $attachment)
    || admin_mail('Admin notice', 'admin body')) {
    exit(1);
}
echo "both sent\n";
PHP
my ($status, $output) = run_command(
    cwd => $tmp, cmd => [$php, '-d', "include_path=$tmp", '-r', $send],
);
kill 'TERM', $pid;
waitpid($pid, 0);
is($status, 0, 'both sends complete in a single PHP invocation') or diag $output;
like($output, qr/^both sent$/m, 'control returns after the second send');

my @mail = map { decode_json($_) } split /\n/, read_file("$tmp/inbox");
is_deeply([map { $_->{to} } @mail], [['old@example.test'], ['admin@example.test']],
    'each notification arrives once at its own envelope recipient');
my ($user, $admin) = map { $_->{data} } @mail;
like($user, qr/^Subject: User notice\r?$/m, 'user subject');
like($user, qr/^user body\r?$/m, 'user body');
like($user, qr/filename="?account\.txt"?/i, 'user attachment name');
my $payload = encode_base64('user attachment', '');
like($user, qr/^\Q$payload\E\r?$/m, 'user attachment contents');
like($admin, qr/^Subject: Admin notice\r?$/m, 'administrator subject');
like($admin, qr/^admin body\r?$/m, 'administrator body');
unlike($admin, qr/Content-Disposition: attachment|user body|old\@example\.test/i,
    'administrator message contains none of the user message or attachment');
done_testing();
