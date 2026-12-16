# Diagnostic GearOS depuis Windows. Lecture seule, sans droits administrateur requis pour la plupart des données.
# N'affiche aucune clé BitLocker, aucun numéro de série ni aucun nom de compte.
$ErrorActionPreference = 'Stop'
function Section($titre, [scriptblock]$action) {
    Write-Output ""
    Write-Output "=== $titre ==="
    try { & $action } catch { Write-Output "Non disponible : $($_.Exception.GetType().Name)" }
}
Section 'Ordinateur et Windows' {
    Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model, SystemType | Format-List
    Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber | Format-List
}
Section 'Carte graphique' {
    Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion | Format-Table -AutoSize
}
Section 'Secure Boot' { Confirm-SecureBootUEFI }
Section 'Protection du volume Windows' {
    if (-not (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)) { Write-Output 'Non disponible'; return }
    Get-BitLockerVolume -MountPoint $env:SystemDrive | Select-Object MountPoint, ProtectionStatus, VolumeStatus | Format-List
}
Section 'Partitions du disque Windows' {
    $win = Get-Partition -DriveLetter ($env:SystemDrive.TrimEnd(':'))
    Get-Partition -DiskNumber $win.DiskNumber | Sort-Object Offset | Select-Object PartitionNumber, DriveLetter, GptType,
        @{n='TailleGio';e={[math]::Round($_.Size / 1GB, 2)}} | Format-Table -AutoSize
    Get-Volume -FileSystemLabel 'GEARBOOT', 'GEARDATA' -ErrorAction SilentlyContinue |
        Select-Object FileSystemLabel, FileSystem, DriveLetter, HealthStatus | Format-Table -AutoSize
}
Write-Output ""
Write-Output 'Diagnostic terminé. Aucune partition, option de démarrage ou protection n’a été modifiée.'
