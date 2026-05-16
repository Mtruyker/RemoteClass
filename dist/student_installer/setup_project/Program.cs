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

            Process.Start(new ProcessStartInfo
            {
                FileName = exePath,
                WorkingDirectory = installDir,
                UseShellExecute = true,
            });

            MessageBox(IntPtr.Zero, "RemoteClass Student СѓСЃС‚Р°РЅРѕРІР»РµРЅ Рё Р·Р°РїСѓС‰РµРЅ.", AppName, 0x40);
            return 0;
        }
        catch (Exception ex)
        {
            MessageBox(IntPtr.Zero, "РќРµ СѓРґР°Р»РѕСЃСЊ СѓСЃС‚Р°РЅРѕРІРёС‚СЊ RemoteClass Student:\n" + ex.Message, AppName, 0x10);
            return 1;
        }
    }

    private static Stream OpenPayload()
    {
        Stream? stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("RemoteClassStudentPayload.zip");
        if (stream == null)
        {
            throw new InvalidOperationException("Р’СЃС‚СЂРѕРµРЅРЅС‹Р№ Р°СЂС…РёРІ РїСЂРёР»РѕР¶РµРЅРёСЏ РЅРµ РЅР°Р№РґРµРЅ.");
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
}
