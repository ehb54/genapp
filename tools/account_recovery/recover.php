<?php
// Installed privately in the application runtime. The host frontend owns the TTY.
if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit;
}

function recovery_event($event, $details = []) {
    fwrite(STDOUT, json_encode(['event' => $event] + $details, JSON_THROW_ON_ERROR) . "\n");
    fflush(STDOUT);
}

function recovery_input() {
    $line = fgets(STDIN, 4097);
    if ($line === false || substr($line, -1) !== "\n") {
        throw new RuntimeException('Incomplete input.');
    }
    return json_decode($line, true, 8, JSON_THROW_ON_ERROR);
}

function recovery_policy($request) {
    $path = '/etc/genapp/account-recovery.json';
    for ($entry = $path; $entry !== '/'; $entry = dirname($entry)) {
        $info = lstat($entry);
        if (!$info || is_link($entry) || $info['uid'] !== 0 || ($info['mode'] & 0022)) {
            return null;
        }
    }
    return recovery_enrollment(json_decode(file_get_contents($path), true, 16, JSON_THROW_ON_ERROR), $request);
}

function recovery_enrollment($policy, $r) {
    foreach (['app', 'account', 'operator', 'email', 'id', 'action'] as $field) {
        if (!isset($r[$field]) || !is_string($r[$field])) {
            return null;
        }
    }
    if (!preg_match('/^[a-f0-9]{32}$/D', $r['id']) ||
        !preg_match('/^[A-Za-z][A-Za-z0-9_]{2,29}$/D', $r['account']) ||
        !in_array($r['action'], ['preview', 'recover', 'retry'], true) ||
        !filter_var($r['email'], FILTER_VALIDATE_EMAIL) ||
        filter_var($r['email'], FILTER_SANITIZE_EMAIL) !== $r['email'] || preg_match('/[\s,;]/', $r['email'])) {
        return null;
    }
    $site = $policy[$r['app']] ?? [];
    $allowed = $site['operators'][$r['operator']][$r['account']] ?? null;
    if ($allowed !== $r['email'] || ($site['local_password_recovery'] ?? false) !== true ||
        !isset($site['ajax'], $site['external_identity_fields']) || !is_array($site['external_identity_fields'])) {
        return null;
    }
    foreach ($site['external_identity_fields'] as $field) {
        if (!is_string($field) || !preg_match('/^[A-Za-z][A-Za-z0-9_]{0,63}$/D', $field)) {
            return null;
        }
    }
    return $site;
}

function recovery_application_allows($site) {
    $ajax = $site['ajax'];
    if (!is_string($ajax) || $ajax[0] !== '/' || realpath($ajax) !== $ajax || basename($ajax) !== 'ajax') {
        throw new RuntimeException('Invalid installed application.');
    }
    require_once $ajax . '/ga_password_reset.php';
    $policy = dirname($ajax, 2) . '/ui2/auth/policy.php';
    if (is_file($policy)) {
        require_once $policy;
        if (!function_exists('ga_external_auth_blocks') || ga_external_auth_blocks('password_login') ||
            ga_external_auth_blocks('password_change') || ga_external_auth_blocks('email_change')) {
            return false;
        }
    } elseif (ga_reset_requires_auth_policy()) {
        return false;
    }
    return true;
}

function recovery_bootstrap($site, $app) {
    global $ga_db_log_file;
    if (!recovery_application_allows($site)) {
        return false;
    }
    $ajax = $site['ajax'];
    // mail.php's Mail.php dependency comes from the installed PEAR include path.
    chdir('/');
    require_once $ajax . '/ga_db_lib.php';
    if (ga_reset_application_name() !== $app || isset($ga_db_log_file) || !ga_db_status(ga_db_open())) {
        return false;
    }
    return true;
}

function recovery_account($r, $site) {
    $result = ga_db_findOne('users', '', ['name' => $r['account']]);
    if (!ga_db_status($result)) {
        throw new RuntimeException('Account read unavailable.');
    }
    $doc = ga_db_output($result);
    if (!$doc || empty($doc['password']) || isset($doc['suspended']) ||
        isset($doc['needsapproval']) ||
        (isset($doc['needsemailverification']) && $doc['needsemailverification'] !== 'verified')) {
        return null;
    }
    foreach (array_merge(['globusid', 'googleid'], $site['external_identity_fields']) as $field) {
        if (isset($doc[$field])) {
            return null;
        }
    }
    return $doc instanceof ArrayObject ? $doc->getArrayCopy() : $doc;
}

function recovery_filter($doc, $site) {
    $filter = ga_reset_account_filter($doc);
    $accountFields = ['emailchangewhen', 'emailchangeoperation', 'lastlogin', 'lastfailedloginattempts', 'groups', 'group'];
    foreach (array_merge($accountFields, $site['external_identity_fields']) as $field) {
        $filter[$field] = ga_reset_field_condition($doc, $field);
    }
    return $filter;
}

function recovery_mask($address) {
    if (!filter_var($address, FILTER_VALIDATE_EMAIL)) {
        return '(unavailable)';
    }
    [$local, $domain] = explode('@', $address, 2);
    return substr($local, 0, 1) . '***@' . substr($domain, 0, 1) . '***';
}

function recovery_pending($doc) {
    if (!isset($doc['password_reset_hash'], $doc['password_reset_expires'])) {
        return 'none';
    }
    return $doc['password_reset_expires'] >= ga_db_output(ga_db_date()) ? 'unexpired' : 'expired';
}

