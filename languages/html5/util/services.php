#!/usr/bin/env php
<?php
// Keep the historical CLI. All operations go through the same Linux supervisor.
if (PHP_SAPI !== 'cli' || !function_exists('pcntl_exec')) {
    exit(1);
}
pcntl_exec('/usr/bin/env', array_merge(
    ['python3', __DIR__ . '/messaging_supervisor.py'], array_slice($argv, 1)
));
fwrite(STDERR, "Could not start the messaging supervisor\n");
exit(1);
