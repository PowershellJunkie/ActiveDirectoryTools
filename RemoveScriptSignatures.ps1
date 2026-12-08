$FolderPath = Read-Host "Enter full folder path to unsign all powershell scripts in that path"

Get-ChildItem -LiteralPath $FolderPath -Recurse -File |
    Where-Object { $_.Extension -in '.ps1', '.psm1', '.psd1' } |
    ForEach-Object {

        $Content = Get-Content -LiteralPath $_.FullName -Raw

        $NewContent = $Content -replace '(?ms)^# SIG # Begin signature block\r?\n.*?^# SIG # End signature block[ \t]*(?:\r?\n)?', ''

        if ($NewContent -ne $Content) {
            Set-Content -LiteralPath $_.FullName -Value $NewContent -NoNewline
            Write-Host "Signature removed: $($_.FullName)" -ForegroundColor Green
        }
    }
