[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$token = Read-Host "Enter your Vercel Token"
$deploymentId = Read-Host "Enter Deployment ID (dpl_...)"
$outDir = Join-Path $PSScriptRoot "recovered-project"

if ([string]::IsNullOrWhiteSpace($token) -or [string]::IsNullOrWhiteSpace($deploymentId)) {
    Write-Error "Token and Deployment ID are required."
    exit 1
}

$headers = @{ Authorization = "Bearer $token" }

Write-Host "Fetching file tree from Vercel..." -ForegroundColor Cyan
$files = Invoke-RestMethod -Uri "https://api.vercel.com/v6/deployments/$deploymentId/files" -Headers $headers

function Download-Tree {
    param(
        $nodes,
        [string]$basePath
    )

    foreach ($node in $nodes) {
        $target = Join-Path $basePath $node.name
        if ($node.type -eq "directory") {
            New-Item -ItemType Directory -Force -Path $target | Out-Null
            if ($node.children) {
                Download-Tree -nodes $node.children -basePath $target
            }
        }
        elseif ($node.type -eq "file" -and $node.uid) {
            $parentDir = Split-Path $target -Parent
            New-Item -ItemType Directory -Force -Path $parentDir | Out-Null
            $url = "https://api.vercel.com/v7/deployments/$deploymentId/files/$($node.uid)"
            $res = Invoke-RestMethod -Uri $url -Headers $headers
            if ($res.data) {
                $bytes = [System.Convert]::FromBase64String($res.data)
                [System.IO.File]::WriteAllBytes($target, $bytes)
                Write-Host "Saved: $target" -ForegroundColor Green
            }
        }
    }
}

New-Item -ItemType Directory -Force -Path $outDir | Out-Null
Download-Tree -nodes $files -basePath $outDir
Write-Host "`nDone! Recovered files saved to: $outDir" -ForegroundColor Yellow
