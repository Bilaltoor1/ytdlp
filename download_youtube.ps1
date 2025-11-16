Param(
    [string]$Url = "https://youtu.be/jVVwYXV22zg?si=kMgP31RlE9eTFTmI",
    [string]$OutputDir = ".",
    [string]$StartTime = "",
    [string]$EndTime = "",
    [string]$Quality = "720",
    [string]$Format = "mkv"
)

function Get-YtDlpCommand {
    # Try to find yt-dlp in PATH first
    $ytdlpCmd = Get-Command yt-dlp -ErrorAction SilentlyContinue
    if ($ytdlpCmd) {
        return @{
            Type = "direct"
            Command = "yt-dlp"
        }
    }

    # Check common user installation paths
    $userScripts = Join-Path $env:APPDATA "Python\Python*\Scripts\yt-dlp.exe"
    $ytdlpExe = Get-Item $userScripts -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($ytdlpExe) {
        Write-Host "Found yt-dlp at: $($ytdlpExe.FullName)" -ForegroundColor Green
        return @{
            Type = "direct"
            Command = $ytdlpExe.FullName
        }
    }

    # Try via Python module
    $python = Get-Command python -ErrorAction SilentlyContinue
    if ($python) {
        Write-Host "yt-dlp not found in PATH. Checking if installed via pip..." -ForegroundColor Yellow
        $testModule = & $python.Source -m yt_dlp --version 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Found yt-dlp as Python module." -ForegroundColor Green
            return @{
                Type = "python"
                Command = $python.Source
            }
        }

        Write-Host "Installing yt-dlp via pip..." -ForegroundColor Yellow
        & $python.Source -m pip install --upgrade yt-dlp
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Failed to install yt-dlp via pip. Please install yt-dlp manually: https://github.com/yt-dlp/yt-dlp#installation"
            exit 1
        }
        Write-Host "yt-dlp installed successfully." -ForegroundColor Green
        
        # Check again for the executable in user scripts
        $ytdlpExe = Get-Item $userScripts -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($ytdlpExe) {
            return @{
                Type = "direct"
                Command = $ytdlpExe.FullName
            }
        }
        
        return @{
            Type = "python"
            Command = $python.Source
        }
    } else {
        Write-Error "Python not found. Please install yt-dlp manually: https://github.com/yt-dlp/yt-dlp#installation"
        exit 1
    }
}

try {
    $ytdlpInfo = Get-YtDlpCommand
} catch {
    Write-Error "Pre-check failed: $_"
    exit 1
}

function Get-FormatSpec {
    param([string]$quality, [bool]$useTimeRange)
    
    if ($quality -eq "best") {
        if ($useTimeRange) {
            return "best"
        } else {
            return "bestvideo+bestaudio/best"
        }
    }
    
    # Extract height from quality (e.g., "720p" -> 720 or "720" -> 720)
    $height = $quality -replace 'p$', ''
    if ($height -notmatch '^\d+$') {
        Write-Warning "Invalid quality '$quality', using 'best'"
        if ($useTimeRange) {
            return "best"
        } else {
            return "bestvideo+bestaudio/best"
        }
    }
    
    if ($useTimeRange) {
        return "best[height<=$height]"
    } else {
        return "bestvideo[height<=$height]+bestaudio/best[height<=$height]"
    }
}

try {
    $resolvedOut = Resolve-Path -Path $OutputDir -ErrorAction SilentlyContinue
    if (-not $resolvedOut) {
        New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
        $resolvedOut = Resolve-Path -Path $OutputDir
    }
    
    # Determine if we're using time ranges
    $useTimeRange = $false
    if ($StartTime -or $EndTime) {
        $useTimeRange = $true
    }
    
    # Set output template. When using time ranges we add extra placeholders to avoid 'fixed output name' conflicts.
    if ($useTimeRange) {
        # section_number + autonumber + format_id ensure uniqueness if yt-dlp decides to split/represent multiple components
        $OutTemplate = [System.IO.Path]::Combine($resolvedOut.Path, "%(uploader)s - %(title)s [%(id)s] [sec%(section_number)s][%(autonumber)s][%(format_id)s].%(ext)s")
    } else {
        $OutTemplate = [System.IO.Path]::Combine($resolvedOut.Path, "%(uploader)s - %(title)s [%(id)s].%(ext)s")
    }

    # Choose format – for time-ranged cuts prefer 'best' to avoid separate video/audio downloads triggering fixed name error
    if ($useTimeRange) {
        $formatSpec = Get-FormatSpec -quality $Quality -useTimeRange $true
    } else {
        $formatSpec = Get-FormatSpec -quality $Quality -useTimeRange $false
    }

    $ytdlpArgs = @(
        '-f', $formatSpec,
        '--no-mtime',
        '--output', $OutTemplate,
        '--continue',
        '--no-playlist',
        '--retries', '10',
        '--fragment-retries', '10'
    )

    # Only add merge-output-format when using separate video/audio streams
    if (-not $useTimeRange) {
        $ytdlpArgs += @('--merge-output-format', $Format, '--hls-prefer-native', '--hls-use-mpegts')
    } else {
        # HLS flags still helpful—retain them
        $ytdlpArgs += @('--hls-prefer-native', '--hls-use-mpegts')
    }

    # Add time range if specified
    if ($useTimeRange) {
        $rangeSpec = ""
        if ($StartTime -and $EndTime) {
            $rangeSpec = "*$StartTime-$EndTime"
        } elseif ($StartTime) {
            $rangeSpec = "*$StartTime-inf"
        } elseif ($EndTime) {
            $rangeSpec = "*0-$EndTime"
        }
        
        if ($rangeSpec) {
            $ytdlpArgs += '--download-sections'
            $ytdlpArgs += $rangeSpec
            $ytdlpArgs += '--force-keyframes-at-cuts'
            Write-Host "Time range: $rangeSpec" -ForegroundColor Cyan
        }
    }

    Write-Host "Starting yt-dlp..." -ForegroundColor Cyan
    Write-Host "Output directory: $($resolvedOut.Path)" -ForegroundColor Cyan
    Write-Host "URL: $Url" -ForegroundColor Cyan

    # Build command based on how yt-dlp is available; use call operator to preserve quoting for spaces
    if ($ytdlpInfo.Type -eq "python") {
        $allArgs = @('-m', 'yt_dlp') + $ytdlpArgs + @($Url)
        & $ytdlpInfo.Command @allArgs
    } else {
        & $ytdlpInfo.Command @($ytdlpArgs + @($Url))
    }

    $exit = $LASTEXITCODE

    if ($exit -eq 0) {
        Write-Host "Download finished successfully." -ForegroundColor Green
        exit 0
    } else {
        Write-Error "yt-dlp exited with code $exit. See console output above for details."
        exit $exit
    }
} catch {
    Write-Error "Error running yt-dlp: $_"
    exit 1
}
