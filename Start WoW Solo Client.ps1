param([switch]$Check)

$ErrorActionPreference = 'Stop'
$gamePath = Join-Path $PSScriptRoot 'Wow.exe'
$configPath = Join-Path $PSScriptRoot 'WTF\Config.wtf'
$realmPath = Join-Path $PSScriptRoot 'Data\ruRU\realmlist.wtf'
$loginPath = Join-Path $PSScriptRoot 'AzerothCore-Solo\var\solo-login.txt'
$glueLog = Join-Path $PSScriptRoot 'Logs\GlueXML.log'
$connectionLog = Join-Path $PSScriptRoot 'Logs\connection.log'

function Test-SoloSettings {
    $config = Get-Content -LiteralPath $configPath -Raw
    $realm = Get-Content -LiteralPath $realmPath -Raw
    $addresses = [regex]::Matches($realm, '(?im)^\s*set\s+realmlist\s+([^\r\n]+)')
    $savedRealms = [regex]::Matches($config, '(?im)^\s*set\s+realmlist\s+([^\r\n]+)')
    $accounts = [regex]::Matches($config, '(?im)^\s*set\s+accountName\s+([^\r\n]+)')
    return (
        $addresses.Count -eq 1 -and $addresses[0].Groups[1].Value.Trim() -eq '127.0.0.1' -and
        $savedRealms.Count -eq 1 -and $savedRealms[0].Groups[1].Value.Trim() -eq '"127.0.0.1"' -and
        $accounts.Count -eq 1 -and $accounts[0].Groups[1].Value.Trim() -eq '"SOLOADMIN"' -and
        $config -match '(?im)^SET locale "ruRU"[ \t]*\r?$' -and
        $config -match '(?im)^SET readEULA "1"[ \t]*\r?$' -and
        $config -match '(?im)^SET readTOS "1"[ \t]*\r?$' -and
        $config -match '(?im)^SET readTerminationWithoutNotice "1"[ \t]*\r?$' -and
        $config -match '(?im)^SET movie "0"[ \t]*\r?$'
    )
}

$nativeCode = @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class SoloWoWWindow
{
    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint pid);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetClassName(IntPtr window, StringBuilder name, int capacity);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern bool PostMessage(IntPtr window, uint message, UIntPtr value, IntPtr flags);

    public static bool IsActiveGameWindow(IntPtr window, uint expectedPid)
    {
        uint pid;
        if (window == IntPtr.Zero || window != GetForegroundWindow() ||
            GetWindowThreadProcessId(window, out pid) == 0 || pid != expectedPid)
            return false;

        var className = new StringBuilder(128);
        return GetClassName(window, className, className.Capacity) != 0 &&
            className.ToString().StartsWith("GxWindowClass", StringComparison.OrdinalIgnoreCase);
    }

    public static bool Submit(IntPtr window, uint pid, string password)
    {
        const uint WM_CHAR = 0x0102;
        const uint WM_KEYDOWN = 0x0100;
        const uint WM_KEYUP = 0x0101;
        const uint VK_RETURN = 0x0D;

        foreach (char character in password)
        {
            if (!IsActiveGameWindow(window, pid) ||
                !PostMessage(window, WM_CHAR, (UIntPtr)character, new IntPtr(1)))
                return false;
        }

        return IsActiveGameWindow(window, pid) &&
            PostMessage(window, WM_KEYDOWN, (UIntPtr)VK_RETURN, new IntPtr(0x001C0001)) &&
            PostMessage(window, WM_KEYUP, (UIntPtr)VK_RETURN, new IntPtr(unchecked((int)0xC01C0001)));
    }
}
'@

$game = $null
$password = $null
$passwordLine = $null
try {
    if (!$Check -and (Get-Process -Name Wow -ErrorAction SilentlyContinue)) {
        Write-Host 'WoW is already running. Auto-login runs only when opening a fresh client.'
        exit 0
    }

    $version = (Get-Item -LiteralPath $gamePath).VersionInfo
    if (!(Test-SoloSettings) -or $version.FileMajorPart -ne 3 -or $version.FileMinorPart -ne 3 -or
        $version.FileBuildPart -ne 5 -or $version.FilePrivatePart -ne 12340) {
        throw 'Local client settings did not match.'
    }

    $savedLogin = Get-Content -LiteralPath $loginPath
    $passwordLine = @($savedLogin -cmatch '^Password: [\x21-\x7e]{1,16}$')
    if ($savedLogin -cnotcontains 'Account: SOLOADMIN' -or $passwordLine.Count -ne 1) {
        throw 'The local SOLOADMIN login file was invalid.'
    }
    $password = $passwordLine[0].Substring('Password: '.Length)
    $savedLogin = $null
    $passwordLine = $null
    Add-Type -TypeDefinition $nativeCode

    if ($Check) {
        Write-Output 'Local realm, saved account, login file and window helper verified.'
        exit 0
    }

    $startedAt = [DateTime]::UtcNow
    $game = Start-Process -FilePath $gamePath -WorkingDirectory $PSScriptRoot -PassThru
    $deadline = $startedAt.AddSeconds(35)
    do {
        Start-Sleep -Milliseconds 200
        $game.Refresh()
        if ($game.HasExited) { throw 'The client closed before login.' }

        $logTime = [IO.File]::GetLastWriteTimeUtc($glueLog)
        $window = $game.MainWindowHandle
        if ($logTime -ge $startedAt -and [DateTime]::UtcNow -ge $logTime.AddSeconds(1) -and
            [SoloWoWWindow]::IsActiveGameWindow($window, $game.Id)) {
            # A connection in the fresh log means the player has already started signing in.
            if ([IO.File]::GetLastWriteTimeUtc($connectionLog) -ge $startedAt -and
                (Select-String -LiteralPath $connectionLog -SimpleMatch 'LOGIN_STATE_CONNECTING' -Quiet)) {
                exit 0
            }
            if (!(Test-SoloSettings) -or ![SoloWoWWindow]::Submit($window, $game.Id, $password)) {
                throw 'The game window or local settings changed before login.'
            }
            exit 0
        }
    } while ([DateTime]::UtcNow -lt $deadline)
    throw 'The login window was not ready.'
}
catch {
    if ($Check) {
        Write-Error 'Auto-login check failed.'
        exit 1
    }

    Write-Host 'Auto-login unavailable. Use the usual login screen.'
    if ($null -eq $game) {
        Start-Process -FilePath $gamePath -WorkingDirectory $PSScriptRoot
    }
}
finally {
    $savedLogin = $null
    $passwordLine = $null
    $password = $null
    if ($null -ne $game) { $game.Dispose() }
}
