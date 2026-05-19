$ErrorActionPreference = 'Stop'

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$distRoot = Join-Path $projectRoot 'dist'
$packageRoot = Join-Path $distRoot 'student_installer'
$payloadDir = Join-Path $packageRoot 'payload'
$setupProjectDir = Join-Path $packageRoot 'setup_project'
$setupPublishDir = Join-Path $packageRoot 'setup_publish'
$bundleDir = Join-Path $projectRoot 'build\windows\x64\runner\Release'
$studentExe = Join-Path $bundleDir 'RemoteClassStudent.exe'
$payloadZip = Join-Path $packageRoot 'RemoteClassStudentPayload.zip'
$installerExe = Join-Path $distRoot 'RemoteClassStudentSetup.exe'

function Test-WindowsSymlinkSupport {
  $testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("remoteclass-symlink-test-" + [guid]::NewGuid().ToString('N'))
  try {
    $target = Join-Path $testRoot 'target'
    $link = Join-Path $testRoot 'link'
    New-Item -ItemType Directory -Path $target -Force | Out-Null
    New-Item -ItemType SymbolicLink -Path $link -Target $target -ErrorAction Stop | Out-Null
    return $true
  } catch {
    return $false
  } finally {
    Remove-Item -LiteralPath $testRoot -Recurse -Force -ErrorAction SilentlyContinue
  }
}

if (-not (Test-WindowsSymlinkSupport)) {
  Write-Host "Flutter Windows plugins require symlink support." -ForegroundColor Yellow
  Write-Host "Enable Windows Developer Mode with: start ms-settings:developers"
  throw "Windows symlink support is disabled. Enable Developer Mode or run this PowerShell session as Administrator, then rerun the script."
}

function Stop-RemoteClassStudent {
  Get-Process RemoteClassStudent -ErrorAction SilentlyContinue |
    Stop-Process -Force -ErrorAction SilentlyContinue
}

function Compress-ArchiveWithRetry {
  param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [Parameter(Mandatory = $true)]
    [string]$DestinationPath
  )

  $attempts = 5
  for ($attempt = 1; $attempt -le $attempts; $attempt++) {
    try {
      Compress-Archive -Path $Path -DestinationPath $DestinationPath -Force
      return
    } catch {
      if ($attempt -eq $attempts) {
        throw
      }

      Start-Sleep -Seconds 2
    }
  }
}

Stop-RemoteClassStudent

