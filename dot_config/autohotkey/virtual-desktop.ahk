; Virtual desktop helpers (AutoHotkey v2)
;
;   Ctrl+Shift+Win+Left   Move the active window to the previous desktop and follow it
;   Ctrl+Shift+Win+Right  Move the active window to the next desktop and follow it
;
; Requires VirtualDesktopAccessor.dll next to this script
; (installed by chezmoi via .chezmoiexternal.toml.tmpl).
#Requires AutoHotkey v2.0
#SingleInstance Force

VDA_PATH := A_ScriptDir "\VirtualDesktopAccessor.dll"
if !FileExist(VDA_PATH) {
    MsgBox("VirtualDesktopAccessor.dll not found:`n" VDA_PATH, "virtual-desktop.ahk", "Iconx")
    ExitApp(1)
}
hVDA := DllCall("LoadLibrary", "Str", VDA_PATH, "Ptr")
if !hVDA {
    MsgBox("Failed to load " VDA_PATH, "virtual-desktop.ahk", "Iconx")
    ExitApp(1)
}

VDAProc(name) {
    global hVDA
    proc := DllCall("GetProcAddress", "Ptr", hVDA, "AStr", name, "Ptr")
    if !proc
        throw Error("VirtualDesktopAccessor: missing function " name)
    return proc
}

GetDesktopCountProc := VDAProc("GetDesktopCount")
GetCurrentDesktopNumberProc := VDAProc("GetCurrentDesktopNumber")
GoToDesktopNumberProc := VDAProc("GoToDesktopNumber")
MoveWindowToDesktopNumberProc := VDAProc("MoveWindowToDesktopNumber")

MoveActiveWindowBy(delta) {
    hwnd := WinExist("A")
    if !hwnd
        return
    ; Ignore the desktop and taskbar
    cls := WinGetClass(hwnd)
    if (cls = "Progman" || cls = "WorkerW" || cls = "Shell_TrayWnd" || cls = "Shell_SecondaryTrayWnd")
        return

    count := DllCall(GetDesktopCountProc, "Int")
    current := DllCall(GetCurrentDesktopNumberProc, "Int")
    target := current + delta
    if (target < 0 || target >= count)
        return

    DllCall(MoveWindowToDesktopNumberProc, "Ptr", hwnd, "Int", target, "Int")
    ; Focusing the taskbar before switching prevents other windows' taskbar icons from flashing
    try WinActivate("ahk_class Shell_TrayWnd")
    DllCall(GoToDesktopNumberProc, "Int", target, "Int")
    try WinActivate(hwnd)
}

^+#Left::MoveActiveWindowBy(-1)
^+#Right::MoveActiveWindowBy(1)
