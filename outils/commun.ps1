$ErrorActionPreference = 'Stop'
$Racine = Split-Path $PSScriptRoot -Parent
$Donnees = Join-Path $Racine '.local\mariadb'

function Read-EnvFile {
    $chemin = Join-Path $Racine '.env'
    if (-not (Test-Path -LiteralPath $chemin)) { throw 'Fichier .env absent : lancez outils\installer-base.ps1.' }
    $valeurs = @{}
    foreach ($ligne in [IO.File]::ReadAllLines($chemin)) {
        if ($ligne -match '^\s*([A-Z_]+)\s*=\s*(.*?)\s*$') { $valeurs[$Matches[1]] = $Matches[2] }
    }
    foreach ($cle in $valeurs.Keys) {
        if ($valeurs[$cle] -match '["\r\n]') { throw "Caractere interdit dans $cle." }
    }
    $valeurs
}

function Test-Port([int]$Port) {
    $client = New-Object Net.Sockets.TcpClient
    try {
        $attente = $client.BeginConnect('127.0.0.1', $Port, $null, $null)
        $attente.AsyncWaitHandle.WaitOne(500) -and $client.Connected
    } catch { $false } finally { $client.Dispose() }
}

function Stop-BaseFigee {
    Get-CimInstance Win32_Process -Filter "Name='mysqld.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine.Contains("--datadir=`"$Donnees`"") } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
    Start-Sleep -Seconds 1
}

function Start-BaseLocale($Config) {
    $port = [int]$Config.DB_PORT
    if (Test-Port $port) { return }
    $arguments = "--no-defaults --datadir=`"$Donnees`" --port=$port --bind-address=127.0.0.1 --character-set-server=utf8mb4 --collation-server=utf8mb4_unicode_ci --innodb-buffer-pool-size=256M --max-allowed-packet=64M"
    foreach ($essai in 1..4) {
        Stop-BaseFigee
        $processus = Start-Process (Join-Path $Config.MARIADB_BIN 'mysqld.exe') $arguments -WindowStyle Hidden -PassThru
        $limite = (Get-Date).AddSeconds(12)
        while ((Get-Date) -lt $limite -and -not $processus.HasExited) {
            if (Test-Port $port) { return }
            Start-Sleep -Milliseconds 300
        }
    }
    throw "MariaDB ne repond pas sur le port $port. Voir le fichier .err dans .local\mariadb."
}

$Sauvegardes = Join-Path $Racine 'sauvegardes'
$SauvegardesGardees = 15

function Save-Base($Config, [string]$Nom) {
    New-Item -ItemType Directory -Force -Path $Sauvegardes | Out-Null
    $fichier = Join-Path $Sauvegardes ("{0}_{1}.sql" -f (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'), $Nom)
    $env:MYSQL_PWD = $Config.DB_PASSWORD
    try {
        & (Join-Path $Config.MARIADB_BIN 'mysqldump.exe') "-h$($Config.DB_HOST)" "-P$($Config.DB_PORT)" "-u$($Config.DB_USER)" --default-character-set=utf8mb4 --single-transaction --routines --triggers "--result-file=$fichier" $Config.DB_NAME
        if ($LASTEXITCODE -ne 0) { Remove-Item -LiteralPath $fichier -ErrorAction SilentlyContinue; throw "mysqldump a echoue ($LASTEXITCODE)" }
    } finally { Remove-Item Env:MYSQL_PWD }
    Get-ChildItem $Sauvegardes -Filter '*_demarrage.sql' | Sort-Object Name -Descending | Select-Object -Skip $SauvegardesGardees | Remove-Item
    $fichier
}

function Restore-Base($Config, [string]$Fichier) {
    $env:MYSQL_PWD = $Config.DB_PASSWORD
    try {
        $source = $Fichier.Replace('\', '/')
        & (Join-Path $Config.MARIADB_BIN 'mysql.exe') "-h$($Config.DB_HOST)" "-P$($Config.DB_PORT)" "-u$($Config.DB_USER)" --default-character-set=utf8mb4 $Config.DB_NAME -e "source $source"
        if ($LASTEXITCODE -ne 0) { throw "La restauration a echoue ($LASTEXITCODE)" }
    } finally { Remove-Item Env:MYSQL_PWD }
}
