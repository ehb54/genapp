<?php
// Shared by generated login handlers and the private operator CLI.
function ga_reset_application_name() {
    return '__application__';
}

function ga_reset_requires_auth_policy() {
    return '__~external_auth_policy{enabled}' === 'enabled';
}

function ga_reset_unset_fields() {
    return array_fill_keys(array('password_reset_hash', 'password_reset_expires',
        'password_reset_requested_at', 'password_reset_requested_ip'), 1);
}

function ga_reset_field_condition($doc, $key) {
    if (isset($doc[$key])) {
        return ['$eq' => $doc[$key]];
    }
    $fields = $doc instanceof ArrayObject ? $doc->getArrayCopy() : (array)$doc;
    return array_key_exists($key, $fields) ? ['$exists' => true, '$eq' => null] : ['$exists' => false];
}

function ga_reset_account_filter($doc) {
    // Match the exact account and credential state read by this operation.
    $keys = array('name', '_id', 'email', 'password', 'password_reset_hash',
        'password_reset_expires', 'expiretime', 'expiretimes',
        'suspended', 'needsapproval', 'needsemailverification', 'globusid', 'googleid');
    $filter = array();
    foreach ($keys as $key) {
        $filter[$key] = ga_reset_field_condition($doc, $key);
    }
    return $filter;
}

function ga_reset_update_one($criteria, $update) {
    $result = ga_db_update('users', '', $criteria, $update);
    if (!ga_db_status($result)) {
        return false;
    }
    $write = ga_db_output($result);
    if (is_object($write) && method_exists($write, 'getMatchedCount')) {
        return $write->isAcknowledged() && $write->getMatchedCount() === 1;
    }
    return is_array($write) && isset($write['n']) && (int)$write['n'] === 1;
}

function ga_reset_complete_login($doc, $pending, $update) {
    $criteria = ga_reset_account_filter($doc);
    if ($pending) {
        $criteria['password_reset_expires']['$gte'] = ga_db_output(ga_db_date());
        $update['$set']['password'] = $doc['password_reset_hash'];
        $update['$set']['expiretime'] = $doc['password_reset_expires'];
        $update['$set']['expiretimes'] = 0;
    }
    if (isset($doc['password_reset_hash'])) {
        $update['$unset'] += ga_reset_unset_fields();
    }
    return ga_reset_update_one($criteria, $update);
}

function ga_reset_issue($doc, $origin, $criteria = null) {
    $email = filter_var($doc['email'] ?? '', FILTER_SANITIZE_EMAIL);
    if (!$email || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
        return array('status' => 'Could not find valid email address associated with this user');
    }
    try {
        $temporary = bin2hex(random_bytes(16));
        $hash = password_hash($temporary, PASSWORD_DEFAULT);
        if (!$hash) {
            throw new RuntimeException();
        }
    } catch (Throwable $error) {
        return array('error' => 'Unable to prepare password reset', 'status' => 'Unable to reset password');
    }
    $now = ga_db_output(ga_db_date());
    $update = array('$set' => array(
        'password_reset_hash' => $hash,
        'password_reset_expires' => ga_db_date_add_secs($now, 3600),
        'password_reset_requested_at' => $now,
        'password_reset_requested_ip' => $origin
    ), '$unset' => array('lastfailedloginattempts' => 1));
    if (!ga_reset_update_one($criteria ?? ga_reset_account_filter($doc), $update)) {
        return array('error' => 'Account changed or database update failed', 'status' => 'Unable to reset password');
    }
    try {
        require_once __DIR__ . '/mail.php';
        $mailFailed = mymail($email, 'reminder', "Now: " . $temporary .
            "\nExpires in one hour or one use\nPlease change after login");
    } catch (Throwable $error) {
        $mailFailed = true;
    }
    if ($mailFailed) {
        $rolledBack = ga_reset_update_one(array('name' => $doc['name'], 'password_reset_hash' => $hash),
            array('$unset' => ga_reset_unset_fields()));
        return array('error' => $rolledBack ? 'Could not send email, mail server is down or not accepting requests' :
            'Mail submission failed; verify the current pending reset before retrying',
            'status' => 'Unable to login or send password email');
    }
    return array('status' => 'Check your registered email address', 'submitted' => true);
}
