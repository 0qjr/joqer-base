. "$PSScriptRoot\commun.ps1"

function New-MotDePasse {
    $octets = New-Object byte[] 24
    $alea = [Security.Cryptography.RandomNumberGenerator]::Create()
    $alea.GetBytes($octets)
    $alea.Dispose()
    -join ($octets | ForEach-Object { $_.ToString('x2') })
}

function Invoke-Sql([string]$Sql, [string]$Utilisateur, [string]$MotDePasse, [string]$Base) {
    $env:MYSQL_PWD = $MotDePasse
    try {
        & $mysql --no-defaults --protocol=tcp "-h127.0.0.1" "-P$($config.DB_PORT)" "-u$Utilisateur" --default-character-set=utf8mb4 -e $Sql $Base
        if ($LASTEXITCODE -ne 0) { throw 'Commande SQL en echec.' }
    } finally { Remove-Item Env:MYSQL_PWD }
}

if (Test-Path -LiteralPath $Donnees) { throw 'La base locale existe deja dans .local\mariadb.' }

$fichierEnv = Join-Path $Racine '.env'
if (-not (Test-Path -LiteralPath $fichierEnv)) { Copy-Item -LiteralPath (Join-Path $Racine '.env.example') $fichierEnv }
$config = Read-EnvFile
if (-not $config.DB_PASSWORD) {
    $config.DB_PASSWORD = New-MotDePasse
    $texte = [IO.File]::ReadAllText($fichierEnv) -replace '(?m)^DB_PASSWORD=[ \t]*', "DB_PASSWORD=$($config.DB_PASSWORD)"
    [IO.File]::WriteAllText($fichierEnv, $texte)
}
foreach ($cle in 'DB_NAME', 'DB_USER', 'DB_PASSWORD') {
    if ($config[$cle] -notmatch '^\w+$') { throw "$cle : lettres, chiffres et _ uniquement." }
}
if (Test-Port ([int]$config.DB_PORT)) { throw "Le port $($config.DB_PORT) est deja utilise." }

$mysql = Join-Path $config.MARIADB_BIN 'mysql.exe'
$motDePasseRoot = New-MotDePasse
New-Item -ItemType Directory -Force -Path (Split-Path $Donnees) | Out-Null
& (Join-Path $config.MARIADB_BIN 'mysql_install_db.exe') "--datadir=$Donnees" "--password=$motDePasseRoot" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Initialisation de MariaDB en echec.' }
[IO.File]::WriteAllText((Join-Path $Racine '.local\root.txt'), $motDePasseRoot)
Start-BaseLocale $config

$nom = $config.DB_NAME
$compte = "'$($config.DB_USER)'@'localhost'"
Invoke-Sql 'REPAIR TABLE mysql.db' 'root' $motDePasseRoot '' | Out-Null
Invoke-Sql "CREATE DATABASE $nom CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; CREATE USER $compte IDENTIFIED BY '$($config.DB_PASSWORD)'; GRANT ALL PRIVILEGES ON $nom.* TO $compte;" 'root' $motDePasseRoot ''
Push-Location (Join-Path $Racine 'sql')
$env:MYSQL_PWD = $config.DB_PASSWORD
try {
    cmd /c "`"$mysql`" --no-defaults --protocol=tcp -h127.0.0.1 -P$($config.DB_PORT) -u$($config.DB_USER) --default-character-set=utf8mb4 $nom < joqer.sql"
    if ($LASTEXITCODE -ne 0) { throw 'Import de joqer.sql en echec.' }
} finally {
    Remove-Item Env:MYSQL_PWD
    Pop-Location
}
Write-Host 'Base de test prete. Renseignez CFX_LICENSE_KEY dans .env, puis lancez start.bat.'
