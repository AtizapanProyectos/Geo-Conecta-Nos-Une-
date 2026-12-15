<?php

// Ejecutar en un contenedor local con una base exclusiva de pruebas.
// No usa ni modifica la base geoconecta restaurada en Railway.
$database = getenv('DB_DATABASE') ?: '';
if (!str_starts_with($database, 'geoconecta_integration_') || getenv('APP_ENV') !== 'testing') {
    fwrite(STDERR, "Se requiere APP_ENV=testing y DB_DATABASE=geoconecta_integration_*.\n");
    exit(1);
}

require __DIR__ . '/../../vendor/autoload.php';
$app = require __DIR__ . '/../../bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$client = new MongoDB\Client(config('database.connections.mongodb.dsn'));
$testDb = $client->selectDatabase($database);
if (iterator_count($testDb->listCollections()) !== 0) {
    fwrite(STDERR, "La base de pruebas debe ser nueva y estar vacia.\n");
    exit(1);
}

function check(bool $condition, string $message): void
{
    if (!$condition) {
        throw new RuntimeException($message);
    }
    echo "OK: {$message}\n";
}

$failed = false;
try {
    $permission = CuongNX\MongoPermission\Models\Permission::create([
        'name' => 'integration.view', 'guard_name' => 'web',
    ]);
    $role = CuongNX\MongoPermission\Models\Role::create([
        'name' => 'Integration Role', 'guard_name' => 'web',
    ]);
    $role->givePermissionTo($permission->name);
    $user = App\Models\User::create([
        'name' => 'Integration User', 'email' => 'integration@example.invalid',
        'password' => Illuminate\Support\Facades\Hash::make('local-test-only'),
        'id_area' => 'integration-area',
    ]);
    $user->assignRole($role->name);
    check($user->fresh()->hasRole($role->name), 'Los roles se resuelven mediante ObjectId');
    check($user->fresh()->hasPermissionTo($permission->name), 'Los permisos se heredan del rol');
    check($user->getRoleNames()->contains($role->name), 'Se recuperan los nombres de roles');

    App\Models\Plan::create([
        'name' => 'Integration Inventory', 'id_area' => 'integration-area',
    ]);
    // Plan desactiva incrementing; MongoDB genera el _id y lo devuelve al leerlo.
    $plan = App\Models\Plan::where('name', 'Integration Inventory')->firstOrFail();
    App\Models\Plan::create([
        'name' => 'Another Area Inventory', 'id_area' => 'another-area',
    ]);
    $map = new App\Models\Map(['plans' => [$plan->id]]);
    $associated = $map->inventories()->get();
    check($associated->count() === 1 && (string) $associated->first()->id === (string) $plan->id, 'El mapa recupera sus inventarios asociados');
    check((new App\Models\Map())->inventories()->count() === 0, 'Un mapa sin inventarios devuelve un resultado vacio');

    $http = $app->make(Illuminate\Contracts\Http\Kernel::class);
    $health = $http->handle(Illuminate\Http\Request::create('/healthz'));
    check($health->getStatusCode() === 200, 'La ruta de salud de Railway se conserva');
    $guest = $http->handle(Illuminate\Http\Request::create('/admin/search'));
    check($guest->isRedirect() && str_ends_with($guest->headers->get('Location'), '/login'), 'La busqueda exige autenticacion');

    Illuminate\Support\Facades\Auth::setUser($user);
    $response = $http->handle(Illuminate\Http\Request::create('/admin/search'));
    check($response->getStatusCode() === 200, 'La busqueda autenticada responde correctamente');
    $results = json_decode($response->getContent(), true, flags: JSON_THROW_ON_ERROR);
    check(count($results) === 2, 'La busqueda filtra por area y devuelve inventario y datos');
    $categories = array_map(fn ($row) => $row['data']['category'], $results);
    sort($categories);
    check($categories === ['Datos', 'Inventarios'], 'Se conservan las categorias de la nueva version');
    foreach ($results as $row) {
        check((string) $row['id'] === (string) $plan->id, 'La busqueda devuelve un identificador MongoDB utilizable');
        check(str_contains($row['route'], (string) $plan->id), 'Los enlaces de busqueda incluyen el identificador correcto');
    }
    echo "INTEGRACION_OK\n";
} catch (Throwable $error) {
    $failed = true;
    fwrite(STDERR, 'ERROR: ' . $error->getMessage() . "\n");
} finally {
    // El nombre se valida antes de conectar; solo se borra la base creada por esta prueba.
    $testDb->drop();
}
exit($failed ? 1 : 0);
