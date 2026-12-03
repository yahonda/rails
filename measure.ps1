# Installs Git for Windows and RubyInstaller with Devkit with their default
# options into a clean Windows and reports whether `sh` ends up on the PATH.

function Use-RegistryPath {
  $machine = [Environment]::GetEnvironmentVariable("Path", "Machine")
  $user = [Environment]::GetEnvironmentVariable("Path", "User")
  $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ";"
}

function Report($title, [switch]$KeepPath) {
  Write-Host ""
  Write-Host "== $title"
  if (-not $KeepPath) { Use-RegistryPath }
  Write-Host "  PATH:"
  $env:Path -split ";" | Where-Object { $_ } | ForEach-Object { Write-Host "    $_" }
  foreach ($command in "sh", "bash", "git", "ruby") {
    $found = where.exe $command 2>$null
    $shown = if ($found) { $found -join " | " } else { "(not found)" }
    Write-Host ("  {0,-5} {1}" -f $command, $shown)
  }
  if (Get-Command ruby -ErrorAction SilentlyContinue) {
    ruby C:\work\probe.rb
  }
}

function Install($name, $file, $arguments) {
  Write-Host ""
  Write-Host "-- installing $name with: $arguments"
  $process = Start-Process -FilePath $file -ArgumentList $arguments -Wait -PassThru
  Write-Host "-- exit code $($process.ExitCode)"
}

Write-Host (Get-CimInstance Win32_OperatingSystem).Caption
Report "0. Clean Windows Server Core"

Install "Git for Windows" C:\work\installers\git.exe "/VERYSILENT /NORESTART /SP- /SUPPRESSMSGBOXES"
Report "1. After Git for Windows, default options"

Install "RubyInstaller with Devkit" C:\work\installers\rubyinstaller-devkit.exe "/VERYSILENT /NORESTART /SP- /SUPPRESSMSGBOXES"
Report "2. After RubyInstaller with Devkit, default options"

Write-Host ""
Write-Host "-- running: ridk enable"
ridk enable
Report "3. Same session after ridk enable" -KeepPath
