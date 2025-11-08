# PowerShell script to apply CORS configuration to Firebase Storage
Write-Host "Applying CORS configuration to Firebase Storage bucket..." -ForegroundColor Green
Write-Host ""

# Check if gsutil is available
try {
    $gsutilPath = Get-Command gsutil -ErrorAction Stop
    Write-Host "✅ gsutil found at: $($gsutilPath.Source)" -ForegroundColor Green
} catch {
    Write-Host "❌ ERROR: gsutil is not installed or not in PATH" -ForegroundColor Red
    Write-Host "Please install Google Cloud SDK first: https://cloud.google.com/sdk/docs/install" -ForegroundColor Yellow
    Write-Host ""
    Read-Host "Press Enter to exit"
    exit 1
}

# Apply CORS configuration
Write-Host "Applying CORS configuration to bantaybaha-a979c.firebasestorage.app..." -ForegroundColor Yellow
try {
    & gsutil cors set cors.json gs://bantaybaha-a979c.firebasestorage.app
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host ""
        Write-Host "✅ CORS configuration applied successfully!" -ForegroundColor Green
        Write-Host "Your Firebase Storage bucket now allows cross-origin requests." -ForegroundColor Green
        Write-Host ""
    } else {
        Write-Host ""
        Write-Host "❌ Failed to apply CORS configuration." -ForegroundColor Red
        Write-Host "Please check your Google Cloud credentials and try again." -ForegroundColor Yellow
        Write-Host ""
    }
} catch {
    Write-Host "❌ Error executing gsutil command: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host "Press any key to continue..."
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
