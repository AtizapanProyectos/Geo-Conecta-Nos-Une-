<?php

use Illuminate\Support\Facades\Route;

// Sin sesiones ni consultas a MongoDB: comprueba el arranque HTTP de Laravel.
Route::get('/healthz', fn () => response()->json(['status' => 'ok']));
