<?php

/** @var \Illuminate\Foundation\Application $app */
$app = require __DIR__.'/app-core.php';
$override = dirname(__DIR__).'/.public-path';
$app->usePublicPath(is_file($override) ? trim(file_get_contents($override)) : dirname(__DIR__, 2).'/public_html');

return $app;
