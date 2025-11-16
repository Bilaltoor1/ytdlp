# YouTube download helper (PowerShell)

This small helper script uses `yt-dlp` to download a YouTube video (including live recordings) on Windows via PowerShell.

Files added
- `download_youtube.ps1` — PowerShell wrapper that runs `yt-dlp` with sensible defaults and writes output to a specified folder.

Quick usage

1. Open PowerShell in this folder (or provide a full path to the script).
2. Run the script. Examples:

```powershell
# Download the default (embedded) URL to the current folder
.\download_youtube.ps1

# Download a different URL to a chosen folder
.\download_youtube.ps1 -Url 'https://www.youtube.com/watch?v=VIDEO_ID' -OutputDir 'C:\Videos'

# Download only a specific time range (e.g., from 1:30 to 5:45)
.\download_youtube.ps1 -StartTime '00:01:30' -EndTime '00:05:45'

# Download from a specific start time to the end
.\download_youtube.ps1 -StartTime '00:10:00'

# Download from the beginning to a specific end time
.\download_youtube.ps1 -EndTime '00:03:30'

# Combine URL, output folder, and time range
.\download_youtube.ps1 -Url 'https://www.youtube.com/watch?v=VIDEO_ID' -OutputDir 'C:\Videos' -StartTime '00:02:00' -EndTime '00:08:00'

# Specify video quality (e.g., 720p, 1080p, or 'best')
.\download_youtube.ps1 -Url 'https://www.youtube.com/watch?v=VIDEO_ID' -Quality '720p'

# Specify output format (mp4, mkv, webm, etc.)
.\download_youtube.ps1 -Url 'https://www.youtube.com/watch?v=VIDEO_ID' -Format 'mp4'

# Combine quality with time range
.\download_youtube.ps1 -Url 'https://www.youtube.com/watch?v=VIDEO_ID' -StartTime '00:02:00' -EndTime '00:08:00' -Quality '1080p'

# Full example with all options
.\download_youtube.ps1 -Url 'https://www.youtube.com/watch?v=VIDEO_ID' -OutputDir 'C:\Videos' -StartTime '00:01:00' -EndTime '00:05:00' -Quality '720p' -Format 'mp4'
```

Notes
- The script will try to locate `yt-dlp` on your PATH. If it is missing and `python` is available, it will attempt `python -m pip install --upgrade yt-dlp`.
- If you prefer manual installation, see: https://github.com/yt-dlp/yt-dlp#installation
- The script merges best video and audio streams. Output format (mkv, mp4, webm, etc.) can be controlled with `-Format`. Default is 'mkv'.
- For live streams the script uses `--hls-prefer-native` and `--hls-use-mpegts` which generally helps recording live HLS streams more reliably.
- **Time ranges**: Use `-StartTime` and `-EndTime` with format `HH:MM:SS` or `MM:SS` (e.g., `00:01:30` for 1 minute 30 seconds). The script uses yt-dlp's `--download-sections` feature.
  - Only the specified portion of the video will be downloaded, saving bandwidth and time.
  - Times are relative to the video's timeline (not absolute wall-clock time for live streams).
- **Quality**: Use `-Quality` to specify video resolution (e.g., '720p', '1080p'). Defaults to '720'. For time ranges, it selects the best available at or below the specified height.
- **Format**: Use `-Format` to specify output container (e.g., 'mp4', 'mkv', 'webm'). Defaults to 'mkv'. Only applies when downloading full video (not time ranges).

If you want additional options (e.g., record-only-live, automatic trimming, or converting formats), tell me what you need and I can add flags or a more advanced wrapper.