if (Test-Path $packageRoot) {
  Remove-Item -LiteralPath $packageRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $packageRoot, $payloadDir -Force | Out-Null
New-Item -ItemType Directory -Path $distRoot -Force | Out-Null

Push-Location $projectRoot
try {
  if (Test-Path (Join-Path $projectRoot 'build\windows')) {
    Remove-Item -LiteralPath (Join-Path $projectRoot 'build\windows') -Recurse -Force
  }

  $env:REMOTE_CLASS_APP = 'student'
  flutter build windows -t lib/main_student.dart --release
  if ($LASTEXITCODE -ne 0) {
    throw "flutter build failed with exit code $LASTEXITCODE"
  }
} finally {
  Remove-Item Env:\REMOTE_CLASS_APP -ErrorAction SilentlyContinue
  Pop-Location
}

if (-not (Test-Path $studentExe)) {
  throw "Expected Student executable was not found: $studentExe"
}

Copy-Item -Path (Join-Path $bundleDir '*') -Destination $payloadDir -Recurse -Force
Stop-RemoteClassStudent
Compress-ArchiveWithRetry -Path (Join-Path $payloadDir '*') -DestinationPath $payloadZip

New-Item -ItemType Directory -Path $setupProjectDir -Force | Out-Null

@'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <OutputType>WinExe</OutputType>
    <TargetFramework>net9.0-windows</TargetFramework>
    <RuntimeIdentifier>win-x64</RuntimeIdentifier>
    <SelfContained>true</SelfContained>
    <PublishSingleFile>true</PublishSingleFile>
    <EnableCompressionInSingleFile>true</EnableCompressionInSingleFile>
    <Nullable>enable</Nullable>
    <ImplicitUsings>enable</ImplicitUsings>
  </PropertyGroup>
  <ItemGroup>
    <EmbeddedResource Include="..\RemoteClassStudentPayload.zip" LogicalName="RemoteClassStudentPayload.zip" />
  </ItemGroup>
</Project>
'@ | Set-Content -LiteralPath (Join-Path $setupProjectDir 'RemoteClassStudentSetup.csproj') -Encoding UTF8

@'
using System.Diagnostics;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;

internal static class Program
{
    private const string AppName = "RemoteClass Student";
    private const string RunValueName = "RemoteClassStudentService";

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int MessageBox(IntPtr hWnd, string text, string caption, uint type);

    private static int Main()
    {
        try
        {
            string localAppData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            string appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
            string installDir = Path.Combine(localAppData, "Programs", "RemoteClassStudent");
            string exePath = Path.Combine(installDir, "RemoteClassStudent.exe");
            string startMenuShortcut = Path.Combine(appData, "Microsoft", "Windows", "Start Menu", "Programs", "RemoteClass Student.lnk");
            string desktopShortcut = Path.Combine(desktop, "RemoteClass Student.lnk");
            string uninstallScript = Path.Combine(installDir, "uninstall_remoteclass_student.ps1");

            StopProcess("RemoteClassStudent");

            if (Directory.Exists(installDir))
            {
                Directory.Delete(installDir, recursive: true);
            }
            Directory.CreateDirectory(installDir);

            using Stream payload = OpenPayload();
            ZipFile.ExtractToDirectory(payload, installDir, overwriteFiles: true);

            WriteUninstaller(uninstallScript, installDir, startMenuShortcut, desktopShortcut);
            CreateShortcut(startMenuShortcut, exePath, installDir);
            CreateShortcut(desktopShortcut, exePath, installDir);
            RegisterUninstallEntry(uninstallScript, exePath);
            RegisterAutostart(exePath);

            Process.Start(new ProcessStartInfo
            {
                FileName = exePath,
                WorkingDirectory = installDir,
                UseShellExecute = true,
            });

            MessageBox(IntPtr.Zero, "RemoteClass Student установлен и запущен.", AppName, 0x40);
            return 0;
        }
        catch (Exception ex)
        {
            MessageBox(IntPtr.Zero, "Не удалось установить RemoteClass Student:\n" + ex.Message, AppName, 0x10);
            return 1;
        }
    }

    private static Stream OpenPayload()
    {
        Stream? stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("RemoteClassStudentPayload.zip");
        if (stream == null)
        {
            throw new InvalidOperationException("Встроенный архив приложения не найден.");
        }
        return stream;
    }

    private static void StopProcess(string processName)
    {
        foreach (Process process in Process.GetProcessesByName(processName))
        {
            try
            {
                process.Kill(entireProcessTree: true);
                process.WaitForExit(5000);
            }
            catch
            {
                // Continue installation even if an old process cannot be stopped.
            }
        }
    }

    private static void CreateShortcut(string shortcutPath, string targetPath, string workingDirectory)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(shortcutPath)!);
        Type? shellType = Type.GetTypeFromProgID("WScript.Shell");
        if (shellType == null)
        {
            return;
        }

        dynamic shell = Activator.CreateInstance(shellType)!;
        dynamic shortcut = shell.CreateShortcut(shortcutPath);
        shortcut.TargetPath = targetPath;
        shortcut.WorkingDirectory = workingDirectory;
        shortcut.IconLocation = targetPath;
        shortcut.Save();
    }

    private static void WriteUninstaller(
        string uninstallScript,
        string installDir,
        string startMenuShortcut,
        string desktopShortcut)
    {
        string content = $$"""
        $ErrorActionPreference = 'Stop'
        Get-Process RemoteClassStudent -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        schtasks.exe /Delete /TN '{{RunValueName}}' /F 2>$null
        Remove-Item -LiteralPath '{{startMenuShortcut}}' -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath '{{desktopShortcut}}' -Force -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name '{{RunValueName}}' -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\RemoteClassStudent' -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath '{{installDir}}' -Recurse -Force -ErrorAction SilentlyContinue
        """;
        File.WriteAllText(uninstallScript, content);
    }

    private static void RegisterUninstallEntry(string uninstallScript, string exePath)
    {
        using var key = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(
            @"Software\Microsoft\Windows\CurrentVersion\Uninstall\RemoteClassStudent");
        key.SetValue("DisplayName", AppName);
        key.SetValue("DisplayVersion", "0.1.0");
        key.SetValue("Publisher", "RemoteClass");
        key.SetValue("DisplayIcon", exePath);
        key.SetValue(
            "UninstallString",
            $"powershell.exe -ExecutionPolicy Bypass -File \"{uninstallScript}\"");
    }

    private static void RegisterAutostart(string exePath)
    {
        string command = $"\"{exePath}\" --hidden";
        string taskCommand = $"\\\"{exePath}\\\" --hidden";
        using (var runKey = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(
            @"Software\Microsoft\Windows\CurrentVersion\Run"))
        {
            runKey.SetValue(RunValueName, command);
        }

        try
        {
            Process.Start(new ProcessStartInfo
            {
                FileName = "schtasks.exe",
                Arguments = $"/Create /TN \"{RunValueName}\" /TR \"{taskCommand}\" /SC ONLOGON /RL HIGHEST /F",
                UseShellExecute = false,
                CreateNoWindow = true,
            })?.WaitForExit(10000);
        }
        catch
        {
            // Registry autostart remains as a fallback when elevated task registration is unavailable.
        }
    }
}
'@ | Set-Content -LiteralPath (Join-Path $setupProjectDir 'Program.cs') -Encoding UTF8

if (Test-Path $installerExe) {
  Remove-Item -LiteralPath $installerExe -Force
}
if (Test-Path $setupPublishDir) {
  Remove-Item -LiteralPath $setupPublishDir -Recurse -Force
}

dotnet publish (Join-Path $setupProjectDir 'RemoteClassStudentSetup.csproj') `
  -c Release `
  -r win-x64 `
  --self-contained true `
  -p:PublishSingleFile=true `
  -p:EnableCompressionInSingleFile=true `
  -o $setupPublishDir
if ($LASTEXITCODE -ne 0) {
  throw "dotnet publish failed with exit code $LASTEXITCODE"
}

Copy-Item -LiteralPath (Join-Path $setupPublishDir 'RemoteClassStudentSetup.exe') -Destination $installerExe -Force

if (-not (Test-Path $installerExe)) {
  throw "Installer was not created: $installerExe"
}

Write-Host "Student installer created: $installerExe"
