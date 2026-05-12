param (
    [string]$exePath
)

if (-Not (Test-Path $exePath)) {
    Write-Error "Executable not found: $exePath"
    exit 1
}

# Create a temporary file for dumpbin output
$tempFile = [System.IO.Path]::GetTempFileName()

# Run dumpbin to list required DLLs and CPU features
& "dumpbin.exe" /dependents /headers $exePath | Out-File -FilePath $tempFile -Encoding ascii

Write-Host "Analyzing $exePath ..."
Write-Host "-----------------------------------------"

# Look for CPU features like AVX, SSE, etc.
$matches = Select-String -Path $tempFile -Pattern "avx|sse|ymm|zmm" -SimpleMatch

if ($matches) {
    Write-Host "CPU feature requirements found in binary:"
    $matches | ForEach-Object { Write-Host " - " $_.Line }
} else {
    Write-Host "No explicit AVX/SSE CPU requirements detected in binary."
}

# Clean up
Remove-Item $tempFile -Force
