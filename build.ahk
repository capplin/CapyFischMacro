; Packs FischMacro.ahk and the fonts into "Fisch Macro.exe".
; Install AutoHotkey v2 (64-bit) from autohotkey.com, then double-click this file.
#Requires AutoHotkey v2.0 64-bit
d := A_ScriptDir "\", out := d "Fisch Macro.exe"
FileCopy(A_AhkPath, out, 1)
if !(h := DllCall("BeginUpdateResourceW", "str", out, "int", 0, "ptr"))
    throw Error("Couldn't open " out)
Put(h, 1, d "FischMacro.ahk")
Put(h, 101, d "fonts\Fischfont-Regular.ttf")
Put(h, 102, d "fonts\Fischfont-Bold.ttf")
Put(h, 103, d "fonts\Fischfont-Narrow.ttf")
if !DllCall("EndUpdateResourceW", "ptr", h, "int", 0)
    throw Error("Couldn't write " out)
if !(A_Args.Length && A_Args[1] = "/quiet")
    MsgBox("Done: " out)

Put(h, id, file) {
    data := FileRead(file, "RAW")
    if !DllCall("UpdateResourceW", "ptr", h, "ptr", 10, "ptr", id, "ushort", 0x409, "ptr", data, "uint", data.Size)
        throw Error("Couldn't add " file)
}
