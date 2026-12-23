param([string]$Nom = 'manuelle')
. "$PSScriptRoot\commun.ps1"

try {
    if ($Nom -notmatch '^[\w-]+$') { throw 'Nom invalide : lettres, chiffres et tirets seulement.' }
    $config = Read-EnvFile
    if (Test-Path -LiteralPath $Donnees) { Start-BaseLocale $config }
    Write-Host "Sauvegarde faite : $(Save-Base $config $Nom)"
} catch {
    Write-Host "[ERREUR] $($_.Exception.Message)"
    exit 1
}
