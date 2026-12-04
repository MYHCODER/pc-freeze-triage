# PC Freeze Triage 1.1 - read-only investigation, Windows PowerShell 5.1+
# No repairs, no downloads, no elevation, and no system setting changes.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reports = Join-Path $root 'Reports'
$out = Join-Path $reports ("Triage-" + $stamp)
New-Item -Path $out -ItemType Directory -Force | Out-Null
'Initialized' | Out-File -LiteralPath (Join-Path $out 'Progress.txt') -Encoding UTF8
$script:CollectionNotes = @()
$since = (Get-Date).AddDays(-7)

function Note([string]$name, [string]$message) {
  $script:CollectionNotes += ($name + ': ' + $message)
}
function SafeText([object]$inputValue, [int]$limit = 1400) {
  if ($null -eq $inputValue) { return '' }
  $s = [string]$inputValue
  if ($env:USERPROFILE) { $s = $s.Replace($env:USERPROFILE, '[USERPROFILE]') }
  if ($env:USERNAME) { $s = $s.Replace($env:USERNAME, '[USERNAME]') }
  if ($env:COMPUTERNAME) { $s = $s.Replace($env:COMPUTERNAME, '[COMPUTER]') }
  $s = $s -replace '[\r\n\t]+', ' '
  $s = $s -replace '\s{2,}', ' '
  if ($s.Length -gt $limit) { $s = $s.Substring(0, $limit) + ' [truncated]' }
  return $s
}
# The Windows event's localized LevelDisplayName and Message require
# provider metadata, which may be missing or damaged. Never call either
# LevelDisplayName or group directly over it. Level is a numeric field.
function EventSource($ev) {
  try { return [string]$ev.ProviderName } catch { return '[provider unavailable]' }
}
function EventId($ev) {
  try { return [int]$ev.Id } catch { return -1 }
}
function EventLevelCode($ev) {
  try {
    $raw = $ev.Level
    if ($null -eq $raw) { return -1 }
    return [int]$raw
  } catch { return -1 }
}
function EventLevelName([int]$code) {
  switch ($code) {
    0 { return 'LogAlways' }
    1 { return 'Critical' }
    2 { return 'Error' }
    3 { return 'Warning' }
    4 { return 'Information' }
    5 { return 'Verbose' }
    default { return 'Unknown' }
  }
}
function EventWhen($ev) {
  try {
    if ($null -eq $ev.TimeCreated) { return '' }
    return $ev.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss')
  } catch { return '' }
}
function EventMessage($ev) {
  # Most messages work. A missing provider message DLL must not abort the scan.
  try {
    $m = [string]$ev.Message
    if (-not [string]::IsNullOrWhiteSpace($m)) { return (SafeText $m 1600) }
  } catch { }
  # The event XML contains raw event data without resolving provider metadata.
  # This fallback often identifies the crashed executable even with no message DLL.
  try {
    [xml]$x = $ev.ToXml()
    $values = @()
    if ($null -ne $x.Event.EventData) {
      foreach ($item in @($x.Event.EventData.Data)) {
        if ($null -eq $item) { continue }
        $rawValue = [string]$item.InnerText
        if (-not [string]::IsNullOrWhiteSpace($rawValue)) {
          $values += $rawValue
        }
        if ($values.Count -ge 20) { break }
      }
    }
    if ($values.Count -gt 0) {
      return (SafeText ('[provider message unavailable; event XML data] ' + ($values -join '; ')) 1600)
    }
  } catch { }
  return '[event message and raw data unavailable]'
}
function EventEntry($ev) {
  $lc = EventLevelCode $ev
  return [pscustomobject]@{
    When = (EventWhen $ev)
    Source = (EventSource $ev)
    Id = (EventId $ev)
    LevelCode = $lc
    Level = (EventLevelName $lc)
    Message = (EventMessage $ev)
  }
}
function GroupSummary($evs, [int]$limit=50) {
  $items = @()
  if ($null -eq $evs) { return @() }
  foreach ($ev in @($evs)) {
    try {
      $lc = EventLevelCode $ev
      $items += [pscustomobject]@{
        Source = (EventSource $ev)
        Id = (EventId $ev)
        LevelCode = $lc
        Level = (EventLevelName $lc)
      }
    } catch {
      Note 'Event grouping' (SafeText $_.Exception.Message 250)
    }
  }
  if ($items.Count -eq 0) { return @() }
  $result = @()
  # Group safe, plain PSCustomObjects instead of metadata-backed EventLogRecords.
  $groups = @($items | Group-Object -Property Source, Id, LevelCode | Sort-Object Count -Descending | Select-Object -First $limit)
  foreach ($g in $groups) {
    $first = $g.Group[0]
    $result += [pscustomobject]@{
      Count = [int]$g.Count
      Source = [string]$first.Source
      Id = [int]$first.Id
      LevelCode = [int]$first.LevelCode
      Level = [string]$first.Level
    }
  }
  return $result
}
function PickEvents($evs, [int]$max=100) {
  $result = @()
  if ($null -eq $evs) { return @() }
  $count = 0
  foreach ($ev in @($evs)) {
    if ($count -ge $max) { break }
    try {
      $result += (EventEntry $ev)
    } catch {
      $result += [pscustomobject]@{
        When = ''; Source = '[unavailable]'; Id = -1;
        LevelCode = -1; Level = 'Unknown'; Message = (SafeText $_.Exception.Message 250)
      }
      Note 'Individual event' (SafeText $_.Exception.Message 200)
    }
    $count++
  }
  return $result
}
try {
  Write-Host ''
  Write-Host '============================================================' -ForegroundColor Cyan
  Write-Host ' PC FREEZE TRIAGE v1.1 - STORAGE / CRASH / CHROME' -ForegroundColor Cyan
  Write-Host '============================================================' -ForegroundColor Cyan
  Write-Host 'READ ONLY: no repairs, deletion, configuration changes, or uploads.'
  Write-Host 'Checking the previous 7 days of Windows events.'
  Write-Host ''

  # Critical distinction: Event IDs have meaning only in combination with provider.
  # Query real Error/Warning/Critical levels rather than treating every ID 19 or 55 as storage.
  Write-Host '[1/4] Examining real system warnings/errors and their providers...'
  $systemIssues = @()
  try {
    $systemIssues = @(Get-WinEvent -FilterHashtable @{LogName='System'; StartTime=$since; Level=@(1,2,3)} -MaxEvents 3000 -ErrorAction Stop)
  } catch { Note 'System event logs' (SafeText $_.Exception.Message 300) }
  $storagePattern = '^(?i:disk|stornvme|storahci|storport|iastor.*|nvme|microsoft-windows-storport|microsoft-windows-stornvme|microsoft-windows-ntfs|ntfs|volmgr|partmgr|microsoft-windows-partition|microsoft-windows-storage-.*)$'
  $storageEvents = @($systemIssues | Where-Object { (EventSource $_) -match $storagePattern })
  $wheaEvents = @($systemIssues | Where-Object { (EventSource $_) -match '(?i)WHEA-Logger' })
  $otherSystem = @($systemIssues | Where-Object { (EventSource $_) -notmatch $storagePattern -and (EventSource $_) -notmatch '(?i)WHEA-Logger' })

  'System events finished' | Add-Content -LiteralPath (Join-Path $out 'Progress.txt')
  Write-Host '[2/4] Identifying actual application crashes and hangs...'
  $appCrashEvents = @()
  $appIssueEvents = @()
  try {
    $appCrashEvents = @(Get-WinEvent -FilterHashtable @{LogName='Application'; StartTime=$since; Id=@(1000,1001,1002)} -MaxEvents 1500 -ErrorAction Stop | Where-Object { (EventSource $_) -match '^(?i:Application Error|Application Hang|Windows Error Reporting)$' })
  } catch { Note 'Crash events' (SafeText $_.Exception.Message 300) }
  try {
    $appIssueEvents = @(Get-WinEvent -FilterHashtable @{LogName='Application'; StartTime=$since; Level=@(1,2,3)} -MaxEvents 1000 -ErrorAction Stop)
  } catch { Note 'Application warning/error events' (SafeText $_.Exception.Message 300) }

  'Application events finished' | Add-Content -LiteralPath (Join-Path $out 'Progress.txt')
  Write-Host '[3/4] Checking physical drives and available reliability counters...'
  $disks = @()
  try {
    $physical = @(Get-PhysicalDisk -ErrorAction Stop)
    foreach ($disk in $physical) {
      $entry = [ordered]@{
        Model = SafeText $disk.FriendlyName 160
        MediaType = [string]$disk.MediaType
        Health = [string]$disk.HealthStatus
        OperationalStatus = [string]($disk.OperationalStatus -join ', ')
        SizeGB = [math]::Round(($disk.Size / 1GB),1)
        ReliabilityAvailable = $false
        ReadErrorsUncorrected = $null
        WriteErrorsUncorrected = $null
        ReadErrorsTotal = $null
        WriteErrorsTotal = $null
        TemperatureC = $null
        WearPercent = $null
        PowerOnHours = $null
        Note = ''
      }
      try {
        $counter = $disk | Get-StorageReliabilityCounter -ErrorAction Stop | Select-Object -First 1
        if ($null -ne $counter) {
          $entry.ReliabilityAvailable = $true
          foreach ($field in @('ReadErrorsUncorrected','WriteErrorsUncorrected','ReadErrorsTotal','WriteErrorsTotal','TemperatureC','WearPercent','PowerOnHours')) {
            $src = $field
            if ($field -eq 'TemperatureC') { $src = 'Temperature' }
            if ($field -eq 'WearPercent') { $src = 'Wear' }
            try { $entry[$field] = $counter.$src } catch { $entry[$field] = $null }
          }
        } else {
          $entry.Note = 'No reliability counters returned; SSD health cannot be established from this check.'
        }
      } catch { $entry.Note = 'Reliability counters unavailable: ' + (SafeText $_.Exception.Message 230) }
      $disks += [pscustomobject]$entry
    }
  } catch { Note 'Physical disk inventory' (SafeText $_.Exception.Message 350) }

  'Physical drives finished' | Add-Content -LiteralPath (Join-Path $out 'Progress.txt')
  Write-Host '[4/4] Capturing Chrome activity and creating reports...'
  $chrome = [ordered]@{
    RunningProcesses = 0
    WorkingSetMB = 0
    ExtensionDirectoryCount = $null
    ProfileDirPresent = $false
  }
  try {
    $procs = @(Get-Process chrome -ErrorAction SilentlyContinue)
    $chrome.RunningProcesses = @($procs).Count
    $total = ($procs | Measure-Object WorkingSet64 -Sum).Sum
    if ($null -ne $total) { $chrome.WorkingSetMB = [math]::Round(($total / 1MB),1) }
  } catch { Note 'Chrome process check' (SafeText $_.Exception.Message 250) }
  try {
    $userData = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data'
    $chrome.ProfileDirPresent = Test-Path -LiteralPath $userData
    $extDir = Join-Path $userData 'Default\Extensions'
    if (Test-Path -LiteralPath $extDir) {
      $chrome.ExtensionDirectoryCount = @(Get-ChildItem -LiteralPath $extDir -Directory -ErrorAction Stop).Count
    }
  } catch { Note 'Chrome extension count' (SafeText $_.Exception.Message 250) }

  $report = [ordered]@{
    Tool = 'PC Freeze Triage v1.1'
    CreatedLocal = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    Days = 7
    ReadOnly = $true
    Interpret = 'Counts and Event IDs must be interpreted with their Source and Level. A Healthy disk label does not fully rule out faults.'
    System = [ordered]@{
      WarningErrorCriticalCount = @($systemIssues).Count
      StorageProviderIssuesCount = @($storageEvents).Count
      WHEAProviderIssuesCount = @($wheaEvents).Count
      OtherIssuesCount = @($otherSystem).Count
      StorageProviderSummary = @(GroupSummary $storageEvents)
      StorageProviderEvents = @(PickEvents $storageEvents 120)
      WHEAEvents = @(PickEvents $wheaEvents 75)
      OtherProviderSummary = @(GroupSummary $otherSystem 50)
      RecentOtherSystemIssues = @(PickEvents $otherSystem 60)
    }
    Application = [ordered]@{
      CrashHangReportingEventCount = @($appCrashEvents).Count
      WarningErrorCriticalCount = @($appIssueEvents).Count
      CrashProviderSummary = @(GroupSummary $appCrashEvents 60)
      CrashAndHangEvents = @(PickEvents $appCrashEvents 110)
      OtherWarningErrorSummary = @(GroupSummary $appIssueEvents 50)
      RecentOtherWarningErrors = @(PickEvents $appIssueEvents 60)
    }
    PhysicalDisks = @($disks)
    Chrome = $chrome
    CollectionNotes = @($script:CollectionNotes)
  }

  $summary = @(
    'PC FREEZE TRIAGE v1.1 - READ ONLY',
    ('Created: ' + $report.CreatedLocal),
    'Window: Last 7 days',
    '',
    ('System warnings/errors (all providers): ' + @($systemIssues).Count),
    ('Actual storage-provider warnings/errors: ' + @($storageEvents).Count),
    ('WHEA hardware warnings/errors: ' + @($wheaEvents).Count),
    ('App crash/hang/reporting events: ' + @($appCrashEvents).Count),
    ('Other application warnings/errors: ' + @($appIssueEvents).Count),
    ('Physical drives found: ' + @($disks).Count),
    ('Chrome running processes: ' + $chrome.RunningProcesses),
    '',
    'A storage event count of zero does NOT prove a drive is flawless.',
    'Details: Report.json (provider, level, event ID, abbreviated message).',
    'Note: Event messages may contain application names, filenames or paths.',
    'Review the files before sharing. No files were sent anywhere.',
    ''
  )
  if (@($storageEvents).Count -gt 0) {
    $summary += 'STORAGE SOURCE COUNTS:'
    foreach ($g in @(GroupSummary $storageEvents 15)) {
      $summary += ('  ' + $g.Count + ' x ' + $g.Source + ' / ID ' + $g.Id + ' / ' + $g.Level)
    }
    $summary += ''
  }
  if (@($appCrashEvents).Count -gt 0) {
    $summary += 'RECENT APP CRASH/HANG EVENTS (first message excerpts):'
    foreach ($a in @(PickEvents $appCrashEvents 20)) {
      $summary += ('  ' + $a.When + ' ' + $a.Source + ' ID ' + $a.Id + ' : ' + (SafeText $a.Message 260))
    }
  }
  if (@($script:CollectionNotes).Count -gt 0) {
    $summary += ''
    $summary += 'UNAVAILABLE DATA:'
    foreach ($n in $script:CollectionNotes) { $summary += ('  ' + $n) }
  }
  'Report assembly finished' | Add-Content -LiteralPath (Join-Path $out 'Progress.txt')
  $jsonPath = Join-Path $out 'Report.json'
  $sumPath = Join-Path $out 'Summary.txt'
  $report | ConvertTo-Json -Depth 9 | Out-File -LiteralPath $jsonPath -Encoding UTF8
  $summary | Out-File -LiteralPath $sumPath -Encoding UTF8
  $zipPath = Join-Path $reports ("PC-Freeze-Triage-" + $stamp + '.zip')
  Compress-Archive -LiteralPath @($jsonPath, $sumPath, (Join-Path $out 'Progress.txt')) -DestinationPath $zipPath -Force -ErrorAction Stop
  Write-Host ''
  Write-Host 'TRIAGE v1.1 COMPLETE - NOTHING WAS REPAIRED OR CHANGED.' -ForegroundColor Green
  Write-Host ('Actual storage-provider warnings/errors: ' + @($storageEvents).Count)
  Write-Host ('Crash/hang/reporting events: ' + @($appCrashEvents).Count)
  Write-Host ('Result: ' + $zipPath)
  Write-Host 'Review the report locally. Share only redacted excerpts if needed.'
  exit 0
} catch {
  $errorPath = Join-Path $out 'Error.txt'
  $lines = @('PC Freeze Triage v1.1 error', [string]$_.Exception.ToString(), ('Location: ' + $_.InvocationInfo.PositionMessage))
  $lines | Out-File -LiteralPath $errorPath -Encoding UTF8
  Write-Host ''
  Write-Host 'TRIAGE ERROR - details were saved:' -ForegroundColor Red
  Write-Host $errorPath
  Write-Host ('Error: ' + $_.Exception.Message)
  exit 1
}
