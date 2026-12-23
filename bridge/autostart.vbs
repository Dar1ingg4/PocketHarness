' PocketHarness autostart (Windows sign-in): starts the gateway and the tray
' hidden. Registered by the tray menu item "Start with Windows".
Set fso = CreateObject("Scripting.FileSystemObject")
Set sh = CreateObject("WScript.Shell")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
sh.CurrentDirectory = dir
sh.Run "node """ & dir & "\bridge.mjs""", 0, False
sh.Run "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File """ & dir & "\tray.ps1""", 0, False
