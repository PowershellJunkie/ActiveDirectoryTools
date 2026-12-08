# ==========================================
# PowerShell Bulk Code Signing
# Windows PowerShell 5.1 Compatible
# ==========================================

# CONFIGURATION
$FolderPath = Read-Host "Enter full file path"
$IncludeSubfolders = $true

# Optional: Specify certificate thumbprint
# Leave blank to automatically find a valid Code Signing certificate
$CertificateThumbprint = "<your certificate thumbprint>"

# ==========================================
# FIND CODE SIGNING CERTIFICATE
# ==========================================

$CodeSigningOID = "1.3.6.1.5.5.7.3.3"

$Certificates = Get-ChildItem Cert:\CurrentUser\My |
    Where-Object {
        $_.HasPrivateKey -and
        $_.NotBefore -le (Get-Date) -and
        $_.NotAfter -gt (Get-Date) -and
        ($_.EnhancedKeyUsageList.ObjectId -contains $CodeSigningOID)
    }

if ($CertificateThumbprint) {

    $Certificate = $Certificates |
        Where-Object {
            $_.Thumbprint -eq $CertificateThumbprint
        } |
        Select-Object -First 1

}
else {

    $Certificate = $Certificates |
        Sort-Object NotAfter -Descending |
        Select-Object -First 1

}

if (-not $Certificate) {
    throw "No valid Code Signing certificate with a private key was found."
}

Write-Host "Using Certificate:" -ForegroundColor Cyan
Write-Host "Subject: $($Certificate.Subject)"
Write-Host "Thumbprint: $($Certificate.Thumbprint)"
Write-Host "Expires: $($Certificate.NotAfter)"
Write-Host ""

# ==========================================
# FIND POWERSHELL FILES
# ==========================================

if (-not (Test-Path -LiteralPath $FolderPath -PathType Container)) {
    throw "Folder does not exist: $FolderPath"
}

$Extensions = @(".ps1", ".psm1", ".psd1")

$Files = Get-ChildItem -LiteralPath $FolderPath -File `
    -Recurse:$IncludeSubfolders |
    Where-Object {
        $Extensions -contains $_.Extension.ToLowerInvariant()
    }

if (-not $Files) {
    Write-Warning "No PowerShell scripts found."
    return
}

Write-Host "Found $($Files.Count) PowerShell files." -ForegroundColor Cyan
Write-Host ""

# ==========================================
# SIGN FILES
# ==========================================

$Results = foreach ($File in $Files) {

    Write-Host "Signing: $($File.FullName)" -ForegroundColor Yellow

    try {

        $Signature = Set-AuthenticodeSignature `
            -LiteralPath $File.FullName `
            -Certificate $Certificate `
            -HashAlgorithm SHA256 `
            -ErrorAction Stop

        if ($Signature.Status -eq "Valid") {

            Write-Host "SUCCESS" -ForegroundColor Green

            [PSCustomObject]@{
                File   = $File.FullName
                Status = "Success"
                Detail = $Signature.StatusMessage
            }

        }
        else {

            Write-Host "FAILED: $($Signature.StatusMessage)" -ForegroundColor Red

            [PSCustomObject]@{
                File   = $File.FullName
                Status = "Failed"
                Detail = $Signature.StatusMessage
            }

        }

    }
    catch {

        Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red

        [PSCustomObject]@{
            File   = $File.FullName
            Status = "Error"
            Detail = $_.Exception.Message
        }

    }

}

# ==========================================
# SUMMARY
# ==========================================

Write-Host ""
Write-Host "========== SIGNING SUMMARY ==========" -ForegroundColor Cyan

$Results | Format-Table -AutoSize

Write-Host ""
Write-Host "Total Files: $(@($Results).Count)"
Write-Host "Successful: $(@($Results | Where-Object Status -eq 'Success').Count)"
Write-Host "Failed: $(@($Results | Where-Object Status -ne 'Success').Count)"
