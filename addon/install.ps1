# Copies the bundled gcdeath addon into the AddOns folder of the WoW client
# running as the given process, so whichever install is in front gets it
# (_anniversary_, _classic_era_, _retail_ and so on). Prints the folder.
param([Parameter(Mandatory)][int]$ProcessId)
$ErrorActionPreference = 'Stop'

$game = Split-Path (Get-Process -Id $ProcessId).Path
$target = Join-Path $game 'Interface\AddOns\gcdeath'
New-Item -ItemType Directory -Force $target | Out-Null
Copy-Item -Force (Join-Path $PSScriptRoot 'gcdeath\*') $target
$target
