#Requires AutoHotkey v2.0
#SingleInstance Force

; ---------------------------------------------------------------------------
; Assumes the left Win key has been remapped to Right Ctrl with a Scancode Map
; (see README). Copy, paste, new tab, address bar, Ctrl+click and so on then
; work natively from the Cmd position and need nothing here. What's left is
; what macOS does differently between Ctrl and Cmd:
;
;   Left Ctrl+A            -> Home (start of line)
;   Left Ctrl+E            -> End  (end of line)
;   Left Ctrl+Right Ctrl+Q -> lock, i.e. Ctrl+Cmd+Q as on macOS
;   Right Ctrl+Space       -> Windows Search, like Cmd+Space for Spotlight
;
; "<^" is Left Ctrl and ">^" is Right Ctrl. Only the left one is bound for the
; line keys, so select-all is still Ctrl+A from the Cmd position.
; ---------------------------------------------------------------------------

; Plain Send rather than {Blind}: it lifts the held Ctrl first (otherwise these
; arrive as Ctrl+Home/Ctrl+End and jump through the whole document) and puts it
; back afterwards if it is still physically held, so repeats keep working.
<^a::Send "{Home}"
<^e::Send "{End}"

; Plain Send again, so the held Ctrl is lifted and this arrives as just Win+S.
>^Space::Send "#s"

<^>^q::LockScreen()

LockScreen() {
    ; Let the keys come up first. Key-ups that happen on the lock screen are
    ; never seen here, which can leave Ctrl looking stuck after unlocking. The
    ; timeouts mean it still locks if a key is held.
    for key in ["q", "LCtrl", "RCtrl"]
        KeyWait key, "T1"
    if !DllCall("user32\LockWorkStation")
        MsgBox "Windows refused to lock. Your screen is NOT locked.", "windows-cc", "Icon!"
}
