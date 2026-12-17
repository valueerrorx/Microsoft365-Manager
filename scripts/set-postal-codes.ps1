# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) Mag. Thomas Michael Weissel <valueerror@gmail.com>

# Sets per-user postalCode (BMB Bildungsportal: bPK-BF) via Microsoft Graph $batch (max 20 PATCHes per request)
param(
    [Parameter(Mandatory = $true)]
    [string]$MappingsPath
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

$__mg365ScriptsRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
. (Join-Path $__mg365ScriptsRoot 'Mg365-GraphModules.ps1')

function Write-JsonResult {
    param([hashtable]$Payload, [int]$ExitCode = 0)
    $json = $Payload | ConvertTo-Json -Depth 6 -Compress
    Write-Output "###JSON_START###"
    Write-Output $json
    Write-Output "###JSON_END###"
    exit $ExitCode
}

Ensure-Module "Microsoft.Graph.Users"

$__ms365ConnRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
. (Join-Path $__ms365ConnRoot 'Connect-Mg365App.ps1')
Write-Host "Verbinde mit Microsoft Graph..."
try {
    Connect-Mg365App -ErrorAction Stop
} catch {
    Write-JsonResult @{
        status      = "error"
        message     = "Verbindung fehlgeschlagen: $($_.Exception.Message)"
        updated     = 0
        failed      = 0
        updatedUpns = @()
        errors      = @()
    } 1
}

if (-not (Test-Path -LiteralPath $MappingsPath)) {
    Write-JsonResult @{
        status      = "error"
        message     = "Mappings-Datei nicht gefunden: $MappingsPath"
        updated     = 0
        failed      = 0
        updatedUpns = @()
        errors      = @()
    } 1
}

try {
    $raw = Get-Content -LiteralPath $MappingsPath -Raw -Encoding UTF8
    $parsed = $raw | ConvertFrom-Json
} catch {
    Write-JsonResult @{
        status      = "error"
        message     = "Mappings JSON ungueltig: $($_.Exception.Message)"
        updated     = 0
        failed      = 0
        updatedUpns = @()
        errors      = @()
    } 1
}

$mappingList = @($parsed) | ForEach-Object {
    $upn = [string]$_.upn
    $code = [string]$_.postalCode
    if (-not [string]::IsNullOrWhiteSpace($upn) -and -not [string]::IsNullOrWhiteSpace($code)) {
        @{ upn = $upn.Trim(); postalCode = $code.Trim() }
    }
} | Where-Object { $_ }

if ($mappingList.Count -eq 0) {
    Write-JsonResult @{
        status      = "error"
        message     = "Keine gueltigen Mappings"
        updated     = 0
        failed      = 0
        updatedUpns = @()
        errors      = @()
    } 1
}

$updatedUpns = New-Object System.Collections.Generic.List[string]
$errorItems = New-Object System.Collections.Generic.List[hashtable]
$batchSize = 20

Write-Host "Setze individuelle Postleitzahl fuer $($mappingList.Count) Benutzer (Graph Batch)..."

for ($offset = 0; $offset -lt $mappingList.Count; $offset += $batchSize) {
    $chunk = @($mappingList[$offset..([Math]::Min($offset + $batchSize - 1, $mappingList.Count - 1))])
    $idToUpn = @{}
    $requests = New-Object System.Collections.Generic.List[hashtable]

    for ($i = 0; $i -lt $chunk.Count; $i++) {
        $item = $chunk[$i]
        $upn = $item.upn
        $reqId = "$i"
        $idToUpn[$reqId] = $upn
        $encoded = [uri]::EscapeDataString($upn)
        $requests.Add(@{
            id      = $reqId
            method  = "PATCH"
            url     = "/users/$encoded"
            headers = @{ "Content-Type" = "application/json" }
            body    = @{ postalCode = $item.postalCode }
        })
    }

    try {
        $resp = Invoke-MgGraphRequest -Method POST -Uri '/v1.0/$batch' -Body @{ requests = @($requests) } -ErrorAction Stop
        $seenIds = @{}
        foreach ($r in @($resp.responses)) {
            $seenIds[$r.id] = $true
            $upn = $idToUpn[[string]$r.id]
            if (-not $upn) { continue }
            $statusCode = [int]$r.status
            if ($statusCode -ge 200 -and $statusCode -lt 300) {
                $updatedUpns.Add($upn)
                Write-Host "PLZ gesetzt: $upn"
            } else {
                $msg = "HTTP $statusCode"
                if ($r.body -and $r.body.error -and $r.body.error.message) {
                    $msg = [string]$r.body.error.message
                }
                $errorItems.Add(@{ upn = $upn; message = $msg })
                Write-Host "FEHLER ($upn): $msg"
            }
        }
        foreach ($reqId in $idToUpn.Keys) {
            if (-not $seenIds.ContainsKey($reqId)) {
                $upn = $idToUpn[$reqId]
                $errorItems.Add(@{ upn = $upn; message = "Keine Batch-Antwort" })
                Write-Host "FEHLER ($upn): Keine Batch-Antwort"
            }
        }
    } catch {
        $batchErr = $_.Exception.Message
        if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $batchErr += " $($_.ErrorDetails.Message)" }
        foreach ($item in $chunk) {
            $errorItems.Add(@{ upn = $item.upn; message = $batchErr })
            Write-Host "FEHLER ($($item.upn)): $batchErr"
        }
    }
}

$updated = $updatedUpns.Count
$failed = $errorItems.Count
$status = if ($failed -gt 0 -and $updated -gt 0) { "partial" } elseif ($failed -gt 0) { "error" } else { "ok" }
$message = "PLZ gesetzt: $updated, fehlgeschlagen: $failed"

Write-JsonResult @{
    status      = $status
    message     = $message
    updated     = $updated
    failed      = $failed
    updatedUpns = @($updatedUpns)
    errors      = @($errorItems)
} 0
