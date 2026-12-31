<?php
// Shared by generated module, licensed module and upload endpoints.
function ga_anonymous_empty_get()
{
    if ( ($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET' ||
         ($_SERVER['QUERY_STRING'] ?? '') !== '' ||
         !in_array($_SERVER['CONTENT_LENGTH'] ?? '0', ['0', 0], true) ||
         isset($_SERVER['HTTP_TRANSFER_ENCODING']) ||
         !empty($_REQUEST) || !empty($_GET) || !empty($_POST) || !empty($_FILES) ||
         session_status() !== PHP_SESSION_ACTIVE || !isset($_SESSION) ) {
        return false;
    }

    // An empty request has no _window. Only suppress for known anonymous state.
    foreach ( $_SESSION as $key => $window ) {
        if ( $key === 'count' && is_int($window) ) {
            continue;
        }
        if ( !is_array($window) || !isset($window['logon']) || $window['logon'] !== '' ) {
            return false;
        }
    }
    return true;
}

function ga_post_limit_bytes()
{
    $value = trim(ini_get('post_max_size'));
    if ( function_exists('ini_parse_quantity') ) {
        return ini_parse_quantity($value);
    }
    // PHP before 8.2 supports the same binary K, M and G suffixes.
    $units = ['k' => 1024, 'm' => 1048576, 'g' => 1073741824];
    return (int)$value * ($units[strtolower(substr($value, -1))] ?? 1);
}

function ga_upload_failure($code)
{
    switch ( $code ) {
        case UPLOAD_ERR_INI_SIZE: return [413, 'File exceeds upload_max_filesize.'];
        case UPLOAD_ERR_FORM_SIZE: return [413, 'File exceeds the form size limit.'];
        case UPLOAD_ERR_PARTIAL: return [400, 'Only part of the file was uploaded.'];
        case UPLOAD_ERR_NO_TMP_DIR: return [500, 'Upload temporary directory missing.'];
        case UPLOAD_ERR_CANT_WRITE: return [500, 'Failed to write uploaded file.'];
        case UPLOAD_ERR_EXTENSION: return [500, 'PHP extension stopped the upload.'];
        default: return [500, 'Unexpected PHP upload error.'];
    }
}

function ga_report_request_failure($handler, $failure, $notify = true)
{
    list($status, $message) = $failure;
    http_response_code($status);
    // Handler names come from generated code. Never log request values.
    $event = "GenApp $handler HTTP $status $message";
    error_log($event);
    if ( $notify ) {
        try {
            require_once __DIR__ . '/mail.php';
            if ( error_mail($event) ) {
                error_log('GenApp request notification failed.');
            }
        } catch (Throwable $error) {
            error_log('GenApp request notification unavailable.');
        }
    }
}

// Populated uploads have their own audit, cleanup and JSON responses.
function ga_report_upload_failure($handler, $code)
{
    if ( $code !== UPLOAD_ERR_NO_FILE && $code !== UPLOAD_ERR_OK ) {
        ga_report_request_failure($handler, ga_upload_failure($code));
    }
}

function ga_reject_invalid_request($handler)
{
    $length = (int)($_SERVER['CONTENT_LENGTH'] ?? 0);
    // PHP discards oversized POST data, but query parameters may remain.
    $oversized = ($_SERVER['REQUEST_METHOD'] ?? '') === 'POST' &&
        empty($_POST) && empty($_FILES) && ($limit = ga_post_limit_bytes()) > 0 && $length > $limit;
    if ( !$oversized && !empty($_REQUEST) ) {
        return false;
    }

    $notify = !ga_anonymous_empty_get();
    if ( session_status() === PHP_SESSION_ACTIVE ) {
        session_write_close();
    }
    if ( $oversized ) {
        $failure = [413, "Submission exceeds post_max_size ($limit bytes)."];
    } elseif ( !empty($_FILES) ) {
        $failure = [400, 'Missing request fields for file submission.'];
        foreach ( $_FILES as $file ) {
            $codes = (array)$file['error'];
            array_walk_recursive($codes, function ($code) use (&$failure) {
                if ( $code !== UPLOAD_ERR_OK && $code !== UPLOAD_ERR_NO_FILE ) {
                    $problem = ga_upload_failure($code);
                    if ( $problem[0] >= $failure[0] ) {
                        $failure = $problem;
                    }
                }
            });
        }
    } else {
        $failure = [400, $length > 0 ? 'No usable request fields decoded from body.' :
                                       'Empty request. Required fields are missing.'];
    }
    ga_report_request_failure($handler, $failure, $notify);
    echo json_encode(['error' => $failure[1], '_status' => 'failed']);
    return true;
}
