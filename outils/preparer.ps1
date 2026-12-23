. "$PSScriptRoot\commun.ps1"

try {
    $config = Read-EnvFile
    if (-not $config.CFX_LICENSE_KEY) { throw 'CFX_LICENSE_KEY est vide dans .env.' }
    if (-not $config.DB_PASSWORD) { throw 'DB_PASSWORD est vide dans .env.' }
    if (Test-Path -LiteralPath $Donnees) { Start-BaseLocale $config }

    $utilisateur = [Uri]::EscapeDataString($config.DB_USER)
    $motDePasse = [Uri]::EscapeDataString($config.DB_PASSWORD)
    $lignes = @(
        "sv_licenseKey `"$($config.CFX_LICENSE_KEY)`""
        "set mysql_connection_string `"mysql://${utilisateur}:$motDePasse@$($config.DB_HOST):$($config.DB_PORT)/$($config.DB_NAME)?charset=utf8mb4`""
        "set joqer_owners `"$($config.JOQER_OWNERS)`""
    )
    [IO.File]::WriteAllLines((Join-Path $Racine 'server-data\secrets.cfg'), $lignes)

    $local = Join-Path $Racine 'server-data\local.cfg'
    if (-not (Test-Path -LiteralPath $local)) { [IO.File]::WriteAllText($local, "# Reglages propres a cette machine, ignores par Git.`r`n") }

    try { Save-Base $config 'demarrage' | Out-Null } catch { Write-Host "[ATTENTION] Sauvegarde impossible : $($_.Exception.Message)" }
} catch {
    Write-Host "[ERREUR] $($_.Exception.Message)"
    exit 1
}
