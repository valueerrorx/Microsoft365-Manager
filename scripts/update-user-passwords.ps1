# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) Mag. Thomas Michael Weissel <valueerror@gmail.com>

# Erstellt oder aktualisiert Benutzer basierend auf einer CSV-Datei und weist Lizenzen zu.

param(
    [Parameter(Mandatory = $false)]
    [string]$CSVPath = $env:CSV_PATH,

    [Parameter(Mandatory = $false)]
    [ValidateSet('givenFirst','surnameFirst')]
    [string]$UpnOrder = 'givenFirst',

    # SKU der Lizenz, die neuen Benutzern zugewiesen wird (leer = keine Lizenz).
    [Parameter(Mandatory = $false)]
    [string]$LicenseSkuId = '',

    # Aktive Domain aus der UI; leer = Default-Domain des Tenants ermitteln.
    [Parameter(Mandatory = $false)]
    [string]$TenantDomain = '',

    # Bestehende Benutzer: Abteilung/Position aus CSV übernehmen (sonst übersprungen).
    [switch]$UpdateDepartment,

    # Bestehende Benutzer: Anzeigename "Nachname Vorname" neu setzen.
    [switch]$UpdateDisplayName,

    # Zielfeld für CSV-Spalte ID (Schülerkennzahl/bPK-BF): PostalCode (Vorgabe BMB/Bildungsportal) oder JobTitle; leer = nicht setzen. Neu + bestehend.
    [Parameter(Mandatory = $false)]
    [ValidateSet('', 'PostalCode', 'JobTitle')]
    [string]$IdTarget = '',

    # Nicht vorhandene Benutzer nicht anlegen (nur aktualisieren).
    [switch]$SkipCreate,

    # Gruppen-IDs (kommagetrennt): neue/aktualisierte Benutzer werden Mitglied.
    [Parameter(Mandatory = $false)]
    [string]$GroupIds = ''
)

# Unterdrücke Welcome-Message und Telemetrie
$PSDefaultParameterValues['Out-Default:OutVariable'] = $null
$ErrorActionPreference = 'Continue'

# Falls CSVPath leer ist, verwende Umgebungsvariable
if ([string]::IsNullOrWhiteSpace($CSVPath) -and $env:CSV_PATH) {
    $CSVPath = $env:CSV_PATH
}

try {
    $CSVFilePath = (Resolve-Path -Path $CSVPath -ErrorAction Stop).Path
} catch {
    Write-Error "CSV-Pfad ungültig: $CSVPath"
    return
}

if (-not (Test-Path -Path $CSVFilePath)) {
    Write-Error "CSV-Datei nicht gefunden unter: $($CSVFilePath)"
    return
}

$__ms365ConnRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
. (Join-Path $__ms365ConnRoot 'Mg365-GraphModules.ps1')
Ensure-Mg365GraphModule -Name 'Microsoft.Graph.Users'
Ensure-Mg365GraphModule -Name 'Microsoft.Graph.Users.Actions'
Ensure-Mg365GraphModule -Name 'Microsoft.Graph.Identity.DirectoryManagement'

. (Join-Path $__ms365ConnRoot 'Connect-Mg365App.ps1')
Connect-Mg365App

# Tenant-Domain: bevorzugt die in der UI angezeigte aktive Domain, damit UPN-Vorschau
# und tatsaechlich angelegter UPN nicht auseinanderlaufen.
$tenantDomain = $TenantDomain.Trim()
if ($tenantDomain) {
    Write-Host "Tenant-Domain aus UI: $tenantDomain" -ForegroundColor Cyan
}
try {
    if (-not $tenantDomain) {
        $org = Get-MgOrganization -Top 1
        $tenantDomain = $org.VerifiedDomains | Where-Object { $_.IsDefault -eq $true } | Select-Object -ExpandProperty Name
        if (-not $tenantDomain) {
            $tenantDomain = $org.VerifiedDomains[0].Name
        }
        Write-Host "Tenant-Domain ermittelt: $tenantDomain" -ForegroundColor Cyan
    }
} catch {
    Write-Error "Konnte Tenant-Domain nicht ermitteln: $($_.Exception.Message)"
    return
}

