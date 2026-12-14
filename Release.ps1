$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression

$toc = 'GoldTimer.toc'
$lines = Get-Content -LiteralPath (Join-Path $PSScriptRoot $toc) -Encoding UTF8
$versionLine = $lines | Where-Object { $_ -match '^## Version:' }
if ($versionLine -notmatch '^## Version:\s*([\w.-]+)\s*$') {
    throw "Missing or invalid version in $toc"
}
$outputPath = Join-Path $PSScriptRoot "GoldTimer-$($Matches[1]).zip"

$files = @($toc)
foreach ($line in $lines) {
    $path = $line.Trim()
    if (!$path -or $path.StartsWith('#')) { continue }
    if ($path -notmatch '^(?:[\w-]+[\\/])*[\w-]+\.lua$') {
        throw "Unsupported file in $toc - $path"
    }
    $files += $path.Replace('\', '/')
}

# Build in memory so validation failures leave the previous ZIP intact.
$buffer = [IO.MemoryStream]::new()
$zip = [IO.Compression.ZipArchive]::new($buffer, 'Create', $true)
try {
    foreach ($file in $files) {
        $source = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $file))
        $source = $source -replace '(?ms)^[ \t]*--@debug@\s*$.*?^[ \t]*--@end-debug@[ \t]*\r?\n?', ''
        if ($source -match '@(?:end-)?debug@|gttest|GOLDTIMERTEST|Loot:Simulate') {
            throw "Debug code or unmatched marker in $file"
        }

        $entry = $zip.CreateEntry("GoldTimer/$file")
        $writer = [IO.StreamWriter]::new($entry.Open())
        try { $writer.Write($source) }
        finally { $writer.Dispose() }
    }
}
finally { $zip.Dispose() }

[IO.File]::WriteAllBytes($outputPath, $buffer.ToArray())
$buffer.Dispose()
Write-Output "Created $outputPath"
