param([string]$Fichier)
. "$PSScriptRoot\commun.ps1"

try {
    if (Get-Process -Name FXServer -ErrorAction SilentlyContinue) { throw 'Fermez le serveur Joqer avant de restaurer.' }
    $config = Read-EnvFile
    if (Test-Path -LiteralPath $Donnees) { Start-BaseLocale $config }
    if (-not $Fichier) {
        $liste = @(Get-ChildItem $Sauvegardes -Filter '*.sql' | Sort-Object Name -Descending)
        if ($liste.Count -eq 0) { throw 'Aucune sauvegarde dans sauvegardes\.' }
        for ($i = 0; $i -lt $liste.Count; $i++) { Write-Host ("{0,3}  {1}" -f ($i + 1), $liste[$i].Name) }
        $choix = Read-Host 'Numero de la sauvegarde a remettre (vide pour annuler)'
        if (-not $choix) { exit 0 }
        $Fichier = $liste[[int]$choix - 1].FullName
    }
    if (-not (Test-Path -LiteralPath $Fichier)) { throw "Sauvegarde introuvable : $Fichier" }
    Write-Host "Etat actuel garde dans : $(Save-Base $config 'avant-restauration')"
    Restore-Base $config $Fichier
    Write-Host 'Base restauree.'
} catch {
    Write-Host "[ERREUR] $($_.Exception.Message)"
    exit 1
}