# Lizenz kommt aus der UI-Auswahl (-LicenseSkuId); leer = keine Lizenzzuweisung.
$licenseSkuId = $LicenseSkuId.Trim()
if ([string]::IsNullOrWhiteSpace($licenseSkuId)) {
    $licenseSkuId = $null
    Write-Host "Keine Lizenz ausgewaehlt - Benutzer werden ohne Lizenz angelegt." -ForegroundColor Yellow
}

# Funktion: Normalisiere String für UPN (lowercase, alle Sonderzeichen ersetzen)
function Normalize-ForUPN {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return '' }
    
    # Ersetze zuerst alle Sonderzeichen (auch Großbuchstaben-Varianten)
    # Deutsche Umlaute
    $Text = $Text -replace '[äÄ]', 'ae'
    $Text = $Text -replace '[öÖ]', 'oe'
    $Text = $Text -replace '[üÜ]', 'ue'
    $Text = $Text -replace '[ß]', 'ss'
    # Französische/Italienische Akzente
    $Text = $Text -replace '[àáâãÀÁÂÃ]', 'a'
    $Text = $Text -replace '[èéêëÈÉÊË]', 'e'
    $Text = $Text -replace '[ìíîïÌÍÎÏ]', 'i'
    $Text = $Text -replace '[òóôõÒÓÔÕ]', 'o'
    $Text = $Text -replace '[ùúûÙÚÛ]', 'u'
    $Text = $Text -replace '[ýÿÝŸ]', 'y'
    $Text = $Text -replace '[çÇ]', 'c'
    $Text = $Text -replace '[ñÑ]', 'n'
    
    # Dann zu lowercase konvertieren
    $Text = $Text.ToLower()
    
    # Zum Schluss alle verbleibenden Sonderzeichen entfernen (außer a-z, 0-9, Punkt)
    $Text = $Text -replace '[^a-z0-9\.]', ''
    
    return $Text
}

# Schuljahr-Stempel fürs Büro (ab September neues Schuljahr): z.B. "SJ 2026/27".
# Markiert jeden Benutzer der Import-CSV; wer ihn nicht bekommt, war nicht in der Liste (Abgänger).
$__now = Get-Date
$__syStart = if ($__now.Month -ge 9) { $__now.Year } else { $__now.Year - 1 }
$schoolYearOffice = "SJ $__syStart/$((($__syStart + 1) % 100).ToString('00'))"
Write-Host "Büro-Stempel (wenn CSV kein Büro hat): $schoolYearOffice" -ForegroundColor Cyan

$groupIdList = @($GroupIds -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })

# Benutzer den gewählten Gruppen hinzufügen; "bereits Mitglied" zählt nicht als Fehler. Gibt Fehlertext oder '' zurück.
function Add-UserToGroups {
    param([string]$UserId, [string]$UPN)
    $errors = @()
    foreach ($gid in $groupIdList) {
        try {
            $payload = @{ "@odata.id" = "https://graph.microsoft.com/v1.0/directoryObjects/$UserId" }
            Invoke-MgGraphRequest -Method POST -Uri "/v1.0/groups/$gid/members/`$ref" -Body $payload -ErrorAction Stop
            Write-Host "Gruppe hinzugefügt: $UPN -> $gid" -ForegroundColor Green
        } catch {
            $raw = "$($_.Exception.Message)"
            if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $raw += " $($_.ErrorDetails.Message)" }
            if ($raw.ToLowerInvariant().Contains('already exist')) { continue }
            Write-Host "FEHLER bei Gruppe $gid für ${UPN}: $raw" -ForegroundColor Red
            $errors += "Gruppe ${gid}: $raw"
        }
    }
    return ($errors -join '; ')
}

