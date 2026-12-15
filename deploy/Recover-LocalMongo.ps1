param(
    [Parameter(Mandatory = $true)][string]$SourcePath,
    [string]$Database = 'geoconecta'
)
$ErrorActionPreference = 'Stop'
$source = (Resolve-Path -LiteralPath $SourcePath).Path
if (-not (Test-Path -LiteralPath (Join-Path $source 'WiredTiger'))) {
    throw 'SourcePath debe apuntar a la carpeta que contiene WiredTiger.'
}
docker info --format '{{.ServerVersion}}'
if ($LASTEXITCODE -ne 0) { throw 'Abre Docker Desktop y espera que el motor Linux este listo.' }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$destination = Join-Path (Get-Location).Path "recuperacion-mongo-$stamp"
$copy = Join-Path $destination 'db'
$backup = Join-Path $destination 'backup'
New-Item -ItemType Directory -Path $copy, $backup | Out-Null
# No tocar los originales. El subdirectorio db puede ser otra base completa.
Get-ChildItem -LiteralPath $source -Force | Where-Object Name -ne 'db' | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $copy -Recurse
}
$container = "geoconecta-rescate-$stamp"
docker run -d --name $container --mount "type=bind,source=$copy,target=/data/db" --mount "type=bind,source=$backup,target=/backup" mongo:8.2.3 --bind_ip 127.0.0.1
if ($LASTEXITCODE -ne 0) { throw 'No se pudo iniciar MongoDB. La copia permanece disponible.' }
$ready = $false
for ($attempt = 0; $attempt -lt 20; $attempt++) {
    docker exec $container mongosh --quiet --eval 'db.adminCommand({ping:1}).ok' 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $ready = $true; break }
    Start-Sleep -Seconds 2
}
if (-not $ready) {
    docker logs --tail 40 $container
    throw "MongoDB no inicio. Revisar el contenedor $container sin modificar el original."
}
docker exec $container mongosh --quiet --eval "JSON.stringify(db.getSiblingDB('$Database').getCollectionNames())"
if ($LASTEXITCODE -ne 0) { throw 'No se pudieron consultar las colecciones.' }
$count = docker exec $container mongosh --quiet --eval "db.getSiblingDB('$Database').getCollectionNames().length"
if ($LASTEXITCODE -ne 0 -or [int]$count -eq 0) { throw 'La base solicitada esta vacia; revisar el nombre antes de exportar.' }
docker exec $container mongodump --db $Database --archive=/backup/geoconecta.archive.gz --gzip
if ($LASTEXITCODE -ne 0) { throw 'La exportacion fallo. No restaurar un archivo incompleto.' }
docker exec $container mongosh --quiet --eval "JSON.stringify(db.getSiblingDB('$Database').getCollectionNames().map(n=>({collection:n,count:db.getSiblingDB('$Database').getCollection(n).countDocuments({})})))"
docker stop $container | Out-Null
Write-Output "Respaldo: $(Join-Path $backup 'geoconecta.archive.gz')"
Write-Output 'Conservar este archivo en privado. Comparar documentos e indices antes de restaurar en Railway.'