function recovery_ask($event) {
    recovery_event($event);
    return recovery_input();
}

function recovery_send_code($r, $code) {
    // Send verification in a separate PHP process. The deployed mail helper
    // loads its SMTP classes once per invocation, as it does on a web request.
    $child = proc_open([PHP_BINARY, '-d', 'display_errors=0', __FILE__, '--mail-code'],
        [0 => ['pipe', 'r'], 1 => ['file', '/dev/null', 'w'], 2 => ['file', '/dev/null', 'w']], $pipes);
    if (!is_resource($child)) {
        return false;
    }
    try {
        fwrite($pipes[0], json_encode([$r, $code], JSON_THROW_ON_ERROR) . "\n");
    } finally {
        fclose($pipes[0]);
    }
    return proc_close($child) === 0;
}

function recovery_workflow($r, $site, $authorize, $ask, $sendCode, $clock) {
    $doc = recovery_account($r, $site);
    if (!$doc) {
        return 'ineligible';
    }
    $current = $doc['email'] ?? '';
    $pending = recovery_pending($doc);
    recovery_event('preview', ['current' => recovery_mask($current),
        'destination' => recovery_mask($r['email']), 'pending' => $pending]);
    if ($r['action'] === 'preview') {
        return 'previewed';
    }
    $retry = $r['action'] === 'retry';
    if ($retry !== ($current === $r['email']) || ($retry && empty($doc['emailchangeoperation']))) {
        return 'changed';
    }
    if ($retry && $pending === 'unexpired') {
        return 'pending';
    }
    $filter = recovery_filter($doc, $site);
    if ($ask('send_challenge') !== 'yes') {
        return 'cancelled';
    }
    $code = bin2hex(random_bytes(12));
    $deadline = $clock() + 600;
    if (!$sendCode($r, $code)) {
        return 'challenge-failed';
    }
    $answer = $ask('verify');
    if (!is_string($answer) || !hash_equals($code, $answer) || $clock() >= $deadline) {
        return 'verification-failed';
    }
    unset($answer, $code);
    if ($ask('confirm') !== 'yes') {
        return 'cancelled';
    }
    if ($clock() >= $deadline || $authorize($r) !== $site) {
        return 'denied';
    }
    $latest = recovery_account($r, $site);
    if (!$latest || recovery_filter($latest, $site) != $filter) {
        return 'changed';
    }
    if (!$retry) {
        $change = ['$set' => ['email' => $r['email'], 'emailchangewhen' => ga_db_output(ga_db_date()),
            'emailchangeoperator' => $r['operator'], 'emailchangeoperation' => $r['id']],
            '$unset' => ga_reset_unset_fields() + ['emailchangeip' => 1]];
        if ($current !== '') {
            $change['$push'] = ['previousemail' => $current];
        }
        if (!ga_reset_update_one($filter, $change)) {
            return 'changed';
        }
        // Match precisely the state this operation committed when issuing mail.
        foreach ($change['$set'] as $field => $value) {
            $doc[$field] = $value;
        }
        foreach ($change['$unset'] as $field => $unused) {
            unset($doc[$field]);
        }
    }
    $issued = ga_reset_issue($doc, 'SSH operator recovery', recovery_filter($doc, $site));
    return !empty($issued['submitted']) ? 'submitted' : 'retry-required';
}

function recovery_main($argv) {
    $identity = posix_getpwuid(posix_geteuid());
    if (!$identity || $identity['name'] !== 'genapp-recovery' || $identity['uid'] === 0) {
        return 'denied';
    }
    if (isset($argv[1])) {
        if ($argv[1] !== '--mail-code') {
            return 'denied';
        }
        [$r, $code] = recovery_input();
        $site = recovery_policy($r);
        if (!$site || !is_string($code) || !preg_match('/^[0-9a-f]{24}$/D', $code) || !recovery_bootstrap($site, $r['app'])) {
            return 'denied';
        }
        require_once $site['ajax'] . '/mail.php';
        $body = "Verify the recovery address for " . $r['app'] . " account " . $r['account'] .
            ".\nOperation ID: " . $r['id'] . "\nVerification code: " . $code .
            "\nEnter this code only in the recovery terminal within 10 minutes.";
        exit(mymail($r['email'], 'GenApp recovery address verification', $body) ? 1 : 0);
    }
    $r = recovery_input();
    $site = recovery_policy($r);
    if (!$site || !recovery_bootstrap($site, $r['app'])) {
        return 'denied';
    }
    $authorize = function ($request) {
        $policy = recovery_policy($request);
        return $policy && recovery_application_allows($policy) ? $policy : null;
    };
    return recovery_workflow($r, $site, $authorize, 'recovery_ask', 'recovery_send_code',
        function () { return hrtime(true) / 1000000000; });
}

if (realpath($_SERVER['SCRIPT_FILENAME']) === __FILE__) {
    ini_set('display_errors', '0');
    ini_set('log_errors', '0');
    ob_start(function () { return ''; });
    try {
        $outcome = recovery_main($argv);
    } catch (Throwable $error) {
        $outcome = 'failed';
    }
    recovery_event('result', ['outcome' => $outcome]);
    exit(in_array($outcome, ['previewed', 'submitted', 'cancelled'], true) ? 0 : 1);
}