# Stelle sicher, dass CSV als UTF-8 gelesen wird
$Utf8Encoding = [System.Text.Encoding]::UTF8
$csvContent = Get-Content -Path $CSVFilePath -Raw -Encoding UTF8
# Entferne BOM falls vorhanden
if ($csvContent.StartsWith([char]0xFEFF)) {
    $csvContent = $csvContent.Substring(1)
}
# Konvertiere zu CSV-Objekt
$csvData = $csvContent | ConvertFrom-Csv -Delimiter ';'

$failedUsers = @()

foreach ($row in $csvData) {
    $Vorname = "$($row.Vorname)".Trim()
    $Nachname = "$($row.Nachname)".Trim()
    $Abteilung = "$($row.Abteilung)".Trim()
    $JobTitle = "$($row.Position)".Trim()
    $OfficeLocation = "$($row.'Büro')".Trim()
    if ([string]::IsNullOrWhiteSpace($OfficeLocation)) { $OfficeLocation = "$($row.Buero)".Trim() }
    if ([string]::IsNullOrWhiteSpace($OfficeLocation)) { $OfficeLocation = "$($row.OfficeLocation)".Trim() }
    $Password = "$($row.NewPassword)".Trim()
    $IdValue = if ($IdTarget) { "$($row.ID)".Trim() } else { '' }
    
    # Verwende bereits normalisierte Werte aus CSV, falls vorhanden
    $VornameNormalized = "$($row.VornameNormalized)".Trim()
    $NachnameNormalized = "$($row.NachnameNormalized)".Trim()
    
    # Falls normalisierte Werte nicht vorhanden, normalisiere selbst (für Rückwärtskompatibilität)
    if ([string]::IsNullOrWhiteSpace($VornameNormalized)) {
        $VornameNormalized = Normalize-ForUPN $Vorname
    }
    if ([string]::IsNullOrWhiteSpace($NachnameNormalized)) {
        $NachnameNormalized = Normalize-ForUPN $Nachname
    }
    
    $RawValue = "$($row.ForceChange)".Trim()
    $ForceChange = switch ($RawValue) {
        "1" { $true }
        default { $false }
    }

    # Validiere erforderliche Felder
    if ([string]::IsNullOrWhiteSpace($Vorname) -or [string]::IsNullOrWhiteSpace($Nachname)) {
        Write-Host "FEHLER: Vorname oder Nachname fehlt für: $Vorname $Nachname" -ForegroundColor Red
        continue
    }

    # Build UserPrincipalName from normalized parts; order comes from -UpnOrder (default givenFirst).
    if ($UpnOrder -eq 'surnameFirst') {
        $UPN = "$NachnameNormalized.$VornameNormalized@$tenantDomain"
    } else {
        $UPN = "$VornameNormalized.$NachnameNormalized@$tenantDomain"
    }
    
    # Generiere DisplayName: "Nachname Vorname"
    $DisplayName = "$Nachname $Vorname"

    Write-Host "Verarbeite Benutzer: $DisplayName ($UPN)"

    $PasswordProfile = @{
        'Password' = $Password
        'ForceChangePasswordNextSignIn' = $ForceChange
    }

    # Prüfe ob Benutzer existiert
    $existingUser = $null
    try {
        $existingUser = Get-MgUser -UserId $UPN -ErrorAction SilentlyContinue
    } catch {
        # Benutzer existiert nicht
    }

    if ($null -eq $existingUser -and $SkipCreate) {
        Write-Host "Benutzer existiert nicht, übersprungen (nur aktualisieren): $UPN" -ForegroundColor Yellow
        continue
    } elseif ($null -eq $existingUser) {
        if ([string]::IsNullOrWhiteSpace($Password)) {
            Write-Host "FEHLER: Passwort fehlt für neuen Benutzer ${UPN}" -ForegroundColor Red
            Write-Host "###USER_FAIL###$UPN###Passwort fehlt"
            $failedUsers += $UPN
            continue
        }

        # Benutzer erstellen
        Write-Host "Benutzer existiert nicht, wird erstellt..." -ForegroundColor Yellow
        
        # MailNickname ist der Teil vor dem @ im UPN
        $mailNickname = $UPN.Split('@')[0]
        
        $newUserParams = @{
            'UserPrincipalName' = $UPN
            'DisplayName' = $DisplayName
            'GivenName' = $Vorname
            'Surname' = $Nachname
            'MailNickname' = $mailNickname
            'PasswordProfile' = $PasswordProfile
            'AccountEnabled' = $true
        }
        
        if (-not [string]::IsNullOrWhiteSpace($Abteilung)) {
            $newUserParams['Department'] = $Abteilung
        }
        if (-not [string]::IsNullOrWhiteSpace($JobTitle)) { $newUserParams['JobTitle'] = $JobTitle }
        if (-not [string]::IsNullOrWhiteSpace($IdValue)) { $newUserParams[$IdTarget] = $IdValue }
        $newUserParams['OfficeLocation'] = if ([string]::IsNullOrWhiteSpace($OfficeLocation)) { $schoolYearOffice } else { $OfficeLocation }

        try {
            $newUser = New-MgUser @newUserParams
            if ($null -ne $newUser) {
                Write-Host "Benutzer erfolgreich erstellt: $UPN" -ForegroundColor Green

                # UsageLocation muss gesetzt sein bevor Lizenzen zugewiesen werden können
                # Verwende Österreich als Standard (AT)
                try {
                    Update-MgUser -UserId $UPN -UsageLocation "AT"
                } catch {
                    Write-Host "Warnung: UsageLocation konnte nicht gesetzt werden, versuche trotzdem Lizenz zuzuweisen..." -ForegroundColor Yellow
                }

                # Kurze Pause, damit der Benutzer vollständig im System erstellt wird
                Start-Sleep -Seconds 2

                if ($groupIdList.Count -gt 0) {
                    $groupErr = Add-UserToGroups -UserId $newUser.Id -UPN $UPN
                    if ($groupErr) {
                        Write-Host "###USER_FAIL###$UPN###$groupErr"
                        $failedUsers += $UPN
                    }
                }

                # Lizenz zuweisen (SKU aus der UI-Auswahl)
                if ($null -ne $licenseSkuId) {
                    try {
                        # Versuche zuerst Set-MgUserLicense (falls verfügbar)
                        if (Get-Command Set-MgUserLicense -ErrorAction SilentlyContinue) {
                            Set-MgUserLicense -UserId $UPN -AddLicenses @(@{SkuId = $licenseSkuId}) -RemoveLicenses @()
                            Write-Host "Lizenz zugewiesen: $licenseSkuId" -ForegroundColor Green
                        } else {
                            # Fallback: Direkte REST API
                            $body = @{
                                addLicenses = @(
                                    @{
                                        skuId = $licenseSkuId
                                    }
                                )
                                removeLicenses = @()
                            }
                            $jsonBody = $body | ConvertTo-Json -Depth 10
                            
                            $uri = "https://graph.microsoft.com/v1.0/users/$($newUser.Id)/assignLicense"
                            $response = Invoke-MgGraphRequest -Method POST -Uri $uri -Body $jsonBody -ContentType "application/json" -ErrorAction Stop
                            Write-Host "Lizenz zugewiesen: $licenseSkuId" -ForegroundColor Green
                        }
                    } catch {
                        $errorMessage = $_.Exception.Message
                        # Versuche detaillierte Fehlermeldung aus Response zu extrahieren
                        if ($_.ErrorDetails) {
                            try {
                                $errorDetails = $_.ErrorDetails.Message | ConvertFrom-Json
                                if ($errorDetails.error) {
                                    $errorMessage = "$($errorDetails.error.message) (Code: $($errorDetails.error.code))"
                                }
                            } catch {}
                        }
                        # Falls ErrorDetails nicht verfügbar, versuche aus Exception zu extrahieren
                        if ($_.Exception.Response) {
                            try {
                                $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
                                $responseBody = $reader.ReadToEnd()
                                $errorObj = $responseBody | ConvertFrom-Json
                                if ($errorObj.error.message) {
                                    $errorMessage = "$($errorObj.error.message) (Code: $($errorObj.error.code))"
                                }
                            } catch {}
                        }
                        Write-Host "FEHLER bei Lizenzzuweisung für ${UPN}: $errorMessage" -ForegroundColor Red
                        Write-Host "SKU ID: $licenseSkuId" -ForegroundColor Yellow
                        Write-Host "###USER_FAIL###$UPN###$errorMessage"
                        $failedUsers += $UPN
                        continue
                    }
                } else {
                    Write-Host "Keine Lizenz zugewiesen (keine ausgewaehlt)." -ForegroundColor Yellow
                }
            } else {
                Write-Host "FEHLER: Benutzer konnte nicht erstellt werden (keine Antwort von API)" -ForegroundColor Red
                Write-Host "###USER_FAIL###$UPN###Benutzer konnte nicht erstellt werden"
                $failedUsers += $UPN
                continue
            }
        } catch {
            $msg = $_.Exception.Message
            Write-Host "FEHLER beim Erstellen des Benutzers ${UPN}: $msg" -ForegroundColor Red
            Write-Host "###USER_FAIL###$UPN###$msg"
            $failedUsers += $UPN
            continue
        }
    } else {
        # Bestehender Benutzer: nur Abteilung/Anzeigename (optional) + Schuljahr-Stempel im Büro (nie Passwort/Lizenz).
        $updateMode = ($UpdateDepartment -and -not [string]::IsNullOrWhiteSpace("$Abteilung$JobTitle")) -or $UpdateDisplayName
        $updateParams = @{}
        if ($UpdateDepartment -and -not [string]::IsNullOrWhiteSpace($Abteilung)) { $updateParams['Department'] = $Abteilung }
        if ($UpdateDepartment -and -not [string]::IsNullOrWhiteSpace($JobTitle)) { $updateParams['JobTitle'] = $JobTitle }
        if ($UpdateDisplayName) { $updateParams['DisplayName'] = $DisplayName }
        if ([string]::IsNullOrWhiteSpace($OfficeLocation)) { $updateParams['OfficeLocation'] = $schoolYearOffice }
        if (-not [string]::IsNullOrWhiteSpace($IdValue)) { $updateParams[$IdTarget] = $IdValue }
        if ($updateParams.Count -eq 0) {
            Write-Host "Benutzer existiert bereits, übersprungen: $UPN" -ForegroundColor Yellow
            continue
        }
        try {
            Update-MgUser -UserId $existingUser.Id @updateParams -ErrorAction Stop
            Write-Host "Benutzer existiert bereits, aktualisiert: $UPN ($($updateParams.Keys -join ', '))" -ForegroundColor Green
            if ($updateMode -and $groupIdList.Count -gt 0) {
                $groupErr = Add-UserToGroups -UserId $existingUser.Id -UPN $UPN
                if ($groupErr) {
                    Write-Host "###USER_FAIL###$UPN###$groupErr"
                    $failedUsers += $UPN
                }
            }
        } catch {
            $msg = $_.Exception.Message
            Write-Host "FEHLER beim Aktualisieren für ${UPN}: $msg" -ForegroundColor Red
            Write-Host "###USER_FAIL###$UPN###$msg"
            $failedUsers += $UPN
        }
        continue
    }
}

if ($failedUsers.Count -gt 0) {
    Write-Host "FEHLER: $($failedUsers.Count) Benutzer fehlgeschlagen" -ForegroundColor Red
    exit 1
}
