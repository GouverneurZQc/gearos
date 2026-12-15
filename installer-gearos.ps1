# GearOS : installation sans clé USB, à côté de Windows, en une seule commande.
#
# Dans PowerShell (Démarrer, tape « powershell », Entrée), colle :
#   irm https://raw.githubusercontent.com/GouverneurZQc/gearos/main/installer-gearos.ps1 | iex
#
# Ce que le script fait, dans l'ordre (il pose toutes ses questions au début) :
#   1. Vérifie le PC (UEFI, disque GPT), BitLocker, l'espace libre
#   2. Désactive la mise en veille prolongée / démarrage rapide (powercfg /h off)
#   3. Réduit C: (comme « Réduire le volume » de Windows : tes fichiers ne bougent pas)
#   4. Crée GEARBOOT (FAT32, 1 Go) et GEARDATA (exFAT, 8 Go) dans l'espace libéré
#   5. Télécharge GearOS depuis la version « sans-cle » du dépôt et vérifie chaque morceau (SHA-256)
#   6. Laisse les réponses de l'installation (langue, clavier, fuseau, compte) sur GEARBOOT
#   7. Ajoute une entrée de démarrage unique « GearOS installation » (bcdedit) et redémarre
# Ensuite GearOS s'installe tout seul dans l'espace libre, Windows reste intact.
# Relancer le script est sans danger : il reprend là où il était rendu.

function Install-GearOS {
    [CmdletBinding()]
    param(
        [string]$Lettre = 'C',              # partition de Windows à réduire
        [int]$EspaceGearOSGo = 150,         # place laissée libre pour GearOS lui-même
        [string]$Source = 'https://github.com/GouverneurZQc/gearos/releases/download/sans-cle',
        [string]$Utilisateur = '',
        [string]$MotDePasse = '',
        [switch]$Oui,                       # ne pas demander « OUI » (tests)
        [switch]$Test                       # tests automatiques : pas de bcdedit, pas de redémarrage
    )
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $URL_SCRIPT = 'https://raw.githubusercontent.com/GouverneurZQc/gearos/main/installer-gearos.ps1'
    $GO = 1GB
    $MIO = 1MB

    function Titre($t) { Write-Host ''; Write-Host "== $t" -ForegroundColor Magenta }
    function Ok($t) { Write-Host "   OK : $t" -ForegroundColor Green }
    function Info($t) { Write-Host "   $t" }
    function Arret($t) { throw "ARRÊT : $t" }
    function Go1($octets) { [math]::Round($octets / 1e9, 0) }
    function Aligner($octets) { [int64]([math]::Ceiling($octets / $MIO) * $MIO) }
    function Natif { # lance un programme Windows sans que son texte d'erreur arrête le script ; rend sa sortie
        param([string]$exe, [string[]]$arguments)
        $avant = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        try { $o = & $exe @arguments 2>&1 | ForEach-Object { "$_" } | Out-String } finally { $ErrorActionPreference = $avant }
        return $o
    }

    Write-Host ''
    Write-Host '  GearOS - installation sans clé USB, à côté de Windows' -ForegroundColor Magenta
    Write-Host '  ------------------------------------------------------'

    # ---------- Administrateur ----------
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $admin) {
        Info 'Il faut les droits d''administrateur : Windows va te demander la permission (clique Oui).'
        Start-Process powershell.exe -Verb RunAs -ArgumentList @('-NoExit', '-ExecutionPolicy', 'Bypass', '-Command',
            "irm $URL_SCRIPT | iex")
        return
    }

    # ---------- 1. Vérifications ----------
    Titre 'Vérification du PC'
    if (-not $Test) {
        if ($env:firmware_type -ne 'UEFI') {
            Arret "ce PC démarre en mode « $($env:firmware_type) » (BIOS ancien). L'installation sans clé demande un PC en mode UEFI."
        }
        Ok 'PC en mode UEFI'
    }
    $part = Get-Partition -DriveLetter $Lettre -ErrorAction SilentlyContinue
    if (-not $part) { Arret "pas de lecteur $($Lettre):" }
    $disque = Get-Disk -Number $part.DiskNumber
    if ($disque.PartitionStyle -ne 'GPT') { Arret "le disque de $($Lettre): n'est pas en GPT (il est en $($disque.PartitionStyle))." }
    $vol = Get-Volume -DriveLetter $Lettre
    Ok ("disque : {0} {1} Go (GPT), {2}: a {3} Go libres sur {4} Go" -f $disque.FriendlyName, (Go1 $disque.Size), $Lettre,
        (Go1 $vol.SizeRemaining), (Go1 $vol.Size))

    function PartGear($etiquette) {
        $v = @(Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.FileSystemLabel -eq $etiquette })
        $p = @($v | ForEach-Object { Get-Partition -Volume $_ -ErrorAction SilentlyContinue })
        $ailleurs = @($p | Where-Object { $_.DiskNumber -ne $disque.Number })
        if ($ailleurs.Count -gt 0) { Arret "une partition $etiquette existe déjà sur un autre disque (disque $($ailleurs[0].DiskNumber)). Efface-la dans Gestion des disques, puis relance." }
        $ici = @($p | Where-Object { $_.DiskNumber -eq $disque.Number })
        if ($ici.Count -gt 1) { Arret "il y a plusieurs partitions $etiquette sur ce disque. Garde-en une seule, puis relance." }
        if ($ici.Count -eq 1) { return $ici[0] } else { return $null }
    }
    function EspacesLibres {
        # Trous de plus de 1 Go entre les partitions du disque (l'espace « Non alloué »)
        $d = Get-Disk -Number $disque.Number
        $ps = @(Get-Partition -DiskNumber $d.Number | Sort-Object Offset)
        $libres = @(); $curseur = [int64]$MIO
        foreach ($p in $ps) {
            if ($p.Offset - $curseur -ge $GO) { $libres += [pscustomobject]@{ Offset = $curseur; Size = $p.Offset - $curseur } }
            $curseur = [math]::Max($curseur, $p.Offset + $p.Size)
        }
        $fin = [int64]$d.Size - $MIO
        if ($fin - $curseur -ge $GO) { $libres += [pscustomobject]@{ Offset = $curseur; Size = $fin - $curseur } }
        return $libres
    }
    function PlusGrandLibre {
        $m = [int64]0
        foreach ($e in @(EspacesLibres)) { if ($e.Size -gt $m) { $m = [int64]$e.Size } }
        return $m
    }

    $gb = PartGear 'GEARBOOT'; $gd = PartGear 'GEARDATA'
    if (($gb -and -not $gd) -or ($gd -and -not $gb)) {
        Arret 'une seule des deux partitions GEARBOOT / GEARDATA existe. Efface-la dans Gestion des disques, puis relance.'
    }
    # Reprise après une installation arrêtée en cours de route : l'installateur avait déjà créé les
    # partitions de GearOS (Linux) dans l'espace libre. Sans les effacer, le script croirait qu'il
    # manque de place et réduirait Windows encore une fois.
    if ($gb) {
        $typesLinux = @('{0fc63daf-8483-4772-8e79-3d69d8477de4}', '{4f68bce3-e8cd-4db1-96e7-fbcaf984b709}',
            '{bc13c2ff-59e6-4262-a352-b275fd6f7172}', '{0657fd6d-a4ab-43c4-84e5-0933c84b4f4f}')
        $restes = @(Get-Partition -DiskNumber $disque.Number | Where-Object { $typesLinux -contains ([string]$_.GptType).ToLower() } | Sort-Object Offset)
        if ($restes.Count -gt 0) {
            Titre 'Reste d''une installation arrêtée'
            Info 'Partitions Linux trouvées sur ce disque, à côté de GEARBOOT et GEARDATA :'
            foreach ($x in $restes) { Info ("   partition {0} : {1} Go" -f $x.PartitionNumber, [math]::Round($x.Size / 1e9, 1)) }
            Info 'Elles viennent sûrement de l''installation de GearOS qui a été arrêtée. Je les efface pour reprendre :'
            Info 'leur place redevient libre pour GearOS. Windows, GEARBOOT et GEARDATA ne sont pas touchés.'
            Write-Host '   Si GearOS est déjà installé et marche, ou si tu as un autre Linux à garder sur ce disque, réponds NON.' -ForegroundColor Yellow
            if (-not $Oui) {
                $rep = Read-Host '   Tape OUI pour les effacer'
                if ($rep.Trim().ToUpper() -ne 'OUI') { Info 'Rien n''a été changé.'; return }
            }
            foreach ($x in @($restes | Sort-Object PartitionNumber -Descending)) {
                try { Remove-Partition -DiskNumber $disque.Number -PartitionNumber $x.PartitionNumber -Confirm:$false -ErrorAction Stop }
                catch { Arret "Windows n'a pas pu effacer la partition $($x.PartitionNumber) ($($_.Exception.Message))." }
            }
            Ok ('{0} partition(s) effacée(s) : leur place est libre' -f $restes.Count)
        }
    }
    $taillesGear = 9 * $GO + 2 * $MIO
    $besoinGearOS = [int64]$EspaceGearOSGo * 1000000000
    $plusGrandLibre = PlusGrandLibre
    if ($gb) {
        Ok 'GEARBOOT et GEARDATA existent déjà : je reprends avec elles'
        $areduire = if ($plusGrandLibre -ge $besoinGearOS) { 0 } else { $besoinGearOS }
    } else {
        $areduire = if ($plusGrandLibre -ge ($besoinGearOS + $taillesGear)) { 0 } else { [int64]($besoinGearOS + $taillesGear) }
    }
    if ($areduire -gt 0) {
        $areduire = Aligner $areduire
        $permis = Get-PartitionSupportedSize -DriveLetter $Lettre
        $nouvelle = [int64]([math]::Floor(($part.Size - $areduire) / $MIO) * $MIO)
        if ($nouvelle -lt $permis.SizeMin) {
            Arret ("Windows peut réduire $($Lettre): d'au plus {0} Go pour l'instant, il en faut {1}. Libère de l'espace sur $($Lettre): (ou redémarre le PC), puis relance." -f (Go1 ($part.Size - $permis.SizeMin)), (Go1 $areduire))
        }
        if (($vol.SizeRemaining - $areduire) -lt 30e9) {
            Arret ("il resterait moins de 30 Go libres sur $($Lettre): après la réduction ({0} Go). Libère de l'espace, puis relance." -f (Go1 ($vol.SizeRemaining - $areduire)))
        }
        Ok ("$($Lettre): peut donner {0} Go : il gardera {1} Go libres" -f (Go1 $areduire), (Go1 ($vol.SizeRemaining - $areduire)))
    } else {
        Ok ('il y a déjà {0} Go non alloués : pas besoin de réduire {1}:' -f (Go1 $plusGrandLibre), $Lettre)
    }

    # BitLocker / chiffrement de l'appareil
    $chiffre = $null
    try {
        $chiffre = Get-CimInstance -Namespace 'root/cimv2/Security/MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume `
            -Filter "DriveLetter='$($Lettre):'" -ErrorAction Stop
    } catch { $chiffre = $null }
    $protege = $false
    if ($chiffre) {
        $etat = (Invoke-CimMethod -InputObject $chiffre -MethodName GetProtectionStatus).ProtectionStatus
        $protege = ($etat -eq 1)
    }
    if ($protege) { Info "BitLocker : ACTIVÉ sur $($Lettre):" } else { Ok "BitLocker : pas actif sur $($Lettre):" }

    $secure = $null
    try { $secure = Confirm-SecureBootUEFI } catch { $secure = $null }

    # Langue, clavier, fuseau horaire : ceux de Windows
    $langues = @{ 'fr-CA' = 'fr_CA'; 'fr-FR' = 'fr_FR'; 'en-CA' = 'en_CA'; 'en-US' = 'en_US'; 'en-GB' = 'en_GB'; 'es-ES' = 'es_ES';
        'es-MX' = 'es_MX'; 'pt-BR' = 'pt_BR'; 'de-DE' = 'de_DE'; 'it-IT' = 'it_IT' }
    $ui = (Get-UICulture).Name
    $langue = $langues[$ui]
    if (-not $langue) {
        switch -Wildcard ($ui) { 'fr-*' { $langue = 'fr_FR' } 'en-*' { $langue = 'en_US' } 'es-*' { $langue = 'es_MX' }
            'pt-*' { $langue = 'pt_BR' } 'de-*' { $langue = 'de_DE' } 'it-*' { $langue = 'it_IT' } default { $langue = 'fr_CA' } }
    }
    $claviers = @{ '00001009' = 'ca'; '00011009' = 'ca (multix)'; '00000C0C' = 'ca (fr-legacy)'; '00000409' = 'us';
        '00020409' = 'us (intl)'; '0000040C' = 'fr'; '00000809' = 'gb'; '0000080C' = 'be'; '00000407' = 'de';
        '0000100C' = 'ch (fr)'; '0000080A' = 'latam'; '0000040A' = 'es'; '00000416' = 'br'; '00000410' = 'it' }
    $clavier = 'us'
    try {
        $tip = @((Get-WinUserLanguageList)[0].InputMethodTips)[0]
        if ($tip -match ':([0-9A-Fa-f]{8})$' -and $claviers[$Matches[1].ToUpper()]) { $clavier = $claviers[$Matches[1].ToUpper()] }
    } catch { }
    $fuseaux = @{ 'Eastern Standard Time' = 'America/Toronto'; 'Central Standard Time' = 'America/Winnipeg';
        'Canada Central Standard Time' = 'America/Regina'; 'Mountain Standard Time' = 'America/Edmonton';
        'Pacific Standard Time' = 'America/Vancouver'; 'Atlantic Standard Time' = 'America/Halifax';
        'Newfoundland Standard Time' = 'America/St_Johns'; 'US Eastern Standard Time' = 'America/Indiana/Indianapolis';
        'Romance Standard Time' = 'Europe/Paris'; 'W. Europe Standard Time' = 'Europe/Berlin'; 'GMT Standard Time' = 'Europe/London';
        'Central Europe Standard Time' = 'Europe/Budapest'; 'Central European Standard Time' = 'Europe/Warsaw';
        'E. South America Standard Time' = 'America/Sao_Paulo'; 'Central Standard Time (Mexico)' = 'America/Mexico_City';
        'UTC' = 'UTC' }
    $fuseau = $fuseaux[(Get-TimeZone).Id]
    if (-not $fuseau) { $fuseau = 'America/Toronto' }

    # ---------- Questions (toutes maintenant, ensuite ça roule tout seul) ----------
    Titre 'Ce que je vais faire'
    $n = 1
    if ($areduire -gt 0) { Info ("$n. Réduire $($Lettre): de {0} Go (comme « Réduire le volume » : tes fichiers ne bougent pas)" -f (Go1 $areduire)); $n++ }
    if (-not $gb) { Info "$n. Créer GEARBOOT (1 Go) et GEARDATA (8 Go) dans l'espace libéré"; $n++ }
    Info "$n. Télécharger GearOS (environ 5,6 Go) et vérifier chaque morceau"; $n++
    Info "$n. Préparer un démarrage unique sur l'installation de GearOS, puis redémarrer"; $n++
    Info "$n. GearOS s'installe tout seul dans l'espace libre ($EspaceGearOSGo Go), Windows reste intact"
    Info ("   Langue {0}, clavier « {1} », fuseau {2} (pris de Windows)" -f $langue, $clavier, $fuseau)
    Write-Host ''
    Write-Host '   Ferme tes programmes et garde une copie de tes fichiers importants avant de continuer.' -ForegroundColor Yellow
    if (-not $Oui) {
        $r = Read-Host '   Tape OUI pour continuer'
        if ($r.Trim().ToUpper() -ne 'OUI') { Info 'Rien n''a été changé.'; return }
    }

    if ($protege) {
        Titre 'BitLocker'
        Info "$($Lettre): est chiffré. Pour que Windows ne te demande pas sa clé de récupération quand tu passes"
        Info 'par le menu de GearOS, je mets BitLocker en pause (le disque reste chiffré, la clé n''est plus demandée).'
        $ids = @((Invoke-CimMethod -InputObject $chiffre -MethodName GetKeyProtectors -Arguments @{ KeyProtectorType = [uint32]3 }).VolumeKeyProtectorID)
        foreach ($id in $ids) {
            $cle = (Invoke-CimMethod -InputObject $chiffre -MethodName GetKeyProtectorNumericalPassword -Arguments @{ VolumeKeyProtectorID = $id }).NumericalPassword
            Write-Host "   Clé de récupération : $cle" -ForegroundColor Yellow
        }
        Info 'Prends-la en photo ou note-la (elle est aussi sur https://aka.ms/myrecoverykey).'
        if (-not $Oui) {
            $r = Read-Host '   Tape OUI quand c''est noté'
            if ($r.Trim().ToUpper() -ne 'OUI') { Info 'Rien n''a été changé.'; return }
        }
        $res = Invoke-CimMethod -InputObject $chiffre -MethodName DisableKeyProtectors -Arguments @{ DisableCount = [uint32]0 }
        if ($res.ReturnValue -ne 0) { Arret "BitLocker n'a pas voulu se mettre en pause (code $($res.ReturnValue))." }
        Ok 'BitLocker en pause'
    }

    Titre 'Ton compte dans GearOS'
    if (-not $Utilisateur) {
        $defaut = ($env:USERNAME.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '').ToLower() -replace '[^a-z0-9_-]', ''
        if ($defaut -notmatch '^[a-z_]') { $defaut = 'joueur' }
        while ($true) {
            $u = Read-Host "   Nom d'utilisateur (Entrée = $defaut)"
            if (-not $u) { $u = $defaut }
            $u = $u.Trim().ToLower()
            if ($u -match '^[a-z_][a-z0-9_-]{0,30}$' -and $u -notin @('root', 'admin', 'bin', 'daemon', 'nobody')) { $Utilisateur = $u; break }
            Info 'Lettres minuscules sans accents, chiffres, - ou _ seulement, en commençant par une lettre.'
        }
    }
    if (-not $MotDePasse) {
        while ($true) {
            $a = Read-Host '   Mot de passe' -AsSecureString
            $b = Read-Host '   Encore une fois' -AsSecureString
            $pa = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($a))
            $pb = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($b))
            if ($pa -ne $pb) { Info 'Les deux ne sont pas pareils, recommence.'; continue }
            if ($pa.Length -lt 4) { Info 'Au moins 4 caractères.'; continue }
            if ($pa -match "['""\\\r\n]") { Info 'Pas d''apostrophe, de guillemet ni de barre oblique inverse, s''il te plaît.'; continue }
            $MotDePasse = $pa; break
        }
    }
    $nomComplet = $Utilisateur
    try { $lu = Get-LocalUser -Name $env:USERNAME -ErrorAction Stop; if ($lu.FullName) { $nomComplet = $lu.FullName } } catch { }
    $nomComplet = $nomComplet -replace '["''\\:\r\n=]', ''

    if (-not $Test) {
        try {
            $bat = @(Get-CimInstance Win32_Battery -ErrorAction Stop)
            if ($bat.Count -gt 0 -and -not ($bat | Where-Object { $_.BatteryStatus -eq 2 })) {
                Write-Host '   Le portable est sur la batterie : branche le chargeur pour toute la suite.' -ForegroundColor Yellow
                Read-Host '   Appuie sur Entrée quand il est branché' | Out-Null
            }
        } catch { }
    }
    Write-Host ''
    Write-Host '   À partir d''ici, ça roule tout seul. Ne ferme pas cette fenêtre.' -ForegroundColor Cyan

    # ---------- 2. Démarrage rapide de Windows ----------
    Titre 'Démarrage rapide de Windows'
    Natif powercfg.exe @('/h', 'off') | Out-Null
    if ($LASTEXITCODE -eq 0) { Ok 'désactivé (il garde le disque verrouillé quand Windows s''éteint)' } else { Info 'powercfg /h off a échoué : je continue' }

    # ---------- 3 et 4. Place pour GearOS ----------
    if ($areduire -gt 0) {
        Titre "Réduire $($Lettre):"
        Info 'Ça peut prendre plusieurs minutes sur un disque dur.'
        $part = Get-Partition -DriveLetter $Lettre
        $nouvelle = [int64]([math]::Floor(($part.Size - $areduire) / $MIO) * $MIO)
        try { Resize-Partition -DriveLetter $Lettre -Size $nouvelle }
        catch { Arret "Windows n'a pas pu réduire $($Lettre): ($($_.Exception.Message)). Redémarre le PC, puis relance le script." }
        Ok ("$($Lettre): fait maintenant {0} Go" -f (Go1 $nouvelle))
    }
    function Lettre($p, $etiquette) {
        $p = Get-Partition -DiskNumber $p.DiskNumber -PartitionNumber $p.PartitionNumber
        if (-not $p.DriveLetter -or $p.DriveLetter -eq [char]0) {
            Add-PartitionAccessPath -DiskNumber $p.DiskNumber -PartitionNumber $p.PartitionNumber -AssignDriveLetter
            $p = Get-Partition -DiskNumber $p.DiskNumber -PartitionNumber $p.PartitionNumber
        }
        if (-not $p.DriveLetter -or $p.DriveLetter -eq [char]0) { Arret "pas de lettre libre pour $etiquette" }
        return [string]$p.DriveLetter
    }
    if (-not $gb) {
        Titre 'Créer GEARBOOT et GEARDATA'
        $part = Get-Partition -DriveLetter $Lettre
        $finWindows = $part.Offset + $part.Size
        $trou = @(EspacesLibres | Where-Object { $_.Size -ge $taillesGear } | Sort-Object @{ Expression = { [math]::Abs($_.Offset - $finWindows) } }, Offset)[0]
        if (-not $trou) { Arret 'pas d''espace non alloué de 9 Go pour GEARBOOT et GEARDATA.' }
        $o1 = Aligner $trou.Offset
        $gb = New-Partition -DiskNumber $disque.Number -Offset $o1 -Size (1 * $GO) -GptType '{ebd0a0a2-b9e5-4433-87c0-68b6b72699c7}'
        Format-Volume -Partition $gb -FileSystem FAT32 -NewFileSystemLabel 'GEARBOOT' -Force -Confirm:$false | Out-Null
        $o2 = Aligner ($o1 + 1 * $GO)
        $gd = New-Partition -DiskNumber $disque.Number -Offset $o2 -Size (8 * $GO) -GptType '{ebd0a0a2-b9e5-4433-87c0-68b6b72699c7}'
        Format-Volume -Partition $gd -FileSystem exFAT -NewFileSystemLabel 'GEARDATA' -Force -Confirm:$false | Out-Null
        Ok 'GEARBOOT (FAT32, 1 Go) et GEARDATA (exFAT, 8 Go) créées'
    }
    $B = Lettre $gb 'GEARBOOT'; $D = Lettre $gd 'GEARDATA'
    Ok "GEARBOOT = $($B):   GEARDATA = $($D):"
    $libre = PlusGrandLibre
    if ($libre -lt 40e9) { Arret ("seulement {0} Go non alloués sur le disque : GearOS en demande au moins 40." -f (Go1 $libre)) }
    Ok ('{0} Go non alloués pour GearOS' -f (Go1 $libre))

    # ---------- 5. Téléchargement ----------
    Titre 'Télécharger GearOS'
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    function Telecharger($nom, $dest) {
        $url = "$Source/$nom"
        for ($essai = 1; $essai -le 3; $essai++) {
            if ($curl) {
                $avant = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
                try { & $curl.Source -L --fail --retry 5 --retry-delay 3 --progress-bar -o $dest $url } finally { $ErrorActionPreference = $avant }
                if ($LASTEXITCODE -eq 0) { return }
            } else {
                try { Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing; return } catch { }
            }
            Info "Essai $essai raté pour $nom, je réessaie..."
            Start-Sleep -Seconds 5
        }
        Arret "impossible de télécharger $url (vérifie Internet, puis relance : le script reprend)."
    }
    function Empreinte($f) { (Get-FileHash -Algorithm SHA256 -LiteralPath $f).Hash.ToLower() }
    $sums = "$($D):\SHA256SUMS.txt"
    Telecharger 'SHA256SUMS.txt' $sums
    Telecharger 'squashfs.img.sha256' "$($D):\squashfs.img.sha256"
    $attendu = @{}
    foreach ($l in Get-Content -LiteralPath $sums) { if ($l -match '^([0-9a-fA-F]{64})\s+\*?(\S+)$') { $attendu[$Matches[2]] = $Matches[1].ToLower() } }
    $morceaux = @($attendu.Keys | Where-Object { $_ -like 'squashfs.img.part*' } | Sort-Object { [int]($_ -replace '\D', '') })
    if (-not $attendu['gearos-GEARBOOT.zip'] -or $morceaux.Count -eq 0) { Arret 'liste des fichiers (SHA256SUMS.txt) incomplète.' }
    $imgAttendu = ((Get-Content -LiteralPath "$($D):\squashfs.img.sha256" -TotalCount 1) -split '\s+')[0].ToLower()

    # GEARBOOT : démarrage de l'installateur
    $version = "$($B):\gearos-version.txt"
    $dejaLa = (Test-Path -LiteralPath $version) -and ((Get-Content -LiteralPath $version -TotalCount 1) -eq $attendu['gearos-GEARBOOT.zip']) -and
        (Test-Path -LiteralPath "$($B):\EFI\BOOT\BOOTX64.EFI") -and (Test-Path -LiteralPath "$($B):\gearos-sans-cle.txt")
    if ($dejaLa) { Ok 'GEARBOOT est déjà à jour' } else {
        $zip = "$($D):\gearos-GEARBOOT.zip"
        Telecharger 'gearos-GEARBOOT.zip' $zip
        if ((Empreinte $zip) -ne $attendu['gearos-GEARBOOT.zip']) { Remove-Item -LiteralPath $zip -Force; Arret 'gearos-GEARBOOT.zip est abîmé. Relance le script.' }
        Get-ChildItem -LiteralPath "$($B):\" -Force | Where-Object { $_.Name -ne 'System Volume Information' } | Remove-Item -Recurse -Force
        Expand-Archive -LiteralPath $zip -DestinationPath "$($B):\" -Force
        Remove-Item -LiteralPath $zip -Force
        foreach ($f in 'EFI\BOOT\BOOTX64.EFI', 'EFI\BOOT\grub.cfg', 'images\pxeboot\vmlinuz', 'images\pxeboot\initrd.img', 'gearos-sans-cle.txt') {
            if (-not (Test-Path -LiteralPath "$($B):\$f")) { Arret "fichier manquant sur GEARBOOT : $f" }
        }
        Set-Content -LiteralPath $version -Value $attendu['gearos-GEARBOOT.zip'] -Encoding Ascii
        Ok 'GEARBOOT prêt et vérifié'
    }

    # GEARDATA : le système d'installation (5,3 Go), recollé morceau par morceau
    New-Item -ItemType Directory -Force -Path "$($D):\LiveOS" | Out-Null
    $img = "$($D):\LiveOS\squashfs.img"
    if ((Test-Path -LiteralPath $img) -and (Empreinte $img) -eq $imgAttendu) { Ok 'GEARDATA est déjà à jour' } else {
        if (Test-Path -LiteralPath $img) { Remove-Item -LiteralPath $img -Force }
        $i = 0
        foreach ($m in $morceaux) {
            $i++
            Info "Morceau $i sur $($morceaux.Count) ($m)"
            $tmp = "$($D):\$m"
            Telecharger $m $tmp
            if ((Empreinte $tmp) -ne $attendu[$m]) {
                Remove-Item -LiteralPath $tmp -Force
                Telecharger $m $tmp
                if ((Empreinte $tmp) -ne $attendu[$m]) { Remove-Item -LiteralPath $tmp -Force; Arret "$m est abîmé deux fois de suite. Relance le script plus tard." }
            }
            $sortie = [IO.File]::Open($img, [IO.FileMode]::Append, [IO.FileAccess]::Write)
            $entree = [IO.File]::OpenRead($tmp)
            try { $entree.CopyTo($sortie, 4MB) } finally { $entree.Close(); $sortie.Close() }
            Remove-Item -LiteralPath $tmp -Force
        }
        Info 'Vérification du fichier complet...'
        if ((Empreinte $img) -ne $imgAttendu) { Remove-Item -LiteralPath $img -Force; Arret 'le fichier recollé est abîmé. Relance le script.' }
        Ok 'GEARDATA prêt et vérifié'
    }
    Remove-Item -LiteralPath $sums, "$($D):\squashfs.img.sha256" -Force -ErrorAction SilentlyContinue

    # ---------- 6. Réponses pour l'installation automatique ----------
    Titre 'Réponses pour l''installation'
    $texte = "LANGUE=$langue`nCLAVIER=$clavier`nFUSEAU=$fuseau`nUTILISATEUR=$Utilisateur`nNOM=$nomComplet`nMOTDEPASSE=$MotDePasse`n"
    [IO.File]::WriteAllText("$($B):\gearos-auto.txt", $texte, (New-Object Text.UTF8Encoding $false))
    $MotDePasse = $null; $texte = $null
    Ok "compte « $Utilisateur », langue $langue, clavier « $clavier », fuseau $fuseau"
    Info '(le fichier est effacé par l''installation dès qu''elle le lit)'

    # ---------- 7. Démarrage unique sur l'installation ----------
    Titre 'Démarrage sur l''installation de GearOS'
    if ($Test) {
        Info "Test : bcdedit et redémarrage sautés (entrée prévue : partition=$($B): \EFI\BOOT\BOOTX64.EFI)"
        Ok 'tout est prêt'
        return
    }
    $fichierId = "$($B):\gearos-bcd.txt"
    $id = $null
    if (Test-Path -LiteralPath $fichierId) {
        $id = (Get-Content -LiteralPath $fichierId -TotalCount 1).Trim()
        Natif bcdedit.exe @('/enum', $id) | Out-Null
        if ($LASTEXITCODE -ne 0) { $id = $null }
    }
    if (-not $id) {
        $sortieBcd = Natif bcdedit.exe @('/copy', '{bootmgr}', '/d', 'GearOS installation')
        if ($LASTEXITCODE -ne 0 -or $sortieBcd -notmatch '(\{[0-9a-fA-F-]{36}\})') { Arret "bcdedit /copy a échoué : $sortieBcd" }
        $id = $Matches[1]
        Set-Content -LiteralPath $fichierId -Value $id -Encoding Ascii
    }
    $cmds = @(
        @('/set', $id, 'device', "partition=$($B):"),
        @('/set', $id, 'path', '\EFI\BOOT\BOOTX64.EFI'),
        @('/set', '{fwbootmgr}', 'displayorder', $id, '/addlast'),
        @('/set', '{fwbootmgr}', 'bootsequence', $id)
    )
    foreach ($c in $cmds) {
        $o = Natif bcdedit.exe $c
        if ($LASTEXITCODE -ne 0) { Arret "bcdedit $($c -join ' ') a échoué : $o" }
    }
    Ok "entrée « GearOS installation » $id prête pour le prochain démarrage seulement"

    Titre 'Prêt'
    if ($secure -eq $true) {
        Write-Host '   Secure Boot est actif : à la fin de l''installation, un écran BLEU apparaît UNE fois.' -ForegroundColor Yellow
        Write-Host '   Choisis : Enroll MOK > Continue > Yes > mot de passe gearos > Reboot.' -ForegroundColor Yellow
    }
    Write-Host '   La copie de GearOS montre un compteur (Go écrits, minutes). Sur un disque dur, elle peut prendre' -ForegroundColor Cyan
    Write-Host '   plus d''une heure : laisse le PC branché et ne l''éteins pas tant que le compteur avance.' -ForegroundColor Cyan
    Info 'Si le PC revient dans Windows au lieu d''installer GearOS : Paramètres > Système > Récupération >'
    Info 'Démarrage avancé > Redémarrer maintenant > Utiliser un périphérique > GearOS installation.'
    Write-Host ''
    for ($s = 30; $s -gt 0; $s--) {
        Write-Host -NoNewline ("`r   Redémarrage dans {0,2} s (Ctrl+C pour annuler, tu pourras redémarrer toi-même)" -f $s)
        Start-Sleep -Seconds 1
    }
    Write-Host ''
    Restart-Computer -Force
}

try {
    if ($GearOSParams) { Install-GearOS @GearOSParams } else { Install-GearOS }
} catch {
    Write-Host ''
    Write-Host "   $($_.Exception.Message)" -ForegroundColor Red
    Write-Host '   Rien d''autre n''a été changé après ce point. Tu peux relancer la commande.' -ForegroundColor Red
    if ($GearOSParams -and $GearOSParams.Test) { throw }
}
