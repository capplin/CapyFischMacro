; ============================================================================
;  FISCH MACRO  -  auto cast, shake and reel for Fisch (Roblox), Windows only
;
;  Works like Natro Macro does for Bee Swarm: it looks at the pixels on your
;  screen and sends normal mouse clicks and key presses. It does not touch
;  Roblox's memory or files, and it does not inject anything.
;
;  Needs AutoHotkey v2, which is already built into Fisch Macro.exe
;
;  F1 start    F2 pause/resume    F3 stop
;  F4 show what it sees while reeling    F5 pick colors from a snapshot
;  F6 show it the way to your spot (start and finish)
;
;  Settings are saved in FischMacro.ini, next to this file.
; ============================================================================
#Requires AutoHotkey v2.0
#SingleInstance Force
#MaxThreadsPerHotkey 1
ListLines 0
KeyHistory 0
SendMode "Event"
SetKeyDelay -1, 20
SetMouseDelay -1
SetDefaultMouseSpeed 0
SetTitleMatchMode 3
CoordMode "Mouse", "Screen"
CoordMode "ToolTip", "Screen"
try DllCall("SetThreadDpiAwarenessContext", "ptr", -3, "ptr")
DllCall("winmm\timeBeginPeriod", "uint", 1)
ProcessSetPriority "AboveNormal"

; ---------------------------------------------------------------- settings ---
global IniFile := A_ScriptDir "\FischMacro.ini"
global Defaults := Map(
    "RodSlot", "1", "SwapSlot", "2",
    "CastMode", "Perfect", "LetGoTime", 68,
    "CastHold", 1000, "CastWait", 200, "AfterReel", 0,
    "StopMinutes", 0, "StopFails", 8, "ShowHud", 1,
    "ShakeMode", "Click", "NavKey", "\", "EnterDelay", 40, "ShakeTimeout", 35,
    "FishColor", "434B5B", "FishTol", 8,
    "BarColor", "F1F1F1", "BarTol", 12,
    "ArrowColor", "848587", "ArrowTol", 6,
    "Item1On", 0, "Item1Key", "5", "Item1Min", 15,
    "Item2On", 0, "Item2Key", "6", "Item2Min", 15,
    "Present", 1, "PresentAt", "", "Parry", 1,
    "Webhook", "", "TellRare", 1, "RareOne", 500, "RareWorth", 10000,
    "TellBait", 1, "BaitLow", 100, "TellGone", 1, "TellHour", 1, "TellPicture", 1,
    "BaitAuto", 1, "BaitList", "", "Rejoin", 1, "WayBack", 1, "Server", "", "Spot", "", "SpotName", "", "Boat", "", "GpsLook", "",
    "RollShiny", 0, "RollSpark", 0, "RollSize", "Any", "RollTimes", 0, "RollWant", "", "RollTries", 100, "RollSpend", 50000,
    "GunTurn", 1, "GunSlot", "", "GunPresent", 1, "GunMode", "Auto", "GunFish", "", "GunDive", 1, "GunMost", 0,
    "SpearMode", "Auto", "SpearFish", "", "SpearMost", 0, "SpearSlot", "", "HuntFar", 300, "HuntAir", 20,
    "WishRelic", "Enchant", "WishWant", "", "WishMost", 20,
    "Swap", 0, "SwapDay", "", "SwapNight", "", "SwapWet", "", "SwapWhen", "Rain",
    "Phone", 0, "PhoneKey", "", "Bot", 0, "BotCode", "", "BotOwner", "",
    "Lifetime", 0)
; key -> [lowest, highest] for number settings
global Limits := Map(
    "LetGoTime", [0, 200], "CastHold", [50, 5000], "CastWait", [50, 10000], "AfterReel", [0, 15000],
    "StopMinutes", [0, 6000], "StopFails", [1, 100], "ShowHud", [0, 1],
    "EnterDelay", [10, 1000], "ShakeTimeout", [8, 180],
    "FishTol", [0, 60], "BarTol", [0, 60], "ArrowTol", [0, 60],
    "Item1On", [0, 1], "Item1Min", [1, 600], "Item2On", [0, 1], "Item2Min", [1, 600],
    "Present", [0, 1], "Parry", [0, 1], "TellRare", [0, 1], "RareOne", [2, 10000000], "RareWorth", [100, 99999999],
    "TellBait", [0, 1], "BaitLow", [5, 100000], "TellGone", [0, 1], "TellHour", [0, 1], "TellPicture", [0, 1],
    "BaitAuto", [0, 1], "Rejoin", [0, 1], "WayBack", [0, 1],
    "RollShiny", [0, 1], "RollSpark", [0, 1], "RollTimes", [0, 15], "RollTries", [1, 100000], "RollSpend", [0, 9000000000],
    "GunTurn", [0, 1], "GunPresent", [0, 1], "GunDive", [0, 1], "GunMost", [0, 100000], "SpearMost", [0, 100000], "HuntFar", [50, 5000], "HuntAir", [0, 600],
    "WishMost", [1, 10000], "Swap", [0, 1], "Phone", [0, 1], "Bot", [0, 1],
    "Lifetime", [0, 999999999])
global Cfg := Map()
LoadSettings()

; ------------------------------------------------------------------- state ---
global State := "stopped"        ; stopped / run / paused
global Job := "fish"             ; what it does: fish, roll (appraising) or gun (harpooning)
global LoopActive := false
global Holding := false          ; is the macro holding the left mouse button?
global View := {hwnd: 0, x: 0, y: 0, w: 0, h: 0}
global Cap := Grabber(), CapShake := Grabber(), CapCast := Grabber(), CapFill := Grabber(), CapBar := Grabber(), CapRod := Grabber()
global Presets := "Abyssal/Rod Of The Depths=020000000000020000000000020100000100002423121300000112111200130032123200255553812742112122101220001311220100002354824200000113111100000000000000"             ; pictures of rods it knows from the start
global Status := "Ready"
global ShowSight := false
global Stats := NewStats()
global ItemDue := Map(1, 0, 2, 0)
global BadSpots := [], Guesses := []
global HotLines := []            ; where the hotbar's white lines are
global HotU := 0                 ; how big the hotbar is, 0 = not measured
global HotFor := ""              ; the window it was measured in
global HotSeen := ""             ; the window in which the slot in your hand was seen
global CastOff := 0              ; how early (-) or late (+) the last cast was, in ms
global ShotCount := 0            ; problem screenshots saved since the start
global CastPower := 0            ; how full the bar was on the last cast, in %
global CastLog := []             ; the last 40 casts, in %
global Loose := false            ; accept reel colors that are a bit off?
global Rod := NewRod()
global RingAt := 0               ; when a clear SHAKE button (text and ring) was last found

; ------------------------------------------------------------------ window ---
global Ui := {}, Hud := 0, Picker := 0, Families := []
; colors of the window
global Ink := {water: 0xFF14203A, dock: 0xFF1D2D4D, rope: 0xFF324873, field: 0xFF2A4068, hot: 0xFF375285, snow: 0xFFF1F4F1
    , fog: 0xFF9DB0CF, cap: 0xFF7CCB62, lantern: 0xFFFFB84D, lit: 0xFFFFCB7A, dark: 0xFF1A1408, miss: 0xFFF08A7E}
global LogLines := []            ; newest first
global Busy := false             ; in the middle of a cast or reel? then don't redraw
global NewFish := 0              ; the fish that was just caught, until it has been read
global LateFish := []            ; the ones before it, if there was no time to read them yet
global RodPic := 0               ; picture of the hotbar slot in your hand
global RodX := 0                 ; where the rod's slot starts, on screen
global RodW := 0                 ; and how wide it is
global Reeling := false
global BestFit := 0                ; how well the present's message matched
global HotLimit := 0.75            ; how much of a slot's outline has to be white
global OwnBar := 0                ; the rod's own reel bar, once it's known how it looks
global GoodOwn := 0               ; the last one that worked for a whole fight
global FalseOwn := -9999       ; when something only looked like that one
global FalseReel := -9999      ; when something only looked like the reel bar
global ReelRow := 0              ; the height where the reel bar rests
global FightEnd := -9999         ; when the last fight was over
global HotBack := -9999          ; when the hotbar came back at the end of it
global HotWait := 430            ; from then on, how long until the game takes the next click
global HeldOther := false        ; might something else than the rod be in your hand?
OnError Trouble
if (A_Args.Length && A_Args[1] = "/allow")
    TabOut.Allow()
if (A_Args.Length && (A_Args[1] = "/smooth" || A_Args[1] = "/unsmooth"))
    Frames.Do(A_Args[1] = "/smooth")
if (A_Args.Length && A_Args[1] = "/tabout") {
    ; only the window with the second desktop. F1 and the others belong to the macro in there
    Suspend(true), TabOut.Open()
    return
}
if (A_Args.Length > 2 && A_Args[1] = "/phone") {
    Suspend(true), PhoneServer.Open()
    return
}
CloseOthers()
BuildGui()
BuildHud()
SetTimer Tick, 250
if (A_Args.Length > 1 && A_Args[1] = "/again")
    SetTimer GoOn, -1500
OnExit (*) => (Phone.Again(), SaveRod(), ReleaseMouse(), Keys.Release(), TabIn.on ? TabIn.Shell(true) : 0, 0)
TabIn.Begin()
SetTimer(() => TabIn.Dead(), 5000)
OnMessage(0x5F1, (wp, *) => (SetTimer(() => Slot.Asked_(wp), -10), 1))
OnMessage(Phone.msg, (wp, *) => (SetTimer(() => Phone.Do(wp), -10), 1))
SetTimer(() => Phone.Keep(), 1000)
if !TabIn.on {
    if !Slot.Find()
        Boot.Restore()
    SetTimer(() => Slot.Tick(), 500)
}

F1:: StartMacro()
F2:: PauseMacro()
F3:: StopMacro("Stopped")
F4:: ToggleSight()
F5:: OpenPicker()
F6:: TeachKey()

; ============================================================== main loop ====
MainLoop() {
    global LoopActive, Busy, HotLimit := 0.75
    if LoopActive
        return
    LoopActive := true
    needEquip := true, fails := 0, errors := 0, errorAt := 0
    loop {
        try {
            while (State != "stopped") {
                if (State = "paused") {
                    needEquip := true
                    Sleep 50
                    continue
                }
                if Lost {
                    needEquip := true, fails := 0
                    GetBack()
                    continue
                }
                if !RobloxReady() {
                    needEquip := true
                    Sleep 200
                    continue
                }
                if (Job = "roll" || Job = "wish") {
                    if (Job = "roll")
                        Roll.Run()
                    else
                        Altar.Run()
                    Sleep 50
                    continue
                }
                ; once after each start: what's in the hotbar?
                if (!Trip.kit && !Hunt.ByHand && HotbarState() != "hidden" && A_TickCount - FightEnd > 1500)
                    Trip.kit := true, SeeKit()
                if Trip.due {
                    needEquip := true
                    TakeTrip()
                    continue
                }
                if (Cfg["StopMinutes"] > 0 && RunSeconds() >= Cfg["StopMinutes"] * 60) {
                    StopMacro("Time limit reached")
                    break
                }

                if Hunt.On {
                    if (Trip.noted || !Cfg["WayBack"] || Hunt.ByHand || (Trip.noted := NoteSpot()))
                        Hunt.Turn()
                    continue
                }

                ; already in the middle of a reel (just resumed, or an early bite)?
                if (r := StillFighting()) || (r := Catchup.Stay()) {
                    Catchup.cut := 0
                    if ((how := Reel(r)) = "done")
                        fails := 0, Awake.Good()
                    else if (how = "interrupted")
                        Catchup.Away()
                    Nap(Cfg["AfterReel"] + 1)
                    continue
                }
                if !Alive()
                    continue
                Catchup.Over()

                if (needEquip && Cfg["CastMode"] = "Timed" && !SwapToRod())
                    continue
                needEquip := false
                if (!Trip.noted && Cfg["WayBack"] && !(Trip.noted := NoteSpot()))
                    continue
                if !UseItems()
                    continue
                r := Cast()
                if !r {
                    needEquip := true
                    continue
                }
                if (r = "nobar") {
                    SaveShot("no-power-bar")
                    if !Awake.Failed(++fails) {
                        StopMacro("Can't see the cast power bar. Is your rod in slot " Cfg["RodSlot"] "?")
                        break
                    }
                    AddLog("No cast power bar. Trying again")
                    continue
                }

                ; if it wasn't a fight but only looked like one, go on waiting for the bite
                thrown := A_TickCount, r := Shake(thrown), how := ""
                while (IsObject(r) && (how := Reel(r)) = "false")
                    r := Shake(thrown)
                if (r = "interrupted") {
                    needEquip := true
                    if (HotbarState() = "hidden")
                        Catchup.Away()
                    continue
                }
                if (r = "missed") {
                    AddLog("Couldn't make out the reel bar in this fight. There's a picture of it in the problems folder")
                    NoteCatch(), NewFish.maybe := true, Stats.unsure++, needEquip := true
                    if !Awake.Failed(++fails) {
                        StopMacro("Can't make out the reel bar of this rod")
                        break
                    }
                    continue
                }
                if (r = "away") {
                    Awake.WasEmpty(), Awake.Failed(++fails)
                    AddLog("Nothing was in your hand after that cast. Casting again")
                    FreshRod()
                    continue
                }
                if r {
                    fails := 0, Awake.Good()
                    if (how = "interrupted")
                        Catchup.Away()
                    if (how = "interrupted" || !Nap(Cfg["AfterReel"] + 1))
                        needEquip := true
                    continue
                }

                ; no bite before the timeout
                fails++, Stats.nobite++
                needEquip := true
                waited := Round((A_TickCount - thrown) / 1000)
                if !Awake.Failed(fails) {
                    AddLog("Tip: check the pictures in the 'problems' folder next to the macro.")
                    StopMacro(fails " casts in a row got no bite")
                    break
                }
                AddLog("No bite after " waited " s. Taking the rod out again and casting"), Daily.Close()
                if (!Lost && Cfg["CastMode"] != "Timed")
                    FreshRod()
            }
        } catch as e {
            ReleaseMouse()
            AddLog("Error: " e.Message " (line " e.Line ")")
            ; one odd moment shouldn't end the whole night
            errors := A_TickCount - errorAt > 600000 ? 1 : errors + 1, errorAt := A_TickCount
            if ((errors < 6 || Awake.going) && State = "run") {
                Busy := false, needEquip := true
                Sleep errors < 6 ? 1000 : 20000
                continue
            }
            StopMacro("Stopped by an error, see the log")
        }
        break
    }
    ReleaseMouse()
    ToolTip
    Busy := false, LoopActive := false
}

; True while the macro may keep sending input.
Alive() {
    if (State = "run" && !Lost && WinActive("ahk_id " View.hwnd)) {
        CheckGone()
        if (State = "run" && !Lost)
            return true
    }
    ReleaseMouse()
    if Keys.down.Count
        Keys.Release()
    return false
}

; Sleep that gives up as soon as the macro is paused, stopped or loses Roblox.
Nap(ms) {
    end := A_TickCount + ms
    while ((left := end - A_TickCount) > 0) {
        if !Alive()
            return false
        if (NewFish && !Busy)
            SnapCatch()
        Sleep Min(left, 15)
    }
    return Alive()
}

RobloxReady() {
    global View
    static lost := 0
    hwnd := FindRoblox()
    if !hwnd {
        SetStatus("Waiting for Roblox to open")
        if !lost
            lost := A_TickCount
        else if (A_TickCount - lost > 8000) {
            lost := 0
            if (Cfg["Rejoin"] && !NobodyThere()) {
                ; somebody is there, so it was closed on purpose
                if (State = "run" && !FindRoblox())
                    Gone("Roblox closed", "closed")
            } else
                Gone("Roblox closed")
        }
        return false
    }
    lost := 0
    if !WinActive("ahk_id " hwnd) {
        SetStatus("Click back into Roblox to continue"), InFront(hwnd)
        return false
    }
    return ReadView(hwnd)
}

FindRoblox() {
    for exe in ["RobloxPlayerBeta.exe", "ApplicationFrameHost.exe", "Windows10Universal.exe"]
        if (hwnd := WinExist("Roblox ahk_exe " exe))
            return hwnd
    return 0
}

ReadView(hwnd) {
    global View
    try WinGetClientPos &x, &y, &w, &h, "ahk_id " hwnd
    catch
        return false
    if (w < 400 || h < 300) {
        SetStatus("Make the Roblox window bigger")
        return false
    }
    View := {hwnd: hwnd, x: x, y: y, w: w, h: h}
    return true
}
; The way back, after getting into the game again. If it doesn't work, it starts over
; from the beginning, three times at most.
TakeTrip() {
    global Lost
    Trip.busy := true, began := A_TickCount
    r := GoBack()
    Trip.busy := false
    Keys.Release()
    if (r = "interrupted")
        return
    for line in Trip.log
        Note2File("way.txt", (A_Index = 1 ? FormatTime(, "MM-dd HH:mm:ss") "  " r "`r`n" : "") "    " line "`r`n")
    if (r = "ok") {
        Trip.due := false, Trip.tries := Trip.rests := 0
        if !BackToRod()
            return
        AddLog("Back at your spot after " Span((A_TickCount - began) / 1000))
        if Cfg["TellGone"]
            Discord.Say("Back at your spot", (Cfg["SpotName"] = "" ? "" : Cfg["SpotName"] ". ") "Fishing again.", 0x7CCB62)
        return
    }
    AddLog("The way back didn't work: " r)
    picture := KeepScreen("way")
    if (++Trip.tries < 3 && !RegExMatch(r, "no GPS|showed me|Windows can't|found no|no way that I know")) {
        if Cfg["TellGone"]
            Discord.Say("The way back didn't work", r "`nStarting over from the beginning.", 0xFFB84D, picture, true)
        ; leaving and joining again puts you back at the start
        Lost := {why: "", code: "", at: A_TickCount, working: false}
        return
    }
    ; Something in the way that can be gone later? Then have a rest and start over
    if (!RegExMatch(r, "no GPS|showed me|Windows can't|found no|no way that I know") && ++Trip.rests <= 12) {
        AddLog("Trying the way back again in 10 minutes")
        if (Cfg["TellGone"] && Trip.rests = 1)
            Discord.Say("Couldn't get back to your spot yet", r "`nTrying again every 10 minutes.", 0xFFB84D, picture, true)
        SetStatus("Trying the way back again in 10 minutes")
        if Rest(600000)
            Trip.tries := 0, Lost := {why: "", code: "", at: A_TickCount, working: false}
        return
    }
    if Cfg["TellGone"]
        Discord.Say("Couldn't get back to your spot", r "`nFishing right where you came back, if there's water.", 0xF08A7E, picture, true)
    Trip.due := false, Trip.tries := Trip.rests := 0
    BackToRod()
    AddLog("Fishing right here instead")
    Daily.Close(true)
}

; ================================================================ actions ====
; Only for Timed casts, which can't tell if the rod is out: going to another
; slot first means the rod always ends up in your hand.
SwapToRod() {
    SetStatus("Equipping rod")
    Tap(Cfg["SwapSlot"])
    if !Nap(450)
        return false
    Tap(Cfg["RodSlot"])
    return Nap(700)
}

; Returns true, "nobar" (the power bar never showed up) or false (interrupted).
; Clicks as soon as the hotbar is back. If the game wasn't ready yet, nothing
; happens, so it lets go and tries again right away.
Cast() {
    global HotWait
    SetStatus("Casting")
    began := A_TickCount, idle := idleAt := 0, next := began - FightEnd < 1500
    loop {
        MoveMouse(View.w * 0.5, View.h * 0.45)
        if (!Nap(20) || !WaitForHotbar(3000) || !TakeRodOut())
            return false
        SeeRod()
        hotX := HotLines.Clone()
        SnapCatch(true), HotPic.Keep()
        global Busy := true
        HoldMouse(true)
        ok := Cfg["CastMode"] = "Perfect" ? PerfectRelease(hotX) : Nap(Cfg["CastHold"])
        HoldMouse(false)
        Busy := false
        if !ok
            return false
        ; the first click after a fight: was it too early? Then wait a bit longer the next time
        if next
            HotWait := ok = "idle" ? Min(900, HotWait + 90) : Max(430, HotWait - 10), next := false
        ; Never saw the bar? A line may have gone out anyway, so look for a bite.
        if (ok = "nobar") {
            SaveShot("bar-not-seen")
            ok := HandEmpty() ? "away" : WaitForBite(3000)
            if (ok = "interrupted")
                return false
        }
        if (ok = 1 || ok = "unsure") {
            Stats.casts++, Stats.unseen += ok = "unsure"
            return Nap(Cfg["CastWait"])
        }
        if !Nap(70)
            return false
        if (A_TickCount - began > 20000)
            return "nobar"
        ; The rod is in your hand, but it takes no clicks? Or it isn't in your hand at all? The
        ; game does that now and then right after a catch. Taking it out again helps
        if (ok = "idle" && !idle++)
            idleAt := A_TickCount
        if (ok = "idle" && (idle < 3 || A_TickCount - idleAt < 1000))
            continue
        AddLog(ok = "idle" ? "The rod takes no clicks. Taking it out again" : ok = "away" ? "The game put your rod away. Taking it out again" : "No power bar. Taking the rod out again")
        idle := 0, Daily.Close()
        if !FreshRod()
            return false
    }
}

; =========================================================== never stand still ====
; Casting can go wrong in ways that look fine: the rod is in your hand but takes no
; clicks anymore, or the game put it away right after it was taken out, or the line never
; went out. This notices it by what should have happened by now, and gets it going again.
class Awake {
    static at := 0              ; the last time a fish was on the line
    static first := []          ; ms from casting to the first SHAKE (or the fish)
    static next := []           ; ms from one SHAKE to the next (or the fish)
    static casts := []          ; the last 12 casts: 1 = nothing came
    static slack := 1.0, tries := 0, told := false, joined := -9999999, empty := 0, emptyAt := 0, going := false
    ; a new start
    static Reset() {
        this.at := A_TickCount, this.slack := 1.0, this.tries := 0, this.told := false, this.empty := 0, this.first := [], this.next := [], this.casts := []
        this.going := A_Args.Length > 1 && A_Args[1] = "/again"
    }
    ; there's a fish, so everything works
    static Good() {
        this.at := A_TickCount, this.slack := 1.0, this.tries := 0, this.told := false, this.empty := 0, this.going := true, this.Ended(0)
    }
    static Ended(none) {
        this.casts.Push(none)
        if (this.casts.Length > 12)
            this.casts.RemoveAt(1)
    }
    static Note(list, ms) {
        list.Push(ms)
        if (list.Length > 40)
            list.RemoveAt(1)
    }
    ; How long to wait for the next thing: a bit longer than it ever took. How fast fish
    ; bite depends on the rod, the bait and the place, so it's learned from your own casts
    static Limit(list, least) {
        most := Cfg["ShakeTimeout"] * 1000
        if (list.Length < 3)
            return Min(most, 20000 * this.slack)
        all := []
        for v in list {
            i := all.Length + 1
            while (i > 1 && all[i - 1] > v)
                i--
            all.InsertAt(i, v)
        }
        ; Too many of the last casts brought nothing? Then fish take longer now
        none := 0
        for v in this.casts
            none += v
        more := none > 3 && none > this.casts.Length * 0.3 ? 1 + (none / this.casts.Length - 0.3) * 4 : 1
        return Min(most, Max(all.Length < 8 ? 12000 : least, all[Ceil(all.Length * 0.95)] * 1.6 + 2500) * this.slack * more)
    }
    ; can the hotbar be trusted when it says that nothing is in your hand?
    static CanTell() => this.empty < 4 || A_TickCount - this.emptyAt > 180000
    ; the fish is on the line
    static Bite(seen, signAt, learn) {
        if learn
            this.Note(seen ? this.next : this.first, A_TickCount - signAt)
    }
    static WasEmpty() {
        this.empty := this.CanTell() && this.empty < 4 ? this.empty + 1 : 1, this.emptyAt := A_TickCount
    }
    ; A cast without a fish. It never gives up as long as it worked before: it only tries
    ; harder. Returns false if it never worked since the start
    static Failed(fails) {
        global Lost
        this.tries++, this.slack := this.tries < 3 ? 1.0 : Min(4, this.slack * 1.35)
        if (!this.going && fails >= Cfg["StopFails"])
            return false
        quiet := A_TickCount - this.at
        if (quiet > 150000 && !this.told) {
            this.told := true, picture := KeepScreen("stuck")
            AddLog("No fish for " Span(Round(quiet / 1000)) ". Still trying, the rod is taken out again before every cast")
            if Cfg["TellGone"]
                Discord.Say("No fish for " Span(Round(quiet / 1000)), "Still trying. If it doesn't work, I join the game again.", 0xFFB84D, picture, true)
        }
        ; still nothing? Then something in the game is stuck, and only joining again helps
        if (quiet > 300000 && this.going && Cfg["Rejoin"] && Cfg["WayBack"] && A_TickCount - this.joined > 1200000) {
            this.joined := this.at := A_TickCount, this.told := false
            AddLog("No fish for " Span(Round(quiet / 1000)) ". Joining the game again")
            Lost := {why: "", code: "", at: A_TickCount, working: false}
        } else if (this.tries > 6 && !Nap(Min(8000, 1000 * (this.tries - 6))))
            return true
        return true
    }
}

; Puts the rod away and takes it out again, and makes sure that it stays in your hand:
; sometimes the game puts it away once more. Returns false if interrupted
FreshRod() {
    key := Cfg["RodSlot"], steady := false
    SetStatus("Taking the rod out again")
    if !WaitForHotbar(3000)
        return false
    loop 5 {
        turn := A_Index, state := HotbarState()
        if (state = "unsure" || state = "hidden") {
            ; too bright to see it. Going to another slot first means it ends up in your hand
            Tap(Cfg["SwapSlot"])
            if !Nap(500)
                return false
            Tap(key)
            return Nap(800)
        }
        if (state = "out") {
            held := Slots.Held(), Tap(key)
            ; something else was in your hand? Then the key took the rod out right away
            if (held != "" && held != key) {
                if !Nap(600)
                    return false
            } else if ((r := WaitHot("away", 800)) = "")
                return false
        }
        if (HotbarState() = "away") {
            if !Nap(150 + 200 * turn)
                return false
            if (HotbarState() = "away")
                Tap(key)
            if ((r := WaitHot("out", 900)) = "")
                return false
        }
        ; is it still there after a moment?
        end := A_TickCount + 700, there := all := 0
        while (A_TickCount < end) {
            all++, there += HotbarState() != "away"
            if !Nap(30)
                return false
        }
        if (there >= all - 1 && HotbarState() != "away")
            return true
    }
    return true
}
; Waits until the hotbar looks like that: true, false (it didn't) or "" (interrupted)
WaitHot(state, ms) {
    end := A_TickCount + ms, n := 0
    while (A_TickCount < end) {
        n := HotbarState() = state ? n + 1 : 0
        if (n > 1)
            return true
        if !Nap(25)
            return ""
    }
    return false
}

; Is the hotbar really on the screen? Snow behind it can look like one. So remember how its
; names and lines looked right before the cast, and compare: only the edges count, not how
; bright it is
class HotPic {
    static was := 0, vw := 0
    static Read() {
        static cap := Grabber()
        k := HotK(), wide := Min(View.w, Round(845 * k)), fx := (View.w - wide) // 2, fy := Round(HotY(0.952))
        cap.Grab(View, fx, fy, wide, Round(54.8 * k))
        out := [], n := cap.w // 3 - 2
        loop 6 {
            p := cap.ptr + Round((A_Index - 0.5) * cap.h / 6) * cap.stride, v := NumGet(p, "UInt") >> 8 & 255
            loop n
                q := NumGet(p + A_Index * 12, "UInt") >> 8 & 255, out.Push(q - v), v := q
        }
        return out
    }
    static Keep() {
        this.was := this.Read(), this.vw := View.w
    }
    ; 0 = something else, 1 = exactly the same
    static Same() {
        if (!this.was || this.vw != View.w)
            return 0
        now := this.Read(), a := b := ab := 0
        if (now.Length != this.was.Length)
            return 0
        for i, v in this.was
            w := now[i], a += v * v, b += w * w, ab += v * w
        return a && b ? ab / Sqrt(a * b) : 0
    }
}
; nothing in your hand, and that's sure
HandEmpty() => HotbarState() = "away" && Awake.CanTell() && HotPic.Same() > 0.6

; Something else came in front of Roblox by itself, like a message of Windows or an update?
; When nobody touched the mouse since, nobody's there to click it away
InFront(hwnd) {
    static since := 0, seenAt := 0, last := -99999
    if (A_TickCount - seenAt > 3000)
        since := A_TickCount
    seenAt := A_TickCount
    quick := TabIn.on || Catchup.cut && A_TickCount - Catchup.cut < 60000
    if (A_TickCount - since < (quick ? 2500 : 15000) || A_TimeIdle < (quick ? 2300 : 14000) || A_TickCount - last < 20000 || !IsObject(MouseAt))
        return
    MouseGetPos &x, &y
    if (Abs(x - MouseAt.x) > 12 || Abs(y - MouseAt.y) > 12)
        return
    last := A_TickCount, title := ""
    try title := WinGetTitle("A")
    AddLog("Another window came in front of Roblox" (title = "" ? "" : " (" SubStr(title, 1, 40) ")") ". Going back to the game")
    try WinActivate("ahk_id " hwnd)
}

; Presses the rod's key only if the hotbar shows that nothing is being held.
TakeRodOut() {
    global HotLimit
    was := -1
    loop 3 {
        ; right after a catch the outline can be missing for a moment
        away := A_TickCount + 450
        while (HotbarState() = "away" && A_TickCount < away)
            if !Nap(25)
                return false
        if (A_TickCount < away) {
            ; or is something else in your hand? The number of its slot tells
            if ((held := Slots.Held()) = "" || held = Cfg["RodSlot"] || A_Index = 3)
                return true
            if !Nap(70)
                return false
            if (Slots.Held() != held)
                continue
            SetStatus("Taking the rod out"), was := -1
            Tap(Cfg["RodSlot"])
            if !Nap(600)
                return false
            continue
        }
        ; Did the key change how much one slot stands out? Then its outline just looks a bit
        ; different, and it's in your hand when that is stronger. Remember that
        score := HotScore()
        if (was >= 0 && Abs(was - score) > 0.15) {
            HotLimit := Max(0.3, Min(0.75, (was + score) / 2))
            if (score > was)
                return true
        }
        was := score
        SetStatus("Taking the rod out")
        Tap(Cfg["RodSlot"])
        if !Nap(800)
            return false
    }
    return true
}

; "out": something is in your hand (its slot has a white outline)
; "away": the hotbar is there but no slot is outlined
; "hidden": no hotbar, which is normal while casting and reeling
; "unsure": the hotbar is there, but what's behind it is too bright to tell
HotLook() {
    vw := View.w, vh := View.h
    fx := Round(vw * 0.28), fy := Max(0, Round(HotY(0.932)))
    CapBar.Grab(View, fx, fy, Round(vw * 0.44), vh - fy)
    return ReadHotbar(CapBar, vh, vh - CapBar.h)
}

; ============================================================ how big things are ====
; The hotbar isn't bigger or smaller with the window: it has a size of its own, and that
; depends on the size of everything in Windows (100%, 125%, 150%). HotU says how big it is
; here, compared to a slot of 67 pixels. 0 = not known yet, then it's taken from the window.
HotK() => HotU ? HotU : View.h / 1369
; a height in the hotbar, given as part of a window that's 1369 high
HotY(part) => View.h - (1 - part) * 1369 * HotK()

; The slot of what's in your hand has a white outline, and that's a square at the bottom of
; the window. So look for one of any size. Returns true if it's known now
FitHotbar() {
    global HotU, HotFor
    static cap := Grabber(), last := 0, tries := 0, maybe := 0
    size := View.w "x" View.h
    if (HotFor != size)
        HotU := 0, HotFor := size, tries := 0, last := 0, maybe := 0
    else if (tries < 0)
        return true
    if (A_TickCount - last < (tries < 12 ? 400 : 5000))
        return false
    last := A_TickCount, tries++, tall := Min(View.h, 200), fx := Round(View.w * 0.12)
    cap.Grab(View, fx, View.h - tall, Round(View.w * 0.76), tall), lines := []
    ; upright white lines that end just above the edge of the window
    loop cap.w - 8 {
        x := A_Index + 3, p := cap.ptr + x * 4, y := tall - 2, top := low := 0, miss := 0
        while (y > 2 && (low || y > tall - 16)) {
            if ((NumGet(p + y * cap.stride, "UInt") & 0xC0C0C0) = 0xC0C0C0)
                low := low ? low : y, top := y, miss := 0
            else if (low && ++miss > 3)
                break
            y--
        }
        if (low - top < 34 || low - top > 150)
            continue
        ; thin: what's next to it is darker
        dark := 0
        loop 5
            q := top + (low - top) * A_Index // 6, dark += Lum(cap.Pixel(x - 3, q)) < 190 || Lum(cap.Pixel(x + 3, q)) < 190
        if (dark < 4)
            continue
        if (lines.Length && x - lines[-1].x < 4) {
            if (low - top > lines[-1].tall)
                lines[-1] := {x: x, tall: low - top, low: low}
        } else
            lines.Push({x: x, tall: low - top, low: low})
    }
    ; two of them as far apart as they are high
    was := HotU, done := [], guess := 0
    for i, a in lines
        for j, b in lines {
            d := b.x - a.x
            if (d < 34 || d > 150 || Abs(d - (a.tall + b.tall) / 2) > d * 0.12)
                continue
            u := Round(d / 67, 2), new := true
            for v in done
                new := new && Abs(v - u) > 0.02
            if !new
                continue
            done.Push(u), HotU := u
            if (HotLook() != "out" || HotLines.Length != 2)
                continue
            u := (HotLines[2] - HotLines[1]) / 67
            ; the number in the slot says it's one. If that can't be read, look twice
            if (Slots.Held() != "" || maybe && Abs(maybe - u) < 0.02) {
                HotU := u, tries := -1
                if (Abs(HotU / (View.h / 1369) - 1) > 0.03)
                    AddLog("Your hotbar has another size than usual here (" Round(HotU * 100) "%). Measured it")
                return true
            }
            guess := guess ? guess : u
            if (done.Length > 6)
                break 2
        }
    HotU := was, maybe := guess
    return false
}
; What the hotbar shows. If it can't be found, maybe it has another size here. And as long as
; it was never seen in this window, "hidden" means nothing: then only the line under the reel
; tells if there's a fight, and otherwise it's "unsure"
HotbarState() {
    global HotSeen
    static looked := 0, times := 0, seenAt := 0, first := 0
    state := HotLook(), size := View.w "x" View.h, now := A_TickCount
    if (state != "hidden" || Reeling)
        seenAt := now
    ; (something in a fight can look like it for a moment, that doesn't count)
    if (state = "out" && !Reeling && !Busy) {
        times++, first := times = 1 ? now : first
        if (times > 3 && now - first > 150)
            HotSeen := size
    } else if (state = "hidden" && !Busy && !Reeling) {
        times := 0
        ; gone for that long? Then it wasn't the hotbar, or it looks different now
        if (HotSeen = size && now - seenAt > 45000)
            HotSeen := ""
    }
    if (HotSeen = size || state != "hidden")
        return state
    if (!Busy && A_TickCount - looked > 300) {
        looked := A_TickCount
        if (FitHotbar() && (state := HotLook()) = "out") {
            HotSeen := size
            return state
        }
    }
    if Reeling
        return "hidden"
    at := GrabReel(OwnRow())
    return LineRow(Cap, at.row, at.left + at.track * 0.2302, at.left + at.track * 0.7688) = "" && !(OwnBar && OwnBar.HasProp("neck") && MeetSpecial(at, OwnRow())) ? "unsure" : "hidden"
}

; ------------------------------------------------------- when the colors are a bit off ---
; The fish in front of the white bar: a thin dark gap in it, over its whole height. That's
; there whatever its color is. Returns {x, row} or 0
FishGap(c, row, from, to, near, vw) {
    k := vw / 2560, x0 := Max(3, Round(from)), x1 := Min(c.w - 4, Round(to)), y1 := row + Round(15 * k), y2 := row - Round(15 * k)
    if (y2 - 20 * k < 0 || y1 + 20 * k >= c.h)
        return 0
    White(p) => (p & 255) > 214 && (p >> 8 & 255) > 214 && (p >> 16 & 255) > 214
    p := c.ptr + y1 * c.stride, q := c.ptr + y2 * c.stride, seen := 0, dark := 0, best := 0, x := x0
    while (x <= x1) {
        a := White(NumGet(p + x * 4, "UInt")), b := White(NumGet(q + x * 4, "UInt"))
        if (a && b) {
            wide := x - dark
            if (dark && seen > 12 * k && wide > 5 * k && wide < 26 * k) {
                mid := (dark + x - 1) / 2
                ; it goes on above and below the bar, in the same color
                v := c.Pixel(mid, row), up := down := 255
                for d in [29, 32, 35]
                    up := Min(up, Unlike(v, c.Pixel(mid, row - d * k))), down := Min(down, Unlike(v, c.Pixel(mid, row + d * k)))
                if (up < 44 && down < 44 && Lum(v) < 150 && (!best || Abs(mid - near) < Abs(best.x - near)))
                    best := {x: mid, row: row}
            }
            dark := 0, seen++
        } else if !dark
            dark := x
        if (dark && x - dark > 30 * k)
            seen := 0
        x++
    }
    return best
}
; how different two colors are
Unlike(a, b) => Max(Abs((a >> 16 & 255) - (b >> 16 & 255)), Abs((a >> 8 & 255) - (b >> 8 & 255)), Abs((a & 255) - (b & 255)))
; While the fish is outside, the bar isn't white: it's see-through, and red, yellow or
; green. But it has one color from end to end, it's as wide as before, and it's a bit
; higher than the dark track. long: how many pixels wide it should be
DimBar(c, row, from, to, vw, long) {
    k := vw / 2560, x0 := Max(0, Round(from)), x1 := Min(c.w - 1, Round(to)), y := row + Round(14 * k), hop := Max(2, Round(3 * k)), slack := 16 * k
    if (long < 30 || row - 24 * k < 0 || row + 24 * k >= c.h || x1 - x0 < 60)
        return 0
    p := c.ptr + y * c.stride, best := 0, bestGap := long * 0.035 + 2 * hop
    for part in [0.5, 0.3, 0.7, 0.15, 0.85] {
        seed := x0 + (x1 - x0) * part
        if (best && seed > best.barL && seed < best.barR)
            continue
        ; the color here, and how far it goes to both sides. Something small in front of it is no end
        m := NumGet(p + Round(seed) * 4, "UInt"), ends := []
        for way in [-hop, hop] {
            x := last := Round(seed)
            while ((x += way) >= x0 && x <= x1 && Abs(x - last) <= slack)
                if (Unlike(NumGet(p + x * 4, "UInt"), m) <= 14)
                    last := x
            ends.Push(last)
        }
        gap := Abs(ends[2] - ends[1] - long)
        if (gap >= bestGap)
            continue
        ; higher than the track?
        same := other := 0
        loop 7 {
            q := ends[1] + (ends[2] - ends[1]) * A_Index / 8, same += Unlike(m, c.Pixel(q, row + 23 * k)) < 26 && Unlike(m, c.Pixel(q, row - 23 * k)) < 26
            ; and what's above and below it is something else
            other += Unlike(m, c.Pixel(q, row + 34 * k)) > 9 || Unlike(m, c.Pixel(q, row - 34 * k)) > 9
        }
        if (same >= 5 && other >= 4)
            bestGap := gap, best := {fish: -1, barL: ends[1], barR: ends[2], arrL: -1, arrR: -1, dim: true}
    }
    return best
}
; The normal white bar at the start of a fight, by its shape alone: white, 52 pixels high, in
; the middle, and the fish is a dark gap in it
FindWhite(c, vw, from, to) {
    k := vw / 2560, mid := (from + to) / 2, out := (to - from) * 0.035, y := Round(34 * k)
    White(x, y) => (v := c.Pixel(x, y), (v & 255) > 222 && (v >> 8 & 255) > 222 && (v >> 16 & 255) > 222)
    while (y < c.h - 92 * k) {
        if (White(mid - out, y) && White(mid + out, y)) {
            top := low := y
            while (top > 0 && White(mid - out, top - 1))
                top--
            while (low < c.h - 1 && White(mid - out, low + 1))
                low++
            if (Abs(low - top + 1 - 52 * k) < 7 * k) {
                cy := Round((top + low) / 2)
                if ((g := FishGap(c, cy, from, to, mid, vw)) && Abs(g.x - mid) < 12 * k) {
                    r := ReadBar(c, cy, from, to, vw), r.cy := cy, r.fish := g.x, r.thick := true
                    if (r.barL >= 0 && Abs(r.barL + r.barR - 2 * mid) < 16 * k && r.barL > from + 8 * k)
                        return r
                }
            }
            y := Max(y, low)
        }
        y += Max(2, Round(9 * k))
    }
    return 0
}

; Is there a fight on the screen? Right after one, its bar may still be sliding
; away, so only one that rests at its usual height counts. Returns its place.
; ------------------------------------------------------------------ never leave a fish alone
; Something came in front of Roblox, or the bar couldn't be made out, and there's a fish on the
; line? Then nobody would click, and the fish gets away. So as long as the reel is there, look
; for its bar again and again, and click evenly until it's found
class Catchup {
    static cut := 0, told := 0, said := 0, turned := 0

    ; the hotbar is gone and the frame of the progress line is there
    static Sees() {
        if (A_TickCount - FightEnd < 400 || HotbarState() != "hidden")
            return false
        at := GrabReel(OwnRow())
        return LineRow(Cap, at.row, at.left + at.track * 0.2302, at.left + at.track * 0.7688) != "" || MeetSpecial(at, OwnRow())
    }
    ; Stays with a fight that's already going on. Returns the reel once its bar is found, or 0
    ; when there's no fight (any more)
    static Stay() {
        if !this.Sees()
            return 0
        global Busy := true
        try
            return this.Look()
        finally {
            HoldMouse(false)
            Busy := false
        }
    }
    static Look() {
        began := A_TickCount, seen := began, hits := 0, this.told := 0
        loop {
            if !Alive() {
                this.Away()
                return 0
            }
            if (r := StillFighting()) || (r := MeetOwn()) || A_TickCount - began > 500 && (r := this.Loose())
                return r
            if (HotbarState() = "out")
                return 0
            if this.Sees()
                seen := A_TickCount, hits++
            else if (A_TickCount - seen > 500)
                return 0
            if (A_TickCount - began > 350 && hits > 3)
                this.Hover()
            Sleep 5
        }
    }
    static Loose() {
        r := LookForReel(2, true)
        return r && ReelRow && Abs(r.cy - ReelRow) >= View.h * 0.03 ? 0 : r
    }
    ; Holding pushes the bar to the right, letting go to the left. As long of one as of the other
    ; keeps it about where it is, and that's where most fish are most of the time
    static Hover() {
        if (A_TickCount - this.turned < 62)
            return
        this.turned := A_TickCount, HoldMouse(!Holding)
        if !this.told {
            this.told := A_TickCount
            if (A_TickCount - this.said > 60000 || !this.said) {
                this.said := A_TickCount
                AddLog("There's a fish on, but its bar can't be made out. Clicking evenly until it can"), SaveShot("bar-unclear")
            }
        }
    }
    ; the game isn't in front any more, in the middle of a fight
    static Away() {
        if (State != "run" || Lost)
            return
        if !this.cut {
            title := ""
            try title := WinGetTitle("A")
            AddLog("Another window came in front in the middle of a fight" (title = "" ? "" : " (" SubStr(title, 1, 40) ")") ". It goes on when Roblox is in front again")
        }
        this.cut := A_TickCount
    }
    ; ... and is it back, but the fight is over?
    static Over() {
        if !this.cut
            return
        if (HotbarState() = "out" || A_TickCount - this.cut > 60000)
            this.cut := 0, AddLog("That fight ended while Roblox wasn't in front, so I can't say how"), NoteCatch(), NewFish.maybe := true, Stats.unsure++
    }
}
StillFighting() {
    if (A_TickCount - FightEnd < 400 || HotbarState() = "out")
        return 0
    r := LookForReel(2)
    if (r && ReelRow && Abs(r.cy - ReelRow) >= View.h * 0.03)
        r := 0
    return (own := FindOwn(HotSeen = View.w "x" View.h ? 0.66 : 0.8)) ? own : r
}
; The same for a rod with a reel bar of its own, once it's known how that looks.
; least: how well its marker has to fit
; ------------------------------------------------------------------ the Oppressor
; Its reel is the neck of a guitar: black, with a pale line along the top and pale frets across.
; The bar is steel blue (see-through and dark while the fish is outside), the fish is a blade that
; reaches over both edges of the neck. Now and then a spiked ball comes down on a "!". White corners
; close in around it, and when the inside lights up, a right click with the bar on it parries.
; It answers the same questions as Skin, so the reeling works like with any other bar.
; All sizes are measured in a game that's 3440 wide, k makes them fit
class Neck {
    ready := true, good := true, live := true, wrong := 0, usual := 1, dx := 0, dc := 0, neck := true
    __New(vw, vh) {
        this.vw := vw, this.vh := vh, this.k := k := vw / 3440, this.track := vw * 0.404, this.lineAt := 0, this.width := 0.4 * this.track
        this.slope := 0, this.lastGood := 0, this.redAt := -9999, this.ring := 0, this.hitAt := -9999, this.level := 0, this.full := 0, this.off := 0
        this.same := 0, this.cand := 0, this.known := false, this.from := 0
    }
    ; How wide is the bar? It keeps its width during a fight, but the ball, the corners and the sparks cover
    ; bits of it, and then it only looks smaller. So a new width counts when it's been the same for a
    ; while with nothing in the way: soon at the start, where the bar stands still in the middle, or when
    ; it's wider than thought. Narrower in the middle of a fight has to last for much longer
    Measure(seen, calm, still) {
        if (!calm || seen < 0.1 * this.track || seen > 0.96 * this.track) {
            this.same := 0
            return
        }
        this.same := Abs(seen - this.cand) < 0.011 * this.track ? this.same + 1 : 1, this.cand := seen
        if (Abs(seen - this.width) < 0.011 * this.track) {
            this.width += (seen - this.width) * 0.2, this.known := true
            return
        }
        if (this.same >= (still ? 4 : this.known ? 40 : 6))
            this.width := seen, this.known := true, this.same := 0
    }
    Left(c) => (c.w - this.track) / 2
    static Px(c, x, y) {
        x := Round(x), y := Round(y)
        return x < 0 || y < 0 || x >= c.w || y >= c.h ? -1 : NumGet(c.ptr + y * c.stride + x * 4, "UInt")
    }
    ; pale blue like the frets, the line and the blade: 1. The same in red, right after a hit: 2
    static Pale(v, least := 95) {
        if (v < 0)
            return 0
        r := v >> 16 & 255, g := v >> 8 & 255, b := v & 255
        if (b >= least && b < 236 && Abs(r - b * 0.813) < 4.6 && Abs(g - b * 0.916) < 4)
            return 1
        return r >= 130 && g < r * 0.5 && b < r * 0.48 && r - g > 80 ? 2 : 0
    }
    ; how far is the line along the top off, and how much is it tilted? 0 when it isn't there
    Find(c, row, reach := 10) {
        k := this.k, left := this.Left(c), mid := c.w / 2, list := [], n := 0, red := 0
        reach := Round(reach * k * 1.35), y0 := Round(row - 36.5 * k)
        loop 26 {
            x := Round(left + this.track * (0.012 + 0.036 * (A_Index - 1))), n++
            y := y0 - reach, end := y0 + reach
            while (y <= end) {
                if (kind := Neck.Pale(Neck.Px(c, x, y), 136)) {
                    ; right below it is the neck: black, or the bar
                    v := Neck.Px(c, x, y + Ceil(9 * k)), q := Max(v >> 16 & 255, v >> 8 & 255, v & 255), z := Neck.Pale(Neck.Px(c, x, y - Ceil(9 * k)), 136)
                    if (v >= 0 && !z && (q < 62 || this.Solid(v))) {
                        list.Push({x: x - mid, y: y - y0}), red += kind = 2
                        break
                    }
                }
                y++
            }
        }
        if (list.Length < 7)
            return 0
        best := {n: 0}, tilt := reach > 14 * k ? 6 : 1
        loop 2 * tilt + 1 {
            s := (A_Index - tilt - 1) * 0.008, box := Map()
            for q in list
                y := Round(q.y - s * q.x), box[y] := (box.Has(y) ? box[y] : 0) + 1
            for y, m in box {
                m += (box.Has(y - 1) ? box[y - 1] : 0) + (box.Has(y + 1) ? box[y + 1] : 0)
                if (m > best.n || m = best.n && Abs(s) < Abs(best.s))
                    best := {n: m, dy: y, s: s}
            }
        }
        return best.n >= Max(7, list.Length * 0.6) ? {dy: best.dy, s: best.s, n: best.n, red: red > list.Length / 2} : 0
    }
    ; the color of the bar itself
    ; (right after a hit it's a bit redder)
    Solid(v, red := 0) {
        r := v >> 16 & 255, g := v >> 8 & 255, b := v & 255
        return b >= 68 && b < 178 && r > b * 0.68 && r < b * (red ? 0.825 : 0.785) && g > b * 0.83 && g < b * (red ? 0.925 : 0.905)
    }
    ; and while the fish is outside: dark, but not black, and not bluish
    static Dim(v) {
        r := v >> 16 & 255, g := v >> 8 & 255, b := v & 255
        return g >= 21 && g < 92 && g >= b && r >= 18 && g - r < 24
    }
    ; {x, c, w, dy, ms, bs}, all in pixels of c
    Look(c, row, mx, guess) {
        now := A_TickCount, k := this.k, left := this.Left(c), mid := c.w / 2
        near := now - this.hitAt < 2600 || now - this.redAt < 2600 || now - this.lastGood > 120
        ; where it was the last time, else further around that
        if (lvl := this.Find(c, row + this.off, 6))
            lvl.dy += this.off
        else if !(lvl := this.Find(c, row, 14))
            lvl := this.Find(c, row, 44)
        this.off := lvl ? lvl.dy : 0
        if !lvl {
            this.ring := 0
            ; A hit makes it jump, tilt and flash, and the ball covers a lot of it. It's still there
            return this.lastGood && now - this.lastGood < (near ? 1900 : 350) ? {x: mx, c: guess, w: this.width, dy: 0, ms: 0.8, bs: 0.3, guessed: true} : 0
        }
        this.lastGood := now, base := row + lvl.dy, s := lvl.s
        if lvl.red
            this.redAt := now
        this.level := lvl
        ring := this.ring := this.Ring_(c, base, s, left, mid)
        ; ---- the bar: the longest piece with its color
        step := Max(2, Round(4 * k)), x := left + 2, stop := left + this.track - 2, from := last := -1, best := {n: 0}, n := 0, kind := 0
        a0 := ring ? ring.a - 3 * k : -99, a1 := ring ? ring.b + 3 * k : -99
        while (x <= stop) {
            if (x >= a0 && x <= a1) {
                x += step
                continue
            }
            d := s * (x - mid), hits := dim := 0
            for off in [-27, -19, -11]
                if ((v := Neck.Px(c, x, base + d + off * k)) >= 0)
                    hits += this.Solid(v, lvl.red), dim += Neck.Dim(v)
            if (hits > 1 || dim > 1) {
                ; the frets, the blade and what flies around may cover a bit of it
                gap := 64 * k + (a1 > last && a0 < x && last > 0 ? a1 - a0 : 0)
                if (from < 0 || x - last > gap)
                    from := x, n := 0, kind := 0
                last := x, n++, kind += hits > 1 ? 1 : -1
                if (n > best.n)
                    best := {n: n, a: from, b: x, solid: kind > 0}
            }
            x += step
        }
        found := best.n * step > 0.13 * this.track
        if found {
            a := best.a - step / 2, b := best.b + step / 2, w := this.width
            ; An end that's behind the corners can't be seen. Then it's as wide as before
            hideA := ring && a > a0 && a < a1 + 4 * step, hideB := ring && b < a1 && b > a0 - 4 * step
            if (hideA && !hideB)
                a := Max(left, b - w)
            else if (hideB && !hideA)
                b := Min(left + this.track, a + w)
            else {
                seen := b - a, calm := !ring && now - this.hitAt > 2600 && now - this.redAt > 2600 && best.solid
                this.Measure(seen, calm, now - this.from < 1300 && Abs((a + b) / 2 - left - this.track / 2) < 0.02 * this.track), w := this.width
                ; a piece is covered, or something next to it has its color: go by the end that fits the guess
                if (Abs(seen - w) > 0.012 * this.track) {
                    if (Abs(b - w / 2 - guess) < Abs(a + w / 2 - guess))
                        a := b - w
                    else
                        b := a + w
                }
            }
            bar := (a + b) / 2, this.full := w
        }
        ; ---- the blade
        wild := now - this.hitAt < 1300 || now - this.redAt < 700
        m := this.Blade(c, base, s, mid, mx - (wild ? 0.1 : 0.22) * this.track, mx + (wild ? 0.1 : 0.22) * this.track, ring), m := m || wild ? m : this.Blade(c, base, s, mid, left, left + this.track, ring)
        return {x: m ? m.x : mx, c: found ? bar : guess, w: this.width, dy: Abs(lvl.dy) < 2 ? 0 : lvl.dy, ms: m ? 1 : 0.8, bs: found ? 1 : 0.3, red: lvl.red, unseen: !m}
    }
    ; the fish: pale over the neck, in it and below it
    Blade(c, base, s, mid, from, to, ring) {
        k := this.k, x := Max(4, Round(from)), to := Min(c.w - 5, to), best := {n: 0}
        while (x <= to) {
            d := base + s * (x - mid), v := Neck.Px(c, x, d - 27 * k), p := Neck.Pale(v, 178)
            if (p || Neck.Pale(Neck.Px(c, x, d + 53 * k), 92)) {
                n := 0
                for off in [-72, -64, -56, -50]
                    n += Neck.Pale(Neck.Px(c, x, d + off * k), 150) > 0
                for off in [-27, -19, -11]
                    n += Neck.Pale(Neck.Px(c, x, d + off * k), 172) > 0
                for off in [47, 53, 59, 65]
                    n += Neck.Pale(Neck.Px(c, x, d + off * k), 88) > 0
                if (n > best.n)
                    best := {n: n, a: x, b: x}
                else if (n = best.n && n && x - best.b < 12 * k)
                    best.b := x
            }
            x++
        }
        return best.n >= 8 && best.b - best.a < 34 * k ? {x: (best.a + best.b) / 2, n: best.n} : 0
    }
    ; the white corners: {x, w, a, b, glow}, or 0
    Ring_(c, base, s, left, mid) {
        k := this.k, x := Max(0, Round(left - 20 * k)), stop := Min(c.w - 1, Round(left + this.track + 20 * k)), runs := [], from := -1, need := 24 * k
        while (x <= stop + 1) {
            white := false
            if (x <= stop) {
                d := base + s * (x - mid)
                white := (Neck.Px(c, x, d - 45 * k) & 0xF0F0F0) = 0xF0F0F0 && (Neck.Px(c, x, d + 42.5 * k) & 0xF0F0F0) = 0xF0F0F0
            }
            if (white && from < 0)
                from := x
            else if (!white && from >= 0) {
                if (x - from >= need && x - from < 56 * k)
                    runs.Push({a: from, b: x - 1})
                from := -1
            }
            x++
        }
        for i, one in runs
            loop runs.Length - i {
                two := runs[i + A_Index], w := two.b - one.a
                if (w < 80 * k || w > 275 * k)
                    continue
                at := (one.a + two.b) / 2, d := base + s * (at - mid), dark := 0
                ; between them is the black diamond
                for q in [[-15, 0], [15, 0], [-9, -9], [9, 9], [0, -21], [0, 21]]
                    v := Neck.Px(c, at + q[1] * k, d + q[2] * k), dark += v >= 0 && (v >> 16 & 255) < 26 && (v >> 8 & 255) < 26 && (v & 255) < 32
                if (dark < 5)
                    continue
                ; lit up inside?
                lit := 0
                for q in [[one.a + 12 * k, -28], [two.b - 12 * k, -28], [one.a + 16 * k, -31], [two.b - 16 * k, -31]]
                    v := Neck.Px(c, q[1], d + q[2] * k), lit += v >= 0 && (v & 255) > 186 && (v >> 8 & 255) > 164 && (v >> 16 & 255) > 126 && (v & 255) > (v >> 16 & 255) + 12
                return {x: at, w: w / k, a: one.a, b: two.b, glow: w < 125 * k && lit > 1}
            }
        return 0
    }
    ; how full is the line below it?
    Progress(c, row, a, b) {
        if (!(lvl := this.level) || lvl.red || A_TickCount - this.redAt < 700 || A_TickCount - this.hitAt < 900)
            return ""
        y := row + 101 * this.k, mid := c.w / 2, n := last := miss := 0, x := a + 4 * this.k, step := (b - a) / 90
        while (x < b - 4 * this.k) {
            n++, was := last
            for off in [0, -2.5, 2.5]
                if ((v := Neck.Px(c, x, y + off * this.k + lvl.s * (x - mid))) >= 0 && (v & 255 > 116 || v >> 16 & 255 > 128)) {
                    last := n
                    break
                }
            ; where it ends, it ends. What shines further right is something else
            miss := last = was ? miss + 1 : 0
            if (miss > 4)
                break
            x += step
        }
        return !last ? 0.01 : Min(1, last / 88)
    }
    Real(w) => this.width / this.track
    RealFull(w) => (this.full ? this.full : this.width) / this.track
    Body(c, row, x) => this.Find(c, row, 10) ? 1 : 0
    StartLine(c, row, a, b) => true
    LearnLine(p*) => 0
    Any(p*) => 0
    About() => "Oppressor, " Round(this.width / this.track, 3) " wide"
    ; Is it on the screen? at: the picture of the reel, see GrabReel. slow: at the very start
    static one := 0
    static Meet(at, row) {
        global OwnBar
        if (!this.one || this.one.vw != View.w || this.one.vh != View.h)
            this.one := Neck(View.w, View.h)
        it := this.one, k := it.k
        if !(lvl := it.Find(Cap, at.row, 14))
            return 0
        ; the line alone could be something else. So the frets have to be there too, except where
        ; the bar is in front of them
        left := at.left, y := at.row + lvl.dy, mid := Cap.w / 2, hits := 0, no := 0
        for p in [0.0865, 0.169, 0.2737, 0.3865, 0.5245, 0.6863, 0.866] {
            x := left + it.track * p, d := y + lvl.s * (x - mid), ok := false
            loop 5
                if Neck.Pale(Neck.Px(Cap, x + A_Index - 3, d - 19 * k), 110) && Neck.Pale(Neck.Px(Cap, x + A_Index - 3, d - 9 * k), 110)
                    ok := true
            if ok
                hits++
            else if (v := Neck.Px(Cap, x, d - 19 * k)) >= 0 && !it.Solid(v) && !Neck.Dim(v)
                no++
        }
        if !hits
            return 0
        it.lastGood := 0, it.off := 0, it.from := A_TickCount, it.same := 0
        if (!(r := it.Look(Cap, at.row, mid, mid)) || r.HasProp("guessed") || r.bs < 0.5 || (hits < 2 || no > 2) && !it.ring)
            return 0
        if (OwnBar != it)
            OwnBar := it
        fish := (r.x - left) / it.track, center := (r.c - left) / it.track
        return {cy: row + lvl.dy, skin: it, fish: fish, center: center, place: at.row + lvl.dy, ms: 1, bs: 1, a: left + it.track * 0.2302, b: left + it.track * 0.7688, neck: true}
    }
}
; Parrying: where the bar has to be, and when to press
class Parry {
    static pressed := 0, seen := 0, was := 0, hits := 0, balls := 0, shot := 0, shots := 0, lit := 0, early := 0, open := false
    static Reset() => (this.pressed := this.seen := this.was := this.hits := this.balls := this.shot := this.lit := this.early := 0, this.open := false)
    ; Returns where the middle of the bar should be now, or "" when there's no ball
    static Aim(skin, left, track, fish, center, w) {
        ring := skin.ring, now := A_TickCount
        if (!ring || !Cfg["Parry"])
            return ""
        x := (ring.x - left) / track
        ; a new ball: another place, or the corners are wide open again
        if (!this.was || now - this.seen > 500 || Abs(this.was.x - x) > 0.03 || ring.w > this.was.w + 40)
            this.balls++, this.lit := 0, this.pressed := 0, this.open := true
        this.was := {x: x, w: ring.w}, this.seen := now
        half := w / 2, room := Max(0.01, half - 0.07)
        if (ring.glow && !this.pressed) {
            this.lit := this.lit ? this.lit : now, this.open := false
            if (Abs(center - x) < half - (now - this.lit > 90 ? 0.002 : 0.02)) {
                Click "Right"
                this.pressed := now, this.hits++, this.shot := now, skin.hitAt := now
            }
        }
        if (this.pressed && now - this.pressed > 60)
            return ""
        ; on the "!", and as close to the fish as that allows
        return Max(half, Min(1 - half, Max(x - room, Min(x + room, fish))))
    }
}

; ------------------------------------------------------------------ the Maelstrom
; Its bar goes from purple on the left to pale blue on the right. It opens at half its width and
; then grows, so it can't be learned like other bars. On top of it sits a dark panel with a charge
; meter that goes along with it. Holding fills the meter, and letting go while it's over 80% and
; the fish is inside gives 15% progress. It answers the same questions as Neck and Skin.
; All sizes are measured in a game that's 2560 wide
class Glacier {
    ready := true, good := true, live := true, wrong := 0, usual := 1, dx := 0, dc := 0, neck := true, ring := 0, hitAt := -9999
    __New(vw, vh) {
        this.vw := vw, this.vh := vh, this.k := vw / 2560, this.track := vw * 0.404, this.lineAt := 0, this.width := 0.447 * this.track
        this.lastGood := 0, this.off := 0, this.charge := 0, this.falling := false, this.letGo := 0, this.boosts := 0, this.wide := 0
    }
    Left(c) => (c.w - this.track) / 2
    ; purple to pale blue: blue is always full, and the more red the more to the right
    static Ice(v) {
        if (v < 0)
            return 0
        r := v >> 16 & 255, g := v >> 8 & 255, b := v & 255
        return b >= 232 && r >= 126 && r <= 226 && g - r >= 2 && g - r <= 27 && b - r >= 26
    }
    static Dark(v) => v >= 0 && (v >> 16 & 255) < 92 && (v >> 8 & 255) < 92 && (v & 255) < 100
    ; the height of the bar: {dy, n: at how many places}, 0 if it can't be seen
    Find(c, row, reach) {
        k := this.k, left := this.Left(c), box := Map(), n := 0, r0 := r1 := -1, x := left + 6 * k, hop := Max(1, Round(2 * k))
        while (x < left + this.track) {
            y := row
            if (Glacier.Ice(Neck.Px(c, x, y)) || Glacier.Ice(Neck.Px(c, x, y := row - reach * 0.6)) || Glacier.Ice(Neck.Px(c, x, y := row + reach * 0.6))) {
                top := low := Round(y)
                while (top > row - 80 * k && Glacier.Ice(Neck.Px(c, x, top - 1)))
                    top--
                while (low < row + 80 * k && Glacier.Ice(Neck.Px(c, x, low + 1)))
                    low++
                if (Abs(low - top + 1 - 52 * k) < Max(3, 7 * k)) {
                    dy := Round((top + low) / 2 - row), box[dy] := (box.Has(dy) ? box[dy] : 0) + 1, n++
                    red := Neck.Px(c, x, y) >> 16 & 255, r0 := r0 < 0 ? red : r0, r1 := red
                }
            }
            x += 24 * k
        }
        best := 0, at := 0
        for dy, m in box
            if ((s := m + (box.Has(dy - 1) ? box[dy - 1] : 0) + (box.Has(dy + 1) ? box[dy + 1] : 0)) > best)
                best := s, at := dy
        return best >= 4 ? {dy: at, n: best, rise: r1 - r0} : 0
    }
    ; {x, c, w, dy, ms, bs}, all in pixels of c
    Look(c, row, mx, guess) {
        now := A_TickCount, k := this.k, left := this.Left(c), end := left + this.track
        if !(lvl := this.Find(c, row + this.off, 8 * k)) && (lvl := this.Find(c, row, 40 * k))
            this.off := 0
        else if lvl
            lvl.dy += this.off
        dy := lvl ? lvl.dy : this.off, y := row + dy, found := false
        if lvl {
            this.lastGood := now, this.off := dy
            ; both ends, a bit above and below the arrow
            a := b := -1, x := Round(left - 3 * k), y1 := Round(y - 20 * k), y2 := Round(y + 20 * k)
            while (x <= end + 3 * k) {
                if (Glacier.Ice(Neck.Px(c, x, y1)) || Glacier.Ice(Neck.Px(c, x, y2)))
                    a := a < 0 ? x : a, b := x
                x++
            }
            w := b - a + 1
            if (w > 0.12 * this.track) {
                ; it only grows at the start. Later something can cover one end
                if (!this.wide || Abs(w - this.width) < 0.02 * this.track || w > this.width || ++this.less > 25)
                    this.width := w, this.wide := Max(this.wide, w), this.less := 0
                else if (Abs(b - this.width / 2 - guess) < Abs(a + this.width / 2 - guess))
                    a := b - this.width
                else
                    b := a + this.width
                bar := (a + b) / 2, found := true
            }
        }
        ; The fish is outside, and the bar is see-through? The panel on top of it is still there
        if (!found && (p := this.Panel(c, y, guess)) != "")
            bar := p, found := true, this.lastGood := now
        if (!found && now - this.lastGood > 420)
            return 0
        this.Meter(c, y, found ? bar : guess)
        m := this.Fish(c, y, Max(left, mx - 0.2 * this.track), Min(end, mx + 0.2 * this.track), mx), m := m || now - this.fishAt < 160 ? m : this.Fish(c, y, left, end, mx)
        if m
            this.fishAt := now
        return {x: m ? m.x : mx, c: found ? bar : guess, w: this.width, dy: Abs(dy) < 2 ? 0 : dy, ms: m ? 1 : 0.8, bs: found ? 1 : 0.3, unseen: !m}
    }
    less := 0, fishAt := 0
    ; the middle of the dark panel, 368 wide, with its pale edge on top. "" if it isn't there
    Panel(c, y, guess) {
        k := this.k, left := this.Left(c), from := -1, last := -1, x := Round(left + 20 * k), best := "", y1 := Round(y - 35 * k), y2 := Round(y - 55 * k)
        while (x <= left + this.track) {
            on := x < left + this.track - 1 && Glacier.Dark(v := Neck.Px(c, x, y1)) && Glacier.Dark(Neck.Px(c, x, y2)) && Lum(Neck.Px(c, x, y - 63 * k)) > Lum(v) + 40
            if on
                from := from < 0 ? x : from, last := x
            else if (from >= 0 && x - last > 22 * k) {
                if (Abs(last - from - 366 * k) < 30 * k && (best = "" || Abs((from + last) / 2 - guess) < Abs(best - guess)))
                    best := (from + last) / 2
                from := -1
            }
            x++
        }
        return best
    }
    ; how full the charge meter is
    Meter(c, y, mid) {
        k := this.k, a := mid - 167 * k, n := full := red := miss := 0
        loop 40 {
            x := a + 334 * k * (A_Index - 0.5) / 40, hit := false
            for d in [-44, -42, -46, -40, -48]
                if ((v := Neck.Px(c, x, y + d * k)) >= 0 && (r := v >> 16 & 255) > 126) {
                    hit := true, red += r > (v & 255)
                    break
                }
            if hit
                full := A_Index, n++, miss := 0
            else if (++miss > 3)       ; (the fish covers a bit of it)
                break
        }
        this.charge := n > 1 ? full / 40 : 0, this.falling := red > n / 2
    }
    ; the fish: a dark thin line that goes further up and down than the bar
    Fish(c, y, from, to, near) {
        k := this.k, gap := Max(3, Round(15 * k)), best := 0, start := -1, x := Round(from), top := 0
        while (x <= to + 1) {
            s := 0
            if (x <= to)
                for d in [-18, 18, 32, 36] {
                    v := Lum(Neck.Px(c, x, y + d * k)), l := Lum(Neck.Px(c, x - gap, y + d * k)) - v, r := Lum(Neck.Px(c, x + gap, y + d * k)) - v
                    ; darker than the bar, lighter than the track, or between them where the bar ends
                    if (l > 14 && r > 14 || l < -12 && r < -12 || A_Index < 3 && Max(l, r) > 60 && Min(l, r) < -12)
                        s++
                    else if (A_Index < 3)
                        break
                }
            if (s >= 2 && start < 0)
                start := x, top := s
            else if (s >= 2)
                top := Max(top, s)
            else if (start >= 0) {
                w := x - start, mid := (start + x - 1) / 2
                if (w >= 4 * k && w <= 24 * k && (!best || top - Abs(mid - near) / this.track * 9 > best.s))
                    best := {x: mid, n: top, s: top - Abs(mid - near) / this.track * 9}
                start := -1
            }
            x++
        }
        return best
    }
    Progress(c, row, a, b) {
        k := this.k, a := this.Left(c) + this.track * 0.2234, b := this.Left(c) + this.track * 0.7747, y := row + 67 * k, last := miss := 0
        loop 100 {
            x := a + (b - a) * (A_Index - 0.5) / 100, hit := false
            for d in [0, -3, 3]
                if Glacier.Ice(Neck.Px(c, x, y + d * k)) {
                    hit := true
                    break
                }
            if hit
                last := A_Index, miss := 0
            else if (++miss > 4)
                break
        }
        return last ? last / 100 : 0.01
    }
    ; Holding pushes the bar against the right end, and there the meter can fill up without the bar
    ; going anywhere. So when the fish is well inside there, hold until it's over 80%, and let go
    ; for a moment. Everywhere else following the fish comes first
    Steer(want, fish, center, w, soon) {
        now := A_TickCount
        if (now - this.letGo < 50)
            return false
        low := 1 - w + Min(0.1, w * 0.24)
        if (center + w / 2 < 0.975 || Min(fish, soon) < low)
            return want
        if (Holding && this.charge >= 0.85) {
            this.letGo := now, this.boosts++, this.charge := 0
            return false
        }
        return true
    }
    Real(w) => this.width / this.track
    RealFull(w) => Max(this.wide, this.width) / this.track
    Body(p*) => 1
    StartLine(p*) => true
    LearnLine(p*) => 0
    Any(p*) => 0
    About() => "Maelstrom, " Round(this.width / this.track, 3) " wide, " this.boosts " boosts"
    static one := 0
    static Meet(at, row) {
        global OwnBar
        if (!this.one || this.one.vw != View.w || this.one.vh != View.h)
            this.one := Glacier(View.w, View.h)
        it := this.one, k := it.k
        if !(lvl := it.Find(Cap, at.row, 14 * k)) || lvl.rise < 18
            return 0
        ; the dark track next to it, and the line of the progress below
        y := at.row + lvl.dy, dark := 0
        for p in [0.02, 0.05, 0.1, 0.15, 0.85, 0.9, 0.95, 0.98]
            dark += Glacier.Dark(Neck.Px(Cap, at.left + it.track * p, y + 8 * k))
        if (dark < 3)
            return 0
        it.off := 0, it.wide := 0, it.less := 0, it.boosts := 0, it.letGo := 0, mid := Cap.w / 2
        if (!(r := it.Look(Cap, at.row, mid, mid)) || r.bs < 0.5 || r.unseen)
            return 0
        OwnBar := it
        return {cy: row + lvl.dy, skin: it, fish: (r.x - at.left) / it.track, center: (r.c - at.left) / it.track, place: y, ms: 1, bs: 1, a: at.left + it.track * 0.2302, b: at.left + it.track * 0.7688, neck: true}
    }
}
; bars that need a reader of their own
MeetSpecial(at, row) => (n := Neck.Meet(at, row)) ? n : Glacier.Meet(at, row)
FindOwn(least := 0.8) {
    if (!OwnBar || !OwnBar.ready || OwnBar.vw != View.w || A_TickCount - FalseOwn < 1500)
        return 0
    row := OwnRow(), at := GrabReel(row)
    if (n := MeetSpecial(at, row))
        return n
    if OwnBar.HasProp("neck")
        return 0
    if ((d := LineRow(Cap, at.row, at.left + at.track * 0.2302, at.left + at.track * 0.7688)) = "")
        return 0
    ; the line tells the exact height
    place := at.row + Round(78.5 * View.w / 2560 + d) - OwnBar.lineAt
    if (Abs(place - at.row) > View.h * 0.012 || !(r := OwnBar.Find(Cap, place, least)) || r.ms < least - 0.05 || r.bs < 0.5)
        return 0
    return {cy: row + place - at.row, skin: OwnBar, fish: (r.x - at.left) / at.track, center: (r.c - at.left) / at.track, place: place, ms: r.ms, bs: r.bs, a: at.left + at.track * 0.2302, b: at.left + at.track * 0.7688}
}
; It only looked like a reel: don't look for that one again for a moment
NotReal(own) {
    global FalseOwn, FalseReel
    if own {
        FalseOwn := A_TickCount
        if (++own.wrong > 2)
            own.good := false
    } else
        FalseReel := A_TickCount
}
; how wide the bar of this rod should be, 0 if nobody knows
OwnWidth() => Rod.known && Rod.trust ? Max(0.05, Min(0.9, 0.3 + Rod.control)) : 0
OwnRow() => ReelRow ? ReelRow : Round(View.h * 0.8561)
; Takes a picture of the whole reel. Returns where things are in it
GrabReel(row) {
    vw := View.w, vh := View.h, fx := Round(vw * 0.27), above := Round(vh * 0.075), track := vw * 0.404
    Cap.Grab(View, fx, row - above, Round(vw * 0.46), Min(above + Round(vh * 0.105), vh - row + above - 1))
    return {row: above, left: vw * 0.298 - fx, track: track}
}
; The hotbar is gone, but there's no normal reel bar? Many rods have their own. At first
; everything stands still in the middle, so that's when to learn how it looks. It has to
; stay exactly the same for a while, because it slides into place, and that can stutter.
MeetOwn() {
    global OwnBar
    static new := 0, seenAt := 0, since := 0, looks := 0, d0 := 0
    if (A_TickCount - FalseOwn < 1500)
        return new := 0
    row := OwnRow(), at := GrabReel(row), mid := Round(at.left + at.track / 2), a := at.left + at.track * 0.2302, b := at.left + at.track * 0.7688
    if (n := MeetSpecial(at, row)) {
        new := 0
        ; while it's still sliding into place it isn't where it's going to rest
        if (A_TickCount - seenAt > 700)
            since := A_TickCount, d0 := n.cy
        if (Abs(d0 - n.cy) > 1)
            since := A_TickCount, d0 := n.cy
        seenAt := A_TickCount
        return seenAt - since > 100 ? n : 0
    }
    if ((d := LineRow(Cap, at.row, a, b, 16, true)) = "")
        return new := 0
    if (new && A_TickCount - seenAt < 500 && (Abs(d - d0) <= 1 || Max(Abs(d), Abs(d0)) <= 4.5)) {
        if (A_TickCount - seenAt < 90)
            return 0
        r := new.Look(Cap, new.row, mid, mid), expect0 := OwnWidth()
        if (r && r.ms > 0.85 && r.bs > 0.6 && !r.dy && Abs(r.x - mid) < 5 && Abs(r.c - mid) < 5) {
            looks++, seenAt := A_TickCount
            if (looks < 2 || seenAt - since < (expect0 && new.RealFull(0) < expect0 * 0.75 ? 1000 : d > 6 ? 600 : 250))
                return 0
            own := new, new := 0, own.dx := r.x - mid, own.dc := r.c - mid
            if !own.StartLine(Cap, own.row, a, b)
                own.Progress(Cap, own.row, a, b)
            OwnBar := own, own.live := true
            return {cy: row + own.row - at.row, skin: own, fish: 0.5, center: 0.5, fresh: true}
        }
    }
    expect := OwnWidth(), new := 0
    ; some rods have that line a bit closer to the bar
    place := at.row + (Abs(d) <= 6 ? Round(d) : 0), lineAt := at.row + Round(78.5 * View.w / 2560 + d) - place
    s := Skin(View.w, View.h), s.lineAt := lineAt, got := s.Learn(Cap, place, at.left, expect)
    if (expect && got < 0.6) {
        ; the bar can also be wider or smaller than the rod's own Control says
        t := Skin(View.w, View.h), t.lineAt := lineAt, more := t.Learn(Cap, place, at.left, 0)
        if (more > got + 0.35)
            s := t, got := more
    }
    if (got > (expect ? 0.16 : 0.25))
        s.LearnLine(Cap, place, a, b), new := s, new.row := place, d0 := d, since := seenAt := A_TickCount, looks := 0
    return 0
}
; Is the frame of the progress line where it should be for a bar at this height?
AtLine(cy) {
    row := OwnRow(), at := GrabReel(row), d := LineRow(Cap, at.row, at.left + at.track * 0.2302, at.left + at.track * 0.7688)
    return d != "" && Abs(cy - row - d) <= 4 * View.w / 2560
}
; Is there a frame of a progress line between a and b? Whatever its colors are, it's two
; straight lines, 13 pixels apart: all along them the color changes in the same row and in
; the same way. On rough ground it changes all over the place, and soft shading changes in
; every row. Returns how much it's lower than usual (or higher, below 0), "" if there's none.
; new: at the start of a fight, when most of it is still empty.
LineRow(c, row, a, b, reach := 16, new := false) {
    k := View.w / 2560, edge := Round(4 * k), y0 := row + Round((72 - reach) * k) - edge, y1 := Min(c.h - 1, row + Round((86 + reach) * k) + edge)
    xs := [], was := [], v := [], x := a + 14 * k
    if (y0 < 1 || a < 0 || b >= c.w || y1 < row + 91 * k)
        return ""
    while (x < b - 12 * k)
        p := Round(x) * 4, xs.Push(p), was.Push(NumGet(c.ptr + (y0 - 1) * c.stride + p, "UInt")), x += 31 * k
    n := xs.Length, y := y0
    while (y <= y1) {
        line := c.ptr + y * c.stride, r := g := l := ar := ag := al := 0
        for i, p in xs {
            q := NumGet(line + p, "UInt"), o := was[i], was[i] := q
            if (q = o)
                continue
            e := (q >> 16 & 255) - (o >> 16 & 255), e := e > 60 ? 60 : e < -60 ? -60 : e, r += e, ar += Abs(e)
            e := (q >> 8 & 255) - (o >> 8 & 255), e := e > 60 ? 60 : e < -60 ? -60 : e, g += e, ag += Abs(e)
            e := (q & 255) - (o & 255), e := e > 60 ? 60 : e < -60 ? -60 : e, l += e, al += Abs(e)
        }
        r := Abs(r), g := Abs(g), l := Abs(l)
        if (r >= g && r >= l)
            v.Push(r / Max(1, ar) * Min(30, ar / n))
        else
            v.Push(g >= l ? g / Max(1, ag) * Min(30, ag / n) : l / Max(1, al) * Min(30, al / n))
        y++
    }
    ; a line stands out from the rows around it
    sharp := []
    loop v.Length - 2 * edge
        i := A_Index + edge, sharp.Push(Max(0, v[i] - (v[i - edge] + v[i + edge] + v[i - edge + 1] + v[i + edge - 1]) / 4))
    ; Two of them at the right distance. Text behind the reel can look like that too, so
    ; the usual places count more: right here, or 12 pixels higher
    list := [], best := -9999, gap := 12.5 * k
    for i, one in sharp {
        if (one < 1.5)
            continue
        for e in [-1.5, -0.5, 0.5, 1.5] {
            j := i + Round(gap + e)
            if (j > sharp.Length || sharp[j] < 1.5 || Min(one, sharp[j]) < 8 && one + sharp[j] < 22)
                continue
            m := y0 + edge + (i + j) / 2 - 1 - row - 78.5 * k, off := Abs(m / k)
            s := one + sharp[j] - Abs(e) * 0.5 - (off <= 4.5 ? 0 : Abs(m / k + 12) <= 3 ? 6 : 6 * (off - 4.5)), list.Push([s, m])
            if (s > best)
                best := s, at := m
        }
    }
    if !list.Length
        return ""
    sum := 0, all := 0
    for q in list
        if (q[1] > best - 12 && Abs(q[2] - at) <= 2)
            w := q[1] - best + 12, all += w, sum += w * q[2]
    ; The empty part of the line is smooth. The weaker its frame, the smoother it has to be,
    ; because the lines of text above the hotbar can pass for a weak one
    d := sum / all, mid := row + Round(78.5 * k + d), wide := b - a, limit := 8 + Max(0, best - 22) * 0.7
    return Smooth(c, mid, a + wide * 0.25, b - 8 * k, limit) || !new && Smooth(c, mid, a + wide * 0.75, b - 8 * k, limit) ? d : ""
}
; Do the colors change only a little along these three rows?
Smooth(c, row, x0, x1, limit) {
    k := View.w / 2560, n := 0, rough := 0
    for dy in [-3, 0, 3] {
        p := c.ptr + (row + Round(dy * k)) * c.stride, x := x0, was := NumGet(p + Round(x) * 4, "UInt")
        while ((x += 4 * k) < x1)
            v := NumGet(p + Round(x) * 4, "UInt"), n++, rough += Skin.Step(v, was) > limit, was := v
    }
    return rough <= n * 0.3
}

; Waits until the hotbar is on screen. Only if it could be read before. While
; it's gone, a fight may still be going on: then return false, so that nothing
; else is clicked and the main loop gets back to the fight.
WaitForHotbar(ms) {
    global HotBack
    static known := false
    began := A_TickCount
    loop {
        ; bright ground can pass for the hotbar, so look for a fight in any case. Right
        ; after a fight only the outline of the rod's slot counts
        state := HotbarState()
        if (state = "out" && !HotBack)
            HotBack := A_TickCount
        ; Right after a fight the reel still slides away across the hotbar, and until it's gone
        ; the game doesn't take a click
        if (state != "hidden" && (state = "out" || A_TickCount - FightEnd > (HotSeen = "" ? 1000 : 450)) && A_TickCount - HotBack >= HotWait)
            return StillFighting() ? false : known := true
        if (state = "hidden" && !known)
            return Alive()
        if (StillFighting() || A_TickCount - began > 250 && Catchup.Sees())
            return false
        if (LateFish.Length && state = "out" && A_TickCount - HotBack < HotWait - 200)
            ReadCatch()
        if (A_TickCount - began > Max(ms, 6000))
            return Alive()
        if !Nap(15)
            return false
    }
}
; the hotbar for sure, not just something bright
HotbarThere() => (state := HotbarState()) = "out" || state = "unsure"

; Have the hotbar's white lines (seen just before the click) disappeared?
HotbarGone(xs) {
    vh := View.h, left := xs[1] - 5, fy := Round(HotY(0.953)), n := 0
    CapBar.Grab(View, left, fy, xs[xs.Length] - left + 6, Round(HotY(0.99)) - fy + 1)
    for x in xs
        n += HotLine(CapBar, x - left, HotRows(CapBar, vh, fy)) > 0
    return n < xs.Length * 0.5
}

; True as soon as a SHAKE button or the reel shows up.
WaitForBite(ms) {
    end := A_TickCount + ms
    while (A_TickCount < end) {
        if !Alive()
            return "interrupted"
        if (LookForReel(2) || HotbarState() = "hidden" && MeetOwn() || LookForShake(false, 1) && (Sleep(40), LookForShake(false, 1)))
            return true
        Sleep 30
    }
    return false
}

; ----------------------------------------------------------- perfect cast ---
; The power bar next to your character has black sides, a green cap at the top
; and a white fill. The fill climbs at a different speed on every cast, so a
; fixed time can't work. Instead: find the bar, measure how full it is on every
; look, draw a line through that, and let go when the fill gets to the green.
; Returns true, "idle" (the click did nothing), "away" (nothing in your hand), "nobar",
; "unsure" (let go, but maybe not at the right moment) or false (interrupted).
PerfectRelease(hotX) {
    static last := 0                        ; where the bar was at the start of the last cast
    good := [], seenAt := 0, gone := 0, sure := 0, blank := 0, emptyAt := 0, empties := 0
    began := Now(), hide := 0, lastHot := began, bar := 0, first := 0, foundAt := 0, looks := 0, misses := 0
    all := [], tops := 0, high := false, peek := 0, hotSeen := 0, hotAt := 0, was := began, gap := 16, told := false, tall := 0, tallAt := 0, fit := 0, fitAt := 0, known := 0
    loop {
        if !Alive()
            return false
        t := Now()
        if (hotX.Length && !hide) {
            ; the hotbar goes away the moment the cast really starts
            if HotbarGone(hotX)
                hide := (lastHot + t) / 2
            else {
                lastHot := t
                if (!bar && t - began > 450)
                    return "idle"
                if (t - began < 300) {
                    Sleep 1
                    continue
                }
            }
            t := Now()
        }
        ; No power bar, but the hotbar is there, with the rod's slot outlined? Then the click did
        ; nothing. (Its outline can be covered for a moment, so that alone doesn't say it started)
        if (!bar && !foundAt && t - began > 330 && t - hotAt > 40) {
            hotAt := t, hotSeen := HotbarState() = "out" ? hotSeen + 1 : 0
            if (hotSeen > 2)
                return "idle"
        }
        ; the hotbar never went away, and nothing is in your hand? Then no power bar will come
        if (!bar && !foundAt && t - began > 420 && t - emptyAt > 60) {
            emptyAt := t, empties := HandEmpty() ? empties + 1 : 0
            if (empties > 3)
                return "away"
        }
        m := bar ? FollowBar(bar) : SpotBar(++looks)
        if (bar && !m)
            m := NearBar(bar)
        ; Something covers its green top, or it's too dark there? Then it's most likely where
        ; it was the last time.
        if (!m && !bar && last && last.vw = View.w && last.vh = View.h && t - began > 200)
            m := SameBar(last)
        ; No fill anymore? Then it's somewhere else now, or gone for a moment
        if (sure && (!m || m.f <= 0.03) && t - seenAt > 24) {
            if ((q := NearBar(sure)) && q.f > 0.03)
                m := q
            else if (Mod(++blank, 5) = 0 && (q := SpotBar(++looks)) && q.f > 0.03 && Abs(q.h / sure.h - 1) < 0.3)
                m := q
        }
        gap := Max(12, Min(60, gap * 0.7 + (t - was) * 0.3)), was := t
        if m {
            if !bar
                first := first ? first : m, foundAt := foundAt ? foundAt : t
            ; While you hold, the camera slowly zooms in: 4% a second. Without that the fill
            ; wouldn't climb in a straight line
            if (m.h != tall)
                tall := m.h, tallAt := t
            bar := known := m.f > 0.03 || !sure ? m : sure, misses := 0, all.Push({t: t, f: 1 - (1 - m.f) / (1 + 0.00004 * (t - tallAt)), h: m.h})
            ; a look that shows some fill. (If the bar is gone, only one that fits to the line)
            if (m.f > 0.03 && (!gone || Abs((t - gone.a) / gone.b - all[all.Length].f) < 0.07))
                good.Push(all[all.Length]), seenAt := t, sure := m, gone := 0
            ; count the times it was at the top
            if (m.f >= 0.93)
                high := true
            else if (high && m.f < 0.6)
                high := false, tops++
        } else if (bar && ++misses > 14)
            bar := 0, misses := 0           ; lost it: look everywhere again

        if m {
            ; The longer it goes on, the less picky: a cast that's nearly perfect is better
            ; than one that's let go anywhere
            if (new := Climb(all, Max(tops, Floor((t - foundAt) / 1500))))
                fit := new, fitAt := t
            else if (t - foundAt > 4500 && all.Length > 2) {
                ; Still no idea how fast it is? Then let go when it's almost up there
                a := all[all.Length - 1], z := all[all.Length]
                if (z.f > 0.86 && z.f < 0.96 && z.f > a.f + 0.004 && a.f > 0.6) {
                    HoldMouse(false)
                    BadCast("let go by eye", began, foundAt, looks, tops, all)
                    return "unsure"
                }
            }
        }
        ; Now and then the game takes the bar away while it fills, because it's still tidying up
        ; after the last catch. The cast goes on, and the fill climbs evenly. So what was seen
        ; until then says when it gets to the top
        if (!gone && seenAt && t - seenAt > 100 && good.Length > 5 && (new := Climb(good, tops)) && new.full - Delay(new) > t - 8)
            gone := new
        if gone
            fit := gone, fitAt := t
        ; it was gone before it could be measured? Then don't wait any longer
        else if (foundAt && (t - Max(seenAt, foundAt) > 1500 && t - began > 1700 || good.Length < 6 && !tops && m && m.f <= 0.03 && t - Max(seenAt, foundAt) > 550)) {
            HoldMouse(false)
            BadCast("the bar went away", began, foundAt, looks, tops, all)
            return "unsure"
        }
        ; When it's known when it gets to the top, one bad look right before that doesn't matter
        if (fit && t - fitAt < 120) {
            goal := fit.full - Delay(fit), late := Now() - goal
            ; (too late for this top? Then take the next)
            if (late > -Max(24, gap * 1.6) && late <= Max(8, fit.b * 0.03)) {
                Critical "On"
                while ((left := goal - Now()) > 0)
                    if (left > 4)
                        Sleep 1
                let := Now()
                HoldMouse(false)
                Critical "Off"
                last := {left: first.left, right: first.right, top: first.top, bottom: first.bottom, h: first.h, vw: View.w, vh: View.h}
                if gone
                    Note2File("casts.txt", "# the bar went away at " Round(seenAt - began) " ms, full after " Round(gone.b) " from " gone.n " looks`r`n")
                CheckRelease({began: began, hide: hide, gone: gone ? 1 : 0, bar: gone ? sure : known, leg: LastLooks(all, 60), fit: fit, let: let
                    , found: foundAt, looks: looks, tops: tops + 1})
                return true
            }
        }
        ; The button is down but there's no power bar? Then make sure it isn't held
        ; in the middle of a fight.
        if (!bar && t - began > 800 && t - peek > 250) {
            peek := t
            if (LookForReel(2) || FindOwn())
                return false
        }
        if (!bar && !told && t - began > 1200)
            told := true, SaveShot("power-bar-hidden")
        if (t - began > (bar ? 9000 : hide ? 2400 : 3500)) {
            HoldMouse(false)
            BadCast(bar ? "never sure" : "no bar", began, foundAt, looks, tops, all)
            return bar ? "unsure" : "nobar"
        }
        Sleep 1
    }
}
LastLooks(all, n) {
    out := []
    loop Min(n, all.Length)
        out.Push(all[all.Length - Min(n, all.Length) + A_Index])
    return out
}
; for finding out later what went wrong
BadCast(why, began, foundAt, looks, tops, all) {
    AddLog("Couldn't time this cast (" why ")")
    out := "# bad cast: " why ", bar found " (foundAt ? Round(foundAt - began) : "?") " in " looks " looks, tops " tops "`n"
    for s in all
        out .= Round(s.t - began) "," Round(s.f, 3) " "
    Note2File("casts.txt", out "`n")
}

; How long before the top to let go. A click takes the game about two and a half
; frames to show, so at a low frame rate it has to be earlier.
Delay(fit) => Cfg["LetGoTime"] + Max(0, Min(60, (fit.step - 17) * 2.6))

; The fill climbs evenly. So look for the straight line that most of the last looks agree
; on. When your character says something, that text goes right across the bar, and then some
; looks are wrong: those just don't agree with the others, so they don't matter.
;   full = when the fill reaches the top, b = ms from empty to full
Climb(all, tops := 0) {
    ts := [], fs := [], was := -1, i := Max(0, all.Length - 42)
    ; Only count a look when the fill has moved: the same frame seen twice says nothing new,
    ; and would make the bar look slower at a low frame rate.
    while (++i <= all.Length) {
        s := all[i]
        if (s.f > 0.02 && s.f < 0.945 && Abs(s.f - was) > 0.004)
            ts.Push(s.t), fs.Push(s.f)
        was := s.f
    }
    k := ts.Length, now := all[all.Length].t, most := 0, least := tops > 1 ? 4 : tops ? 5 : 6
    if (k < least)
        return 0
    for part in [0.7, 0.45, 0.28] {
        g := Max(3, Floor(k * part)), hop := Max(1, (k - g) // 12), i := k - g
        while (i > 0) {
            if ((d := fs[i + g] - fs[i]) > 0 && (q := (ts[i + g] - ts[i]) / d) > 230 && q < 4000) {
                o := ts[i] - q * fs[i], tol := Max(14, q * 0.015), n := 0
                for j, f in fs
                    if (Abs(o + q * f - ts[j]) <= tol)
                        n++, z := j
                if (n > most && now - ts[z] <= Max(90, q * (tops ? 0.35 : 0.2)))
                    most := n, a := o, b := q
            }
            i -= hop
        }
    }
    if (most < least)
        return 0
    ; now the exact line through those
    loop 2 {
        tol := Max(16, b * 0.018), on := [], sx := 0, sy := 0, sxx := 0, sxy := 0, t0 := ts[1]
        for j, f in fs
            if (Abs(a + b * f - ts[j]) <= tol)
                y := ts[j] - t0, on.Push(j), sx += f, sy += y, sxx += f * f, sxy += f * y
        n := on.Length
        if (n < least || (d := n * sxx - sx * sx) < n * 0.0001)
            return 0
        b := (n * sxy - sx * sy) / d, a := (sy - b * sx) / n + t0
        if (b < 230 || b > 4000)
            return 0
    }
    if (n < (k - on[1] + 1) * 0.5 || ts[on[n]] - ts[on[1]] < (tops ? 60 : 80) || fs[on[n]] - fs[on[1]] < 0.10)
        return 0
    sq := 0, steps := []
    for i, j in on {
        sq += (a + b * fs[j] - ts[j]) ** 2
        if (i > 1)
            steps.Push(ts[j] - ts[on[i - 1]])
    }
    ; how far off could the top be?
    off := Sqrt(sq / n), err := Max(off, 4) * Sqrt(1 / n + (1 - sx / n) ** 2 * n / d)
    if (err > Max(6, b * 0.02) * (1 + 0.5 * tops))
        return 0
    return {full: a + b, a: a, b: b, n: n, off: off, step: Max(15, Middle(steps))}
}
; Is the bar where it was at the start of the last cast? There has to be white fill between
; its two black sides, from the bottom up, and nothing white next to them.
SameBar(last) {
    if (!(m := FollowBar(last)) || m.n < 4 || m.f > 0.97)
        return 0
    c := CapFill, l := m.left - c.ox, r := m.right - c.ox, foot := m.bottom - c.oy, rows := Min(m.n, 30), good := 0
    if (l < 3 || r > c.w - 4)
        return 0
    loop rows {
        y := foot - A_Index + 1
        good += FillRow(c, l, r, y) && IsBlack(c.Pixel(l, y)) && IsBlack(c.Pixel(r, y)) && !IsFill(c.Pixel(l - 2, y)) && !IsFill(c.Pixel(r + 2, y))
    }
    return good >= rows * 0.75 ? m : 0
}

; After letting go the bar pops bigger and stands still for half a second, so
; that shows exactly how full it was. From that comes how early or late it was.
CheckRelease(c) {
    global CastPower, CastOff, CastLog
    static count := 0, offs := []
    count++, seen := 0, pop := 0, lastT := c.leg[c.leg.Length].t, bar := c.bar, tall := bar.h, miss := 0
    end := Now() + 330
    while (!c.gone && Now() < end) {
        if !Alive()
            return
        t := Now(), m := FollowBar(bar)
        if (!m || Abs(m.h / tall - 1) > 0.05 || m.f <= 0.03) {
            pop := pop ? pop : (lastT + t) / 2
            if (++miss >= 3)
                break
        } else
            miss := 0, pop := 0, bar := m, lastT := t, c.leg.Push({t: t, f: m.f, h: m.h})
        Sleep 1
    }
    fit := c.fit, off := pop ? Round(pop - fit.full) : ""
    ; the frozen bar
    power := 0, tint := "", verdict := ""
    while (Now() < c.let + 420) {
        if !Nap(20)
            return
        if (q := FrozenBar(bar)) {
            verdict := q.perfect || verdict = "perfect" ? "perfect" : "not"
            if (q.f >= power)
                power := q.f, tint := q.tint, seen := q.f
        }
        if (power && Now() > c.let + 300)
            break
    }
    if power {
        ; the green cap hides the last bit, so above 93% go by the time instead
        if (power < 0.93 && !(verdict = "perfect" && off != "" && Abs(off) < fit.b * 0.09))
            off := Round((1 - power) * fit.b) * (off != "" && off < 0 ? -1 : 1)
        else if (off != "" && Abs(off) > fit.b * 0.07)
            off := Round(fit.b * 0.05) * (off < 0 ? -1 : 1)
        if (power >= 0.93 || verdict = "perfect")
            power := off = "" ? 0.97 : 1 - Min(0.07, Abs(off) / fit.b)
    } else if (off != "")
        power := Max(0, 1 - Abs(off) / fit.b)
    if (off != "" && Abs(off) < 250 && !c.gone) {
        ; go by the middle one of the last five, so one odd cast changes little
        CastOff := off, offs.Push(off)
        if (offs.Length > 5)
            offs.RemoveAt(1)
        mid := Middle(offs)
        if (Abs(mid) > 4)
            PutSetting("LetGoTime", Cfg["LetGoTime"] + Max(-10, Min(10, mid * 0.4)))
    }
    if (!power && off = "" && verdict = "") {
        ; too dark or covered: no idea how it went, so don't count it as a bad one
        Stats.unseen++
        AddLog("Cast, but couldn't see how good it was (this bar took " Round(fit.b / 1000, 2) " s to fill)")
        return
    }
    CastPower := Round(power * 100)
    ; the game's own answer counts, if it could be seen
    good := verdict = "" ? CastPower >= 94 : verdict = "perfect"
    CastPower := good ? Max(CastPower, 94) : Min(CastPower, 92)
    CastLog.Push(CastPower)
    if good
        Stats.green++
    if (CastLog.Length > 40)
        CastLog.RemoveAt(1)
    Rod.casts++, Rod.green += good
    AddLog("Cast " CastPower "%" (good ? (verdict = "" ? ", on the green" : ", Perfect") : off != "" && off < 0 ? ", let go too early" : ", let go too late")
        . " (this bar took " Round(fit.b / 1000, 2) " s to fill)")
    if (count > 80)
        return
    out := "# cast " count ": " CastPower "% off " off ", frozen at " (tint = "" ? "?" : Round(seen, 3)) " color " tint " " verdict ", fill time " Round(fit.b) ", fit " Round(fit.off, 1) " n" fit.n
        . ", frame " Round(fit.step) ", top " c.tops ", started " (c.hide ? Round(c.hide - c.began) : "?") ", bar found " Round(c.found - c.began) " in " c.looks
        . " looks, let go " Round(c.let - c.began) ", pop " (pop ? Round(pop - c.began) : "?") ", full " Round(fit.full - c.began)
        . ", early " Cfg["LetGoTime"] ", tall " tall ", x " bar.x " bottom " bar.bottom "`n"
    for s in c.leg
        out .= Round(s.t - c.began) "," Round(s.f, 3) " "
    Note2File("casts.txt", out "`n")
    ; a small picture that also shows the game's own rating
    if (count <= 24 || verdict = "not" && count <= 60)
        SaveCrop("cast " Format("{:02}", count) " " CastPower, bar.x - View.w * 0.10, bar.bottom - View.h * 0.26, View.w * 0.20, View.h * 0.32)
}

; The bar right after letting go: up to twice as big, and the fill has a color.
FrozenBar(bar) {
    side := (bar.right - bar.left) * 3 + 16, up := Round(bar.h * 1.95)
    fx := Max(0, bar.left - side), fy := Max(0, bar.bottom - up)
    CapFill.Grab(View, fx, fy, Min(View.w - fx, bar.right - bar.left + side * 2), Min(View.h - fy, up + Round(bar.h * 0.5)))
    c := CapFill, mid := (bar.left + bar.right) // 2 - fx, thin := bar.right - bar.left
    ; a chat message often covers part of the bar, so try a few heights
    ; and take the one that agrees with most rows
    best := 0
    for part in [0.12, 0.25, 0.42, 0.55, 0.68]
        if ((q := FrozenAt(c, bar, bar.bottom - fy - Round(bar.h * part), mid, thin)) && (!best || q.rows > best.rows))
            best := q
    return best
}
FrozenAt(c, bar, cy, mid, thin) {
    ; the fill is a bright column with a darker line on both sides
    for dx in [0, 1, -1, 2, -2, 3, -3, 5, -5, 7, -7, 9, -9, 12, -12] {
        x := mid + dx
        if (x < 3 || x > c.w - 4 || !IsBright(c.Pixel(x, cy)))
            continue
        xl := x, xr := x
        while (xl > 0 && IsBright(c.Pixel(xl, cy)))
            xl--
        while (xr < c.w - 1 && IsBright(c.Pixel(xr, cy)))
            xr++
        ; the fill is darker on its left, so step past that part to the black side
        while (xl > 0 && xr - xl < thin * 2.4 && Lum(c.Pixel(xl, cy)) > 140)
            xl--
        while (xr < c.w - 1 && xr - xl < thin * 2.4 && Lum(c.Pixel(xr, cy)) > 140)
            xr++
        w := xr - xl
        if (w < 2 || w > thin * 2.4 || Lum(c.Pixel(xl, cy)) > 140 || Lum(c.Pixel(xr, cy)) > 140)
            continue
        x := (xl + xr + 1) // 2, foot := cy, bad := 0, y := cy, skip := Round(View.h * 0.032)
        while (y < c.h - 1 && bad < skip)
            if SameTint(c, xl, xr, ++y, cy)
                foot := y, bad := 0
            else
                bad++
        ; up to the end of the green cap
        y := cy, top := -1, run := 0
        while (y > 1 && foot - y < bar.h * 1.75) {
            y--, q := c.Pixel(x, y)
            if ((q >> 8 & 255) - Max(q >> 16 & 255, q & 255) > 42 && !SameTint(c, xl, xr, y, cy))
                top := y, run++
            else if (run >= 2)
                break
            else
                run := 0
        }
        if (top < 0 || foot - top < bar.h * 0.9)
            continue
        ; the split most rows agree with: a chat message or the shine can only fool a few
        from := top + Round((foot - top + 1) * 0.045), score := 0, best := 0, head := foot, y := foot
        while (y >= from) {
            score += SameTint(c, xl, xr, y, cy) ? 1 : -1
            if (score > best)
                best := score, head := y
            y--
        }
        q := c.Pixel(xr - 1, cy)
        ; the game turns the bar green when the cast is Perfect
        return {f: (foot - head + 1) / (foot - top + 1), rows: best, tint: Format("{:06X}", q), perfect: (q >> 8 & 255) - Max(q >> 16 & 255, q & 255) > 18}
    }
    return 0
}
; Does this row look like the filled row at y0? Same tint, darker on the left; the
; shine makes it up to half as bright.
SameTint(c, xl, xr, y, y0) {
    p := c.Pixel(xr - 1, y), q := c.Pixel(xr - 1, y0), a := Lum(p), b := Lum(q)
    if (a < b * 0.45 || a > b * 1.25 || b < 60)
        return false
    for s in [16, 8, 0] {
        ; the tint fades to white near both ends
        now := (p >> s & 255) / a, ref := (q >> s & 255) / b
        if (now < Min(ref, 1) - 0.11 || now > Max(ref, 1) + 0.11)
            return false
    }
    ratio := Lum(c.Pixel(xl + 1, y)) / a
    return ratio > 0.40 && ratio < 0.94 && Abs(ratio - Lum(c.Pixel(xl + 1, y0)) / b) < 0.22
}
IsBright(p) => Max(p >> 16 & 255, p >> 8 & 255, p & 255) > 208 && Lum(p) > 150

Middle(list) {
    c := list.Clone(), n := c.Length
    loop n - 1 {
        i := A_Index + 1, v := c[i]
        while (i > 1 && c[i - 1] > v)
            c[i] := c[i - 1], i--
        c[i] := v
    }
    return Mod(n, 2) ? c[n // 2 + 1] : (c[n // 2] + c[n // 2 + 1]) / 2
}

; Looks for the power bar. It's just right of your character, so look there
; first; every fourth look covers more, in case the camera is at an odd angle.
SpotBar(look) {
    static at := 0
    vw := View.w, vh := View.h
    if (at && Mod(look, 2) = 1)
        fx := at.x * vw - vw * 0.05, fy := at.y * vh - vh * 0.24, fw := vw * 0.10, fh := vh * 0.30
    else if (Mod(look, 8) = 0)
        fx := vw * 0.25, fy := vh * 0.10, fw := vw * 0.55, fh := vh * 0.82
    else
        fx := vw * 0.45, fy := vh * 0.22, fw := vw * 0.27, fh := vh * 0.58
    fx := Max(0, Round(fx)), fy := Max(0, Round(fy))
    CapCast.Grab(View, fx, fy, Min(vw - fx, Round(fw)), Min(vh - fy, Round(fh)))
    if !(m := FindBar(CapCast, vw, vh, look > 2 && Mod(look, 3) = 0))
        return 0
    m := ToWindow(m, fx, fy), at := {x: m.x / vw, y: m.bottom / vh}
    return m
}
ToWindow(m, fx, fy) {
    m.x += fx, m.left += fx, m.right += fx, m.top += fy, m.bottom += fy
    return m
}

; The same bar again, close to where it was. The camera moves a little, so find
; the two black sides first, then the green cap, then the top of the fill.
; Returns 0 when the bar is gone or has changed size.
FollowBar(bar) {
    wide := bar.right - bar.left, side := Max(8, Round(View.w * 0.006))
    fx := Max(0, bar.left - side), fy := Max(0, bar.top - Round(bar.h * 0.16))
    CapFill.Grab(View, fx, fy, Min(View.w - fx, wide + side * 2 + 1), Min(View.h - fy, Round(bar.h * 1.34)))
    c := CapFill, x0 := bar.left - fx, y0 := bar.top - fy, h := bar.h
    loop side * 2 + 1 {
        x := x0 + (Mod(A_Index, 2) ? -1 : 1) * (A_Index // 2)
        if (x < 0 || x + wide >= c.w || !SidesHere(c, x, x + wide, y0, h))
            continue
        ; if something covers the green cap, it's where it was a moment ago
        if ((top := CapTop(c, x, x + wide, Min(c.h - 1, y0 + Round(h * 0.4)))) < 0)
            top := y0
        else
            top -= Round(h * 0.0615)
        foot := top + h - 1
        if (foot >= c.h || Abs(top - y0) > h * 0.16)
            continue
        n := foot - FillTop(c, x, x + wide, top, foot) + 1
        return {x: x + fx, left: x + fx, right: x + wide + fx, top: top + fy, bottom: foot + fy, h: h, n: n, f: n / h}
    }
    return 0
}
SidesHere(c, xl, xr, top, h) {
    miss := 0
    for k in [0.16, 0.24, 0.32, 0.40, 0.48, 0.56, 0.64, 0.72, 0.80, 0.88] {
        y := top + Round(h * k)
        if (y >= c.h)
            return false
        ; a chat bubble can cover part of the bar
        if (!IsBlack(c.Pixel(xl, y)) || !IsBlack(c.Pixel(xr, y)))
            if (++miss > 3)
                return false
    }
    return true
}
; Up the black sides to where they end, just below the top of the green cap.
; Returns that row, or -1 if there's no cap above it.
CapTop(c, xl, xr, from) {
    y := from, last := from, green := 0, solid := 0, gap := 0, dark := 0, skip := Round(View.h * 0.032), mid := (xl + xr) // 2, maybe := -1, strong := 0, edge := 0
    while (y > 0 && gap <= skip) {
        y--
        p := c.Pixel(xl, y), q := c.Pixel(xr, y)
        ; (a real cap is greener than what's left and right of it, green light on the ground isn't)
        if (xl > 4 && xr < c.w - 5)
            strong += (c.Pixel(mid, y) >> 8 & 255) > Max(c.Pixel(xl - 4, y) >> 8 & 255, c.Pixel(xr + 4, y) >> 8 & 255) + 14
        if ((IsBlack(p) || IsBlack(q)) && (strong < 2 || IsLine(c, xl, y) && IsLine(c, xr, y))) {
            ; Still going? Then what looked like the cap was a chat message in front of the
            ; bar. Above the real cap there can only be a dark spot in the scenery
            if (maybe >= 0 && ++dark < 4) {
                gap++
                continue
            }
            last := y, green := solid := gap := dark := 0, maybe := -1, strong := 0, edge := 0
            continue
        }
        dark := 0
        gap++
        ; both sides turn solid green at the real top
        if (IsSolidGreen(p) && IsSolidGreen(q)) {
            if (++solid >= 2)
                return last
        } else
            solid := 0
        ; The black sides turn green right where they end, and both the same way. That's the cap,
        ; whatever shines through its middle
        edge := gap < 16 && EdgeGreen(p, q) ? edge + 1 : 0
        if (edge >= 2)
            return last
        if (maybe < 0 && IsCapGreen(c.Pixel(mid, y)) && IsCapGreen(c.Pixel(xr - 1, y))) {
            if (++green >= 2)
                maybe := last
        } else
            green := 0
    }
    return maybe
}
EdgeGreen(p, q) => (p >> 8 & 255) > 50 && (p >> 8 & 255) > Max(p >> 16 & 255, p & 255) * 1.18 && (q >> 8 & 255) > Max(q >> 16 & 255, q & 255) * 1.18 && Unlike(p, q) < 26
; The cap of the bar: green from one side to the other, and greener than what's beside it
RealCap(c, xl, xr, top, h) {
    n := Max(2, Round(h * 0.0615 * 0.6)), ok := 0, mid := (xl + xr) // 2
    if (xl < 5 || xr > c.w - 6)
        return false
    loop n {
        y := top + A_Index - 1, m := c.Pixel(mid, y), good := true
        for x in [xl, mid, xr]
            p := c.Pixel(x, y), good := good && (p >> 8 & 255) > 28 && (p >> 8 & 255) > Max(p >> 16 & 255, p & 255) + 6
        ok += good && (m >> 8 & 255) > Max(c.Pixel(xl - 5, y) >> 8 & 255, c.Pixel(xr + 5, y) >> 8 & 255) + 10
    }
    return ok >= n * 0.65
}
; a thin black line: darker than what's left and right of it
IsLine(c, x, y) {
    v := Lum(c.Pixel(x, y))
    return x > 3 && x < c.w - 4 && v < 27 && Min(Lum(c.Pixel(x - 3, y)), Lum(c.Pixel(x + 3, y))) > v + 5
}
IsSolidGreen(p) {
    g := p >> 8 & 255
    return g > 62 && g > (p >> 16 & 255) * 1.4 && g > (p & 255) * 1.6
}
; The first row of the fill: the split that agrees with most rows. A chat bubble or
; the shine can make some rows look wrong, but never most of them.
FillTop(c, xl, xr, top, foot) {
    from := top + Max(2, Round((foot - top + 1) * 0.045)), score := 0, best := 0, head := foot + 1, y := foot
    while (y >= from) {
        score += FillRow(c, xl, xr, y) ? 1 : -1
        if (score > best)
            best := score, head := y
        y--
    }
    return head
}
; Is this row filled? The fill is always darker on the left than on the right,
; also under the shine. The empty part just shows the scenery, a bit darker.
FillRow(c, xl, xr, y) {
    p := c.Pixel(xr - 1, y), a := p >> 16 & 255, g := p >> 8 & 255, b := p & 255
    if (g < 112 || Max(a, g, b) - Min(a, g, b) > 34)
        return false
    if (xr - xl < 5)
        return Lum(p) > 140 && IsBlack(c.Pixel(xl, y))
    q := Lum(c.Pixel(xl + 1, y)) / ((a + g + b) / 3)
    return q > 0.42 && q < 0.88
}

; Close to where it was, but maybe a different size: the boat or camera moved.
NearBar(bar) {
    side := Round(View.w * 0.018), fx := Max(0, bar.left - side), fy := Max(0, bar.top - Round(bar.h * 0.35))
    CapFill.Grab(View, fx, fy, Min(View.w - fx, bar.right - bar.left + side * 2), Min(View.h - fy, Round(bar.h * 1.7)))
    m := FindBar(CapFill, View.w, View.h)
    return m && Abs(m.h / bar.h - 1) < 0.3 ? ToWindow(m, fx, fy) : 0
}

; ----------------------------------------------- power bar, any camera angle ---
FindBar(c, vw, vh, fine := false) {
    ys := Max(3, Round(vh * (fine ? 0.011 : 0.007))), xs := fine ? 1 : Max(1, Round(vw / 850)), most := Round(vw * 0.012)
    y := c.h - 2, tests := 0
    while (y > 0) {
        p := c.ptr + y * c.stride, x := 0
        while (x < c.w) {
            if ((NumGet(p, "UInt") & 0xC0C0C0) = 0xC0C0C0 && IsFill(NumGet(p, "UInt"))) {
                from := x
                while (x < c.w && IsFill(NumGet(p, "UInt")))
                    x += xs, p += xs * 4
                if (x - from <= most && ++tests < 400 && (m := MeasureBar(c, from, y, vw, vh)))
                    return m
                continue
            }
            x += xs, p += xs * 4
        }
        y -= ys
    }
    return 0
}

; Is this white pixel part of the power bar's fill? It is if there's a black
; line close by on both sides, and those lines end in green at the top.
; f = how full the bar is, from 0 to 1.
MeasureBar(c, x, y, vw, vh) {
    most := Max(6, Round(vw * 0.011)), xl := x, xr := x
    while (xl > 0 && x - xl < most && !IsBlack(c.Pixel(xl, y)))
        xl--
    if !IsBlack(c.Pixel(xl, y))
        return 0
    while (xr < c.w - 1 && xr - x < most && !IsBlack(c.Pixel(xr, y)))
        xr++
    w := xr - xl - 1
    if (!IsBlack(c.Pixel(xr, y)) || w < 1 || w > most || !FillRow(c, xl, xr, y))
        return 0
    if ((end := CapTop(c, xl, xr, y)) < 0)
        return 0
    ; down to the bottom. A chat message can cover part of the bar
    foot := y, bad := 0, k := y, skip := Round(vh * 0.032)
    while (k < c.h - 1 && bad < skip)
        if (FillRow(c, xl, xr, ++k) && IsBlack(c.Pixel(xl, k)))
            foot := k, bad := 0
        else
            bad++
    h := Round((foot - end + 1) / 0.9385), top := foot - h + 1
    if (top < 0)
        return 0
    head := FillTop(c, xl, xr, top, foot)
    if (h < vh * 0.03 || h < w * 7 || h > (w + (w < 3)) * 60 || foot - head < 2 || !SidesHere(c, xl, xr, top, h))
        return 0
    lines := all := 0, y := top + Round(h * 0.09)
    while (y < head - 2)
        all++, lines += IsLine(c, xl, y) || IsLine(c, xr, y), y += Max(1, h // 24)
    if (foot - head < h * 0.3 && lines < all * 0.3 && !RealCap(c, xl, xr, top, h))
        return 0
    return {x: xl, left: xl, right: xr, top: top, bottom: foot, h: h, n: foot - head + 1, f: (foot - head + 1) / h}
}
IsFill(p) {
    g := p >> 8 & 255
    return g > 196 && (p >> 16 & 255) > 180 && (p & 255) > 165 && g - (p & 255) < 45 && Abs((p >> 16 & 255) - g) < 26
}
IsBlack(p) => (p >> 8 & 255) < 40 && (p & 255) < 40 && (p >> 16 & 255) < 72 && Lum(p) < 27
; the green cap is see-through, so over brown ground it's only a little green
IsCapGreen(p) {
    a := p >> 16 & 255, g := p >> 8 & 255, b := p & 255
    return g > 50 && g > a * 1.08 && g > b * 1.15
}




; ---------------------------------------------------- problem screenshots ---
; Saves what Roblox looks like when something isn't recognized, so it can be
; fixed. Only the Roblox window, only on this PC, and at most 12 per start.
SaveShot(why) {
    static count := Map()
    if (!ShotCount)
        count := Map()
    if (ShotCount >= 24 || !View.w || count.Get(why, 0) >= 5)
        return
    count[why] := count.Get(why, 0) + 1
    shot := Grabber()
    try {
        shot.Grab(View, 0, 0, View.w, View.h)
        SavePicture(shot, why)
    }
}
; a picture of just the reel, to look at later
SaveBand(x, y, w, h, folder) {
    static pic := Grabber()
    dir := A_ScriptDir "\problems\" folder
    try {
        DirCreate dir
        pic.Grab(View, x, y, w, h), SavePng(pic.Picture(), dir "\" FormatTime(, "MMdd-HHmmss") ".jpg")
    }
}
SavePicture(shot, why) {
    global ShotCount
    if (ShotCount >= 24)
        return
    ShotCount++
    dir := A_ScriptDir "\problems"
    try {
        DirCreate dir
        SavePng(shot.Picture(), dir "\" FormatTime(, "MMdd-HHmmss") "-" why ".jpg")
    }
}
; a small part of the screen
SaveCrop(name, x, y, w, h) {
    dir := A_ScriptDir "\problems\casts"
    try {
        DirCreate dir
        x := Max(0, Round(x)), y := Max(0, Round(y))
        shot := Grabber(), shot.Grab(View, x, y, Min(View.w - x, Round(w)), Min(View.h - y, Round(h)))
        SavePng(shot.Picture(), dir "\" name ".png")
    }
}

; Adds text to a file in the problems folder.
Note2File(name, text, keep := false) {
    dir := A_ScriptDir "\problems"
    try {
        DirCreate dir
        if (FileExist(dir "\" name) && FileGetSize(dir "\" name) > 3000000) {
            if keep
                FileMove dir "\" name, dir "\older-" name, true
            else
                FileDelete dir "\" name
        }
        FileAppend text, dir "\" name
    }
}

class Gdip {
    static Start() {
        static token := 0
        if token
            return
        DllCall("LoadLibrary", "str", "gdiplus")
        si := Buffer(24, 0), NumPut("uint", 1, si)
        DllCall("gdiplus\GdiplusStartup", "ptr*", &token, "ptr", si, "ptr", 0)
    }
}
SavePng(bmp, file) {
    Gdip.Start()
    DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", bmp, "ptr", 0, "ptr*", &img := 0)
    id := Buffer(16)
    ; full pictures are saved as JPEG, which is much quicker
    DllCall("ole32\CLSIDFromString", "str", SubStr(file, -4) = ".jpg" ? "{557CF401-1A04-11D3-9A73-0000F81EF32E}" : "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", id)
    DllCall("gdiplus\GdipSaveImageToFile", "ptr", img, "str", file, "ptr", id, "ptr", 0)
    DllCall("gdiplus\GdipDisposeImage", "ptr", img)
    DllCall("DeleteObject", "ptr", bmp)
}

UseItems() {
    global ItemDue, HeldOther
    if (HeldOther && (!WaitForHotbar(3000) || !BackToRod()))
        return false
    if (!OpenPresent() || !Swap.Turn() || !BaitTurn())
        return false
    loop 2 {
        i := A_Index
        if (!Cfg["Item" i "On"] || Cfg["Item" i "Key"] = "" || A_TickCount < ItemDue[i])
            continue
        if (!WaitForHotbar(3000) || !TakeRodOut())
            return false
        SeeHotbar()
        SetStatus("Using item in slot " Cfg["Item" i "Key"])
        HeldOther := true
        Tap(Cfg["Item" i "Key"])
        if (!Nap(700) || !ClickItem() || !Nap(1800))
            return false
        ItemDue[i] := A_TickCount + Cfg["Item" i "Min"] * 60000
        AddLog("Used item in slot " Cfg["Item" i "Key"])
        if !BackToRod()
            return false
    }
    return true
}
ClickItem() {
    if !Alive()
        return false
    MoveMouse(View.w * 0.5, View.h * 0.45)
    Sleep 40
    HoldMouse(true)
    Sleep 60
    HoldMouse(false)
    return true
}
; Remembers where the rod's slot is, while the rod is in your hand
SeeHotbar() {
    global RodX, RodW
    if (HotbarState() = "out" && HotLines.Length = 2 && ((held := Slots.Held()) = "" || held = Cfg["RodSlot"]))
        RodX := HotLines[1], RodW := HotLines[2] - HotLines[1]
}
; Looks through your hotbar, once after each start: where the rod is, and what else is there
global Kit := Map()
SeeKit() {
    global Kit
    if (HotbarState() = "hidden")
        return
    ; is the rod in another slot than the settings say?
    held := Slots.Held()
    if (held != "" && held != Cfg["RodSlot"]) {
        c := Grabber(), x := HotLines[1], w := HotLines[2] - x - 1, y := Round(HotY(0.95)), name := enchant := ""
        c.Grab(View, x + 1, y, w, Min(w - 3, View.h - y - 1))
        try MatchRod(WinText.Read(SlotPicture(c)), &name, &enchant)
        if (name != "")
            PutSetting("RodSlot", held), AddLog("Your rod is in slot " held)
    }
    Kit := Tools(), text := ""
    for name, t in Kit
        text .= (text = "" ? "" : ", ") name " in slot " t.slot
    if (text != "")
        AddLog("In your hotbar: " text)
}
; Is the slot that starts at x the one with the white outline?
Outlined(x) {
    if (HotbarState() = "hidden")
        return false
    loop HotLines.Length // 2
        if (Abs(HotLines[A_Index * 2 - 1] - x) < 5)
            return true
    return false
}
; Presses a slot's key until that slot has the white outline. The boxes can move while
; that happens, so what counts is the number in the box, or else its place.
HoldSlot(key, x) {
    loop 3 {
        if InHand(key, x)
            return true
        Tap(key), end := A_TickCount + 900
        while (A_TickCount < end) {
            if !Nap(30)
                return false
            if InHand(key, x)
                return Nap(120)
        }
    }
    return false
}
InHand(key, x) => (now := Slots.Held()) != "" ? now = key : x && Outlined(x)
BackToRod() {
    global HeldOther
    SetStatus("Taking the rod out")
    if RodX {
        if (!HoldSlot(Cfg["RodSlot"], RodX) && !Alive())
            return false
    } else {
        Tap(Cfg["RodSlot"])
        if !Nap(700)
            return false
    }
    HeldOther := false
    return Alive()
}

; ========================================================= Bottomless Present ====
; Opens the Bottomless Present between two casts. It's found in the hotbar by its
; name, so it can be in any slot. Then it clicks. If the game says to wait, it
; tries again one minute after that time.
OpenPresent() {
    global HeldOther, BestFit := 0
    static told := false
    if (!Cfg["Present"] || PresentLeft() > 0)
        return true
    if (!WaitForHotbar(3000) || !TakeRodOut())
        return false
    ; right after a catch the hotbar can still be on its way back
    loop 12 {
        SeeHotbar()
        if (p := Gift.Find())
            break
        if !Nap(150)
            return false
    }
    if !p {
        if !told
            AddLog("No Bottomless Present in your hotbar. Put it in any slot and it's opened for you")
        told := true
        return PresentIn(120)
    }
    told := false
    SetStatus("Opening the Bottomless Present")
    HeldOther := true
    if !HoldSlot(p.slot, p.x) {
        if !Alive()
            return false
        AddLog("Couldn't take out the Bottomless Present (slot " p.slot "). Trying again in 3 minutes")
        PresentIn(180)
        return BackToRod()
    }
    ; The first click opens it. The second one then gets the "wait" message, and
    ; that shows that it really was opened, and for how long to wait.
    wait := ""
    loop 2 {
        if (!ClickItem() || !Nap(300))
            return false
        if ((wait := ReadWait(A_Index = 1 ? 2300 : 3200)) = "interrupted")
            return false
        SavePresent(p, A_Index, wait)
        if (wait = "open") {
            ; it said that it opened, so there's no need to click again
            wait := 1740, clicks := 1
            break
        }
        if (wait != "")
            break
        clicks := A_Index
    }
    if (wait = "") {
        AddLog("Clicked the Bottomless Present, but couldn't read how long to wait (best match " Round(BestFit, 2) "). Trying again in 5 minutes")
        PresentIn(300)
    } else {
        PresentIn(wait + 60)
        if IsSet(clicks) {
            Stats.presents++
            AddLog("Opened the Bottomless Present. Next one in " Span(wait + 60))
        } else
            AddLog("The Bottomless Present needs " Span(wait) " more. Trying again in " Span(wait + 60))
    }
    return BackToRod()
}
PresentIn(sec) {
    PutSetting("PresentAt", DateAdd(A_Now, Round(sec), "Seconds"))
    return true
}
; seconds until the next try, "" if it's off
PresentLeft() => !Cfg["Present"] ? "" : Cfg["PresentAt"] = "" ? 0 : Max(0, DateDiff(Cfg["PresentAt"], A_Now, "Seconds"))
PresentText() {
    left := PresentLeft()
    return left = "" ? "" : left > 60 ? "Present in " Ceil(left / 60) " min" : left > 0 ? "Present in a minute" : "Present is next"
}
Span(sec) {
    sec := Round(sec), m := sec // 60, s := Mod(sec, 60)
    return m ? m " min" (s ? " " s " s" : "") : s " s"
}
; Watches the screen for "wait 12 minutes and 5 seconds", in any of the ways a game
; can write that. Returns the seconds, or "" if there's no such message.
ReadWait(ms) {
    end := A_TickCount + ms, tries := 0
    loop {
        if ((s := PresentSays()) = "open" || s != "" && Sane(s))
            return s
        if ((s := Reader.WaitTime()) != "" && Sane(s))
            return s
        if (++tries = 2 || tries = 5) {
            s := ParseWait(ScreenText())
            if (s != "" && Sane(s))
                return s
        }
        if (A_TickCount > end)
            return ""
        if !Nap(60)
            return "interrupted"
    }
}
Sane(s) => s >= 0 && s <= 2700
ParseWait(text) {
    text := StrLower(RegExReplace(text, "\s+", " "))
    if !RegExMatch(text, "wa[il1]t|again in|cooldown|cool down|ready in|available in|open in|opened in|next in|until", &m)
        return ""
    text := SubStr(text, Max(1, m.Pos - 50), 170)
    text := RegExReplace(text, "(?<=\d)o", "0")
    if RegExMatch(text, "(\d{1,2}):(\d\d)(?::(\d\d))?", &c)
        return c[3] != "" ? c[1] * 3600 + c[2] * 60 + c[3] : c[1] * 60 + c[2]
    sum := 0, found := false, at := 1
    while (at := RegExMatch(text, "(\d+)(?:[.,]\d+)? ?([hms])(?!ore|aybe)", &c, at))
        sum += c[1] * (c[2] = "h" ? 3600 : c[2] = "m" ? 60 : 1), found := true, at += c.Len
    return found ? sum : ""
}
; All text in the middle of the game, read by Windows. "" if Windows can't do that.
ScreenText(x0 := 0.2, y0 := 0.06, w := 0.6, h := 0.86) {
    if WinText.off
        return ""
    try {
        c := Grabber(), c.Grab(View, View.w * x0, View.h * y0, Round(View.w * w), Round(View.h * h))
        g := Grabber(), g.Make(c.w, c.h), g.solid := true, i := 0, n := c.w * c.h * 4
        ; light text becomes black on white, everything else goes away
        while (i < n) {
            v := NumGet(c.ptr, i, "UInt")
            NumPut("uint", (v & 255) > 165 && (v >> 8 & 255) > 165 && (v >> 16 & 255) > 165 ? 0xFF000000 : 0xFFFFFFFF, g.ptr, i), i += 4
        }
        return WinText.Read(g) "`n" WinText.Read(Enlarge(c, 1))
    } catch as e {
        WinText.Failed(e)
        return ""
    }
}
; The present's own messages: "Try again in 29m." and "The present opens!". Returns the
; seconds to wait, "open", or "" if there's no such message. A few lines can stand above
; each other, the newest one at the bottom.
PresentSays() {
    global BestFit
    static cap := Grabber()
    k := View.h / 1369, size := 37.25 * k, half := Round(500 * k), top := Round(362 * k)
    cap.Grab(View, View.w // 2 - half, View.h - top, half * 2, Round(150 * k)), open := false
    for up in [229, 268, 307] {
        y := top - Round(up * k)
        m := LineHas(cap, "again in", "I", 37.375 * k, half + 40 * k, half + 230 * k, y), BestFit := Max(BestFit, m.s)
        if (m.s > 0.6 && (sec := TimeAfter(cap, m.x + m.wide + Letters.Width(" ", "I", size), m.y, size)) != "")
            return sec
        open := open || LineHas(cap, "present opens", "I", size, half - 260 * k, half + 60 * k, y).s > 0.6
    }
    return open ? "open" : ""
}
LineHas(c, text, font, size, x0, x1, y) {
    t := Letters.Make(text, font, size), best := {s: 0, x: 0, y: y, wide: t.wide}
    for dy in [0, -1, 1] {
        x := Round(x0)
        while (x < x1) {
            if ((s := Letters.Fit(c, t, x, y + dy)) > best.s)
                best := {s: s, x: x, y: y + dy, wide: t.wide}
            x++
        }
        if (best.s > 0.8)
            break
    }
    return best
}
; "29m", "45s" or "1m 5s" in bold, from here on. "" if there's no time
TimeAfter(c, x, y, size) {
    sum := 0, some := false
    loop 3 {
        num := ""
        loop 3 {
            top := 0.62, ch := ""
            loop parse "0123456789"
                if ((m := Letters.Near(c, Letters.Make(A_LoopField, "BI", size), x, y, 1, 3, 1)).s > top)
                    top := m.s, ch := A_LoopField, at := m.x
            if (ch = "")
                break
            num .= ch, x := at + Letters.Width(ch, "BI", size)
        }
        if (num = "")
            break
        top := 0.6, unit := ""
        for u, v in Map("h", 3600, "m", 60, "s", 1)
            if ((m := Letters.Near(c, Letters.Make(u, "BI", size), x, y, 1, 3, 1)).s > top)
                top := m.s, unit := u, worth := v, at := m.x
        if (unit = "")
            return ""
        sum += num * worth, some := true, x := at + Letters.Width(unit " ", "BI", size)
    }
    return some ? sum : ""
}
; keeps a few pictures of what the game shows after a click
SavePresent(p, click, wait) {
    static n := 0
    if (++n > 8)
        return
    dir := A_ScriptDir "\problems\present"
    try {
        DirCreate dir
        shot := Grabber(), shot.Grab(View, View.w * 0.2, 0, Round(View.w * 0.6), View.h)
        SavePng(shot.Picture(), dir "\" FormatTime(, "MMdd-HHmmss") " slot " p.slot " click " click (wait = "" ? "" : " wait " wait) ".jpg")
    }
}

; Finds the present in the hotbar. What it looks like was measured on 19 screenshots:
; places where its name is white, and places right beside them that are dark.
class Gift {
    static white := 0, dark := 0, digits := 0, cap := 0
    static Load() {
        this.white := this.Points(PresentShape()[1], 15), this.dark := this.Points(PresentShape()[2], 15), this.digits := Map(), this.cap := Grabber()
        for part in StrSplit(SlotDigits(), " ") {
            n := Integer(SubStr(part, 2, 2)), q := this.Points(SubStr(part, 4), 0), on := [], off := []
            for v in q
                (A_Index <= n ? on : off).Push(v)
            this.digits[SubStr(part, 1, 1)] := {on: on, off: off}
        }
    }
    static Points(s, up) {
        out := [], i := 1
        while (i < StrLen(s))
            a := Ord(SubStr(s, i, 1)), b := Ord(SubStr(s, i + 1, 1)), out.Push([(a = 126 ? 96 : a) - 35, (b = 126 ? 96 : b) - 35 + up]), i += 2
        return out
    }
    static Find() {
        if !this.white
            this.Load()
        k := View.h / 1369, fx := Round(View.w * 0.26), fy := Round(View.h - 73 * k), c := this.cap
        c.Grab(View, fx, fy, Round(View.w * 0.48), Round(73 * k)), best := 0, top := 0.86
        for dy in [2, 1, 3] {
            y := Round(dy * k), x := 2, a := []
            for q in this.white
                a.Push(Min(c.h - 1, y + Round(q[2] * k)) * c.stride + Round(q[1] * k) * 4)
            while (x < c.w - 74 * k) {
                p := c.ptr + x * 4, miss := 0, ok := true
                for at in a {
                    v := NumGet(p + at, "UInt")
                    if ((v & 255) < 140 || (v >> 8 & 255) < 140 || (v >> 16 & 255) < 140)
                        if (++miss > 22 || A_Index < 9 && miss > 2) {
                            ok := false
                            break
                        }
                }
                if ok {
                    dark := 0
                    for q in this.dark {
                        v := c.Pixel(x + q[1] * k, Min(c.h - 1, y + q[2] * k))
                        dark += Max(v & 255, v >> 8 & 255, v >> 16 & 255) < 130
                    }
                    s := (1 - miss / a.Length + dark / this.dark.Length) / 2
                    if (s > top)
                        top := s, best := {x: x + fx, y: y, score: s}
                }
                x++
            }
        }
        if !best
            return 0
        best.slot := this.Slot(best, fx, k)
        return best.slot = "" ? 0 : best
    }
    ; Which key is it? Count from the rod's slot, or read the small number.
    static Slot(m, fx, k) {
        for b in Slots.Look()
            if (Abs(b.x - m.x) < 9 * k)
                return b.key
        if (HotLines.Length = 2 && RodX && Abs(HotLines[1] - RodX) < 5 && IsNumber(Cfg["RodSlot"])) {
            steps := (m.x - RodX) / (69 * k), n := Cfg["RodSlot"] + Round(steps)
            if (Abs(steps - Round(steps)) < 0.07 && n >= 1 && n <= 9)
                return n
        }
        best := "", top := 0.8, c := this.cap
        for d, t in this.digits
            for dx in [0, -1, 1] {
                on := off := 0
                for q in t.on
                    v := c.Pixel(m.x - fx + dx + q[1] * k, m.y + q[2] * k), on += Min(v & 255, v >> 8 & 255, v >> 16 & 255) > 115
                for q in t.off
                    v := c.Pixel(m.x - fx + dx + q[1] * k, m.y + q[2] * k), off += Max(v & 255, v >> 8 & 255, v >> 16 & 255) < 115
                if ((s := (on / t.on.Length + off / t.off.Length) / 2) > top)
                    top := s, best := d
            }
        return best
    }
}
PresentShape() => [
    "Z0.2@4P2W?6/,37.23FAS1P>04T/V4R=',P3:-~.1<,1a4>10.1=1C2;B1'2_0L@<4I/M@a.P/WB1B~1PB?@:,1@4?E0\1E3Z4+3143;=B'1X=P1H.a1=AU4U1I4(4P-FB5.T1I>9.(,B0E@P.E.IB"
        . "J@6,6=G.D?//:3W>L.>32?I?P?M2,21;I2>/XCK=b3M1:.61A??CP0@@'/W;>@B/L/EC9@"
    , "N)/EZE%*d1<5K<V5+6@D6*D.[,7>RA--S.K142F6_61:Z;=,&2><E?IDO68EI,b,8/X0?1S;X@3A;AOE2,)/^/00Q2C3[3C;/>N?UD**R*V,M-G0-2~293/565J5c5%6@659W99;U>BAKADE:*&-@-"
        . "</N0U2)3H3S426Y6F<O<3=A=<>H>??0B7B=C2D'+,+4+8+/,E,Q,^,7-G-X-~-3.>.c.%/"]
SlotDigits() => (
    "165#$$$%$&$'$($)$*$+$,$-$.$/$0$1$2$3$4$5$6$7$8$9$:$;$<$=$>$?$@$#%#&#'#(#)*)+)#***+*#+++#,+,#-+-#.+.#/+/#0)0*0+0,0#1#2#3#4#5#6#7#8#9#:##$#%#&#'#(#)#/#0"
        . "#1#2#3#4#5#8#9#:#;#<#=#>#?#@#$%%%&%'%(%)%*%+%,%-%.%/%0%1%2%3%4%5%6%7%8%9%:%;%<%=%>%?%@%$&@&$'@'$()(*(+(,(@($))),)@)$*,*@*$+)+*+,+@+$,*,,,@,$-*-,-@-$.,"
        . ".@.$/(/)/,/-/@/$0(0@0$1(1)1*1+1,1-1@1$2@2$3@3$4@4$5@5$6$7$8$9@9$:@: 217))*)+))*,*,+,,+-*.+.)/*/)0*0+0,0=:<#=#>#(()(*(+(,((),)-)(***-*(+)+*+++-+*,-,)-*"
        . "-,---(.).,.(/+/,/-/(1)1*1+1,1-1<9=9>9<: 313))*)+),*,+*,+,,-,.,/)0*0+0(()(*(+(,(()-)(***-*)+*+++-+),,,-,)-*---+.*/+/-/(0-0(1)1*1+1,1 419+),)**+*,**+,+)"
        . ",,,)-,-(.).*.+.,.-.,/,0*(+(,(-())*)-))*-*(+)+-+(,-,'-(-*---.-'...'/(/)/*/-/./+0-0+1,1-1 5165#))*)+),))*)+),*,+,,-,.,/)0*0+04#6#4$5$6$(()(*(+(,(-(()-)("
        . "***+*,*-*(+*+++,+(,-,(-)-*-+---+.(/*/+/-/(0,0-0(1)1*1+1,14:5:6: 620*)+),))***)+),*,+,,,)-,-).)/,/*0+0.6@9@:##?#@#)(*(+(,(-(()))-)(*+*-*(+*+++,+-+-,*-+"
        . "-(.*.+.(/+/(0)0-0)1*1+1,1-5.5/5-6-7/7#8?8#9?9#:?: 711))*)+),),*+++,+-*.*/*0(()(*(+(,(-((*)***+*-**+-+*,,,)-,-).,.)/)0)1*1+1 819*)+))*,*)+,+*,+,,,)-+-,"
        . "-).,.)/,/*0+0,0)(*(+(,(()))-)(***+*-*(+*+++-+(,-,(---(.*.+.(/*/+/(0-0)1*1+1,1-1 917*)+))*,*)+,+),,,)-*-+-,-,.,/)0*0+0)(*(+(,((),)-)(***+*-**+++-+(,*,+"
        . ",(-(.).*.+.-.(/*/-/(0,0-0(1)1*1+1,1")


; ------------------------------------------------------------------ shake ---
; Clicks SHAKE every time it shows up, until the reel bar appears. It never
; presses anything unless it can see the button, so it can't open menus.
; Returns the reel position, 0 when nothing comes anymore, "away" (nothing in your hand) or
; "interrupted".
Shake(began) {
    global BadSpots, OwnBar
    static casts := 0
    ; the last thing that happened with this line, and whether that's sure enough to learn from
    signAt := casts = Stats.casts ? A_TickCount : began, learn := casts != Stats.casts, casts := Stats.casts, nothing := noLine := 0
    SetStatus("Waiting for a bite")
    BadSpots := [], navOn := false, seen := 0, gone := 0, looks := 0, told := false, missed := false, calm := 0, triedAt := 0, hidden := 0, twice := 0, outlined := false, offAt := 0, back := 0, lineAt := 0, Catchup.told := 0
    shots := [6000, 15000]
    loop {
        if !Alive()
            return "interrupted"
        ; The hotbar goes away when the reel starts. If the reel can't be found
        ; then, its colors may be a bit different, so be less strict.
        slots := HotbarState()
        if (slots != "hidden")
            gone := 0
        else if !gone
            gone := A_TickCount
        waited := gone ? A_TickCount - gone : 0
        ; Bright snow can pass for the hotbar, but not for the outline of the rod's slot. So
        ; when that was there and is gone now, it may be a fight as well
        if (slots = "out")
            outlined := true, offAt := 0
        else if !offAt
            offAt := A_TickCount
        off := outlined && offAt ? A_TickCount - offAt : 0
        ; Is the bar not the normal white one? Then the rod has its own, and at the
        ; start there's time to learn how that looks.
        r := LookForReel(2, waited > 500)
        ; (at the start the fish is always in the middle. If not, the frame of the
        ; progress line has to be there too, at the right distance)
        if (r && r.thick && (Abs(r.fish - 0.5) < 0.03 || !gone || waited > 2300 || AtLine(r.cy))) {
            OwnBar := 0, Awake.Bite(seen, signAt, learn)
            return r
        }
        ; Known from the last fight? Then it doesn't matter if the start was missed
        if ((waited > 120 || slots != "hidden" && slots != "out") && OwnBar && OwnBar.good && (own := FindOwn(0.64))) {
            ; Not a perfect fit? That can be when the fish is outside of the bar, but it can also
            ; be another rod. So at first give its look a chance to be learned, and look twice
            if (own.ms >= 0.85 && own.bs >= 0.8 || Max(waited, off) > (OwnBar.wrong ? 2500 : 1300) && ++twice > 1) {
                ; at the very start? Then the empty part of the line can be seen best
                if (Max(waited, off) < 1500 && Abs(own.fish - 0.5) < 0.008 && Abs(own.center - 0.5) < 0.008)
                    OwnBar.StartLine(Cap, own.place, own.a, own.b)
                Awake.Bite(seen, signAt, learn)
                return own
            }
        } else
            twice := 0
        if ((waited > 200 && waited < 3500 || off > 200 && off < 3500) && (own := MeetOwn())) {
            Awake.Bite(seen, signAt, learn)
            return own
        }
        if (r && waited > 1500)
            return r
        hidden := Max(hidden, waited)
        ; There was a fight, but its bar couldn't be made out. When the line of the progress is
        ; gone again it's over, so don't go on waiting
        if ((Max(waited, off) > 900 || missed) && A_TickCount - triedAt > 200) {
            triedAt := A_TickCount, at := GrabReel(OwnRow())
            d := slots = "out" ? "" : LineRow(Cap, at.row, at.left + at.track * 0.2302, at.left + at.track * 0.7688)
            noLine := d = "" ? noLine + 1 : 0
            if (d != "" && (gone || d < 2 * View.h / 1369))
                missed := true, calm := 0, lineAt := A_TickCount
            else if !gone
                calm++
        }
        if (missed && !noLine && slots != "out" && Max(waited, off) > 2000 && A_TickCount - lineAt < 500)
            Catchup.Hover()
        else if Holding
            HoldMouse(false)
        if (Max(waited, off) > 1800 && !told && (missed || waited))
            told := true, SaveShot("reel-not-seen")
        back := slots = "out" ? back + 1 : 0
        if (missed && calm > 2 || hidden > 2500 && back > 8)
            return "missed"
        since := A_TickCount - began
        if (since > Cfg["ShakeTimeout"] * 1000)
            return 0
        ; Longer than it ever took? Then the line isn't in the water. (Not when the hotbar is
        ; gone, because then there may be a fight)
        list := seen ? Awake.next : Awake.first, limit := Awake.Limit(list, seen ? 4500 : 5500)
        if ((!gone || noLine > 8) && A_TickCount - signAt > limit) {
            Awake.Ended(1)
            return 0
        }
        ; Nothing in your hand? Then there's no line either
        if (slots != "away" || gone || r)
            nothing := 0
        else if !nothing
            nothing := A_TickCount
        else if (A_TickCount - nothing > 800) {
            if HandEmpty()
                return "away"
            nothing := 0
        }
        if (shots.Length && since > shots[1]) {
            shots.RemoveAt(1)
            if (A_TickCount - RingAt > 4000)
                SaveShot("no-shake")
        }
        looks++
        if (Cfg["ShakeMode"] = "Navigation") {
            if LookForShake(false, looks) {
                if !navOn
                    Tap(Cfg["NavKey"]), navOn := true
                Tap("Enter"), signAt := A_TickCount
                Sleep Cfg["EnterDelay"]
            }
        } else if ((!waited || HotSeen != View.w "x" View.h) && ClickShake(since > 9000 && A_TickCount - RingAt > 9000, looks)) {
            if learn
                Awake.Note(seen ? Awake.next : Awake.first, A_TickCount - signAt)
            seen++, Stats.shakes++, signAt := A_TickCount
            SetStatus("Shaking")
            ; the button is gone for a moment now, so there's time to read
            SnapCatch(), ReadSome()
        }
        if !waited {
            LookAtCatch(A_TickCount - RingAt > 300)
            if (A_TickCount - RingAt > 300)
                LookAround()
        }
        Sleep 5
    }
}

; Finds the SHAKE button on screen, measured from the corner of Roblox. The
; button has a blue ring of a fixed size, so look for that everywhere. Every
; sixth look also tries the slower way (white letters), in case the ring's
; color changes one day.
LookForShake(allowWeak, look := 0) {
    global RingAt
    fx := Round(View.w * 0.03), fy := Round(View.h * 0.03)
    CapShake.Grab(View, fx, fy, Round(View.w * 0.94), Round(View.h * 0.93))
    if (hit := FindRing(CapShake, View.w, View.h, Mod(look, 3) = 0)) {
        RingAt := A_TickCount
        return {x: hit.x + fx, y: hit.y + fy, ring: true}
    }
    if (Mod(look, 6) || A_TickCount - RingAt < 1500)
        return 0
    fx := Round(View.w * 0.12), fy := Round(View.h * 0.06)
    CapShake.Grab(View, fx, fy, Round(View.w * 0.76), Round(View.h * 0.86))
    if !(hit := FindShake(CapShake, View.w, View.h, allowWeak))
        return 0
    if hit.ring
        RingAt := A_TickCount
    return {x: hit.x + fx, y: hit.y + fy, ring: hit.ring}
}

ClickShake(allowWeak, look) {
    if !(hit := LookForShake(allowWeak, look))
        return false
    x := hit.x, y := hit.y
    near := View.w * 0.012
    ; a guess (no ring found) is tried once per spot, so a name tag can't keep
    ; cancelling casts
    if !hit.ring {
        for g in Guesses
            if (Abs(g.x - x) < near && Abs(g.y - y) < near)
                return false
        Guesses.Push({x: x, y: y})
    }
    spot := 0
    for b in BadSpots
        if (Abs(b.x - x) < near && Abs(b.y - y) < near)
            spot := b
    if spot {
        ; give the button time to go away, and never keep hammering one place
        if (spot.n >= (hit.ring ? 12 : 3) || A_TickCount - spot.t < 260)
            return false
        spot.n++, spot.t := A_TickCount
    } else
        BadSpots.Push({x: x, y: y, n: 1, t: A_TickCount})
    ; the game needs a frame to notice the mouse is on the button
    MoveMouse(x, y)
    Sleep 34
    if !Alive()
        return false
    HoldMouse(true)
    Sleep 34
    HoldMouse(false)
    return true
}

; ------------------------------------------------------------------- reel ---
; Keeps the fish inside the bar. Hold = bar speeds up to the right,
; release = bar speeds up to the left. What to do when is worked out in Fight.
Reel(first) {
    global Busy := true, Reeling := true
    try
        return ReelIn(first)
    finally
        Busy := false, Reeling := false
}
ReelIn(first) {
    global FalseReel, ReelRow, NewFish, FightEnd, OwnBar, GoodOwn, Loose, HotBack := 0
    static reels := 0, prev := {casts: -1, how: ""}, pics := [Grabber(), Grabber(), Grabber(), Grabber()]
    SetStatus("Reeling")
    vw := View.w, vh := View.h
    left := vw * 0.298, track := vw * 0.404          ; where the track sits
    fx := Round(vw * 0.27), fw := Round(vw * 0.46), wide := Round(vw * 0.025)
    bandY := Round(vh * 0.78), bandH := Round(vh * 0.19)
    above := Round(vh * 0.075), low := Round(vh * 0.105), reach := Round(vh * 0.022), cy := first.cy

    size := BarSize(Rod.width), duel := 0, center := 0.5, seenBar := 0, fish := 0.5
    ; a rod with a reel bar of its own?
    skin := first.HasProp("skin") ? first.skin : 0
    if skin
        size.w := skin.Real(OwnWidth()), fish := first.fish, center := first.center
    neck := skin && skin.HasProp("neck"), Parry.Reset()
    began := lastFish := Now(), lastTip := 0, pt := 0
    frames := 0, inside := 0, widths := 0, clean := 0, progress := -1, topProgress := 0, fullAt := 0, fullSince := 0, wasGood := 0, notes := ""
    home := 0, side := 0, sameRow := 0, sameSide := 0, rowWas := 0, sideWas := 0, lowSince := 0, hot := 0, shakes := 0, shookAt := 0
    lately := 0, before := 0, latelyAt := 0          ; the highest progress of the last moments
    picAt := 0, picNo := 0, picTime := [0, 0, 0, 0]
    checkAt := 0, back := 0, outAt := 0, out := 0, looked := 0, zeroAt := 0, bodyAt := 0, varies := false, lineOk := false, rest := first.cy, still_ := 0, seenAt_ := 0, blind := 0.1, told := !skin, a := 0, b := 0, moved := 0, jumps := 0, blank := 0, least := 1, most := 0, stood := {f: -1, c: -1, p: -1, t: 0}
    barAt := fishAt := 0
    real := false, recent := 1.0, startP := 0, rate := 0.15, rateAt := 0, rateFrom := 0, good := 0, goodAt := 0

    ; every click is told to the tracking, with the time it really happened
    Mouse(down) {
        was := Holding
        HoldMouse(down)
        if (duel && Holding != was)
            duel.Clicked((Now() - began) / 1000, Holding)
    }

    loop {
        if !Alive() {
            ToolTip
            return "interrupted"
        }
        t := Now(), r := 0
        ; Fast way: only look around the place where the bar rests. A shake can move
        ; it up or down, even by more than the bar is high, but the fish line is
        ; longer, and its middle is the middle of the bar.
        sec := (t - began) / 1000, off := 0, d := ""
        if skin {
            mid := home ? home : rest
            Cap.Grab(View, fx, mid - above, fw, Min(above + low, vh - mid + above - 1))
            r := skin.Look(Cap, above, left - fx + track * (duel ? duel.fish.At(sec) : fish), left - fx + track * (duel ? duel.bar.Guess(sec) : center))
            if r
                row := above + r.dy, cy := mid + r.dy
            ; It may still have been sliding into place when it was recognized. The line under
            ; it tells exactly where it rests, once that stays the same
            if (r && !neck && !home && t - began < 1500 && (ln := LineRow(Cap, above, left - fx + track * 0.2302, left - fx + track * 0.7688)) != "") {
                there := mid + Round(78.5 * vw / 2560 + ln) - skin.lineAt, still_ := there = seenAt_ ? still_ + 1 : 1, seenAt_ := there
                if (still_ > 2 && there != rest)
                    rest := there, sameRow := 0
            }
            ; not a good fit? Then make sure the reel is still there
            if (r && r.ms < 0.8 && LineRow(Cap, row, left - fx + track * 0.2302, left - fx + track * 0.7688) = "")
                r := 0
            ; it still moved into place while its look was learned? Then learn it again
            if (r && !duel && first.HasProp("fresh") && t - began < 900 && Abs(r.dy) > 2 && ++moved > 2) {
                OwnBar := 0, ToolTip()
                return "false"
            }
        } else if (t - began > 1200) {
            mid := home ? home : cy, near := left - fx + track * (duel ? duel.fish.At(sec) : 0.5), line := 0
            Cap.Grab(View, fx, mid - above, fw, Min(above + low, vh - mid + above - 1))
            for y in [above, above - reach, above + reach]
                if (line := FishLine(Cap, y, left - fx - (A_Index > 1 || t - shookAt < 700 ? wide : 4), left - fx + track + (A_Index > 1 || t - shookAt < 700 ? wide : 4), near, vw, vh))
                    break
            ; Its color can be a bit different, above all in front of the white bar
            if !line
                for y in [above, above - reach, above + reach]
                    if (line := FishLine(Cap, y, left - fx - wide, left - fx + track + wide, near, vw, vh, 3.5)) || (line := FishGap(Cap, y, left - fx, left - fx + track, near, vw))
                        break
            if line {
                row := line.row, cy := mid + row - above, d := FrameShift(Cap, row, left - fx + track * 0.7688, wide, vh), off := d = "" ? 0 : d - side
                r := ReadBar(Cap, row, left + off - fx, left + track + off - fx - 1, vw), r.fish := line.x
                ; no white and no arrow? The fish is outside, and the bar is see-through
                if (r.barL < 0 && r.arrL < 0) {
                    r := DimBar(Cap, row, left + off - fx, left + track + off - fx - 1, vw, size.w * track)
                    if (!r && (r := ReadBar(Cap, row, left + off - fx, left + track + off - fx - 1, vw, 4)).arrL < 0)
                        r := 0
                    ; The bar can't be made out, but the fish can? Then it's known for a moment where the
                    ; bar has to be by now
                    if (!r && duel && duel.free && t - barAt < 700)
                        q := left + off - fx + (duel.bar.Guess(sec) - size.w / 2) * track, r := {fish: 0, barL: q, barR: q + size.w * track, arrL: -1, arrR: -1, blind: true}
                    if r
                        r.fish := line.x
                }
            } else if (duel && duel.free && t - fishAt < 1500) {
                ; The bar is there, but something is in front of the fish? Then go by where it was going
                row := above, cy := mid, d := FrameShift(Cap, row, left - fx + track * 0.7688, wide, vh), off := d = "" ? 0 : d - side
                r := ReadBar(Cap, row, left + off - fx, left + track + off - fx - 1, vw)
                if ((r.barL < 0 || r.barR - r.barL < size.w * track * 0.8) && !(r := DimBar(Cap, row, left + off - fx, left + track + off - fx - 1, vw, size.w * track)))
                    r := 0
                if r
                    r.fish := left + off - fx + duel.fish.At(sec) * track, r.unseen := true
            }
            if (r && !r.HasProp("blind"))
                barAt := t
            if (r && !r.HasProp("unseen"))
                fishAt := t
        }
        ; The bar slides into place when it appears, so find its height again at the
        ; start and whenever it isn't where it was.
        if (!r && !skin) {
            Cap.Grab(View, fx, bandY, fw, bandH)
            if !(r := FindReel(Cap, vw, vh)) {
                was := Loose, Loose := true, r := FindReel(Cap, vw, vh), Loose := was
            }
            if r {
                row := r.cy, cy := r.cy + bandY, d := FrameShift(Cap, row, left - fx + track * 0.7688, wide, vh), off := d = "" ? 0 : d - side
                if off
                    line := r, r := ReadBar(Cap, row, left + off - fx, left + track + off - fx - 1, vw), r.fish := line.fish, r.cy := line.cy
            }
        }
        ; During a fight the hotbar is gone. Is it back? Then the fight is over, whatever
        ; it is that still looks like the reel
        ; The outline of the rod's slot can't be anything else, so that counts at once. Only
        ; something bright at its place has to be there for longer
        if (t - outAt > (frames > 9 && t - began > 38 * frames ? 95 : 45)) {
            outAt := t, slots := HotbarState(), looked++, out := slots = "out" ? out + 1 : 0
            if (out = 1)
                HotBack := A_TickCount
            if (t - checkAt > 250)
                checkAt := t, back := slots = "out" || slots = "unsure" && !(skin && r && r.ms >= 0.8 && r.bs >= 0.5) ? back + 1 : 0
        }
        if (out > (t - began > 700 ? 1 : 5)) {
            Mouse(false)
            if (t - began > 700)
                break
            NotReal(skin), ToolTip()
            return "false"
        }
        if (back > 3)
            r := 0
        ; Right after it's full the reel slides away, and then something behind it can look
        ; like it, above all in the dark. But a fish never leaps across the bar or leaves it,
        ; and the bar doesn't suddenly have other colors: such a look doesn't count
        soon := fullAt && t - fullAt < 3000
        if (skin && r && frames) {
            if (neck && r.HasProp("unseen") && r.unseen)
                r.x := left - fx + track * (duel ? duel.fish.At(sec) : fish)
            spot := (r.x + fx - left) / track, leap := Abs(spot - (duel ? duel.fish.At(sec) : fish)) > 0.2 && t - lastFish < 400
            ; (some bars change their colors during the fight, there that says nothing)
            if (!neck && !soon && t - bodyAt > 200)
                bodyAt := t, varies := varies || r.bs > 0.5 && skin.Body(Cap, row, r.c) < 0.6
            if (!neck && (spot < -0.02 || spot > 1.02) || !neck && leap && (soon || r.bs < 0.42) || !neck && soon && !varies && skin.Body(Cap, row, r.c) < 0.35)
                r := 0
        }
        ; Not there: it may just have ended. Don't start a new click, because that
        ; would throw a tiny cast.
        if !r {
            if (t - lastFish > 100)
                Mouse(false)
            ; the hotbar only comes back when the fight is over
            hot := HotbarThere() ? hot + 1 : 0, back := hot ? back : 0
            if (neck ? t - lastFish > (slots = "hidden" ? 4000 : 900) || hot >= 4 && t - lastFish > 120 : t - lastFish > (fullAt && t - fullAt < 1500 ? 90 : 800) || hot >= 4 && t - lastFish > 120)
                break
            Sleep 5
            continue
        }
        hot := 0
        ; The bar rests on one row. When it slides down, it's over. But fish can make
        ; it shake: then it jumps around for half a second and comes back.
        sameRow := Abs(cy - rowWas) <= 1 ? sameRow + 1 : 0, rowWas := cy
        if (t - began > 700 && sameRow >= 8 && (!home || Abs(cy - home) < vh * 0.01))
            home := cy, ReelRow := skin ? ReelRow : cy
        down := home ? cy - home : 0
        lowSince := down > vh * 0.010 && !neck ? (lowSince ? lowSince : t) : 0
        if (lowSince && (down > vh * (fullAt && t - fullAt < 1500 ? 0.034 : 0.045) || t - lowSince > 300)) {
            Mouse(false), shakes := Max(0, shakes - 1)
            break
        }
        ; left or right: the frame of the progress line told how far it's off
        if (d != "") {
            sameSide := d = sideWas ? sameSide + 1 : 0, sideWas := d
            if (sameSide >= 8 && sameRow >= 8)
                off += side - d, side := d
        }
        lastFish := t
        guess := duel ? duel.bar.Guess(sec) : center, still := !duel || !duel.free, seenBar := pt := t
        if skin
            fish := (r.x + fx - left) / track, center := (r.c + fx - left) / track, size.w := skin.Real(OwnWidth()), size.kind := r.bs >= 0.42 ? "s" : "?"
        else
            fish := (r.fish + fx - left - off) / track, center := size.Center(r, (fx - left - off) / track, track, fish, guess, still)
        if (off && Abs(center - guess) > Abs(center + off / track - guess) + 0.002)
            ; no, the bar was fine where it was
            off := 0, fish := (r.fish + fx - left) / track, center := size.Center(r, (fx - left) / track, track, fish, guess, still)
        else if (d = "" && !still) {
            ; The frame can't be seen. But when the bar and the fish both jump by the same
            ; bit, it can only be a shake: the bar never jumps by itself.
            jump := center - guess
            if (Abs(jump) > 0.007 && Abs(jump - fish + duel.fish.At(sec)) < 0.3 * Abs(jump) + 0.002)
                off := jump * track, fish -= jump, center -= jump
        }
        fish := Max(0, Min(1, fish))
        if (home && (Abs(cy - home) > 4 || Abs(off) > 4))
            shakes += t - shookAt > 700, shookAt := t

        ; how full is it, and how fast is it filling up?
        a := left + off + side - fx + track * 0.2302, b := left + off + side - fx + track * 0.7688
        if (skin && !duel && !lineOk && still_ > 3 && rest = mid && sec < 1.6 && Abs(fish - 0.5) < 0.01 && Abs(center - 0.5) < 0.01)
            lineOk := skin.StartLine(Cap, row, a, b)
        if !skin
            progress := ReadProgress(Cap, row, a, b, vh)
        else if (!duel && !lineOk && sec < 1.3)
            progress := blind      ; still moving into place
        else if ((progress := skin.Progress(Cap, row, a, b)) = "")
            progress := blind      ; can't tell: neither almost full nor almost empty
        else
            blind := neck ? progress : 0.03, told := true
        ; It fills up bit by bit. Suddenly much more is most likely a wrong look, for
        ; example when the reel starts to slide away. Believe it when it stays like that
        if (frames && progress > good + 0.3 && (++jumps < 4 || home && Abs(cy - home) > 2 && jumps < 25))
            progress := Max(good, 0)
        else
            jumps := 0
        topProgress := Max(topProgress, progress)
        if (t - latelyAt > 300)
            before := lately, lately := 0, latelyAt := t
        lately := Max(lately, progress)
        ; A real fight shows its progress in its frame right away, and the hotbar is
        ; gone. If neither is so after a moment, something else just looks like the
        ; bar: don't click then, because the line is still in the water and a click
        ; would pull it in.
        if (!real && !(real := skin ? true : progress > 0 && d != "")) {
            if (t - began < 600) {
                Sleep 1
                continue
            }
            if HotbarThere() {
                FalseReel := A_TickCount, ToolTip()
                return "false"
            }
            real := true
        }
        ; In a fight everything moves. If it all stands still for seconds, it's no fight
        if (Abs(fish - stood.f) > 0.004 || Abs(center - stood.c) > 0.004 || Abs(progress - stood.p) > 0.01)
            stood := {f: fish, c: center, p: progress, t: t}
        else if (t - stood.t > 5000 && (t - stood.t > 12000 || HotbarState() != "hidden")) {
            Mouse(false), NotReal(skin), ToolTip()
            return "false"
        }
        if (progress >= 0.93)
            fullAt := t
        ; Nothing left of it? Then the fish is gone, and the reel with it
        zeroAt := skin && !neck && told && progress <= 0.015 && t - began > 1500 ? (zeroAt ? zeroAt : t) : 0
        if (zeroAt && t - zeroAt > 600) {
            if (HotbarState() = "out" || !varies && skin.Body(Cap, row, r.c) < 0.35) {
                Mouse(false)
                break
            }
            ; but the bar is still there? Then it's the line that was read wrong. Learn it again
            skin.DeleteProp("empty"), told := false, zeroAt := 0, good := 0, goodAt := sec
        }
        if (!startP && progress > 0 && told) {
            startP := progress
            ; In the middle of a fight, but without a new cast? Then it's still the fish
            ; from before, and that one wasn't over yet: don't count it twice.
            if (prev.casts = Stats.casts && startP > 0.15 && A_TickCount - FightEnd < 20000) {
                if (prev.how = "Caught a fish")
                    Stats.caught--, Rod.caught--, Cfg["Lifetime"]--, NewFish := 0
                else if (prev.how = "Fish got away")
                    Stats.lost--, Rod.lost--
                prev.casts := -1
                AddLog("That fish is still on the line, so on with it")
            }
        }
        if (sec - rateAt > 0.5) {
            if (progress > rateFrom && rateFrom > 0)
                rate := (progress - rateFrom) / (sec - rateAt)
            rateAt := sec, rateFrom := progress
        }
        if (progress > 0.02)
            good := progress, goodAt := sec
        ; When it's about to end, don't start a new click: if the reel closes first,
        ; that click would throw a tiny cast. But the end takes only a moment. If it
        ; goes on for longer, the progress was read wrong, so go on fighting.
        if (good <= 1 - Max(0.008, Min(0.04, rate * (BarSense.delay[BarSense.use] + 0.13))))
            fullSince := 0, wasGood := good
        else if !fullSince
            fullSince := t
        ending := lowSince || fullSince && t - fullSince < (wasGood > 0.8 ? 900 : 450)
            || topProgress > 0 && progress <= 0.02 && sec - goodAt < (good < 0.1 ? 1 : 0.3) || out || looked < 2

        ; At first the bar stands still in the middle while the progress fills to a
        ; fifth. The clicking starts a moment before that, so it's hovering already
        ; when the bar is let go.
        if !duel {
            if (sec > (first.HasProp("fresh") ? 0.7 : 1.4) || progress > 0.16 || Abs(center - 0.5) > 0.012 || Abs(fish - 0.5) > 0.012)
                duel := Fight(sec, fish, center, size.w)
        } else {
            duel.bar.w := size.w
            if (r.HasProp("sure") && duel.free)
                duel.bar.Jump(sec, center)
            if neck {
                aim := Parry.Aim(skin, left - fx, track, fish, center, size.w)
                if (aim = "" && duel.aim != "")
                    duel.fish.pace := duel.fish.pace
                duel.aim := aim
                if (Parry.shot && A_TickCount - Parry.shot > 260) {
                    Parry.shot := 0
                    if (++Parry.shots <= 12)
                        SaveBand(fx, bandY, fw, bandH, "parry")
                }
            }
            want := duel.Look(sec, fish, center, !ending, progress > 0.19)
            if (skin && skin.HasProp("charge") && !ending)
                want := skin.Steer(want, fish, center, size.w, duel.fish.At(sec + 0.3))
            if (!want || Holding || !ending)
                Mouse(want)
        }

        frames++, isIn := Abs(fish - center) <= size.w / 2, inside += isIn, blank += skin && size.kind = "?", least := Min(least, center), most := Max(most, center)
        ; how much of the last second was it inside?
        recent += ((isIn ? 1 : 0) - recent) / 50
        if (size.kind = "w")
            widths += size.w, clean++
        if (frames < 9000)
            notes .= Round(t - began) "," Round(fish, 3) "," Round(center, 3) "," Round(size.w, 3) "," Holding "," Round(progress, 2) "," size.kind "," cy
                . (duel ? "," Round(duel.fish.goal, 2) "," Round(duel.fish.pace, 2) "," duel.bar.again : ",,,") "," Round(off) "`n"
        ; keep the last four pictures, for when the fish gets away
        if (t - picAt > 1400) {
            picAt := t, k := Mod(picNo++, 4) + 1, picTime[k] := sec
            pics[k].Grab(View, fx, bandY, fw, bandH)
        }
        if (ShowSight && t - lastTip > 120) {
            lastTip := t
            ToolTip "fish " Round(fish * 100) "%" (duel ? " going to " Round(duel.fish.goal * 100) "%" : "")
                . "   bar " Round((center - size.w / 2) * 100) "-" Round((center + size.w / 2) * 100) "%   " (Holding ? "HOLD" : "release")
                . "   progress " (progress < 0 ? "?" : Round(progress * 100) "%")
                . "   " Round(frames * 1000 / Max(1, t - began)) " looks/s"
                , View.x + left, View.y + vh * 0.72
        }
        if (t - began > 1200000)
            break
        Sleep 1
    }
    Mouse(false)
    ToolTip
    if (frames < 5) {
        if (topProgress > 0) {
            AddLog("Only saw the very end of that fight")
            return "done"
        }
        NotReal(skin)
        return "false"
    }
    inPct := Round(inside / frames * 100), took := Round((pt - began) / 1000)
    if (topProgress <= 0) {
        Stats.unsure++, how := "Reel finished"
    } else if (told && Max(before, lately) >= 0.12 || recent > (told ? 0.75 : 0.5) || fullAt && seenBar - fullAt < 1500) {
        ; it only gets away when the progress has run down to nothing, and it only
        ; runs down while the fish is outside of the bar
        Stats.caught++, Rod.caught++, Cfg["Lifetime"]++, how := "Caught a fish"
        NoteCatch()
        SaveSetting("Lifetime")
    } else
        Stats.lost++, Rod.lost++, how := "Fish got away"
    prev := {casts: Stats.casts, how: how}, FightEnd := A_TickCount
    ; Was the bar often lost from sight, or didn't it ever move? Then it wasn't as wide as
    ; the list says, so next time look for it without that. And the other way around
    if (skin && frames > 200 && (blank > frames * 0.35 || most - least < 0.02))
        Rod.trust := !Rod.trust
    ; it worked, so the next fight can start with it right away
    if (skin && frames > 60 && blank < frames * 0.2 && inPct >= 50)
        skin.good := true, skin.wrong := 0, GoodOwn := skin
    else if (skin && !skin.good && GoodOwn)
        OwnBar := GoodOwn
    ; remember how wide this rod's bar really is
    if (clean > 60 && inPct > 60)
        Rod.width := Round(widths / clean, 3)
    else if (skin && inPct > 40)
        Rod.width := Round(skin.RealFull(OwnWidth()), 3)
    SaveRod()
    if (neck && Parry.open && Parry.balls)
        Parry.balls--, Parry.open := false
    if neck
        Stats.balls += Parry.balls, Stats.parries += Parry.hits
    AddLog(how " (in bar " inPct "% of the time" (took >= 15 ? ", " took " s" : "") ")" (neck && Parry.balls ? ", parried " Parry.hits " of " Parry.balls : ""))
    notes := "# reel " (++reels) (skin ? " (own bar: " skin.About() ")" : "") " " how ", in bar " inPct "%, " frames " looks in " Round(pt - began) " ms, model " BarSense.use ", clicked again " (duel ? duel.bar.again : 0) ", shook " shakes "`n" notes
    if (reels <= 25)
        Note2File("reels.txt", notes)
    ; the ones worth looking at later: lost, hard or long
    if (how != "Caught a fish" || inPct < 96 || took > 20)
        Note2File("hard-fish.txt", notes, true)
    if (how != "Caught a fish" || inPct < 80)
        SaveFight(pics, picTime, how)
    return "done"
}

; Puts the last pictures of a fight into the problems folder.
SaveFight(pics, times, how) {
    static saved := 0
    if (++saved > 12)
        return
    dir := A_ScriptDir "\problems\fights"
    try {
        DirCreate dir
        for i, p in pics
            if times[i]
                SavePng(p.Picture(), dir "\" FormatTime(, "MMdd-HHmmss") " " (how = "Caught a fish" ? "caught" : "lost") " at " Format("{:04.1f}", times[i]) "s.jpg")
    }
}

; ============================================================= custom reel bars ====
; Many rods have a reel bar of their own: lemons, polka dots, only an outline. But the
; fish always starts exactly in the middle, and so does the bar, and both stand still
; for the first two seconds. That's enough to learn how they look: which colors the
; fish marker has, and what the two ends of the bar look like. After that they can be
; followed by their look, wherever they go. All places are pixels in the picture c.
class Skin {
    __New(vw, vh) {
        this.vw := vw, this.kx := vw / 2560, this.ky := vw / 2560, this.track := vw * 0.404, this.ready := false, this.lineAt := Round(79 * this.ky)
        this.good := false, this.wrong := 0, this.sides := [0, 0], this.other := [0, 0], this.odd := 0, this.lastGood := 0, this.far := 0, this.farBy := 0, this.off := 0, this.anyN := 0, this.anyW := 0, this.anyOk := 1, this.anyAt := 0, this.twice := 0, this.live := false, this.dx := 0, this.dc := 0, this.clear := 0
    }
    static At(c, x, y) => NumGet(c.ptr + y * c.stride + Round(x) * 4, "UInt")
    ; How wide the bar really is, 0 to 1. What's painted can be a bit wider, because of a
    ; frame around it. expect: what the rod's Control says, 0 if it's not known
    RealFull(expect) {
        full := 2 * this.e0 / this.track
        return expect && Abs(full - expect) < 0.045 ? Min(full, expect) : full - 0.006
    }
    ; the same right now: some rods squeeze it while you hold
    Real(expect) => Max(0.03, this.RealFull(expect) - (2 * this.e0 - this.width) / this.track)
    About() => Format("{:.3f} wide, {} points, progress {}", 2 * this.e0 / this.track, this.mu.Length, this.HasProp("empty") ? "known" : "not known")

    ; How different is this pixel from a color?
    static Gap(v, r, g, b) => Max(Abs((v >> 16 & 255) - r), Abs((v >> 8 & 255) - g), Abs((v & 255) - b))

    ; Learns both from a picture where they stand in the middle. row: the middle row of the
    ; bar, left: where the track begins, expect: how wide the bar should be (0 to 1, 0 if
    ; nobody knows). Returns how sure it is, 0 to 1.
    Learn(c, row, left, expect) {
        this.ready := false, mid := Round(left + this.track / 2)
        if !this.LearnMark(c, row, mid)
            return 0
        if !(got := this.LearnBar(c, row, mid, expect))
            return 0
        this.ready := true, this.off := 0, this.usual := 0.9, this.mx := mid, this.cx := mid, this.odd := 0, this.other := [0, 0]
        this.anyOk := 1, this.anyAt := 0, this.live := true
        q := this.Any(c, row, left, mid - this.half - 3, mid + this.half + 3)
        this.anyOk := q && Abs(q.c - mid) < 7 * this.kx && Abs(q.w - 2 * this.e0) < 14 * this.kx ? 1 : 0, this.live := false
        return got
    }
    ; ------------------------------------------------------------------ the fish marker
    LearnMark(c, row, mid) {
        kx := this.kx, ky := this.ky, far := Round(17 * kx), base := c.ptr
        ; nearly all markers are 18 pixels wide
        if this.MarkPoints(c, row, mid, Round(9 * kx))
            return true
        ; Some are a sword or a spear. Above and below the bar there's nothing else but the
        ; marker, so that shows how wide it is
        wides := []
        for dy in [-37, -34, -31, 30, 33, 36] {
            y := row + Round(dy * ky)
            if (y < 0 || y >= c.h)
                continue
            p := base + y * c.stride + mid * 4, a := NumGet(p - far * 8, "UInt"), b := NumGet(p + far * 8, "UInt"), wide := 0, u := 1
            while (u < far * 2 - 2) {
                k := (u + far * 2) / (far * 4)
                l := NumGet(p - u * 4, "UInt"), r := NumGet(p + u * 4, "UInt")
                if (Skin.Off(l, a, b, 1 - k) > 24 && Skin.Off(r, a, b, k) > 24)
                    wide := u
                else if (u - wide > 4)
                    break
                u++
            }
            wides.Push(wide)
        }
        half := wides.Length ? Round(Middle(wides)) : 0
        return half > 11 * kx && this.MarkPoints(c, row, mid, Min(Round(26 * kx), half))
    }
    MarkPoints(c, row, mid, half) {
        base := c.ptr, kx := this.kx, ky := this.ky, ref := half + Round(6 * kx), pts := [], some := Map()
        for dy in [-37, -33, -29, -21, -14, -7, 0, 7, 14, 21, 29, 33] {
            y := row + Round(dy * ky)
            if (y < 0 || y >= c.h)
                continue
            p := base + y * c.stride + mid * 4, a := NumGet(p - ref * 4, "UInt"), b := NumGet(p + ref * 4, "UInt")
            ; The pixel that stands out most: at the left, in the middle, at the right. Not
            ; right on an edge, because there one pixel to the side is another color. Only a
            ; thin line is fine, it's marked as one
            for part in [[-half - 1, -half // 2 - 1], [-half // 2, half // 2], [half // 2 + 1, half + 1]] {
                top := 14, u := part[1]
                while (u <= part[2]) {
                    v := NumGet(p + u * 4, "UInt"), s := Skin.Off(v, a, b, (u + ref) / (2 * ref))
                    if (s > top) {
                        l := NumGet(p + u * 4 - 4, "UInt"), r := NumGet(p + u * 4 + 4, "UInt"), dl := Skin.Step(v, l), dr := Skin.Step(v, r), s := Min(90, s), line := false
                        if (Max(dl, dr) > 8) {
                            line := Min(dl, dr) > 5 && s >= Skin.Off(l, a, b, (u - 1 + ref) / (2 * ref)) && s >= Skin.Off(r, a, b, (u + 1 + ref) / (2 * ref))
                            s -= line ? s * 0.3 : 1.2 * (Max(dl, dr) - 6)
                        }
                        if ((s += Abs(u) * 0.3) > top)
                            top := s, at := u, col := v, thin := line
                    }
                    u++
                }
                if (top > 14)
                    pts.Push({o: y - row, u: at, v: col, s: top, thin: thin})
            }
        }
        ; The marker looks the same from top to bottom. So a point only counts if there are
        ; others like it above or below, else it's something behind it
        good := []
        for q in pts {
            q.n := 0
            for z in pts
                q.n += z.o != q.o && Abs(z.u - q.u) <= 2 && Skin.Step(z.v, q.v) < 22 + Abs(z.o - q.o) * 0.6
            if (q.n >= 2)
                good.Push(q), some[q.o] := 1
        }
        if (some.Count < 6 || good.Length < 9)
            return false
        this.half := 0, this.mu := [], this.mo := [], this.mr := [], this.mg := [], this.mb := [], this.mw := [], this.mt := [], this.ml := []
        ; first the ones that say most
        loop good.Length {
            best := 0
            for i, q in good
                if (!best || q.s * (2 + Min(6, q.n)) > good[best].s * (2 + Min(6, good[best].n)))
                    best := i
            q := good.RemoveAt(best), this.half := q.n > 3 ? Max(this.half, Abs(q.u)) : this.half
            this.mu.Push(q.u), this.mo.Push(q.o), this.mr.Push(q.v >> 16 & 255), this.mg.Push(q.v >> 8 & 255), this.mb.Push(q.v & 255)
            this.mw.Push((0.4 + q.s / 90) * (0.25 + 0.75 * Min(1, q.n / 5))), this.mt.Push(Max(7, Min(20, q.s * 0.4))), this.ml.Push(q.thin)
        }
        this.half := Max(Round(7 * kx), this.half), this.up := Min(this.mo*), this.low := Max(this.mo*)
        return true
    }
    ; how far a pixel is from the line between two other colors
    static Off(v, a, b, k) {
        return Max(Abs((v >> 16 & 255) - (a >> 16 & 255) * (1 - k) - (b >> 16 & 255) * k), Abs((v >> 8 & 255) - (a >> 8 & 255) * (1 - k) - (b >> 8 & 255) * k), Abs((v & 255) - (a & 255) * (1 - k) - (b & 255) * k))
    }
    ; How well does the marker fit at this x? 0 to 1.
    MarkAt(c, row, x, &sum := 0) {
        s := 0, all := 0, p := c.ptr + row * c.stride + x * 4, st := c.stride, n := this.mu.Length, mr := this.mr, mg := this.mg, mb := this.mb, mw := this.mw, mo := this.mo, mt := this.mt, ml := this.ml
        for i, u in this.mu {
            q := p + mo[i] * st + u * 4, v := NumGet(q, "UInt"), w := mw[i], all += w, t := mt[i], d := Max(Abs((v >> 16 & 255) - mr[i]), Abs((v >> 8 & 255) - mg[i]), Abs((v & 255) - mb[i]))
            if (ml[i] && d >= t)
                v := NumGet(q - 4, "UInt"), d := Min(d, 2 + Max(Abs((v >> 16 & 255) - mr[i]), Abs((v >> 8 & 255) - mg[i]), Abs((v & 255) - mb[i])))
                    , v := NumGet(q + 4, "UInt"), d := Min(d, 2 + Max(Abs((v >> 16 & 255) - mr[i]), Abs((v >> 8 & 255) - mg[i]), Abs((v & 255) - mb[i])))
            if (d < 2.2 * t)
                s += d < t ? w : w * (2.2 * t - d) / (1.2 * t)
            ; far too bad already?
            if (i = 7 && s < all * 0.2)
                return s / all * 0.5
        }
        return s / all
    }
    ; Looks for the marker around a place. Returns {x, s} (s: how well it fits)
    FindMark(c, row, near, wide, step := 2) {
        ; not all of it can be in the picture there
        if (row + this.up < 0 || row + this.low >= c.h)
            return {x: near, s: 0}
        lo := Max(this.half + 3, Round(near - wide)), hi := Min(c.w - this.half - 4, Round(near + wide)), best := {x: near, s: 0}, x := lo
        while (x <= hi) {
            if ((s := this.MarkAt(c, row, x)) > best.s)
                best := {x: x, s: s}
            x += step
        }
        if (best.s < 0.2)
            return best
        ; the exact place: the middle of all the ones that are about as good
        x0 := Round(best.x), list := Map(), list[x0] := best.s, top := best.s, lo := this.half + 3, hi := c.w - this.half - 4
        for dir in [-1, 1] {
            x := x0
            while ((x += dir) >= lo && x <= hi && Abs(x - x0) < 14 * this.kx) {
                list[x] := s := this.MarkAt(c, row, x), top := Max(top, s)
                if (s < top - 0.1 && Abs(x - x0) > step)
                    break
            }
        }
        sum := 0, wsum := 0
        for x, s in list
            if (s > top - 0.07)
                w := s - top + 0.07, sum += w * x, wsum += w
        best := {x: sum / wsum, s: top}
        return best
    }
    ; ------------------------------------------------------------------ the bar
    ; Finds the two ends: the same distance to the left and to the right of the middle.
    LearnBar(c, row, mid, expect) {
        kx := this.kx, ky := this.ky, rows := [], gl := [], gr := [], t := Round(3 * kx), most := Round(this.track * (expect > 0.8 ? 0.48 : 0.44))
        for dy in [-17, -11, -5, 5, 11, 17]
            rows.Push(Round(dy * ky))
        from := expect ? Round(this.track * expect / 2 - 14 * kx) : Round(this.track * 0.035), to := expect ? Round(this.track * expect / 2 + 26 * kx) : most
        from := Max(this.half + 8, from), to := Min(most, to)
        ; how strong is the step at every distance?
        for dy in rows {
            p := c.ptr + (row + dy) * c.stride + mid * 4, l := [], r := [], e := from
            while (e <= to) {
                l.Push(Skin.Step(NumGet(p - (e - t) * 4, "UInt"), NumGet(p - (e + t) * 4, "UInt")))
                r.Push(Skin.Step(NumGet(p + (e - t) * 4, "UInt"), NumGet(p + (e + t) * 4, "UInt")))
                e++
            }
            gl.Push(l), gr.Push(r)
        }
        n := to - from + 1, all := []
        loop n {
            i := A_Index, sl := 0, sr := 0
            loop rows.Length {
                l := gl[A_Index], r := gr[A_Index], bl := 0, br := 0
                for d in [-4, -2, 0, 2, 4]
                    if (i + d >= 1 && i + d <= n)
                        bl := Max(bl, l[i + d]), br := Max(br, r[i + d])
                sl += Min(80, bl), sr += Min(80, br)
            }
            s := Min(sl, sr) + 0.35 * Max(sl, sr)
            all.Push(expect ? s * Max(0.1, 1 - 0.012 * Abs((from + i - 1) - this.track * expect / 2 - 3 * kx) / kx) : s)
        }
        ; The best few places. An arrow or a pattern on the bar has edges too, but there the
        ; colors right outside of the edge are the same as further inside. If the width is
        ; known, only the best one counts
        top := 0, at := 0, tried := 0, plain := 0
        while (tried < (expect ? 1 : 9)) {
            best := 0
            for i, s in all
                if (s > best)
                    best := s, pick := i
            if (best <= top || !best)
                break
            tried++, s := expect ? best : best * (1 - 0.55 * this.Alike(c, row, mid, rows, from + pick - 1))
            if (s > top)
                top := s, at := pick, plain := best
            loop 2 * Round(6 * kx) + 1
                if ((k := pick - Round(6 * kx) - 1 + A_Index) >= 1 && k <= n)
                    all[k] := 0
        }
        this.clear := top / (rows.Length * 108)
        if (plain < rows.Length * (expect ? 7 : 16))
            return 0
        e0 := from + at - 1, this.sides := [0, 0], reach := Round(15 * kx)
        for side, dir in [-1, 1] {
            g := dir < 0 ? gl : gr, pts := []
            for j, dy in rows {
                best := expect ? 7 : 13, f := 0, i := Max(1, at - reach), stop := Min(n, at + reach)
                while (i <= stop) {
                    s := Min(90, g[j][i]) - Abs(i - at) * 0.5
                    if (s > best)
                        best := s, f := i
                    i++
                }
                if f
                    pts.Push(this.EndPoint(c, row, dy, mid + dir * (from + f - 1), dir, mid + dir * e0))
            }
            if (pts.Length < 2)
                return 0
            this.sides[side] := pts
        }
        this.e0 := e0, this.width := 2 * e0, this.wl := this.wr := e0, this.inner := []
        for dy in [-14, -5, 5, 14] {
            p := c.ptr + (row + Round(dy * ky)) * c.stride, r := g := b := off := 0, list := []
            for x in this.Inside(mid)
                list.Push(v := NumGet(p + x * 4, "UInt")), r += v >> 16 & 255, g += v >> 8 & 255, b += v & 255
            n := list.Length, r /= n, g /= n, b /= n
            for v in list
                off += Skin.Gap(v, r, g, b) / n
            ; and what's next to it
            o := [], u := e0 + 12 * kx
            while (u < this.track / 2 - 14 * kx)
                o.Push(NumGet(p + Round(mid - u) * 4, "UInt"), NumGet(p + Round(mid + u) * 4, "UInt")), u += 9 * kx
            oR0 := oG0 := oB0 := 0
            for v in o
                oR0 += (v >> 16 & 255) / o.Length, oG0 += (v >> 8 & 255) / o.Length, oB0 += (v & 255) / o.Length
            this.inner.Push({dy: Round(dy * ky), r: r, g: g, b: b, tol: Max(26, Min(60, off * 2.5)), o: o.Length > 7, r2: oR0, g2: oG0, b2: oB0
                , len: (r - oR0) ** 2 + (g - oG0) ** 2 + (b - oB0) ** 2})
        }
        return Min(1, plain / (rows.Length * 60))
    }
    ; sixteen places inside of the bar, without the middle, where the marker was
    Inside(center) {
        list := [], from := Min(this.half + 8 * this.kx, this.width / 2 - 14 * this.kx), wide := Max(4, this.width / 2 - 14 * this.kx - from)
        loop 8
            list.Push(Round(center - from - wide * (A_Index - 1) / 7), Round(center + from + wide * (A_Index - 1) / 7))
        return list
    }
    ; How much of the bar still has the colors it had at the start? 0 to 1
    Body(c, row, center) {
        good := 0, all := 0, m0 := this.mx - this.half - 3, m1 := this.mx + this.half + 3, spots := this.Inside(center)
        for q in this.inner {
            if (row + q.dy < 0 || row + q.dy >= c.h)
                continue
            p := c.ptr + (row + q.dy) * c.stride
            for x in spots
                if (x >= 0 && x < c.w && (x < m0 || x > m1))
                    all++, good += Skin.Gap(NumGet(p + x * 4, "UInt"), q.r, q.g, q.b) < q.tol
        }
        return all < 12 ? 1 : good / all
    }
    ; In how many rows are the colors right outside of this edge also there inside? 0 to 1
    Alike(c, row, mid, rows, e) {
        kx := this.kx, n := 0, same := 0
        for dy in rows
            for dir in [-1, 1] {
                p := c.ptr + (row + dy) * c.stride + mid * 4, o := NumGet(p + dir * Round(e + 7 * kx) * 4, "UInt"), n++
                for back in [10, 16, 23, 31, 40]
                    if (e - back * kx > this.half + 6 * kx && Skin.Step(o, NumGet(p + dir * Round(e - back * kx) * 4, "UInt")) < 14) {
                        same++
                        break
                    }
            }
        return same / n
    }
    static Step(a, b) => Max(Abs((a >> 16 & 255) - (b >> 16 & 255)), Abs((a >> 8 & 255) - (b >> 8 & 255)), Abs((a & 255) - (b & 255)))
    ; Notes what an end looks like in one row. x: where the step is, dir: -1 left, 1 right,
    ; from: the place that counts as the end of the bar
    EndPoint(c, row, dy, x, dir, from) {
        p := c.ptr + (row + dy) * c.stride + x * 4, t := Round(3 * this.kx), a := NumGet(p - dir * t * 4, "UInt"), o := NumGet(p + dir * t * 4, "UInt")
        q := {dy: dy, u: x - from, t: t, ins: [], r: (a >> 16 & 255) - (o >> 16 & 255), g: (a >> 8 & 255) - (o >> 8 & 255), b: (a & 255) - (o & 255)}
        for d in [t, t * 3, t * 5]
            v := NumGet(p - dir * d * 4, "UInt"), q.ins.Push([-dir * d, v >> 16 & 255, v >> 8 & 255, v & 255])
        q.len := Max(1, q.r * q.r + q.g * q.g + q.b * q.b), q.w := Min(1, Sqrt(q.len) / 60), q.tol := Max(6, Min(25, Sqrt(q.len) * 0.4))
        return q
    }
    ; How well does this end fit at x? Skips what's behind the marker. -1: can't tell
    EndAt(c, row, pts, dir, x, m0, m1) {
        s := 0, all := 0, st := c.stride, base := c.ptr + row * st, last := c.w - 1
        for q in pts {
            xe := x + q.u, xo := xe + dir * q.t
            if (xo > m0 && xo < m1 || xe > m0 && xe < m1 || xo < 1 || xo >= last)
                continue
            line := base + q.dy * st, k := 0, n := 0, first := 0
            for z in q.ins {
                xi := xe + z[1]
                if (xi > m0 && xi < m1 || xi < 0 || xi > last)
                    continue
                v := NumGet(line + xi * 4, "UInt"), d := Max(Abs((v >> 16 & 255) - z[2]), Abs((v >> 8 & 255) - z[3]), Abs((v & 255) - z[4])), n++
                if (d < 2.2 * q.tol)
                    k += d < q.tol ? 1 : (2.2 * q.tol - d) / (1.2 * q.tol)
                if (A_Index = 1)
                    first := v
            }
            if !n
                continue
            k /= n
            if first {
                v := NumGet(line + xo * 4, "UInt")
                h := (((first >> 16 & 255) - (v >> 16 & 255)) * q.r + ((first >> 8 & 255) - (v >> 8 & 255)) * q.g + ((first & 255) - (v & 255)) * q.b) / q.len
                h := h < 0.15 ? 0 : h > 0.65 ? 1 : (h - 0.15) * 2
                k := 0.45 * k + 0.55 * h
            } else
                k *= 0.6
            s += q.w * k, all += q.w
        }
        return all < 0.3 ? -1 : s / all
    }
    ; Looks for one end around a place: {x, s}, s = -1: hidden behind the marker
    FindEnd(c, row, pts, dir, near, wide, m0, m1) {
        ; the further away from where it should be, the less likely
        best := {x: near, s: -1}, x := Round(near - wide), stop := near + wide, far := 0.0035 / this.kx
        while (x <= stop) {
            if ((s := this.EndAt(c, row, pts, dir, x, m0, m1)) >= 0 && (s -= Abs(x - near) * far) > best.s)
                best := {x: x, s: s}
            x += 3
        }
        if (best.s < 0.25)
            return best
        x0 := best.x - 3, sum := 0, wsum := 0, list := [], best.s := 0
        loop 7
            s := this.EndAt(c, row, pts, dir, x0 + A_Index - 1, m0, m1), list.Push(s), best.s := Max(best.s, s)
        for i, s in list
            if (s > best.s - 0.08)
                w := s - best.s + 0.08, sum += w * (x0 + i - 1), wsum += w
        best.x := sum / wsum
        return best
    }
    ; One look. near: where the marker should be, guess: where the middle of the bar should
    ; be. Returns {x, c, w, dy, ms, bs}: the marker, the middle of the bar, its width, how
    ; far it's up or down, and how sure (0 to 1), or 0 if the marker isn't there.
    Look(c, row, near, guess) {
        near += this.dx, guess += this.dc
        m := this.FindMark(c, row, near, 46 * this.kx), dy := 0
        if (m.s < 0.62) {
            q := this.FindMark(c, row, c.w / 2, c.w / 2, 3)
            if (q.s > m.s + 0.08)
                m := q
        }
        ; is the whole thing shaking, or sliding away?
        if (m.s < 0.85) {
            for y in [-24, -16, -9, 9, 16, 24] {
                y := Round(y * this.ky), q := this.FindMark(c, row + y, m.s < 0.4 ? near : m.x, (m.s < 0.4 ? 46 : 5) * this.kx)
                if (q.s > m.s + 0.07)
                    m := q, dy := y
            }
            if dy
                for y in [dy - 5, dy - 3, dy + 3, dy + 5] {
                    q := this.FindMark(c, row + y, m.x, 2)
                    if (q.s > m.s + 0.02)
                        m := q, dy := y
                }
        }
        if (m.s < 0.45 || m.s < this.usual * 0.6)
            return 0
        this.usual += (m.s - this.usual) / 50, row += dy
        this.Trust(c, row, Round(m.x))
        m0 := m.x - this.half - 3, m1 := m.x + this.half + 3
        r := this.Ends(c, row, this.sides, guess, 12, m0, m1)
        if (r.s < 0.55) {
            q := this.Ends(c, row, this.sides, guess, 48, m0, m1)
            if (q.s > r.s + 0.05)
                r := q
        }
        ; does that search still find the right thing? Now and then compare them while it's clear
        if (this.live && r.s > 0.85 && !r.HasProp("one") && ++this.anyAt > 12) {
            this.anyAt := 0, keep := this.anyOk, this.anyOk := 1, q := this.Any(c, row, (c.w - this.track) / 2, m0, m1), this.anyOk := keep
            if (q && Abs(q.c - r.c) < 14 * this.kx && Abs(q.w - r.w) < 26 * this.kx)
                this.anyOk := Min(1, this.anyOk + 0.1), this.twice := 0
            else if (q && q.s <= r.s + 0.03)
                this.anyOk := Max(0, this.anyOk - 0.25), this.twice := 0
            else if (q && this.anyOk >= 0.5) {
                ; that one fits even better? Then the old place is only something that looks like an end
                this.anyAt := 11
                if (++this.twice > 1) {
                    this.twice := 0, this.off := 0, this.far := 0, this.width := q.w, this.cx := q.c, this.lastGood := A_TickCount, this.mx := m.x
                    return {x: m.x - this.dx, c: q.c - this.dc, w: q.w, dy: dy, ms: m.s, bs: q.s, sure: true}
                }
            }
        }
        ; Only one end fits, or none, and that for some looks in a row? Then it may have become
        ; wider or smaller
        this.off := r.s < 0.42 || r.HasProp("one") ? this.off + 1 : 0
        if (this.off > 1 && (any := this.Any(c, row, (c.w - this.track) / 2, m0, m1)) && any.s > r.s + (r.HasProp("one") ? 0.05 : 0) && (Abs(any.w - this.width) > 8 * this.kx || Abs(any.c - r.c) > 10 * this.kx)) {
            this.anyN := Abs(any.w - this.anyW) < 40 * this.kx ? this.anyN + 1 : 1, this.anyW := any.w
            if (this.anyN > 1 || any.s > 0.8) {
                this.off := 0, this.anyN := 0, this.far := 0, this.width := any.w, this.cx := any.c, this.lastGood := A_TickCount, this.mx := m.x
                return {x: m.x - this.dx, c: any.c - this.dc, w: any.w, dy: dy, ms: m.s, bs: Max(0.45, any.s), sure: true}
            }
        }
        ; some bars look different while the fish is outside
        if (r.s < 0.5 && this.other[1]) {
            q := this.Ends(c, row, this.other, guess, r.s < 0.3 ? 48 : 12, m0, m1)
            if (q.s > r.s + 0.1)
                r := q
        }
        if (r.s < 0.42 && this.lastGood && A_TickCount - this.lastGood < 250 && (q := this.LearnOther(c, row, guess, m0, m1)))
            r := q
        ; far away from its place, and not a perfect fit? Then only if it stays there
        if (r.s >= 0.42 && r.s < 0.72 && Abs(r.c - guess) > 9 * this.kx) {
            this.far := Abs(r.c - guess - this.farBy) < 12 * this.kx ? this.far + 1 : 1, this.farBy := r.c - guess
            if (this.far < 4)
                r := {c: guess, w: this.width, s: 0.3}
        } else
            this.far := 0
        if (r.s >= 0.42)
            this.lastGood := A_TickCount, this.width := r.w, this.cx := r.c
        else
            r := {c: guess, w: this.width, s: r.s}
        this.mx := m.x
        return {x: m.x - this.dx, c: r.c - this.dc, w: r.w, dy: dy, ms: m.s, bs: r.s}
    }
    ; Some rods make the bar wider or smaller in the middle of a fight. So where is the longest
    ; piece with the colors of the bar? Returns {c, w, s}, or 0. left: where the track begins
    Any(c, row, left, m0, m1) {
        if (this.anyOk < 0.5 || !this.live)
            return 0
        rows := []
        for q in this.inner
            if (q.o && q.len > 900 && row + q.dy >= 0 && row + q.dy < c.h)
                rows.Push({p: c.ptr + (row + q.dy) * c.stride, r: q.r, g: q.g, b: q.b, r2: q.r2, g2: q.g2, b2: q.b2, tol: q.tol * 1.3})
        if (rows.Length < 3)
            return 0
        kx := this.kx, x := Max(0, Round(left)), stop := Min(c.w - 1, Round(left + this.track)), step := Max(1, Round(4 * kx)), gap := 46 * kx
        from := -1, last := -999, n := 0, best := {n: 0}, need := rows.Length - 1
        while (x <= stop) {
            if (x > m0 && x < m1) {
                ; behind the marker: that says nothing
                last := last > m0 - gap ? x : last, x += step
                continue
            }
            hits := 0
            for q in rows {
                v := NumGet(q.p + x * 4, "UInt"), a := Max(Abs((v >> 16 & 255) - q.r), Abs((v >> 8 & 255) - q.g), Abs((v & 255) - q.b))
                if (a < q.tol && a < Max(Abs((v >> 16 & 255) - q.r2), Abs((v >> 8 & 255) - q.g2), Abs((v & 255) - q.b2)))
                    hits++
            }
            if (hits >= need) {
                if (from < 0 || x - last > gap)
                    from := x, n := 0
                last := x, n++, end := x
                if (n > best.n)
                    best := {n: n, a: from, b: end}
            }
            x += step
        }
        if (best.n < 6)
            return 0
        a := this.EdgeNear(c, row, -1, best.a, m0, m1), b := this.EdgeNear(c, row, 1, best.b, m0, m1), w := b.x - a.x
        if (w < 0.05 * this.track || w > 0.98 * this.track || best.n * step < w * 0.5)
            return 0
        return a.s > 0.5 && b.s > 0.5 ? {c: (a.x + b.x) / 2, w: w, s: (a.s + b.s) / 2} : 0
    }
    ; the end of the bar at about this place, whichever of its two looks fits better
    EdgeNear(c, row, dir, x, m0, m1) {
        best := {x: x, s: 0}
        for sides in [this.sides, this.other]
            if (sides[1] && (e := this.FindEnd(c, row, sides[dir < 0 ? 1 : 2], dir, Round(x), Round(15 * this.kx), m0, m1)).s > best.s)
                best := e
        ; the marker stands right on it? Then it's there, somewhere behind it
        if (best.s < 0.5 && x > m0 - 12 * this.kx && x < m1 + 12 * this.kx)
            best := {x: x, s: 0.55}
        return best
    }
    ; Is this reel on the screen, anywhere? For a fight that's already going on. Returns the
    ; same as Look
    Find(c, row, least := 0.8) {
        m := this.FindMark(c, row, c.w / 2, c.w / 2, 3)
        if (m.s < least)
            return 0
        m0 := m.x - this.half - 3, m1 := m.x + this.half + 3, lo := (c.w - this.track) / 2, full := 2 * this.e0, best := {s: 0}
        ; in small steps only if there's nothing with big ones: some bars are just a thin outline
        for step in [6, 2] {
            for sides in [this.sides, this.other] {
                if !sides[1]
                    continue
                x := lo - 10 * this.kx
                while (x + full < lo + this.track + 10 * this.kx) {
                    a := this.EndAt(c, row, sides[1], -1, Round(x), m0, m1), b := this.EndAt(c, row, sides[2], 1, Round(x + full), m0, m1)
                    s := a < 0 ? b * 0.9 : b < 0 ? a * 0.9 : (a + b) / 2
                    if (s > best.s)
                        best := {s: s, c: x + this.e0}
                    x += step * this.kx
                }
            }
            if (best.s > 0.6)
                break
        }
        ; or is it wider or smaller by now?
        this.width := full, this.mx := m.x
        if (best.s < 0.85 && (any := this.Any(c, row, lo, m0, m1)) && (any.s > best.s + 0.05 || this.Body(c, row, best.c) < 0.5)) {
            this.width := any.w, this.mx := m.x, this.lastGood := A_TickCount, this.cx := any.c, this.off := 0
            return {x: m.x - this.dx, c: any.c - this.dc, w: any.w, dy: 0, ms: m.s, bs: any.s}
        }
        if (best.s < 0.5)
            return 0
        this.width := full, this.mx := m.x, this.lastGood := 0
        ; dark scenery can look like the marker, but not like the whole bar
        if (this.Body(c, row, best.c) < 0.5)
            return 0
        return this.Look(c, row, m.x, best.c)
    }
    ; ------------------------------------------------------------------ the progress line
    ; Every rod paints it differently. But at the start it fills up from the left, so what
    ; changes between two looks is where it ends. After that, everything that's different
    ; from the empty line is full. a, b: the two ends of its frame
    LearnLine(c, row, a, b) {
        look := this.Line(c, row, a, b)
        if !this.HasProp("line0") {
            this.line0 := look, this.line0At := A_TickCount
            return
        }
        if (A_TickCount - this.line0At < 350)
            return
        first := 0, last := 0, n := look.Length, hits := 0, steps := []
        for i, v in look
            if (i <= this.line0.Length && (d := Skin.Step(v, this.line0[i])) > 16)
                first := first ? first : i, last := i, hits++, steps.Push(d)
        this.line0 := look, this.line0At := A_TickCount
        ; one piece with few holes, that's it
        if (hits < 3 || last > n * 0.97 || hits < (last - first + 1) * 0.5)
            return
        ; what's behind the reel shines through the empty part a bit, so when the colors
        ; are far apart, small differences don't count
        none := look[Min(n, last + 2)], tol := Max(16, Min(70, Middle(steps) * 0.4))
        ; it fills up from the left, so there it has to look different
        if (Skin.Step(look[2], none) < tol || Skin.Step(look[4], none) < tol)
            return
        this.empty := look.Clone(), this.lineTol := tol
        loop last
            this.empty[A_Index] := none
    }
    ; At the start of a fight the line is a tenth to a fifth full. So its left end is full for
    ; sure, and the right half is empty: that shows both colors right away
    StartLine(c, row, a, b) {
        look := this.Line(c, row, a, b), n := look.Length
        if (n < 40)
            return false
        from := n // 2, r := g := l := 0, k := n - 4 - from
        loop k
            v := look[from + A_Index], r += (v >> 16 & 255) / k, g += (v >> 8 & 255) / k, l += (v & 255) / k
        steps := [], same := 0
        loop 4
            steps.Push(Skin.Gap(look[A_Index + 1], r, g, l))
        loop k
            same += Skin.Gap(look[from + A_Index], r, g, l) < 40
        ; not filled at all yet, or something in front of it?
        if (Middle(steps) < 30 || same < k * 0.88)
            return false
        this.empty := look.Clone(), none := Round(r) << 16 | Round(g) << 8 | Round(l)
        for i, v in look
            if (i <= from || Skin.Step(v, none) >= 40)
                this.empty[i] := none
        this.lineTol := Max(16, Min(70, Middle(steps) * 0.4))
        return true
    }
    Line(c, row, a, b) {
        list := [], y := row + this.lineAt
        if (y >= c.h || a < 0 || b >= c.w)
            return list
        p := c.ptr + y * c.stride, x := a + 4
        while (x < b - 3)
            list.Push(NumGet(p + Round(x) * 4, "UInt")), x += 4 * this.kx
        return list
    }
    ; 0 to 1, or "" if it can't be told
    Progress(c, row, a, b) {
        if !this.HasProp("empty") {
            this.LearnLine(c, row, a, b)
            return ""
        }
        ; It's full up to the place where most of the pieces before it look different and
        ; most of those after it don't: the full part can have a pattern
        look := this.Line(c, row, a, b), n := Min(look.Length, this.empty.Length), last := 0, sum := 0, top := 0
        for i, v in look {
            if (i > n)
                break
            sum += Skin.Step(v, this.empty[i]) > this.lineTol ? 1 : -0.35
            if (sum > top)
                top := sum, last := i
        }
        return n ? last / n : ""
    }
    Ends(c, row, sides, guess, wide, m0, m1) {
        half := this.width / 2, wide := Round(wide * this.kx), full := 2 * this.e0
        a := this.FindEnd(c, row, sides[1], -1, Round(guess - half), wide, m0, m1), b := this.FindEnd(c, row, sides[2], 1, Round(guess + half), wide, m0, m1)
        if (a.s > 0.42 && b.s > 0.42) {
            w := b.x - a.x, gap := w - this.width
            if (Abs(gap) <= 8 * this.kx) {
                this.odd := 0
                return {c: (a.x + b.x) / 2, w: Abs(w - full) < 8 * this.kx ? full : w, s: (a.s + b.s) / 2}
            }
            ; some rods squeeze the bar while you hold
            if (a.s > 0.72 && b.s > 0.72 && w > full * 0.2 && w < full * 1.04 && (this.width < full - 1 || ++this.odd > 2)) {
                this.odd := 0
                return {c: (a.x + b.x) / 2, w: Abs(w - full) < 8 * this.kx ? full : w, s: (a.s + b.s) / 2}
            }
            ; else one of them is something else: take the one that's closer to its place
            if (Abs(a.x - guess + half) - a.s * 12 * this.kx < Abs(b.x - guess - half) - b.s * 12 * this.kx)
                return {c: a.x + half, w: this.width, s: a.s * 0.9, one: true}
            return {c: b.x - half, w: this.width, s: b.s * 0.9, one: true}
        }
        ; (the other one can be hidden behind the marker, that's fine)
        r := a.s > b.s ? {c: a.x + half, w: this.width, s: a.s * 0.9} : {c: b.x - half, w: this.width, s: Max(0, b.s * 0.9)}
        if (Min(a.s, b.s) >= 0)
            r.one := true
        return r
    }
    ; The parts of the marker that fit everywhere count more than those that let the
    ; background through.
    Trust(c, row, x) {
        if (Abs(x - this.mx) < 3)
            return
        p := c.ptr + row * c.stride + x * 4, st := c.stride, mr := this.mr, mg := this.mg, mb := this.mb, mw := this.mw, mo := this.mo, mt := this.mt
        for i, u in this.mu {
            v := NumGet(p + mo[i] * st + u * 4, "UInt"), d := Max(Abs((v >> 16 & 255) - mr[i]), Abs((v >> 8 & 255) - mg[i]), Abs((v & 255) - mb[i]))
            mw[i] := Max(0.06, mw[i] * 0.94 + (d < mt[i] * 1.3 ? 0.08 : 0))
        }
    }
    ; The bar suddenly looks different: the fish is outside. Where it should be right now is
    ; known well enough, so learn its other look there.
    LearnOther(c, row, guess, m0, m1) {
        half := this.width / 2, both := [0, 0], found := [], t := Round(3 * this.kx), reach := Round(9 * this.kx)
        for side, dir in [-1, 1] {
            from := Round(guess + dir * half), hits := []
            for dy in [-17, -11, -5, 5, 11, 17] {
                dy := Round(dy * this.ky), best := 11, at := 0, x := from - reach
                while (x <= from + reach) {
                    if (x - t > 0 && x + t < c.w && !(x + t > m0 && x - t < m1)) {
                        p := c.ptr + (row + dy) * c.stride + x * 4
                        s := Min(80, Skin.Step(NumGet(p - dir * t * 4, "UInt"), NumGet(p + dir * t * 4, "UInt"))) - Abs(x - from) * 0.6
                        if (s > best)
                            best := s, at := x
                    }
                    x++
                }
                if at
                    hits.Push([dy, at])
            }
            if (hits.Length < 4)
                continue
            xs := []
            for h in hits
                xs.Push(h[2])
            end := Round(Middle(xs)), keep := []
            for h in hits
                if (Abs(h[2] - end) <= 16 * this.kx)
                    keep.Push(h)
            if (keep.Length >= 4)
                found.Push({dir: dir, side: side, hits: keep, d: end - from})
        }
        ; Both have to be off by the same: outside of the ends, or inside of them
        if (found.Length < 2)
            return 0
        off := (found[1].d + found[2].d) / 2, c0 := guess + off
        if (Abs(off) > 6 * this.kx)
            return 0
        for f in found {
            pts := [], end := Round(c0 + f.dir * half)
            for h in f.hits
                pts.Push(this.EndPoint(c, row, h[1], h[2], f.dir, end))
            both[f.side] := pts
        }
        this.other := both
        return {c: c0, w: this.width, s: 0.5}
    }
}

; Where the middle of the bar is, and how wide it is. Normally the middle is
; halfway between the two ends. When the fish or an arrow sits near an end, that
; end looks cut off. Then the two arrows count, or the other end together with
; the width: whatever fits best with where the bar should be.
class BarSize {
    __New(w) {
        this.w := w, this.kind := "w", this.known := 0, this.odd := 0, this.oddW := 0
    }
    ; from the middle of the bar to the middle of an arrow
    static Arrow(w) => 0.433 * w - 0.0181
    Center(r, dx, track, fish, guess, still) {
        w := this.w, ends := r.barL >= 0, two := r.arrR - r.arrL > 0.05 * track
        L := r.barL / track + dx, e := r.barR / track + dx, seen := e - L, p := r.arrL / track + dx, q := r.arrR / track + dx
        if (ends && (still || !this.known) && Min(fish - L, e - fish) > 0.2 * seen) {
            ; it stands still at the start: a good moment to measure it, if the fish isn't
            ; in front of an end. On a small bar the bit between the end and the arrow is
            ; too short to be found
            m := two && Abs(byArrows := (q - p + 0.0362) / 0.866 - seen) > 0.02 ? byArrows + seen : seen
            if (m > 0.03 && m < 0.98)
                this.w := w := this.known && Abs(m - w) < 0.05 ? w * 0.8 + m * 0.2 : m, this.known++
        }
        a := BarSize.Arrow(w)
        if (ends && Abs(seen - w) <= 0.012)
            c := (L + e) / 2, this.kind := "w"
        else if (two && Abs(q - p - 2 * a) < 0.012)
            c := (p + q) / 2, this.kind := "2"
        else if ends
            c := this.Near(L + w / 2, e - w / 2, guess), this.kind := "e"
        else if two
            c := this.Near(p + a, q - a, guess), this.kind := "2"
        else
            c := this.Near(p + a, p - a, guess), this.kind := "1"
        ; Did the width change? With the fish well inside, both ends can be seen for
        ; sure, and it has to stay that way for a while.
        if (ends && !still && Min(fish - L, e - fish) > 0.2 * w) {
            if (Abs(seen - w) <= 0.012)
                this.w := w * 0.97 + seen * 0.03, this.odd := 0
            else if (!two || Abs(byArrows := (q - p + 0.0362) / 0.866 - w) > 0.02 || Abs(byArrows + w - seen) < 0.008) {
                this.odd := Abs(seen - this.oddW) < 0.008 ? this.odd + 1 : 1, this.oddW := seen
                if (this.odd >= 25)
                    this.w := seen, this.odd := 0
            }
        }
        return Max(w / 2, Min(1 - w / 2, c))
    }
    Near(a, b, guess) => Abs(a - guess) <= Abs(b - guess) ? a : b
}

; ============================================================== the fight ====
; How the fish swims, measured from real fights: it heads for a spot on the
; track, fast at first and slower and slower, and picks a new spot after about
; 2.15 times its "pace". Every fish has its own pace: 0.2 s for the wildest, 1 s
; and more for the calm ones. Nobody says what the pace is, so 18 swimmers with
; different paces all try to explain what is seen, and the ones that do it best
; get the say. Places go from 0 to 1 along the track, times are in seconds.
class Swimmer {
    __New(pace) {
        z := (Ln(pace) + 0.1) / 0.7
        this.pace := pace, this.past := -0.5 * z * z, this.now := 0.0, this.share := 1 / 18, this.runs := 0
    }
    ; a new run starts: from this place, at this time
    Begin(t, f) {
        this.t0 := t, this.f0 := f, this.n := 0, this.odd := 0, this.oddBy := 0.0, this.goal := 0.0, this.off := 0.0
        this.w := 0.0, this.y := 0.0, this.yy := 0.0, this.x := 0.0, this.xx := 0.0, this.xy := 0.0
    }
    Add(t, f, w) {
        x := Exp((this.t0 - t) / this.pace), y := f - this.f0, wx := w * x, wy := w * y
        this.n++, this.w += w, this.y += wy, this.yy += wy * y, this.x += wx, this.xx += wx * x, this.xy += wx * y
    }
    ; Where is it going, and how well does this pace explain the run so far?
    Fit(t) {
        f0 := this.f0
        if this.runs
            m := (Max(0, f0 - 0.45) + Min(1, f0 + 0.45)) / 2 - f0, q := 5.102e-5
        else
            m := 0, q := 0.04
        x := this.x, xx := this.xx, xy := this.xy
        a := this.w - 2 * x + xx + q, b := x - xx, c := xx + 0.16, p := this.y - xy + m * q, det := a * c - b * b
        g := (p * c - xy * b) / det, o := (a * xy - b * p) / det, this.goal := g, this.off := o
        l := (g * p + o * xy - this.yy - m * m * q) * 43750, e := f0 + g
        if (e < -0.02)
            l -= Min(6, (e + 0.02) ** 2 * 555)
        else if (e > 1.02)
            l -= Min(6, (e - 1.02) ** 2 * 555)
        if this.runs {
            if ((e := Abs(g) - 0.5) > 0)
                l -= Min(4, e * e * 200)
            if ((e := (t - this.t0) / this.pace - 2.5) > 0)
                l -= 2 * Min(3, e / 2.15 + Min(1, e * 4) / 2)
        }
        this.now := l
    }
    At(t) {
        x := Exp((this.t0 - t) / this.pace)
        return this.f0 + this.goal * (1 - x) + this.off * x
    }
}
class FishSense {
    __New(t, f) {
        this.all := [], this.best := 0, this.speed := 0.0, this.pace := 0.905, this.goal := f, this.since := t, this.runs := 0
        loop 18 {
            s := Swimmer(0.13 * (3 / 0.13) ** ((A_Index - 1) / 17)), s.Begin(t, f), s.Add(t, f, 1), s.Fit(t), this.all.Push(s)
        }
        this.last := t, this.before := t, this.pt := t, this.pf := f, this.pw := 1.0
    }
    ; one picture
    Look(t, f) {
        v := this.speed, w := 1 / (1 + 9 * v * v), top := -1e18, pt := this.pt, pf := this.pf, pw := this.pw, good := this.before
        for s in this.all {
            pace := s.pace, t0 := s.t0, x := Exp((t0 - t) / pace), goal := s.goal, off := s.off
            r := f - s.f0 - goal * (1 - x) - off * x, ph := (t - t0) / pace
            thr := 0.0032 + 0.012 * Abs((goal - off) * x / pace)
            if (s.n < 4)
                thr *= 1.5
            early := s.runs && ph < 1.65
            if early
                thr *= 1 + 2 * Min(1, (1.65 - ph) / 0.6)
            if (Abs(r) > thr) {
                if (s.odd * r > 0) {
                    ; twice to the same side: it has turned, after the last picture that still fitted
                    f1 := good < t0 ? s.f0 : s.At(good), tg := Max(good, t0)
                    s.past += Max(s.now, -14) - (early ? 4.5 : 2.5), s.runs++
                    s.Begin(tg + Min(0.010, (pt - tg) / 2), f1), s.Add(pt, pf, pw), s.Add(t, f, w)
                } else {
                    if (s.odd && s.oddBy < 2)
                        s.Add(pt, pf, pw)
                    s.odd := r > 0 ? 1 : -1, s.oddBy := Abs(r) < 0.025 ? 0 : Abs(r) / thr
                }
            } else {
                if s.odd {
                    ; one odd picture alone was read wrong if it was far off
                    if (s.oddBy < 2)
                        s.Add(pt, pf, pw)
                    s.odd := 0
                }
                s.Add(t, f, w)
            }
            s.Fit(t)
            if ((x := s.past + s.now) > top)
                top := x, this.best := s
        }
        sum := 0.0, lp := goal := v := 0.0
        for s in this.all {
            d := s.past + s.now - top, s.share := d < -20 ? 0 : Exp(d), sum += s.share
            if (top > 0 || top < -50)
                s.past -= top
        }
        for s in this.all
            if (p := s.share /= sum)
                pace := s.pace, lp += p * Ln(pace), goal += p * (s.f0 + s.goal), v += p * (s.goal - s.off) * Exp((s.t0 - t) / pace) / pace
        this.pace := Exp(lp), this.goal := Max(0, Min(1, goal)), this.speed := v, this.since := this.best.t0, this.runs := this.best.runs
        this.before := this.last, this.last := t, this.pt := t, this.pf := f, this.pw := w
    }
    ; where it will be
    At(t) {
        y := 0.0
        for s in this.all
            if (s.share > 0.004)
                y += s.share * s.At(t)
        return Max(0, Min(1, y))
    }
}

; How the bar moves, measured the same way: holding pushes it to the right,
; letting go pushes it just as hard to the left, and a click shows about 0.09 s
; later. At the ends it bounces. Six of these run side by side with other delays
; and strengths, so it notices by itself if your game answers slower than usual.
class BarSense {
    static delay := [0.09, 0.06, 0.13, 0.18, 0.09, 0.09], push := [1.1, 1.1, 1.1, 1.1, 0.8, 1.5]
    static miss := [2e-6, 2e-6, 2e-6, 2e-6, 2e-6, 2e-6], looks := 0, use := 1
    __New(t, c, w) {
        this.w := w, this.at := [], this.dn := [], this.held := false, this.lastClick := -9.0, this.again := 0, this.far := 0
        this.c := [0, 0, 0, 0, 0, 0], this.v := [0, 0, 0, 0, 0, 0], this.Put(t, c, 0), this.pc := c, this.pt := t
    }
    Put(t, c, v) {
        loop 6
            this.c[A_Index] := c, this.v[A_Index] := v
        this.t := t, this.two := false, this.wrong := 0, this.far := 0
    }
    ; it was found again, not where it was thought to be
    Jump(t, c) {
        if (Abs(c - this.Guess(t)) > 0.012)
            v := this.v[BarSense.use], this.Put(t, c, Max(-0.5, Min(0.5, v))), this.pc := c, this.pt := t
    }
    Clicked(t, down) {
        this.at.Push(t), this.dn.Push(down), this.held := down, this.lastClick := t
        if (this.at.Length > 14)
            this.at.RemoveAt(1), this.dn.RemoveAt(1)
    }
    ; Runs model j from t0 to t1. follow: also the two ways it can go after a
    ; click, doing what it's told (o) or the opposite (n).
    Run(j, &c, &v, t0, t1, follow := false) {
        L := BarSense.delay[j], push := BarSense.push[j], at := this.at, dn := this.dn, last := at.Length, i := last
        lo := this.w / 2, hi := 1 - lo, t := t0
        while (i && at[i] + L > t0)
            i--
        a := i && dn[i] ? push : -push
        loop {
            e := t1, turn := i < last && at[i + 1] + L < t1
            if turn
                e := Max(t, at[i + 1] + L)
            h := e - t, d := a * h * h / 2
            if (follow && this.two) {
                oc := this.oc + this.ov * h + d, ov := this.ov + a * h
                if (oc < lo)
                    oc := lo, ov := ov < -0.05 ? -0.58 * ov : Max(0, ov)
                else if (oc > hi)
                    oc := hi, ov := ov > 0.05 ? -0.58 * ov : Min(0, ov)
                nc := this.nc + this.nv * h - d, nv := this.nv - a * h
                if (nc < lo)
                    nc := lo, nv := Max(0, nv)
                else if (nc > hi)
                    nc := hi, nv := Min(0, nv)
                this.oc := oc, this.ov := ov, this.nc := nc, this.nv := nv
            }
            c += v * h + d, v += a * h
            if (c < lo)
                c := lo, v := v < -0.05 ? -0.58 * v : Max(0, v)
            else if (c > hi)
                c := hi, v := v > 0.05 ? -0.58 * v : Min(0, v)
            if !turn
                return
            i++, a := dn[i] ? push : -push, t := e
            if follow
                this.two := true, this.wrong := 0, this.turned := e, this.oc := this.nc := c, this.ov := this.nv := v
        }
    }
    ; Where it should be now, by itself.
    Guess(t) {
        j := BarSense.use, c := this.c[j], v := this.v[j]
        this.Run(j, &c, &v, this.t, t)
        return c
    }
    ; One picture. True if the game didn't notice the last click.
    Look(t, seen, same, sure) {
        use := BarSense.use, cs := this.c, vs := this.v, lo := this.w / 2
        loop 6
            c := cs[A_Index], v := vs[A_Index], this.Run(A_Index, &c, &v, this.t, t, A_Index = use), cs[A_Index] := c, vs[A_Index] := v
        this.t := t
        if same
            return false
        if (Abs(seen - cs[use]) > 0.05) {
            if (++this.far > 2)
                this.Put(t, seen, (seen - this.pc) / Max(0.012, t - this.pt))
            return false
        }
        this.far := 0, free := seen > lo + 0.006 && seen < 1 - lo - 0.006, miss := BarSense.miss
        loop 6 {
            r := seen - cs[A_Index], cs[A_Index] += 0.45 * r, vs[A_Index] += 4.6 * r
            if free
                miss[A_Index] += (Min(r * r, 1e-4) - miss[A_Index]) / 200
        }
        ; another delay or strength has to be clearly better before it takes over
        if (free && ++BarSense.looks > 150 && !Mod(BarSense.looks, 20)) {
            b := use
            loop 6
                if (miss[A_Index] < miss[b])
                    b := A_Index
            if (b != use && miss[b] < miss[use] / 2)
                BarSense.use := b, this.two := false
        }
        since := this.two ? t - this.turned : 0
        if (since < 0.13 || since > 0.32) {
            this.wrong := 0
            return false
        }
        o := Abs(seen - this.oc), n := Abs(seen - this.nc), this.wrong := o > 0.011 && n < o / 4 ? this.wrong + 1 : 0
        if (this.wrong < 3 || !sure)
            return false
        ; it does the opposite of what it was told
        L := BarSense.delay[BarSense.use], i := this.at.Length
        while (i && this.at[i] + L > t)
            i--
        if i
            this.dn[i] := !this.dn[i]
        this.again++, this.Put(t, seen, this.nv)
        return true
    }
}

; Decides: hold or let go? The best answer for every situation was worked out
; beforehand, by trying all of them against millions of made-up fish that swim
; like the real ones. This small net of numbers is what came out of it.
class Judge {
    static net := 0
    static Load() {
        this.net := []
        n := 13
        for part in NetText() {
            rows := [], i := 1, s := part.text, k := 2 * part.scale / 8280
            loop part.size {
                row := []
                loop n + 1 {
                    a := Ord(SubStr(s, i, 1)), b := Ord(SubStr(s, i + 1, 1)), i += 2
                    row.Push((((a = 126 ? 96 : a) - 35) * 91 + (b = 126 ? 96 : b) - 35) * k - part.scale)
                }
                rows.Push(row)
            }
            this.net.Push(rows), n := part.size
        }
    }
    ; Above 0: hold. c, v: the bar's middle and its speed. f, g: the fish and where
    ; it's going. ph: how long it has been going there.
    static Ask(c, v, f, g, ph, w, pace) {
        if !this.net
            this.Load()
        w := Max(0.13, Min(0.72, w)), pace := Max(0.12, Min(2.6, pace)), side := 1
        if (c > 0.5)
            c := 1 - c, v := -v, f := 1 - f, g := 1 - g, side := -1
        d := f - g, k := 2 * w
        x := [c * 4 - 1.2, v * 2, Max(-k, Min(k, f - c)) / w, Max(-k, Min(k, g - c)) / w, (f - c) * 2, (g - c) * 2
            , Max(-2, Min(2, v * Abs(v) / 2.3 / w)), Max(0, Min(2.6, ph / pace)) - 1.2, w * 2.5 - 1, Ln(pace) + 0.7, Max(-0.2, Min(1.5, 2.15 * pace - ph))
            , Max(-k, Min(k, g + d * Exp(-0.15 / pace) - c)) / w, Max(-k, Min(k, g + d * Exp(-0.4 / pace) - c)) / w]
        for rows in this.net {
            y := []
            for q in rows {
                s := q[1]
                for u in x
                    s += u * q[A_Index + 1]
                y.Push(s > 0 || A_Index = 1 && rows.Length = 1 ? s : 0)
            }
            x := y
        }
        return x[1] * side
    }
}

; Puts the three together. Look() gets what's on the screen and says what the
; mouse should do; Clicked() tells it what the mouse really did.
class Fight {
    aim := ""
    static frame := 0.016       ; seconds between two pictures of the game
    __New(t, fish, center, w) {
        this.bar := BarSense(t, center, w), this.fish := FishSense(t, fish), this.pf := fish, this.start := center, this.free := Abs(center - 0.5) > 0.012, this.freeAt := t, this.drawn := 0
    }
    ; sure: the fight isn't about to end. go: the bar has been let go
    Look(t, fish, center, sure := true, go := false) {
        b := this.bar, s := this.fish, same := center = b.pc && fish = this.pf && t - b.pt < 0.1, missed := false
        if !same {
            if (Abs(b.v[BarSense.use]) > 0.12 && t - this.drawn < 0.2)
                Fight.frame += (t - this.drawn - Fight.frame) / 40
            this.drawn := t
        }
        if (!this.free && (go || t >= 1.95 || Abs(center - this.start) > 0.0025))
            this.free := true, this.freeAt := t
        if this.free
            missed := b.Look(t, center, same, sure && t - this.freeAt > 0.15)
        else
            b.Put(t, center, 0)
        if !same
            s.Look(t, fish)
        b.pc := center, b.pt := t, this.pf := fish, held := b.held
        if missed
            return !held
        ; The game misses clicks that come faster than its pictures. That's how the big
        ; ones got away before: one missed click, and the bar ran off to the side.
        if ((since := t - b.lastClick) < Max(0.041, Min(0.1, 1.6 * Fight.frame)))
            return held
        ; where will both be when a click does something?
        j := BarSense.use, c := b.c[j], v := b.v[j], t1 := t + BarSense.delay[j]
        b.Run(j, &c, &v, t, t1)
        k := Sqrt(BarSense.push[j] / 1.15), ph := s.runs ? t1 - s.since : 2.2 * s.pace + t1 - t
        if (this.aim != "")
            ; a ball comes down: be there, and stay there
            y := (this.aim - c - v * Abs(v) / (1.8 * BarSense.push[j])) * 14
        else
            y := Judge.Ask(c, v / k, s.At(t1), s.goal, ph * k, b.w, s.pace * k)
        return (held ? -y : y) > Max(0, 0.8 * (1 - (since - 0.045) / 0.2)) ? !held : held
    }
    Clicked(t, down) => this.bar.Clicked(t, down)
}
NetText() => [
    {size: 24, scale: 3.2771, text: "VYX;YkO{R7ODOAOZPTOhP$QaS7ZxAQQ2:IS[Q)YwV7O4P.?4V'OHQdV2]Jc%TkN.O$b;Y\WuQiH4NBR$N-RRZ#TUTkU4Q]H$KoFUI(T{PqJ$OP]DDWGZ=xP_QuTo\]V>V4OmKPU-M%NhQ;Y3V.SEPs"
        . "NbO]NSNm60K]O1RkX$WzOQY[QpQVFjM\WwIITGVUL?McGlRZXLb2SIKfFCDJYfRQILN>IvO;N^]eX<fDPWN>KJNtKkP=LGONRYQPOtV7fCiSOgN6QcP0WpPg?>NeS@PpRjf\H^A,S,NuM,O|QQQPF_"
        . "PBQDOzN$X>W/K$V7NrX5Z|E@SlaqL*Q9^{\CB'OZPsW}Jr_zb<G<KqBzZPK]VQUKROL_/<THS/\>UBQ,QuS@MBOxR8KGgaRnS{OVT8KYI@Y0JeFVZLP@J%O.n|C*<JQKRcRgOEO2Q)E1NARxKrT-ca"
        . "W&PTTwLlZ(WYTcRX~ZR6Q^[lV4?3##9GQMP1P6QGJmP@tPP5OoO7Q]M-R#SQSaWJJiZKM[XjH1KKK7L&Hsp?P+MHR]NzWTW&MoSL=GIBSqP/LyTV[0eOHfN,IUWJYSC.RyX5KIFSY3QZPU?1N)JufT"
        . "azFyMpO$R@NrZW^yW__=RSPSO)];ZNHGT{>/JtROT^S\O/CBM#O<J^ICNP_rRRVLJiQ[JpK*"}
    , {size: 16, scale: 3.9171, text: "XAPKN$U$TjQRSMLNI[N{Bu~6I1P=ZtZXS2SHKUFa\^OXVtNsWeN+MGQbObU3ZeUJUtNJUaX8PNV8KbYjQmP8M*~+L%PCMLP'BxL2YERhRRNET$O#R,FRK%MyHAQwHmJmHiPzMtY>##KXSiUXQOUUOH"
        . "~zHgOyNoYi[LW4LBLbM7K7WAK9OPTP]9R'V@O+U|[?J<JQMBR;\3OfL\K=QwN$VqM5LZNFP/QXS8^?QbWmDFLJ?DM%W+Ml:jM*R8SlT1~/M<RUE\LlR?S9J|Y2Q-NGJ?SMG7VfR3SCDbP2Qs]aN+Q}"
        . "SXN#T2TZW1OINZK%Yl:aD\KjNBQlFbS=OVTp>xM=VSS/H6[aRRR~Ud;JL^RV4tWQJ*QbL~PAMENbWAM;P8SrMO~3PIVMQmL5V~WnS_H}KGQgTPKGU5LpFBSIO:F3P8L<H^NhZfYNRlU&O2NqW9Q:J\"
        . "\*TcK$TePCSTPpKSP\NiF3SyKUM9T{T7C\QG?tMFXCS1K}OLSQPpG>QXQrPw[>SWD7E0M%JKTQK)NMScOfNvV0R,C7S%Z/RhZ]X:P=T(?MM;HVH&Q]U?K_MdQ\R*UvXfGkMf]RRY@{R>T^YpK0NZQ#"
        . "VLG{S0Z|QlF_SlDALOEdM\W4K1IMM>RBMRSRZ5LUONVEPRN~R_W<SEImTTR|KUY_J+KIQKElXSORTfI5UdIWUqPuPOXlO8HmQLZ$K+TIUILWG]R%YZWdM$OpK}YKQ.M7OvE8RWOqIdORWrUdVnX3Wv"
        . "PrUZAlP<R(G?RWK#HkL&NXQdM0Y.Y&O{MwRE#ZQOTSToM>R0V*"}
    , {size: 1, scale: 2.4455, text: "X>]#Y4b9@N24G,}}I]I^3)CiH+[b]#WUY|"}]

; ==================================================================== rod ====
; Every rod and how much Control it has. The reel bar is 30% of the track wide
; plus the Control, so this says how wide the bar should be.
RodList() {
    static list := 0
    if !list {
        list := []
        for part in StrSplit(RodText(), "|") {
            kv := StrSplit(part, "=")
            list.Push({name: kv[1], control: Number(kv[2]), plain: Plain(kv[1])})
        }
    }
    return list
}
RodText() => (
    "Abaia's Spite=0.35|Abyssal Specter Rod=0.3|Acidgrinder=-0.02|Adventurer's Rod=0|Anchor n' Chain=0.5|"
    . "Ancient Idol Rod=0.3|Antler Rod=0.02|Apollo's Sunshot=0.1|Arctic Rod=0.06|Artisan Rod=0.15|"
    . "Astraeus Serenade=0.3|Astral Rod=0.05|Astralhook Rod=0.2|Auric Rod=0.05|Aurora Rod=0.06|Avalanche Rod=0.15|"
    . "Axe of Rhoads=0.25|Azure Of Lagoon=-0.01|Bat Whisperer Rod=0.15|Beach Ball Rod=0.05|Bellona's Waraxe=0.2|"
    . "Birthday Candle Rod=0|Black Fairy=0.08|Blade Of Glorp=0.05|Blazebringer Rod=0.15|Bloomspire=0|"
    . "Boglin Branch=0.05|Bone Blade=-0.2|Boreal Rod=0.05|Breeze Caster=0.35|Brick Built Rod=0.1|Brick Rod=0.35|"
    . "Brine-Infused Rod=0|Brother's Rod=0.1|Buddy Bond Rod=0|Bunnybloom Caster=-0.1|Candy Cane Rod=0.01|"
    . "Candy Cane-Clobber=0.1|Carbon Rod=0.05|Carrot Rod=0.15|Castbound=0.14|Celestial Rod=0.21|Cerebra=0.2|"
    . "Cerulean Fang Rod=0.25|Challenger's Rod=0.2|Champions Rod=0.25|Chasm-Stalker=0.3|Cheeto Rod=-0.1|"
    . "Christmas Tree Rod=0.1|Chrysalis=0.1|Cinder Block Rod=0.7|Cinderstring=0.05|Clickbait Caster=0.25|"
    . "Clover Rod=-0.14|Cookie Caster=0.1|Coral Rod=0.02|Cornucopia Rod=0.05|Creamsicle Rod=0.05|Crew Rod=-0.1|"
    . "Crimsonwrath=-0.1|Crowbar=0.15|Cryolash=-0.05|Crystalized Rod=0.15|Cupid's Bow=-0.02|Cupid's Embrace=0.1|"
    . "Cusk Purger=-0.05|D.R.E.D.=0.22|Darkheart=-0.1|Dave Rod=0.7|Daybreaker Rod=-0.05|Dead Man's Rod=0.1|"
    . "Decayed Rod=-0.05|Demon-Slayer=0|Depthseeker Rod=0.17|Destiny Rod=0.2|Doomsekkar Rod=0.1|Dreambreaker=0.23|"
    . "Dusekkar Rod=0.05|Duskwire=-0.2|Dutchman's Rod=0.1|Eardrum=0.3|Egg Rod=0.15|Eidolon Rod=0.25|"
    . "Elder Mossripper=0.2|Eldritch Rod=0.05|Electric Guitar=0.14|Ethereal Prism Rod=0.25|Event Horizon Rod=0.05|"
    . "Evil Pitchfork=-0.1|Experimental Rod=0.1234|Fabulous Rod=0|Fairylight Line=0.1|Fallen Divinity=0.11|"
    . "Fallen Rod=0.12|Fallen Snowblade=0.39|Fang of the Eclipse=0.15|Fangsplitter=0.22|Fast Rod=0.05|"
    . "Firefly Rod=-0.01|Firework Rod=0.15|Fischer's Rod=0.05|Fischmas Rod=0.05|Fish Photographer=0.3|"
    . "Fixer's Rod=0.3|Flimsy Rod=0|Floatie Rod=0.05|Fortune Rod=0.05|Free Spirit Rod=0.15|Friendly Rod=0.05|"
    . "Frog Rod=0.15|Frost Warden Rod=0.05|Frostbane Rod=0.05|Frostfire Rod=0.08|Fruitline=0|Fungal Rod=0|"
    . "Gardenkeeper Rod=0.25|Gemstone Rod=-0.1|Gift Rod=0.15|Gingerbread Rod=0.1|Great Dreamer Rod=0.17|"
    . "Great Rod of Oscar=0.1|Hades' Soul-Scythe=0.1|Halibut Harpoon=0.1|Hammyshork=0.15|Haunted Rod=0.05|"
    . "Heaven's Rod=0.2|Ice Warpers Rod=0.15|Igneous Rupturer=0.3|Jack-o-Blazer=0.16|Jinglestar Rod=0.4|"
    . "Katana Rod=0.15|Kings Rod=0.15|Kraken Rod=0.2|Krampus's Rod=0.15|Krampus-Kutter=0.1|Lemonade Serenade=0.2|"
    . "Leprechaun Line=0|Leviathan's Fang Rod=0.1|Liberty-Line=0.1|Lobster Rod=0.3|Long Rod=-0.1|Lucid Rod=-0.05|"
    . "Lucky Rod=0.07|Lullaby=0.25|Luminescent Oath=0.1|Luminous Rod=0.1|Maelstrom=0.15|Magma Rod=0.15|"
    . "Magnet Rod=0.05|Marrow Rod=0.1|Masterline Rod=0.2|Merchant Rod=0.05|Merlin's Staff=0.1|Meteoric Rod=0.05|"
    . "Microphone Rod=0|Midas Rod=0.2|MiguRod=0.101|Miku's Melody=0.39|Milk Rod=0.25|Mission Specialist's Rod=0.1|"
    . "Moonlit Rod=0.05|Mythical Rod=0.05|Nates Blade=0|Necrotic Rod=0.05|Nevermoor=0.12|New Years Rod=0.26|"
    . "Nico's Yarncaster=0.1|NilCaster=0.101|No-Life Rod=0.28|Noctone=0.25|Nocturnal Rod=0.1|Noiseform=0|"
    . "North Pole=0|North-Star Rod=0.04|Northstar Line=0.05|Nutcracker Caster=0.1|Olympian Godbreaker=0.18|"
    . "Omniscient Spinecaster=0.05|Onirifalx=0.17|Oppressor=0.1|Original No-Life Rod=0.2|Paintbrush=0.123|"
    . "Paleontologist's Rod=0.1|Paper Fan Rod=-0.05|Patriot Rod=0.04|Pen Rod=0.15|Peppermint Rod=0.12|"
    . "Phoenix Rod=0.02|Pinion's Aria=0|Plaguereaver=0.4|Plastic Rod=0|Polaris Serenade=0.4|Pool Noodle Rod=0.05|"
    . "Popsicle Rod=0|Poseidon Rod=0.2|Poseidon's Lance=0|Precision Rod=0.05|Rainbow Cluster Rod=0|Random Rod=0.1|"
    . "Rapid Rod=0|Record Breaker=0.22|Reinforced Rod=0.1|Relic Rod=-0.1|Remembrance=-0.1|Requiem=0.1|"
    . "Resourceful Rod=-0.01|Riptide Rod=0.05|Rod Of The Depths=0.15|Rod Of The Eternal King=0.175|"
    . "Rod Of The Exalted One=0.15|Rod Of The Forgotten Fang=0.22|Rod Of The Zenith=-0.1|Rod Of Time=0.05|"
    . "Rod of the Cosmos=0.1|Rod of the Singularity=0.08|Rose Rend=0.15|Rose Rod=0.14|Ruinous Oath=0.08|"
    . "SOULREAPER=0.177|Sand Castle Caster=0.05|Sanguine Spire=0.125|Santa's Miracle Rod=0.25|"
    . "Santa's Wishkeeper=0.2|Scalding Hook=0.12|Scarlet Ravager=0.2|Scarlet Spincaster Rod=-0.2|Scavenger Rod=0.1|"
    . "Scurvy Rod=0|Seasons Rod=0.03|Seraphic Rod=0.25|Shady Rod=0.08|Shamrock Rod=0.15|Silly Fun Happy Rod=-0.01|"
    . "Smurf Rod=0.1|Snowman Rod=0.05|Soulseamed Felina=0|Sovereign Doombringer=0.15|Spirit of the Forest=-0.02|"
    . "Spiritbinder=0.03|Splitbranch Twig=-0.1|Spooky Rod=0.2|Starshell Rod=0.1|Steady Rod=0.1|Steampunk Rod=0.1|"
    . "Stellarwave Melody=0.1|Stone Hammer=0.5|Stone Rod=0.2|Summit Rod=0.25|Sunken Rod=0.15|Superstar Rod=0.1|"
    . "Sweet-Stinger=0.14|Sword of Darkness=-0.17|Sword of Light=0.17|Tempest Rod=0.15|Terrotrapper=0.05|"
    . "Test Rod=0.15|Thalassar's Ruin=-0.2|The Boom Ball=0.5|The Lost Rod=0.08|Tidal Wave Rod=0.1|Tidemourner=0.4|"
    . "Tiki Rod=0.05|Titanium Rod=0.3|Toxic Spire Rod=0.3|Toxinburst Rod=-0.02|Training Rod=0.2|"
    . "Tranquility Rod=0.15|Treasure Rod=0.12|Trident Rod=0.05|Tryhard Rod=-0.37|Turkey-Leg Line=0.126|"
    . "Upside-Down Rod=0|Verdant Oath=0.1|Verdant Shear Rod=0.1|View Smasher=0.25|Vinefang Rod=-0.11|"
    . "Vineweaver Rod=0.1|Volcanic Rod=0.1|Voyager Rod=0.08|Webweaver Rod=0.03|Wicked Fang Rod=0|"
    . "Wildflower Rod=0.17|Wind Elemental=0.055|Wingkeeper=0.11|Wingripper=0.22|Rod Of Wisdom=-0.02|"
    . "Wisdom Rod=-0.02|Xorcist=0.08|Zeus Rod=0.13|Zeus's Thundermaul=0.08")
; enchants, and what they add to Control
EnchantList() {
    static list := 0
    if !list {
        list := []
        ; name=what it adds to Control. From the Fisch Wiki (rblxguide.com), December 2026
        for n in StrSplit("Swift|Hasty|Lucky|Divine|Breezed|Storming|Controlled=0.15|Resilient|Quality|Unbreakable=0.10|Long|Sea King|Steady=0.05|Blessed|Mutated|Ghastly|Noir|Abyssal|Insight|Clever|Scrapper|Wormhole|Scavenger|Chaotic|Flashline|Blood Reckoning|Chronos|Momentum|Hunter"
            . "|Immortal|Mystical|Sea Overlord|Anomalous|Quantum|Piercing|Invincible|Herculean=0.20|Ferocious|Overclocked|Tenacity|Tryhard=-0.10|Wise|Cryogenic|Glittered|Sea Prince|Vicious"
            . "|Rage|Greed|Fractured=-0.10|Twisted=-0.10|Pharaoh's Curse|Putrid|Weak|Wobbly=-0.05|Steady Crown=0.10|Glimmering Crown|Stonewake Crown|Immortal Might|Magnitude Might=0.25|Swift Might|Menacing Spirit|Starforged Spirit|Propensity Spirit"
            . "|Blessed Song|Dune|Eerie|Frightful|Spooky=0.10|Peppermint|Merry|Gingerbread|Santa|Cupid|Valentine's|Beached|Paradise|Tropical|Doomed=-0.15|Eldritch|Grim|Vile|Empyrean|Crested|Sacrificial|Restricted|Holiday|Northstar|Ribboned", "|")
            v := StrSplit(n, "="), list.Push({name: v[1], plain: Plain(v[1]), control: v.Length > 1 ? Number(v[2]) : 0})
    }
    return list
}
Plain(s) => RegExReplace(StrLower(s), "[^a-z0-9]")
NewRod(name := "", enchant := "") {
    c := 0, known := false
    for r in RodList()
        if (r.name = name)
            c := r.control, known := true
    for e in EnchantList()
        if InStr(" " enchant " ", " " e.name " ")
            c += e.control
    o := {name: name, enchant: enchant, control: c, known: known, width: Max(0.05, Min(0.9, 0.30 + c)), print: ""
        , casts: 0, green: 0, caught: 0, lost: 0, seen: 0, trust: true}
    if (name != "")
        for k in ["casts", "green", "caught", "lost"]
            try o.%k% := Integer(IniRead(IniFile, RodSection(o), k, 0))
    try o.width := Number(IniRead(IniFile, RodSection(o), "width", o.width))
    return o
}
RodSection(o) => "Rod " Trim(o.enchant " " o.name)
RodTitle() => Rod.name = "" ? "" : Trim(Rod.enchant " " Rod.name)
SaveRod() {
    if (Rod.name = "")
        return
    try {
        for k in ["casts", "green", "caught", "lost", "width"]
            IniWrite k = "width" ? Format("{:.3f}", Rod.width) : Rod.%k%, IniFile, RodSection(Rod), k
    }
}

; Looks at the slot in your hand. A new picture there means a new rod (or a new
; enchant), so read its name again. Costs about a millisecond when nothing changed.
SeeRod() {
    global Rod, RodPic, OwnBar, GoodOwn
    static odd := 0, oddPrint := "", bars := Map()
    if (HotLines.Length != 2)
        return
    x := HotLines[1], w := HotLines[2] - x - 1, y := Round(HotY(0.95)), h := Min(w - 3, View.h - y - 1)
    if (w < 24)
        return
    CapRod.Grab(View, x + 1, y, w, h)
    p := SlotPrint(CapRod)
    if (p = "" || Rod.print != "" && PrintGap(p, Rod.print) < 0.22) {
        Rod.seen := A_TickCount, odd := 0
        return
    }
    name := "", enchant := ""
    ; seen before, but without an enchant? Then have another look, it may just have been missed
    if !(known := RecallRod(p, &name, &enchant)) || enchant = "" {
        text := "", old := name
        try text := WinText.Read(SlotPicture(CapRod))
        catch as e
            Note2File("log.txt", "Reading the rod's name failed: " e.Message "`r`n")
        MatchRod(text, &name, &enchant)
        if (known && (name != old || enchant = ""))
            name := old, enchant := ""
        else if (name != "") {
            RememberRod(p, name, enchant)
            if known
                try IniDelete IniFile, "Rod pictures", "/" name
        }
    }
    ; Right after a fight the slot can still be moving, and then its name can't be read. It only
    ; counts as another rod if it stays like that
    if (name = "" && Rod.name != "") {
        odd := odd && PrintGap(p, oddPrint) < 0.15 ? odd + 1 : 1, oddPrint := p
        if (odd < 4)
            return
    }
    odd := 0, SaveRod()
    before := RodTitle(), Rod := NewRod(name, enchant), Rod.print := p, Rod.seen := A_TickCount
    ; another rod, another bar. But when you take the first one again, it still knows that one
    if (RodTitle() != before) {
        if GoodOwn
            bars[before] := GoodOwn
        OwnBar := GoodOwn := bars.Has(RodTitle()) ? bars[RodTitle()] : 0
    }
    RodPic := Grabber(), RodPic.Make(CapRod.w, CapRod.h)
    DllCall("BitBlt", "ptr", RodPic.dc, "int", 0, "int", 0, "int", CapRod.w, "int", CapRod.h, "ptr", CapRod.dc, "int", 0, "int", 0, "uint", 0xCC0020)
    AddLog(name = "" ? "Couldn't read your rod's name. You can pick it on the Rod page" : "Rod: " RodTitle())
}
; The letters in the slot as a small grid of numbers, to recognize it later.
SlotPrint(c) {
    static N := 12
    out := "", total := 0
    loop N {
        r0 := (A_Index - 1) * c.h // N, r1 := A_Index * c.h // N
        loop N {
            x0 := (A_Index - 1) * c.w // N, x1 := A_Index * c.w // N, on := 0, all := 0, y := r0
            while (y < r1) {
                p := c.ptr + y * c.stride + x0 * 4, x := x0
                while (x < x1) {
                    v := NumGet(p, "UInt"), all++
                    on += (v & 255) > 150 || (v >> 8 & 255) > 150 || (v >> 16 & 255) > 165
                    x++, p += 4
                }
                y++
            }
            d := Min(9, Round(on / all * 12)), out .= d, total += d
        }
    }
    return total < 30 ? "" : out
}
PrintGap(a, b) {
    if (StrLen(a) != StrLen(b))
        return 1
    d := 0, s := 0
    loop parse a
        v := SubStr(b, A_Index, 1), d += Abs(A_LoopField - v), s += A_LoopField + v
    return d / Max(1, s)
}
; names learned earlier, or picked by hand
RecallRod(p, &name, &enchant) {
    best := 0.22
    for line in StrSplit(Presets "`n" IniSection("Rod pictures"), "`n") {
        kv := StrSplit(line, "=", , 2)
        if (kv.Length < 2 || (gap := PrintGap(p, Trim(kv[2]))) >= best)
            continue
        id := StrSplit(kv[1], "/"), best := gap, enchant := id[1], name := id[2]
    }
    return best < 0.22
}
RememberRod(p, name, enchant) {
    try IniWrite p, IniFile, "Rod pictures", enchant "/" name
}
IniSection(s) {
    try return IniRead(IniFile, s)
    return ""
}
; Finds the rod and enchant in what was read, allowing a few wrong letters.
MatchRod(text, &name, &enchant) {
    name := "", enchant := "", s := Plain(RegExReplace(RegExReplace(text, "^\s*\d\s+"), "m)^\s*\d\s*$"))
    if (StrLen(s) < 4)
        return
    best := 0.26, cut := 0
    for r in RodList() {
        n := StrLen(r.plain)
        for extra in [0, 1, -1] {
            at := StrLen(s) - n - extra
            if (at < 0)
                continue
            gap := EditGap(SubStr(s, at + 1), r.plain) / n
            if (gap < best)
                best := gap, name := r.name, cut := at
        }
    }
    rest := name = "" ? s : SubStr(s, 1, cut), best := 0.4
    for e in EnchantList() {
        n := StrLen(e.plain), part := name = "" ? SubStr(s, 1, n) : rest
        if (part = "")
            break
        gap := EditGap(part, e.plain) / n
        if (gap < best)
            best := gap, enchant := e.name, cut := n
    }
    ; some rods have two of them
    if (name != "" && best > 0.2 && StrLen(rest) > 7) {
        two := []
        loop 2 {
            hit := 0, best := 0.25
            for e in EnchantList() {
                n := StrLen(e.plain), gap := EditGap(SubStr(rest, 1, n), e.plain) / n
                if (gap < best || hit && gap = best && n > StrLen(hit.plain))
                    best := gap, hit := e
            }
            if !hit
                break
            two.Push(hit.name), rest := SubStr(rest, StrLen(hit.plain) + 1)
        }
        ; (the second one can be too new for the list)
        if two.Length
            enchant := two[1] (two.Length > 1 ? " " two[2] : "")
    }
    if (name = "") {
        ; a rod that isn't on the list yet: use the words as they were read
        words := Trim(RegExReplace(RegExReplace(text, "m)^\s*\d\s*$"), "\s+", " "))
        if (enchant != "" && InStr(words, " "))
            words := SubStr(words, InStr(words, " ") + 1)
        name := RegExMatch(words, "i)rod|blade|caster|oath|bringer|binder") ? words : ""
        if (name = "")
            enchant := ""
    }
}
EditGap(a, b) {
    n := StrLen(b), row := []
    loop n + 1
        row.Push(A_Index - 1)
    loop parse a {
        up := row[1], row[1] := A_Index, ca := A_LoopField
        loop parse b {
            was := row[A_Index + 1]
            row[A_Index + 1] := Min(was + 1, row[A_Index] + 1, up + (ca != A_LoopField))
            up := was
        }
    }
    return row[n + 1]
}
; Black letters on white, five times bigger, which is easiest to read.
SlotPicture(c) {
    g := Grabber(), g.Make(c.w, c.h), y := 0
    while (y < c.h) {
        x := 0
        while (x < c.w) {
            v := c.Pixel(x, y), m := Max(v >> 16 & 255, v >> 8 & 255, v & 255)
            m := x < c.w * 0.27 && y < c.h * 0.24 ? 255 : 255 - Max(0, Min(255, Round((m - 118) * 2.6)))
            NumPut("uint", m * 0x10101, g.ptr, y * g.stride + x * 4), x++
        }
        y++
    }
    zoom := 5, big := Grabber(), big.Make(c.w * zoom, c.h * zoom)
    Gdip.Start()
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", c.w, "int", c.h, "int", g.stride, "int", 0x22009, "ptr", g.ptr, "ptr*", &img := 0)
    DllCall("gdiplus\GdipCreateFromHDC", "ptr", big.dc, "ptr*", &gr := 0)
    DllCall("gdiplus\GdipSetInterpolationMode", "ptr", gr, "int", 7)
    DllCall("gdiplus\GdipGraphicsClear", "ptr", gr, "uint", 0xFFFFFFFF)
    DllCall("gdiplus\GdipDrawImageRectI", "ptr", gr, "ptr", img, "int", 0, "int", 0, "int", big.w, "int", big.h)
    DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("gdiplus\GdipDisposeImage", "ptr", img)
    return big
}

; Reads text from a picture with the reader that comes with Windows 10 and 11.
; Shortened from the OCR library by Descolada (github.com/Descolada/OCR), which
; is based on work by malcev.
class WinText {
    static engine := 0, bitmaps := 0, off := false, bad := 0
    static Load() {
        f := this.Factory("Windows.Media.Ocr.OcrEngine", "{5BFFA85A-3384-3540-9940-699120D428A8}")
        this.bitmaps := this.Factory("Windows.Graphics.Imaging.SoftwareBitmap", "{C99FEB69-2D62-4D47-A6B3-4FDB6A07FDF8}")
        try {
            langs := this.Factory("Windows.Globalization.Language", "{9B0252AC-0C27-44F8-B792-9793FB66C63E}")
            h := this.HStr("en-US")
            ComCall(6, langs, "ptr", h, "ptr*", lang := ComValue(13, 0))
            this.Free(h)
            ComCall(9, f, "ptr", lang, "ptr*", eng := ComValue(13, 0))          ; TryCreateFromLanguage
            if eng.Ptr
                this.engine := eng
        }
        if !this.engine {
            ComCall(10, f, "ptr*", eng := ComValue(13, 0))                      ; TryCreateFromUserProfileLanguages
            if !eng.Ptr
                throw Error("no text reader is installed in Windows")
            this.engine := eng
        }
    }
    ; three failures in a row: don't try again until the next start
    static Failed(e) {
        if (!this.engine || ++this.bad >= 3) {
            this.off := true
            Note2File("log.txt", "Windows can't read text here: " e.Message "`r`n")
        }
    }
    ; just the text, one line under the other
    static Read(g) {
        out := ""
        for l in this.Lines(g)
            out .= l.text "`n"
        return out
    }
    ; every line: {text, words: [{text, x, y, w, h}]}
    static Lines(g) {
        ComCall(6, this.Look(g), "ptr*", lines := ComValue(13, 0)), ComCall(7, lines, "uint*", &n := 0), out := []
        loop n {
            ComCall(6, lines, "uint", A_Index - 1, "ptr*", line := ComValue(13, 0))
            ComCall(7, line, "ptr*", &h := 0), l := {text: this.Str(h), words: []}
            ComCall(6, line, "ptr*", words := ComValue(13, 0)), ComCall(7, words, "uint*", &m := 0)
            loop m {
                ComCall(6, words, "uint", A_Index - 1, "ptr*", word := ComValue(13, 0))
                q := Buffer(16, 0), ComCall(6, word, "ptr", q), ComCall(7, word, "ptr*", &h := 0)
                l.words.Push({text: this.Str(h), x: NumGet(q, 0, "float"), y: NumGet(q, 4, "float"), w: NumGet(q, 8, "float"), h: NumGet(q, 12, "float")})
            }
            out.Push(l)
        }
        this.bad := 0
        return out
    }
    static Look(g) {
        if !this.engine
            this.Load()
        ComCall(7, this.bitmaps, "int", 87, "int", g.w, "int", g.h, "int", 0, "ptr*", soft := ComValue(13, 0))
        ComCall(15, soft, "int", 2, "ptr*", &buf := 0)                          ; LockBuffer
        mem := ComObjQuery(buf, "{fbc4dd2a-245b-11e4-af98-689423260cf8}")
        ComCall(6, mem, "ptr*", &ref := 0)
        bytes := ComObjQuery(ref, "{5b0d3235-4dba-4d44-865e-8f1d0e4fd04d}")
        ComCall(3, bytes, "ptr*", &to := 0, "uint*", &size := 0)
        DllCall("gdi32\GdiFlush")
        if (g.HasProp("solid") && g.solid)
            DllCall("RtlMoveMemory", "ptr", to, "ptr", g.ptr, "uptr", Min(size, g.w * g.h * 4))
        else {
            i := 0
            while (i < g.w * g.h * 4 && i < size)
                NumPut("uint", NumGet(g.ptr, i, "uint") | 0xFF000000, to, i), i += 4
        }
        try mem2 := ComObjQuery(ref, "{30D5A829-7FA4-4026-83BB-D75BAE4EA99E}"), ComCall(6, mem2), mem2 := ""
        bytes := "", ObjRelease(ref), mem := "", ObjRelease(buf)
        ComCall(6, this.engine, "ptr", soft, "ptr*", job := ComValue(13, 0))    ; RecognizeAsync
        info := ComObjQuery(job, "{00000036-0000-0000-C000-000000000046}"), late := A_TickCount + 4000
        loop {
            ComCall(7, info, "uint*", &st := 0)
            if (st = 1)
                break
            if (st > 1 || A_TickCount > late)
                throw Error("text reader status " st)
            Sleep 5
        }
        ComCall(8, job, "ptr*", res := ComValue(13, 0))
        return res
    }
    static Str(h) {
        s := StrGet(DllCall("Combase.dll\WindowsGetStringRawBuffer", "ptr", h, "uint*", &len := 0, "ptr"), "UTF-16")
        this.Free(h)
        return s
    }
    static Factory(name, iid) {
        h := this.HStr(name), id := Buffer(16)
        DllCall("ole32\CLSIDFromString", "wstr", iid, "ptr", id)
        bad := DllCall("Combase.dll\RoGetActivationFactory", "ptr", h, "ptr", id, "ptr*", f := ComValue(13, 0), "uint")
        this.Free(h)
        if (bad || !f.Ptr)
            throw Error(name " is missing (" Format("{:#x}", bad) ")")
        return f
    }
    static HStr(s) => (DllCall("Combase.dll\WindowsCreateString", "wstr", s, "uint", StrLen(s), "ptr*", &h := 0), h)
    static Free(h) => DllCall("Combase.dll\WindowsDeleteString", "ptr", h)
}

; ============================================================= words on screen ====
; What Windows reads in a part of the game, and where it stands. x0, y0, w and h are
; parts of the window (0 to 1). The places that come back are pixels from its corner.
ReadWords(x0, y0, w, h, zoom := 2) {
    if WinText.off
        return []
    ; Windows doesn't take pictures of any size
    zoom := Min(zoom, 2500 / (View.w * w), 2500 / (View.h * h))
    try {
        fx := Round(View.w * x0), fy := Round(View.h * y0), c := Grabber()
        c.Grab(View, fx, fy, Round(View.w * w), Round(View.h * h))
        lines := WinText.Lines(Enlarge(c, zoom))
    } catch as e {
        WinText.Failed(e)
        return []
    }
    for l in lines
        for q in l.words
            q.x := q.x / zoom + fx, q.y := q.y / zoom + fy, q.w /= zoom, q.h /= zoom
    return lines
}
; a bigger copy. Its fourth byte is always 255, which the text reader needs
Enlarge(c, zoom) {
    big := Grabber(), big.Make(Round(c.w * zoom), Round(c.h * zoom)), big.solid := true
    Gdip.Start()
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", c.w, "int", c.h, "int", c.stride, "int", 0x22009, "ptr", c.ptr, "ptr*", &img := 0)
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", big.w, "int", big.h, "int", big.stride, "int", 0x26200A, "ptr", big.ptr, "ptr*", &out := 0)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", out, "ptr*", &gr := 0)
    DllCall("gdiplus\GdipSetCompositingMode", "ptr", gr, "int", 1), DllCall("gdiplus\GdipSetInterpolationMode", "ptr", gr, "int", zoom = 1 ? 5 : 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", gr, "int", 4)
    DllCall("gdiplus\GdipDrawImageRectI", "ptr", gr, "ptr", img, "int", 0, "int", 0, "int", big.w, "int", big.h)
    DllCall("gdiplus\GdipDeleteGraphics", "ptr", gr), DllCall("gdiplus\GdipDisposeImage", "ptr", img), DllCall("gdiplus\GdipDisposeImage", "ptr", out)
    return big
}
; Looks for words in what was read, allowing a few wrong letters: {x, y, w, h}, the
; middle is mx, my. 0 if they aren't there. all: a list of every place.
FindWords(lines, want, all := false, most := "") {
    want := Plain(want), n := StrLen(want), most := most != "" ? most : n < 4 ? 0 : Max(1, n // 5), found := []
    for l in lines
        for i, a in l.words {
            s := "", y0 := 99999, x1 := y1 := 0, j := i
            while (j <= l.words.Length && StrLen(s) < n + most) {
                q := l.words[j++], s .= Plain(q.text), x1 := Max(x1, q.x + q.w), y1 := Max(y1, q.y + q.h), y0 := Min(y0, q.y)
                gap := Abs(StrLen(s) - n) > most ? 99 : EditGap(s, want)
                if (gap > most && StrLen(s) <= n + 2 && n > 3 && InStr(s, want))
                    gap := 1
                if (gap <= most) {
                    found.Push({x: a.x, y: y0, w: x1 - a.x, h: y1 - y0, mx: (a.x + x1) / 2, my: (y0 + y1) / 2, gap: gap})
                    break
                }
            }
        }
    if all
        return found
    best := 0
    for f in found
        if (!best || f.gap < best.gap)
            best := f
    return best
}
; Is this the same as before the last turn of the wheel? Then the list is at its end.
; A few lines may be read differently, that happens.
Alike(a, b) {
    if (!a || !b)
        return false
    n := m := 0
    for l in b {
        if !l.words.Length
            continue
        n++, t := Plain(l.text)
        for k in a
            if (k.words.Length && Abs(k.words[1].y - l.words[1].y) < 4 && Plain(k.text) = t) {
                m++
                break
            }
    }
    return n && m >= n * 0.6
}
AllText(lines) {
    s := ""
    for l in lines
        s .= l.text "`n"
    return s
}
; After joining, the Daily Reward window can stand in the middle of the game, and then no click
; gets through to the rod. Takes the reward and closes it with the arrow at its left side
class Daily {
    static at := -99999
    static Close(force := false) {
        if (!force && A_TickCount - this.at < 15000)
            return false
        this.at := A_TickCount, done := false
        loop 3 {
            if !this.Open()
                break
            if (A_Index = 1) {
                for f in FindWords(ReadWords(0.285, 0.29, 0.29, 0.46), "Claim", true, 0)
                    if (f.w < View.w * 0.05) {
                        ClickAt(f.mx, f.my), AddLog("Took the daily reward")
                        if !Nap(1500)
                            return done
                        break
                    }
                if !this.Open()
                    return true
            }
            ClickAt(View.w * 0.3025, View.h * 0.434), done := true
            if !Nap(1100)
                return done
        }
        if done
            AddLog("Closed the Daily Reward window"), KeepOff()
        return done
    }
    static Open() => FindWords(ReadWords(0.28, 0.2, 0.24, 0.1), "Daily Reward").Length > 0
}
; the mouse away from anything it could press
KeepOff() => MoveMouse(View.w * 0.5, View.h * 0.62)
; one normal click somewhere in the game
ClickAt(x, y) {
    if !Alive()
        return false
    MoveMouse(x, y)
    Sleep 60
    HoldMouse(true)
    Sleep 60
    HoldMouse(false)
    return Alive()
}
; pastes text into the box that was just clicked. If no box is waiting for text, this
; does nothing, while typing letters would make you walk.
PasteText(text) {
    old := ClipboardAll()
    A_Clipboard := "", A_Clipboard := text
    if !ClipWait(1)
        return false
    if Alive()
        Send "^v"
    Sleep 250
    A_Clipboard := old
    return Alive()
}
; The outlines of the game's letters (Source Sans, SIL Open Font License), from the space
; to the ~ and then the ×. Letters are separated by a !, their parts by a space. Every
; point is x and y, two characters each, in thousandths of the letter size.
LetterShapes(font) {
    t := ""
    if (font = "M") {
        t := ""
        t .= "!!!!!!!!!!!!+~([+r)l*Q)l*=(T*6(6*-'u)}'Z)i'2)R&f*<&@*S&T*i&k*}'(+4'B+C']+O'z+Y(<!.8+B.L,U*,,U)t+B!*=)@*?).*C(y*K"
        t .= "(j*V(^*h(P+#(H+;(F+S(I+j(Q+}(~,.(m,7(},<)4,>)G,<)Y,7)i,0)x,%**+m*8+X*@+@*C+,*A*u*<*f*4*W*(*L)u*D)e*?)S!*B'n._0?-"
        t .= "90?(x'n!.0+N.K-A.N-d.N.+.K.L.E.k.</..0/J-{/c-g/x-O0/-30<,x0C,a0G,H0I,$0H+^0B+?07+$0)*_/m*C/P*//5)y.q)k.P)[-w)P-A"
        t .= ")5+N)2*z)2*c)4*L)8*2)>)t)F)\)P)F)~)-)t(r*1(~*E(U*](M*v(H+8(F+](G,%(N,E(Z,a(i,|(}-8):-M)V-^)s-m*:-z*^.)+( ,=/7,N/"
        t .= "5,\/0,g/(,t.s,|.~-&.J-'.3-&-v-$-a*i,2*j,8*k,<*l,C*m,M+#-W+'-q+-.0+6.J+B.a+M.q+Y/#+f/,+u/2,*/6 +B)X+1)Z+#)_*s)f*g"
        t .= ")v*^*-*Y*B*X*Y*X*p*Y+*,q,Y,o,P,n,I,m,C,l,:,]+9,V*n,K*I,D*8,:*(,/)u+})h+p)~+c)[+S)X!,7(P-T0?-J0?)|/-)g-h+j.L*g(P!"
        t .= "-a(P-s)b*Y)b,;+9,X+U,w+q-:,4-V,T-o,v.(->.3-W.:-r.>.2.?.P.<.l.6/+.,/C-z/X-k/k-X/{-C0.-,09,m0A,R0G,40I+n0G+M0B+-09"
        t .= "*j0,*N/x*5/e)y/O)d/6)S.v)E.X)<.9)7-r*a-r*f.0*m.G*x.\++.m+<.{+P/++g/2,'/3,:/1,K/*,X.|,c.p,j.b,o.R,q.@,p.-,j-o,_-W"
        t .= ",Q-@,A-*,.,p+v,\+b,J+P,8(a)W(Q(P!*v-(*d+u+X+t+p+q,*+k,;+b,H+U,Q+G,W+6,Y*},X*g,S*O,J*:,>*(,/)t+w)h+c)_+M)Z+5)X*{)"
        t .= "[*i)~*Y)i*M)t*D*'*=*6*9*H*8*[(k*\(l*=(p)|(y)b)))K)7)5)H)#)\(n)r(~*0(U*K(M*g(H+)(F+J(G+j(K,.(S,L(],h(k-'({->)4-S)"
        t .= "J-d)c-q*$-{*C.$*e.%+#-}+;-x+R-o+h-d+{-U,2-C,A--,N-E,[-\,i-q,z.)-2.8-F.E-^.N-w.R.8.S.W.O.s.H/2.</I../^-x/p-d0$-M0"
        t .= "1-40;,u0B,Y0G,;0I+y0H+[0D+?0=+#03*e0'*M/r*8/~*%/L)p/5)c.v)[.Z)V.<+$.=+).P+2.a+=.o+J.|+Y/*+j/1+}/6,5/7,G/5,V/1,d/"
        t .= "+,o.},y.p-%.~-(.L-(.7,}-y,t-d,h-R,X-C,F-7,1-/+u-)+]-(!-H+G.:0?,f0?(d+4(Y*4+f*4+L(P,u(P-5*4.**4.=+G *6+G,?.',P.@+"
        t .= "y+G!)H,D*X,(*n,9+*,E+C,L+_,N+p,M,$,I,1,C,B,7,N,(,V+p,[+[,]+E,[+-,W*o,Q*U,G*=,:*(,*)q+q)c+b)\+Q)X+>)X+))Z*s)~*d)i"
        t .= "*X)u*N*(*G*9*C*K*A*_(u*_(w*A(|*%)))f)5)N)D)9)U)&)h(p*#(b*<(V*V(N*r(H+4(F+W(G+x(M,=(V,Z(d,u(t-2)--H)D-Z)^-j)z-v*>"
        t .= ".$*^.*+%.++D.*+a.&,#-z,>-p,W-d,n-S-'-@-8-*-G,l-R,O-Y,/-[+n-Z+T-U+:-L*}-?+R/'.R/'.f0?*R0?!-i0E-T0E--0D,b0>,>06+w0"
        t .= "*+Q/s+-/]*g/C*I/%*..~)q.=)X-k)D-9)5,_)+,()$+O(}+,)#*e)(*D)0*$)<)a)K)F)])-)s(r*2(~*G(U*_(M*y(H+:(F+](H,#(M,B(X,~("
        t .= "f,z(x-7)2-M)I-_)d-o*&-{*E.(*e.-+,..+W.*,&.#,A-u,Z-i,q-Z-,-H->-3-M,v-Y,[-~,<-c,(-b+o-_+]-Z+K-S+8-I+%-=*o-/*_,{*r-"
        t .= "L*}-a+.-t+E.7+~.P+}.f,C.v,\/$,w/+-9//-W//-]// +i,R+y,P,,,K,9,E,H,7,S,&,Z+m,_+W,~+A,_++,[*m,T*U,J*=,<*),+)r+r)c+c"
        t .= ")]+S)Y+A)X+.)Z*z)~*m)i*b)t*Z*&*T*5*O*E*L*V*K*y*L+>*R+g*\+u*g,'*t,4+',>+6,F+F,M+W,Q!.h/H.u0?)W0?)E/+-1/+)2(P*h(P!"
        t .= ".J.<.J.Y.G.t.@/2.5/I.(/]-s/o-~0#-K00-40:,v0B,[0G,?0I+{0H+^0D+A0<+&02*i0%*R/p*>/]*,/H)x//)l.p)e.S)~.4)~-t)d-Z)l-A"
        t .= ")w-**%,x*/,k*;,_*H,U*-,F)o,6)X,$)D+j)3+S)&+9(w*w(s*X(r*9(v)x)#)^).)G)=)2)N({)b(l)x(_*6(T*Q(M*m(H+/(F+O(G+n(K,1(R"
        t .= ",N(],i(j-'(z-=)2-P)H-~)a-m)}-v*@-z*a-z+'-t+G-h+e-X,%-D,;-*,O-B,\-Y,l-m,}.#-5.2-J.=-b.E-{ ,R*j,N*S,F*?,;*,,.)w+x)"
        t .= "j+e)~+P)Y+9)X+$)Z*n)~*_)j*S)v*J*)*E*:*C*M*C*b*H*x*O+2*Z+E*i+V*y+c+1+m+F+s+^+u+r+s,)+l,7+c,C+V,K+G,Q+6,S+# ,{.6,w"
        t .= "-},p-j,g-Y,\-J,N-=,=-3,+--+q-++_--+O-4+C-=+9-I+2-V+.-f+,-w+-..+0.B+6.T+?.e+K.t+Y/%+i//+|/5,5/6,H/4,W/.,c/%,n.u,u"
        t .= ".g,y.X,{.G!)q)~)i)a)](J)j(J*:(L*c(Q+/([+S(g+u(x,9)/,W)E,q)^-6*(-R*Q-i+#-{+T./,-.8,d.>-8.@-Z.@-|.<.C.6.c.+/'-x/D-"
        t .= "g/_-S/u-:0-,x0<,b0B,K0G,10I+i0G+H0A+)06*g0'*L/o*4/Y)y/@)g/%)X.c)L.C)C-})>-[)=-0)B,a)I,F)S,-)_+q)o+\*&+J*<+;*T+0*"
        t .= "p+)+4+&+H+&+[+)+n+-,$+4,3+:,A+C,\+X,P+<,C*},5*f,%*R+l*>+V*-+>)z+$)p*g)i*M)d*2)a +[,3+J,5+<,9+0,A*},O*s,a*l,u*h-1"
        t .= "*g-G*h-]*l-u*s.3*}.L+/.b+?.u+R/)+a/1+q/5,(/6,6/5,B/1,M/,,V/%,c.p,l.[,r.D,t.-,u-k,s-P,m,z,c,k,Y,],M,Q,@,G,1,>+},8"
        t .= "+l,4!*D)@*E).*J(y*R(j*](^*o(P+*(H+B(F+Z(I+p(Q,)(~,5(m,>(},C)4,E)G,C)Y,>)i,6)x,+**+t*8+_*@+G*C+3*A*|*<*l*4*^*(*S)"
        t .= "u*K)e*F)S +.-h+0-V+5-E+<-7+G-*+Z,x+o,p,,,m,E,p,[,y,n-,,z-:-(-I---[-/-n--.%-).6,|.D,q.R,^._,I.h,1.j+x.i+g.d+W.[+I"
        t .= ".O+=.A+5.1+0-{!!!!!!!!!!!!!!!!!!!!!!*a+D+s+C,:+E,[+J,{+R-?+^-\+l-w,#.4,7.H,O.Z,i.i-+.r-K.w-n.x.4.u.S.m.o.b/..T/F"
        t .= ".B/Z.-/m-q/|-W0--;06,x0<,X0>*)0?(d(P*3(P *t,X+@/+,R/*,i/',|.{-1.p->.b-F.Q-K.>-M.)-L-n-F-U-<-?-/-+,y,v,f,i,P,_,9,"
        t .= "Y+z,W!!!!!!!!+}-R+-0?)L0?*z,P(-(P)v(P+f+A,a(P.A(P,j,E/W0?-i0?!+v,d+&0?)P0?*y+B*M(P+w(P,F+//c0?.%0?!*N)d.|/C//0?)"
        t .= "a0?)O/*-./*(Z)N(L(P.#(P.4)d!!!!!!!!!!!!!!!!!!!!!!!!!,[*.,U)x,K)k,>)~,/)Y+y)S+g)O+V)N+F)M+2)N*{)Q*j)W*[)_*O)j*E)x"
        t .= "*>*.*<*A(t*B(v*%(})f),)O);):)K)()_(s)t(e*1(Z*J(Q*q(I+>(F+c(G,/(M,U(V,y(d-7(r-N)(-b)=-n)N-w)b-})w.%*4.$*N-z*e-p*y"
        t .= "-b+0-R+?-@+L-(+Y,h+d,?+p+q+y+c+|+S,$+C,)+4,/+&,6*w,@*r,H*p,R*q,^*v,n+$,{+0-++>-4+N-:+^->+o-@,#-@,5-?,E-<,T-7,a-0"
        t .= ",k-&,s,t,x,e,y,T.G,S.E,o.?-..5-E.'-Y-r-j-~-z-K.+-4.6,v.>,P.E,(.H+a.G+=.A*u.8*V.+*;-x*$-f)j-P)^->)U-*)O,o)L,W)M,?"
        t .= ")S,*)\+r)i+a)w+R*-+E*E+6*\++*v*}+8*t+Y*l,$*d,9*],J*S,R*L,X*C,[*9!!!!!!!!!+A&>,u0?+|0?*I&>!!!"
    } else if (font = "R") {
        t .= "!)i*~)^.n)\/q*T/q*R.n*G*~ *+(D)o(H)[(V)N(i)J)')N)A)[)U)o)c*+)g*A)c*T)U*b)A*f)'*b(i*T(V*A(H!)X-8)H/))E0**B0**?/)*"
        t .= "/-8 +S-8+C/)+@0*,=0*,:/),*-8!)O(P)h*f(s*f(s+D)o+D*&,}),,}),-\*--\*D/]*y/]*b-\,1-\,I/]-#/],f-\-\-\-\,},~,},N+D-H+"
        t .= "D-H*f,G*f,.(P+T(P+l*f*C*f**(P *J+D+s+D,*,}*\,}!*x'=*x(E*I(N)v(~)L(w)))7)O)p)q)V*:)A*c)2+4)-+V)0+r):,,)I,<)^,E)w,"
        t .= "H*9,C*^,4*|+x+9+[+N*r+s*/,>)m,W)V,t)K-0)D-K)B-j)F.9)T.^)j/#*,/=*O/O*x/Z*x0d+Y0d+Y/\,*/S,P/B,o/+-1.k,~.:,D.R,*.d+"
        t .= "f.o+A.s+$.p*g.g*S.Y*D.F*;..*8-n*=-M*L-3*c,x+%,e+i,C,0,1,Q+w,n+]-*+=-5+$-<*a->*?-9)m-+)F,o)%,P(e,*(R+Y(G+Y'=!*R+="
        t .= "*2+@)q+K)W+[)A+s)/,6(},Z(v-((s-W(v.*(}.S)/.v)A/9)W/Q)q/a*2/l*R/o*r/l+3/a+M/Q+c/9+u.v,'.S,..*,1-W,.-(,',Z+u,6+c+s"
        t .= "+M+[+3+K*r+@ *R+p*j+t+#,'+5,<+B,[+J-'+M-W+J.,+B.R+5.p+#/+*j/8*R/<*:/8*%/+)n.p)a.R)Y.,)V-W)Y-')a,[)n,<*%,'*:+t *e"
        t .= "(D.c/o/@/o+B(D /T(D/4(G.r(R.Y(b.C(z.1)=.$)a-x*/-u*^-x+1.$+Z.1+}.C,@.Y,X.r,h/4,s/T,v/t,s06,h0O,X0e,@0w+}1)+Z10+11"
        t .= "3*^10*/1))a0w)=0e(z0O(b06(R/t(G /T(w/l({0%).07)C0D)b0L*.0O*^0L+30D+Y07+w0%,2/l,?/T,C/<,?/',2.p+w.c+Y.[+3.X*^.[*."
        t .= ".c)b.p)C/')./<({!*W.0*Y-o*~-S*v,s+E-7+i-W+|-m,,.,,0.G,,.b+}.z+q/*+a/2+M/4+6/1*}/(*m.t*a.~*Y.J +'(D*\(G*9(N)u(\)X"
        t .= "(m)A)().)A({)^(s)}(p*D(u*n)'+7)=+W)W+t)u,3*;,K*),s)w-?)n-e)k./)p.Y*#/#*:/B*X/[+#/j+M/o+s/k,7/_,Q/K,d/1,o.l,s.H,n"
        t .= "-z,]-V,D-5,&,s+:,<+]+f,++5,X*c-**:-F*e-_+9-u+k.+,F.x,F.c+b.H+%.)*G-~)l.&)W.F)E.d)7/%)-.j(D.G(P-}(~-V(u-.)4,b(p,5"
        t .= "(X+^(I )e*I)i*')v)d*0)L*J):*i)/+0)++Q)/+q)9,5)J,R)~,#*1+Q*a+&+9*\+m*<+P)}+3)k*m!)X-8)H/))E0**B0**?/)*/-8!*p&V*J'"
        t .= "?*)(+)j(t)W)e)K*Z)G+U)K,P)W-F)j.7*)/%*J/k*p0T+H0<+%/V*c.l*L.$*=-5*3,F*0+U*3*d*=)u*L)+*c(>+%'T+H&n!)N&V(v&n)>'T)["
        t .= "(>)q)+*&)u*0*d*3+U*0,F*&-5)q.$)[.l)>/V(v0<)N0T)t/k*:/%*T.7*g-F*s,P*w+U*s*Z*g)e*T(t*:(+)t'?!*$--)W-J*5.M)/.u)>/H*"
        t .= "I//*R0@+(0@+1/0,=/H,L.u+F.M,#-J+W--*k.(!*r)]*r+j(r+j(r,M*r,M*r.Z+X.Z+X,M-X,M-X+j+X+j+X)]!)8&\)$'1)J'G)g'c)t'y)|("
        t .= "6*#(P)y(O)t(O)^(S)K(^)=(o)9)-)=)E)K)W)_)c)v)g*/)d*@)[*N)M*X):*^(}*~(a*\(8*P'n*='K*#'.)^&p!(y*u(y+Y+N+Y+N*u!)r(D)"
        t .= "[(H)G(V):(i)6)'):)A)G)U)[)c)r)g*-)c*@)U*N)A*R)'*N(i*@(V*-(H!(Z&f+T0>,50>);&f!+8(D*f(I*=(Z)u(u)W)?)@)o)/*M)$+5(|,"
        t .= "%)$,q)/-X)@.5)W.d)u/.*=/H*f/X+8/]+e/X,2/H,U/.,r.d-/.5-@-X-K,q-N,%-K+5-@*M-/)o,r)?,U(u,2(Z+e(I +8)++S)/+k);,%)O,7"
        t .= ")k,F*4,P*b,W+?,Y,%,W,f,P-B,F-p,7.8,%.S+k.g+S.r+8.v*x.r*~.g*K.S*8.8*)-p)z-B)s,f)q,%)s+?)z*b*)*4*8)k*K)O*~);*x)/!)"
        t .= "D(P)D)9*{)9*{.H)b.H)b.}*0/+*T/5*r/B+3/Q+r/Q+r)9-@)9-@(P!(x(P(x)&)Z)c*5*A*e*t+3+G+U+s+p,@,(,g,4-0,8-S,5-u,+.8+u.R"
        t .= "+^.e+?.q*u.u*N.o*+.^)e.F)H.((t.W)B/$)o/C*4/Q*X/Z+$/]+N/Z+s/P,9/@,U/),k.i,{.I-*.$---W-)-/,y,a,f,8,M+j,/+?+e*n+'*'"
        t .= "*:)6*p):+J)<-M)<-M(P!++(D*V(G*,(P)b(~)4(}(j)C)9)y)Y)])})D*>)7*^)0+&)-+J)1+j);,*)M,?)e,K*&,O*G,J*k,<+/,,+@+q+O+W+"
        t .= "[+5+d*h+i*9+k*9,O*c,Q+,,V+I,_+k,r,'-/,4-K,8-k,5.-,+.F+u.Z+_.i+E.r+%.u*Z.p*6.c)q.N)S.4)'.h)N/-)y/G*N/W+(/]+\/X,//"
        t .= "J,V/3,n.v-#.Z-..:-1-q---M-#--,l,m,T,V,8,C+s,4+s,0,=,$,]+m,z+U-5+6-C*m-G*D-D){-;)[-+)>,q)%,X(k,:(Z+c(J!)]+1+o+1+o"
        t .= "-4+o-Q+q-r+s.8+t.T+p.T+W.'+<-U +o(P+o*J(a*J(a+%+a/Q,b/Q,b+1-^+1-^*J,b*J,b(P!+)(D*T(G**(P)a(_)3(|(i)@)6)v)U)[)y)C"
        t .= "*9)7*Y)/*|)-+F)1+g)?,*)U,@)r,N*:,R*d,N+2,B+T,-+p+m,*+L,6+%,:*a,8*H,0*/,$)n+n)B,/)W/Q-*/Q-*.e*D.e*3,^*a,q*z,v+:,x"
        t .= "+n,s,B,b,^,R,v,<-/+|->+\-G+6-J*f-G*:-<)n-+)K,p).,V(p,7(]+q(O+N(G!+D,,+$,'*\+s*:+Y)u+3)}*U*1*&*F)[*~)@+%)/+K)*+i)"
        t .= ".,();,?)Q,Q)m,[*4,_*[,\+',R+G,B+c,++w+h,( +K(D+#(H*Y(S*6(f)r)%)X)H)B)q)2*H)(+&)%+f)',H).-#)8-T)G.#)a.R*$.x*F/9*l"
        t .= "/M+9/Y+b/],7/X,~/I-(/4-F.t,s.A,^.V,D.f,(.p+e.s+H.p+-.h*n.Z*W.E*C.(*2-_*$-3)w,Y)s+u*8,;*^,T++,e+R,j+y,g,B,^,a,N,|"
        t .= ",8-6+x-F+V-O+.-R*[-O*4-F)k-8)K-%)/,i(r,N(^,1(P+m(G!*K(P*Q)B*Y*/*d*r*}+s+C,p+p-j,N.e(|.e(|/Q-P/Q-P.y,w.2,N-I,.,b+"
        t .= "q+y+_+4+S*D+K)N+E(P!+9(D*m(F*J(N*)(Z)g(k)N)%)9)>)*)Z(|)x(y*=(}*e)/+-)C+K)]+e)y+|*;,3*;,7)u,S)X,t)I-3)@-O)=-o)@.3"
        t .= ")H.P)U.j)q/0*;/I*f/X+</]+c/Z,+/Q,J/B,d/--$.e-5.<-:-i-7-I-,-+,x,j,e,P,Q,;,=,*,=,&,Y+o,s+[-/+C-A+'-M*~-Q*8-N)u-F)X"
        t .= "-7)=-$)%,g(k,J(Z,*(N+a(F +f,@,',^,<,},J-C,N-e,K.(,A.B,1.Z+v.l+[.w+:.{*y.x*a.o*L._*;.J*1.1*.-o*3-L*B-0*Z,t*y,~ +;"
        t .= ")&+^))+|)4,:)E,N)\,Y)w,]*;,Z*U,R*k,E+#,)+;+a+P+7+c*f+u*C+Y*&+9)s*|)k*a)h*E)l*$)z)b*4)I*Q)5*q)*!)j-F)m,{)w,Z*,,>*"
        t .= "C,**a+y+*+u+K+z+m,.,5,H,U,o,M-M,>-|,).F+i.a+I.r+#.w*a.s*G.f*0.P)x.4)n-m *g(D*7(I)i(X)E(m)(),)V)~)l)K**);*G)1*d)-"
        t .= "+&)0+B)9+\)G+t)\,-)y,>*B,L*o,T+J,W,.,6+g+l+M+D+=*w+7*P+:*-+C)i+S)O+i)9,))),K({,s(x-F({-m)).6)7.V)J.r)a//){/C*>/Q"
        t .= "*]/Z+#/]+L/Y+q/N,9/;,X.|,r.Z--.0-<-Z-F,|-I,;-G+Y-@+#-6*M-'*#,h)O,J)),((h+](T+6(H!)r,A)[,E)G,R):,f)6-$):->)G-S)[-"
        t .= "~)r-d*--~*@-S*N->*R-$*N,f*@,R*-,E )r(D)[(H)G(V):(i)6)'):)A)G)U)[)c)r)g*-)c*@)U*N)A*R)'*N(i*@(V*-(H!)r,A)[,E)G,R)"
        t .= ":,f)6-$):->)G-S)[-~)r-d*--~*@-S*N->*R-$*N,f*@,R*-,E )8&\)$'1)J'G)g'c)t'y)|(6*#(P)y(O)t(O)^(S)K(^)=(o)9)-)=)E)K)W"
        t .= ")_)c)v)g*/)d*@)[*N)M*X):*^(}*~(a*\(8*P'n*='K*#'.)^&p!-X)x(r+j(r,Q-X.C-X-W+;,d)k,2)k,.+;+W-X*d!(r,z(r-]-X-]-X,z ("
        t .= "r*Z(r+=-X+=-X*Z!(r)x(r*d+4+W,_,.,_,2+4,d(r-W(r.C-X,Q-X+j!*:*~*8+1*?+X*M+{*~,?+1,x+F-8+X-S+d-o+h.3+e.L+].c+O.x+=/"
        t .= ",+$/6*b/9*B/5*$/))c.r)J.Z(v/*)>/K)e/e*(/s*I/z*l/}+@/x+i/j,0/R,I/2,X.f,].8,Y-n,M-M,;-.,&,l+S,3+?+p+/+P+'+-+'*~ *~"
        t .= "(D*I(H*6(V*)(i*%)'*))A*6)U*I)c*~)g*w)c+/)U+=)A+A)'+=(i+/(V*w(H!,w&k,8&p+W&}*{'9*I'Y)z(&)W(W)B)&)4)U)+*-)(*e),+K)"
        t .= "7,-)I,f)b->*%-m*J.;*r._+D.}+t/9,L/K-&/U-]/Y.B/T.|/G/U//0(.k0N.D0l-q1'-=15,^19+z16+C1+*m0u*B0_)y0E)[0()D/d)3/F))/"
        t .= "')&.])+.=)9.,)H-|)[-v)r-t)r-Y)W-;)A,v)3,U).,5)2+s)>+[)S+G)n+<*6+8*~+;+-+E+V+V+}+l,F,-,e,N,},s-2-B-7-[-4-q-+.(,x."
        t .= "7,b.9,b.D-/.{-/.T*x.M*T.M*7.R){._)k.q)a//)^/O)d/m)w0.*:0F*b0Q+)0X+N0Z+w0V,P0L-%0:-Q/}-x/^.>/9.Y.g.m.4.y-V.}-*.z,"
        t .= "Z.q,0.b+b.M+=.4*u-o*V-L*<-#*&,Q)q+{)g+F)d*h)h*+)u)N*0(x*M(N*q(,+?'k+n'W,F'K,}'G-O'J-y'T.E'c.i't/$'C.S',.$&x-O&n "
        t .= ",e)f,z)i-6)t-M*+-f*F.(,/-u,C-f,P-V,W-C,Y-*,V,o,M,Z,>,A+{,.+W,#+0+z*e+|*H,(*1,3){,J)k!*e,S*F+J,U+J,6,S+o-e+O.z+K."
        t .= "z+,-e (S(P*{/c,#/c.K(P-M(P,j*b*1*b)M(P!)O(P)O/c+\/c,@/_,v/S-;/F-U/5-k.{-z.a.).B.,-y.)-Y-|-<-o,|-\,d-D,R-',E-',A-"
        t .= "L,7-l,&.,+j.A+M.N+).R*Z.O*2.D)i.2)J-v)0-Y(u-6(e,j(Y,>(R+j(P *G,]+M,],%,~,M,j,k,z-%-5-1-O-5-n-1.5-$.P,j.d,L.q,%.y"
        t .= "+Q.|*G.| *G)7+^)7,7);,c)E-,)W-A)h-O*$-X*>-[*]-V+'-F+E--+[,d+k,8+u+^+x*G+x!,6(D+\(H++(V*Z(l*2)0)k)W)O*+):*a)-+C))"
        t .= ",,)-,o):-Q)O.,)k.[*3/'*\/F+//]+a/j,;/o,a/l-*/d-J/W-s/<.9.y-g.C-K.\-,.p,d.},</&+o.}+K.s++.~*i.H*Q.)*>-~*/-6*',b*$"
        t .= ",.*'+U*/+%*=*V*P*0*g)l+))S+I)A+m)6,9)2,f)7-2)F-U)]-v)|.I)H-{({-L(]-*(O,_(G!)O(P)O/c+=/c+w/~,P/U-#/E-K/--n.j./.E."
        t .= "F-u.U-E._,k.b,/._+N.U*s.F*B.0)r-o)L-L)--$(o,R(^+z(S+A(P *G)9+7)9+m)=,A)J,h)~--*$-G*J-Y*w-c+O-g,/-c,i-Y-B-G-n--.8"
        t .= ",h.U,A.i+m.v+7.z*G.z!)O(P)O/c-]/c-].x*G.x*G,~-/,~-/+t*G+t*G)<-g)<-g(P!)O(P)O/c-]/c-].x*G.x*G,P-0,P-0+e*G+e*G(P!,"
        t .= "@(D+d(H+1(V*](l*4)0)l)W)O*+):*a)-+C)),,)-,o):-Q)P.,)m.[*6/'*~/F+4/]+h/j,E/o,p/l-;/d-]/U.+/;.L.y-y.C-^.[-?.o,u.|,"
        t .= "G/&+x.}+R.s+/.~*l.H*S.)*>-~*0-6*',b*$,.*(+N*2*u*D*G*\){*|)[+F)D+r)7,H)2,j)5-0)=-M)I-c)Y-c+N,3+N,3,8.T,8.T)5.0(r-"
        t .= "[(Z-$(I!)O(P)O/c*G/c*G,a-g,a-g/c.~/c.~(P-g(P-g+t*G+t*G(P!)O(P)O/c*G/c*G(P!*n(D*?(H)q(U)M(j).),(o)R)P)|)g)Z*')C*E"
        t .= ")6*f)2++)6+F)@+Z)S+h)m+q*6+t*c+t/c,m/c,m*[,h*%,Z)O,L)2,8(t+{(~+^(P+;(G!)O(P)O/c*G/c*G,+*J,+-J/c.M/c,6,z.m(P-k(P+"
        t .= "],9*G*j*G(P!)O(P)O/c*G/c*G)<-U)<-U(P!)O(P)O/c*X/c+{+q,8+-,O*C,S*C,j+--%+q.F/c/P/c/P(P.](P.],M.^,{.a-S.e.+.h.Y.d."
        t .= "Y.0,z,j)7,3)7*m,z*9.Y*5.Y*8.+*<-S*>,{*?,M*?(P!)O(P)O/c*J/c-&+3-m)a-q)a-k*n-g+|-g/c.[/c.[(P-~(P+(-&*<.R*8.R*@-H*C"
        t .= ",;*C(P!,0(D+V(I+&(W*T(n*-)3)g)[)M*/)9*e)-+G)),/)-,r)9-S)M..)g.\*-/(*T/G+&/]+V/k,0/o,e/k-;/]-g/G.3/(.T.\.o../(-S/"
        t .= "4,r/8,//4+G/(*e.o*/.T)[.3)3-g(n-;(W,e(I ,0)2,V)6,x)A-;)S-V)m-m*1.$*V.1+&.9+V.<,/.9,i./-A-y-n-b.:-E.Y-$.o,Z.},0/&"
        t .= "+a.}+<.o*v.Y*Y.:*B-n*1-A*',i*$,/*'+V*/+&*<*V*N*1*e)m+%)S+D)A+f)6!)O(P)O/c+T/c,(/a,S/[,z/Q-A/B-^/.-u.p.+.P.6.*.9-"
        t .= "X.5-(.(,Y-n,6-Q+u--+_,_+O,0+F+X+C*G+C*G(P *G,,+N,,,',0,R,:,r,L-/,f-<---A-X->-y-6.9-).O,p.~,O.o,$.x+J.{*G.{!,0).,"
        t .= "V)2,x)=-;)O-V)i-m*..$*T.1+$.9+U.<,/.9,i./-A-y-n-b.:-E.Y-$.o,Z.},0/&+a.}+<.o*v.Y*Y.:*B-n*1-A*',i*$,/*'+U*/+$*<*T*"
        t .= "N*.*e)i+%)O+D)=+f)2 .C&a-e&f-2&u,a'3,<'S+y'x+b(G+5(Q*f(c*@(})z)C)^)j)G*<)6*o),+M)),/)-,r)9-S)M..)g.\*-/(*T/G+&/]"
        t .= "+V/k,0/o,e/k-;/]-g/G.3/(.T.\.o../(-S/4,r/8,//5+N/+*q.v*?.~)m.E)F.%)%-[(f-3(T,a(H,r(.--'s-G'b-u'Q.L'L.s'O/6'U/F&p"
        t .= "/5&j.y&f!)O(P)O/c+f/c,J/_-'/Q-G/C-b/0-y.r...T.8.0.;-a.7-2.),d-n,B-P,&-,+l,]+].N(P-K(P+c+T*G+T*G(P *G,=+Z,=,.,A,V"
        t .= ",K,u,\-1,u->-:-C-a->.--1.K,u.a,V.o,..x+Z.{*G.{!+O(D*}(G*R(P**(^)N(}(z)J)Q*))w)c*H)I*y)8+P)2+x)5,?)?,Z)O,n)e,z*$-"
        t .= "#*B,z*~,p*x,^+/,H+?,.+M+l+[*i,)*J,8*,,K)k,c)S-&)D-K)?-w)B.<)K.Z)Y.v)m/3*+/H*H/Y*z/i+W/o,5/i,i/Y-</?-c.y-6.C,q.],"
        t .= "N.p,(.}+W/&+5/#*r.u*Z.g*G.T*<.<*8-|*<-~*H-I*[-6*r-'+J,j,L,B,p,0-5+w-Q+]-f+?-s*v-x*I-u*'-l)c-])E-H)+-/(p,k(],H(O+"
        t .= "{(G!*|(P*|.x(l.x(l/c.*/c.*.x+u.x+u(P!,'(D+W(G+/(P*d(_*C(u*')8)k)])Z*0)O*h)L+N)L/c*D/c*D+L*F*v*M*M*X***h)j*z)U+5)"
        t .= "E+Y)7,')2,Q)7,v)E-1)U-C)j-S**-^*M-e*v-g+L-g/c.\/c.\+N.Y*h.N*0.=)].&)8-e(u-D(_,z(P,R(G!*l(P(P/c)N/c*\+m*m+5*|*\+/"
        t .= "*'+A)J+E)J+V*'+e*\+t+5,)+m-7/c.1/c+r(P!*<(P(g/c)b/c*L+j*_*[*r)L*v)L+2*\+I+j,I/c-:/c.:+j.R*\.j)L.n)L/%*\/8+j/}/c0"
        t .= "r/c/E(P.<(P-4,o-#-_,o.N,k.N,[-_,J,o+D(P!(_(P*h,7(l/c)m/c*k-q+)-E+5--+C,m+G,m+T--+_-E+v-q,r/c-o/c+r,3-{(P,z(P+u*K"
        t .= "+[*|+=+Y+9+Y*y*|*~*K)\(P!*^(P*^+=(O/c)M/c*G-~*f,t++,,+/,,+Q,t+q-~,j/c-f/c+W+=+W(P!(}(P(})',j.x)A.x)A/c-w/c-w/2*."
        t .= ")<-z)<-z(P!)S&n)S0<+P0<+P/h*6/h*6'B+P'B+P&n!+X&f(^0>)>0>,8&f!(o&n(o'B*-'B*-/h(o/h(o0<*k0<*k&n!)1+[*n/q+\/q->+[,Q"
        t .= "+[+k-U+:/$+6/$*_-U)y+[!(\'-(\'d-q'd-q'-!+\.k)u0N*T1*,+/9!*\(D*6(H)o(T)Q(h);)))-)K)))s)-*>);*_)Q*{)q+7*>+K*r+\+U+"
        t .= "i,B+s,@,6,:,S,.,l+w-%+\-3+9-7*k-3*E-')},q)^,^)>-<)d-R*6-g*j-v+G-{+p-x,9-m,V-\,m-E-(,w-6,G-:+i-:(P,Q(P,J)/,G)/,#("
        t .= "p+W(Y+.(I *t)++;)/+[)<+{)Q,B)l,B+=+e+5+6+**k*y*N*k*4*U*#*;)y)y)|)~*))L*7)=*S)0!+h(D+E(H*|(T*Y(h*8)'*5)'*.(P)G(P)"
        t .= "G0@*>0@*>.4*<-7*_-R+)-g+Q-v+y-{,K-w,r-j-8-U-S-8-h,o-x,D.&+p.)+:.&*~-w*1-g)b-Q)>-7({,t(c,T(R,1(G +Z).,%)4,F)E,b)a"
        t .= ",x*--+*\-/+9-,+k,},;,l,~,[,u,E-*,*-3+e-6+F-2+&-%*~,k*>,O*>)a*^)I+#)9+@)1!+Q(D+((G*\(Q*8(b)s(y)W);)A)^)0*,)&*Y)#+"
        t .= "1)'+e)1,8)C,a)[-))x-F*>-]*c-n+/-x+W-{,)-w,N-j,o-W-/-B,~,g,J,x,4-++v-4+Z-7+0-1*f,z*H,^*0,8)}+f)x+1)}*X*/*+*F)a*e)"
        t .= "D+.)3+X)-+y)1,<);,W)K,o)^-8)',p(h,J(T+|(H!+7(D*g(H*@(U)y(i)[)+)C)P)2)|)'*S)$+1)'+c)1,6)A,^)W-')q-D*4-\*V-m*x-x+A"
        t .= "-{+h-w,/-l,N-Z,n-C,j.;,j0@-b0@-b(P,y(P,r).,o).,P(o,-(X+a(I +I).+i)2,-)?,L)T,j)q,j,^,L,v,.-++m-3+O-6+*-0*d,z*G,^*"
        t .= "1,8*#+f)y+2)}*W*.***A)_*\)D*})3!+V(D+,(G*~(R*;(b)u(z)Y)<)B)_)1*,)&*Z)#+1)'+d)1,6)C,_)Z-')u-D*9-\*[-m+#-x+G-{+s-w"
        t .= ",>-k,~-X,|-=-7,v-F,P-P,#-S+M-S+3-P*y)t*y)|*I*1){*J)Y*i)?+4)0+~)+,').,F)5,b)B-#)Q-@(v,z(c,T(S,*(H )s+Y,f+Y,c,+,X,"
        t .= "Q,F,n,/-)+l-6+I-:+(-6*e-(*H,n*1,P)|,*!)U(P)U-,(n-,(n-j)U-o)U.a)Y/4)d/[)w/{*004*I0A*f0I+-0L+Y0H,#0<+l/X+Q/a+5/d*x"
        t .= "/~*d/U*W/B*O/(*L.a*L-o+X-o+X-,*L-,*L(P!+5&&*X&**(&5)Z&H)A&[)0&q)%'0(}'N)''l)5(.)K(I)i(a)i(e)X(r)K)))A)?)>)Y)B)v)"
        t .= "O*4)a*H)s*X)s*\)\*t)G+7)9+[)4,))7,K)?,i)M-*)j-M*5-f*a-v+5-{+[-w+z-o-m-o-m-0,d-0,t,x-%,~-.,E-1,'-.+a-&+C,t+(,X*a,"
        t .= "4*H+e*9+5*4*j*8*G*E*1*,**)x*()f*-)Q*:)@*J)8*a)3+#)1,&)1,Z).-))%-K(p-b(Z-p(=-u's-r'V-h':-W&{-@&c-$&O,]&>,6&0+e&) "
        t .= "+5*k+P*o+h*y+}+/,3+G,>+c,A,),>,J,4,e,#,|+i-2+P-<+5-?*u-<*\-2*G,|*6,e*,,J*),)*,+c*7+G*H+/*]*y*u*n +A&_+m&b,7&m,V'"
        t .= "#,m'8,{'O-%'g,}'{,u(0,f(;,H(E+y(H+%(H*b(J*A(P**(<)v(()m'n)j'Y)n'A){',*4&v*Q&i*s&b!)G(P)G0@*>0@*>.4*;-+*_-J+)-c+D"
        t .= "-q+b-x,'-{,K-x,j-o-(-~-=-K-P-%-\,Q-~+s-~(P,i(P,i+h,g,6,_,W,S,p,A-&,*-1+h-4+E-/+%,|*a,d*>,D*>(P!)G(P)G-o*>-o*>(P "
        t .= ")q.x)[.|)I/+)>/=):/S)>/i)I/z)[0*)q0.*,0**>/z*I/i*M/S*I/=*>/+*,.|!(p&-(H&1((&:(9&x(N&r(g&p(|&s)1&{)<'/)E'M)H't)H-"
        t .= "o*?-o*?'t*<'F*2&z)|&Y)j&F)S&8)7&0 )p.x)Z.|)I/+)=/=)9/S)=/i)I/z)Z0*)p0.*+0**</z*H/i*L/S*H/=*</+*+.|!)G(P)G0@*=0@*"
        t .= "=+%*@+%,Y-o-Y-o+l+b-o(P,p(P+=+)*=)u*=(P!*C(D*'(G)l(Q)[(~)P(v)I)6)G)W)G0@*>0@*>)Q*@)A*E)5*L)/*U)-*\)-*g)/*r(L*_(F"
        t .= "!)G(P)G-o*0-o*7-)*:-)*\-I+%-c+L-u+v-{,>-x,[-p,r-c-3-E-F,y-l-C.8-a.S-o.n-x/0-{/S-x/q-o00-~0D-K0Y-%0e,Q0i+s0i(P/r("
        t .= "P/r+h/p,6/h,W/\,p/K-&/4-1.s-4.W-/.:,|-u,e-T,D-T(P,](P,]+h,[,6,S,W,G,p,6-&+z-1+]-4+A-/+#,|*_,e*>,D*>(P!)G(P)G-o*0"
        t .= "-o*7-)*:-)*^-I+)-c+D-q+b-x,'-{,K-x,j-o-(-~-=-K-P-%-\,Q-~+s-~(P,i(P,i+h,g,6,_,W,S,p,A-&,*-1+h-4+E-/+%,|*a,d*>,D*>"
        t .= "(P!+N(D+((G*^(Q*:(b)u(y)Z);)C)^)1*,)'*Y)#+1)'+e)1,8)C,a)Z-))u-F*:-]*^-n+'-x+N-{+u-x,?-n,b-]-'-F-B-)-Y,a-k,8-u+e-"
        t .= "y+1-u*Y-k*,-Y)^-B);-'(y,b(b,?(Q+u(G +N)-+u)3,<)D,X)a,n*+,{*X-$+1,{+e,n,8,X,^,<,{+u-1+N-7+'-1*a,{*D,^*.,8)|+e)x+1"
        t .= ")|*X*.*+*D)a*a)D+')3!)G&9)G-o*0-o*7-7*:-7*]-Q+'-g+P-v+z-{,K-w,r-j-8-U-S-7-h,n-x,D.&+o.)+9.&*~-w*1-g)b-Q)>-7({,t("
        t .= "c,T(R,1(G+h(D+F(H+%(S*^(e*<(|*>('*>&9 +Z).,%)4,F)E,b)a,x*--+*\-/+9-,+k,},;,l,~,[,u,E-*,*-3+e-6+F-2+'-%*a,k*>,O*>"
        t .= ")a*^)I+#)9+@)1!,j&9,j(0,n)-,O(n,,(X+~(I+7(D*g(H*@(U)y(i)[)+)C)P)2)|)'*S)$+1)'+c)1,6)A,^)W-')q-D*4-\*V-m*x-x+A-{+"
        t .= "i-w,0-m,P-Z,q-A,s-A,{-o-b-o-b&9 +I).+i)2,-)?,L)T,j)q,j,^,L,v,.-++m-3+O-6+*-0*d,z*G,^*1,8*#+f)y+2)}*W*.***A)_*\)D"
        t .= "*})3!)G(P)G-o*0-o*7,r*:,r*V-@*w-~+5-o+N-x+i-{,*-y,B-q,2-)+w-/+^-1+>-+*x,s*c,^*P,A*>+w*>(P!*k(D*8(I)c(X)7(m(l),):"
        t .= ")c)[)L)|)9*E)-*n))+0),+H)3+[)?+m)X+s)u+o*1+c*D+P*T+9*~*_*v)w+9)Y+K)A+c)1,'),,L)1,q)@-7)Y-S)z-i*H-w*y-{+I-w+r-k,;"
        t .= "-Y,Z-D,2,k+s,|+Y-/+=-8*y-;*]-9*G-2*6-&*%,j){,P*$,;*/,**@+x*V+m+.+W+s+9,7+&,P*h,]*T,d*<,g)z,b)U,R)2,9(o+q(X+U(M+5"
        t .= "(F!+*(D*a(G*C(O*+(])s(q)c)7)X)^)U*0)U-,(h-,(h-j)Y-o)c/A*M/A*M-o+u-o+u-,*M-,*M*/*O)n*T)W*^)E*k)7+$)/+=),+Y)1+t)9,"
        t .= ")(V+Y(J!*z(D*V(G*7(P)y(_)d(t)P)?)D)n)@*L)@-o*8-o*8*W*:*.*B)h*N)O*_)>*v)3+8)0+\)5+{)C,?)],~*',~-o-W-o-W(P,n(P,g)A"
        t .= ",d)A,A(x+w(\+\(O+?(G!*U(P(\-o)V-o*W*l*n*$+))8+-)8+C*$+Y*l,Z-o-P-o+Z(P!*9(P(h-o)a-o*N*g*]*$*k);*o);+$*$+5*g,%-o,u"
        t .= "-o-f*g-w*$.-);.1);.@*$.O*g/;-o0.-o.b(P-Y(P,n+D,^,.,M,u,I,u,9,.,'+C+>(P!(^(P*G+=(j-o)h-o*N,_*e,7+#+i+'+i+=,7+S,_,"
        t .= "3-o-.-o+Q+4-9(P,;(P+O)f+5*7*u*b*q*b*X*8*@)f)Y(P!)O&5)1&8(q&?)&'%)8&|)K&y)e&|){'+*4';*L']*^(+*i(O(\-o)V-o*^*s*v*0"
        t .= "+2)E+6)E+K*/+_*s,[-o-P-o+O((+<'U+''-*g&f*H&L*/&?)n&8!(o(P(o(|+^-,)0-,)0-o,k-o,k-C)|)8,s)8,s(P!+#&n*Z&q*=&z*&'/)q"
        t .= "'G)g'j)d(=)e(q)i)E)l)s)m*H)i*d)[*})L+/)5+8(r+;(r+o)5+r)L+{)[,-)i,F)m,a)l-7)i-e)e.9)d.m)g/@)q/c*&/{*=00*Z09+#0<+P"
        t .= "0<+P/h+5/h*x/f*f/_*Z/S*R/B*N/+*L.h*O-k*Q-?*R,i*P,K*L,2*D+y*2+d)q+W)q+S*2+F*D+0*L*w*P*_*R*A*Q)k*O)?*L(B*N($*R'h*Z"
        t .= "'W*f'K*x'D+5'B+P'B+P&n!)Q%g)Q0f*00f*0%g!(o&n(o'B).'B)F'D)X'K)e'W)l'h)q($)r(B)o)?)n)k)m*A)o*_)s*w){+0*2+F*M+S*M+W"
        t .= "*2+d){+y)s,2)o,K)m,i)n-?)o-k)r.h)q/+)l/B)e/S)X/_)F/f)./h(o/h(o0<)@0<)e09*'00*>/{*M/c*W/@*Z.m*Y.9*V-e*R-7*Q,a*V,F"
        t .= "*c,-*s+{+.+r+L+o+L+;+.+8*s+/*c*}*V*d*Q*H*R)s*V)E*Y(q*Z(=*W'j*M'G*>'/*'&z)e&q)@&n!,4+@+s+C+Y+M+.+j*b,,*N,6*9,9*$,"
        t .= "5)k,*)Y+s)G+W(t+x),,:)@,Q)U,b)v,r*;,w*W,t*p,j+A,M+i,0+|,&,6,#,K,',_,2,r,D-(,~-V,>-C+}-/+f,u+U,T+E!)S)s)'*E*g,.)'"
        t .= "-q)S.C+8,Z,w.C-H-q+c,.-H*E,w)s+8+]"
    } else if (font = "I") {
        t .= "!)[*^*R/r+D/r+1.q*6*^ )P(D)<(H)-(R)#(b({(v)%)4)3)K)I)[)c)a)w)]**)S*3)B*6).*2(q*$(Z)j(J!)u-3*1.q*@/r+0/r*x.q*N-3 "
        t .= "+d-3+{.q,//r,z/r,g.q,=-3!(v(P)\*g(h*g(u+C)l+C*?-#)J-#)X-Z*Q-Z+1/]+d/]+*-Z,L-Z-,/]-_/]-%-Z-t-Z-f-#,o-#,A+C-7+C-)*"
        t .= "g,/*g+J(P*q(P+W*g*4*g)O(P *E+C+i+C,<-#*s-#!*('=*<(H)m(U)E(j)#))(a)G)7)w)Q)[)q)A*.)4*I),*f))+-)-+K)7+e)I+x)a,))},"
        t .= "-*B,)*d+y+%+g+?+Q+U*x,$*D,N*.,e)w-%)l-C)h-g)n.:*$.d*>/+*b/F+2/X+b/~+v0g,S0g,>/[,~/O-%/<-A/$-Y.d-'.7,l.R,Q.h,2.w+"
        t .= "l.|+N.y+4.o*x.~*g.K*\.2*Y-q*^-O*n-2+,,t+I,\,.,,,J+k,b+J,n+1,v*o,x*N,r)w,a)K,E)%+{(b+^(S+=(I*t(D*~'=!*R+A*.+F)k+T"
        t .= ")S+m)@,1)6,U)2-#)5-R)>.%)M.Q)a.z)|/A*@/\*d/m+2/s+V/n+t/~,2/G,D/(,N._,R.6,O-c,F-5,7,c+},:+c+s+E+X*{+G *W+s*r+x+.,"
        t .= "*+B,@+S,\+~,|+j-E+p-i+r.2+n.\+b/#+U/4+C/>+-/A*n/<*V//*B.t*1.X*$.8)u-o)o-K)m-')q,X)},6*/,%*A+v )|(D/>/s/r/s*U(D ."
        t .= "h(D.D(I.&(W-i(p-V)4-L)X-H*&-K*U-T+(-c+T-w+}.7,D.V,_.z,p/H,v/l,q0/,c0H,J0Z,+0d+b0h+90e*f0\*80M)f08)=/y(v/[([/6(J "
        t .= ".m(v/-({/D)-/X)C/i)_/v*$0%*H0+*l0-+50)+_/x,&/k,7/Y,A/C,D/),?.l,2.X+w.G+[.:+;.0*r.**N.(**.,)[.8)9.E)(.W(y!+$-i+'-"
        t .= "A+/,r+S-.+u-E,6-],L-x,[.;,~.\,].q,T/),D/5,./9+n/5+V/(+A.n+1.S+'.3 *N(D){(I)S(V)1(n(s)1(d)W(_*'(b*I(i*i(v+*)7+P)Y"
        t .= "+q*%,4*O,O*B-.*=-e*@..*H.O*U.n*q/9+9/W+b/i,3/o,T/l,o/a-)/Q-8/:-A.|-D._-A.>-8-|-)-a,e-<,?,v+B,:+Z+b+w+/,>*[,b*1--"
        t .= "*^-O+3-l+g.,,D.r,D.Q+^.-*z-_*?-2)d-V)J-x)5.=)'-x(D-O(U-&(m,X)2,,(o+Y(X+'(I )P*1)S)o)])W)m)B*&)2*?))*\)&+$))+G)4+"
        t .= "h)E,.)[+c*-+A*_+#+9*d+o*9+O)q++)^*m)T*P!)u-3*1.q*@/r+0/r*x.q*N-3!)o&V)Y'?)G(2):)()6)z)9*k)B+Y)Q,B)s-J*F.N+%/Q+i0"
        t .= "S,;0:+U/;*{.9*Q-5*3,.)|+$)v)r)w)C){(l*.'d*9'7*F&i!(Q&V($&p(e'o)?(q)i)u*+*|*=,+*C-7*>.>*1/E*&/s)t0@*K0S*a/j*t.x+%"
        t .= ".'+)-0+&,?*x+Q*h*g*S*%*9)?)t([);'Y!*J-;**-X*o.U)r/+*)/S+1/2+J0A+v0=+n/-,z/;-&.k+u.L,@-F+s-/+?.,!*x)\*x+m)%+m)%,K"
        t .= "*y,K*y.X+Z.X+Z,K-S,K-S+m+Y+m+Y)\!(<&b(1'5(['J(|'e)9(*)E(L)C(L)/(O(y(Y(n(h(j(|(n)9(|)M)5)\)O)a)f)])w)O*&):**(z*%("
        t .= "K)q'{)X'T)7'3(j&t!(s*x)$+X+I+X+<*x!);(D)'(H(t(R(j(b(g(v(l)4(z)K)5)[)O)a)c)])q)S)z)B)}).)x(q)k(Z)U(J!'c&f,N0>-+0>"
        t .= "(?&f!*b(D*B(G*&(P)g(~)R(u)@)4)1)S)$*,(z*g)$+c)4,Z)M-K)m.3*,.Y*H.z*g/9+-/M+N/Y+q/],6/Z,R/P,k/@-%/*-7.k-E.L-S-s-W-"
        t .= "8-R,<-C+D-**T,d)m,K)F,/)&+k(g+K(T+*(H *f)&+$)*+=)5+S)H+s)p,4*H,K+(,\+i,g,R,k-;,i-e,a./,U.N,D.g,-.u+l.z+S.v+:.k+#"
        t .= ".X*_.0*C-W*,,w)u,6)k+M)g*d)i*;)q)q)})Q*3)9*J)+!(j(P(w)5*L)5+Q.L*;.L*E/#*z/-+N/=+v/Q,V/Q+=)5,d)5,X(P!(F(P(N)#)0)W"
        t .= ")h*+*?*V*l+#+8+H+Z+j,(,?,F,l,W->,]-l,Z.-,R.E,D.[,/.l+p.v+P.y+0.u*j.h*J.T*(.9)\.i*-/0*X/I+*/X+Y/],%/Z,F/R,d/D,|/1"
        t .= "-9.k-H.F-M-v-H-C-8,m,y,>,U+i,'+7+I*\*x*5*H)e)n)7,q)7,e(P!*U(D*+(H)~(R)=(d(j)-(G)W(z*$)9)_)[)C)u)5*7),*V))+&)-+K)"
        t .= ":+k)O,()j,6*.,;*R,6*r,(+3+l+K+S+Y+3+d*g+j*8+l*D,K*u,M+C,T+e,~,&,n,<-$,L-7,Z-V,_-t,\.3,T.J,F.^,2.m+t.v+U.y+7.v*r."
        t .= "k*Q.[*3.F)g.y*6/:*b/M+3/Y+a/],7/Y,~/K-'/5-?.r-M.O-R.&-N-Z-A-6--,q,j,U,E,?+s,.+s,*,9+x,T+f,j+P,{+6-**u--*U-**.,z)"
        t .= "f,j)G,S)+,7(o+q(\+M(O+%(G!,/(P+B(P+e*J(_*J(h+#,Z/Q-S/Q,^+--V+--J*J,R*J )b+-+q+-,<-4,K-q,[.X,W.X,/-}+b-K!*V(D*-(G"
        t .= ")b(R)A(d(r)+(P)U)'*#)@)_)])C)v)5*8),*[))+)).+N)>+o)W,-)y,>*H,C*x,@+C,5+a,$+y+g,/+K,9++,<*i,:*Q,4*8,*)v+v)U,5*J/Q"
        t .= "-d/Q-W.j+$.j*K,d*q,r+,,v+D,x+q,s,>,e,~,N,u,6-)+t-2+R-5++-1*V-&**,n)],V);,8(z+q(b+K(R+$(G!)p*d)s*9)})o*2)O*H)8*c)"
        t .= "*+')%+K)++k)=,+)W,@)y,M*D,Q*k,N+2,F+O,8+g,$+z+f,)+G,-+*,)*b+w*H+h*.+S)q+7)p*| +#(D*\(G*<(P){(~)b(u)N)3)=)Q)2)s)*"
        t .= "*>)(*f)++K)2,+)?,d)O-<)d-k)}.:*>._*^/#+%/<+K/N+r/Y,A/],b/Z-$/R-=/E-\/*-t.g-@.>--.W,r.j,Y.t,=.x+w.t+X.i+;.V*z.=*a"
        t .= "-x*J-S*7-'*(,R)x+w*@,=*h,T+5,b+X,f,),a,O,R,n,:-++t-9+K->*v-;*N-2*'-#)^,i)=,P(|,2(d+m(R+I(H!)m(P*1)h*T*v+#+{+U,z+"
        t .= "}-W,P.4-(.j)^.j)l/Q.3/Q.).z-F.<,m-Y,A,u+w,6+Y+P+?*j*|)_*b(P!*x(D*K(H)y(V)R(m)2)1(})L(t)k(q*3(v*a)++.)D+P)c+m*+,+"
        t .= "*Q,>*Q,B*8,^*&,|)v-@)r-e)u.-*#.L*1.h*O//*v/H+I/X+y/],F/Y,l/M-2/9-L.x-Y.~-~.D-c.%-_-X-S-4-@,p,s,H,A,&,A+},U+n,i+["
        t .= ",|+E-0++-;*h->*H-;*#-1)],{)?,e)&,K(l,,(Z+U(J +t,=,<,X,\,z,m-9,w-V,z-v,w.8,n.P,^.d,J.r,2.{+s/#+W.{+<.q+$.~*l.J*~."
        t .= "/*\-i*_-J*j-/*{,t+E,X *|(}+D)&+e)1,')B,>)[,M)z,R*D,M*f,>+',&+@+c+U*u,$*G+a)}+=)k*})~*^)\*;)~)t)l)X*&)A*?)0*\)%!*"
        t .= "'-6**,o*3,R*A,:*U,'*n+x+2+t+N+x+r,*,1,9,J,N,b,j,c-%,c-=,~-h,V.2,F.R,0.i+p.w+Q.|+..v*i.d*N.J*9.(*,-] *7(D)q(G)T(O"
        t .= ");(\(x(v(~):)9)c)K)J)a)7)z)-*<))*])-*|)8+>)K+Y)d+r*),.*N,@*z,O+O,Z,(,7+c+k+M+C+?*{+;*O+@**+O)e+g)N,-)@,V);-+)>-T"
        t .= ")G-z)W.D)k.d*)/%*F/=*g/O+//Y+U/]+x/Z,</Q,X/A,q/--*.n-;.P-F..-N-c-P-;-M,W-F+v-9+>-)*e,o*6,V)g,:)B+u)#+S(e+-(S*a(H"
        t .= "!){,I)g,L)Y,W)O,g)L,{)Q-9)_-P)u-a*4-f*H-b*V-W*_-G*b-3*],v*P,_*:,N );(D)'(H(t(R(j(b(g(v(l)4(z)K)5)[)O)a)c)])q)S)z"
        t .= ")B)}).)x(q)k(Z)U(J!){,I)g,L)Y,W)O,g)L,{)Q-9)_-P)u-a*4-f*H-b*V-W*_-G*b-3*],v*P,_*:,N (<&b(1'5(['J(|'e)9(*)E(L)C(L"
        t .= ")/(O(y(Y(n(h(j(|(n)9(|)M)5)\)O)a)f)])w)O*&):**(z*%(K)q'{)X'T)7'3(j&t!-S)|)#+l)#,K-S.<-S-V+>,a)w,1)w,-+>+W-S*c!)%"
        t .= ",|)%-Z-S-Z-S,| )%*])%+;-S+;-S*]!)%)|)%*c+;+W,\,-,\,1+;,a)%-V)%.<-U,K-U+l!*+*c*2+7*C+~*Z,(*u,G+S-#+n-?,(-[,6-y,;."
        t .= "A,8.Z,1.p,$/&+n/3+Y/:+@/=+$/9*d//*I.z*2.e)d/8*)/S*N/i*x/x+I/}+t/y,>/m,]/Y,t/=-&.v-+.N-&-{,r-U,\-3,B,o+a,5+D+r+,+"
        t .= "Q*v+-*m*] *'(D)n(H)_(R)V(b)S(v)X)4)g)K)|)[*;)a*N)]*])S*f)B*i).*d(q*V(Z*A(J!,D&k+h&o+4&|*^'5*3'R)i'v)K(G)4(z)')X("
        t .= "}*=)&+%)2+d)F,F)a,}*&-U*L.(*w.P+K.r+}/3,W/G-2/S-i/W.J/S/%/F/T/1/}.o0C.L0^-}0q-O0},w1&,@1#+^0t+'0c*R0M*(03)a/p)G/"
        t .= "O)3/-)(.e)$.E)).*)9-q)Q-f)p-c)p-J)V-/)A,k)2,K)-,.)1+n)=+U)Q+B)k+7*2+3*Y+7+*+C+U+U+}+m,F,.,e,P,|,u-1-A-6-^-0-v,z."
        t .= "/,^.1,^.>-..q-..?*f.;*I.;*0.@)v.K)f.\)\.s)Y/.)\/D)e/Y)u/n*/0%*J04*j0@+60H+a0J,60G,e0>-500-]/v.&/[.D/9.^.l.p.=.{-"
        t .= "b/$-5.|,c.q,7.~+g.H+@.**v-b*T-:*8,h){,8)i+^)_+')[*H)_)k)k)8*#(g*=(A*\'}+%'d+M'R+x'H,J'D,z'H-L'T-v'i.2';-W'#,|&p "
        t .= ",Y)b,p)f-+)q-A*)-X*D-|,/-o,E-a,R-Q,Z-A,\-(,Y,l,P,V,@,;+|,&+U+t+-+p*~+r*E+y*.,()x,>)g!*},]*C+H,P+H,F,],=-k,4.},0."
        t .= "}+W-k 'v(P+n/c,m/c-^(P,h(P,V*g*$*g(q(P!(s(P*@/c,9/c,t/_-J/S-s/>.0/).@.l.K.N.N.-.I-_.8-:-{,v-],]-:,J,r,?,q,;-6,1-"
        t .= "S+}-l+i.$+Q.0+4.4*l.0*>.$)q-k)O-Q)3-0(w,e(f,:(Z+f(R+4(P *U,Z+X,Z,),\,O,c,n,n---#-F-<-U-[-Z-}-V.>-K.U-7.h,w.v,S/#"
        t .= ",&/&+&/& )q)2+-)2+g)6,>)A,g)U-$)h-5*&-@*E-C*h-?+,-2+G,x+],Z+n,5+y+c+|*J+|!+a(D+2(H*b(S*=(f)x)$)^)C)I)h):*7)1*e)."
        t .= "+<)4,-)F,x)c-c*0.H*P.l*t/1+A/K+l/_,?/k,p/o-9/l-Y/c-u/S.?/4.[.i.%.@-k.]-R.t-4/',l/,,G/),#.y+].h+2.E*h-s*K-?*5,~*("
        t .= ",$*#+C*'*f*4*4*B)s*T)Z*j)G+*)8+J)/+o),,:)0,^)<-$)O-D)g-g)5-@(s,p(Z,O(N,,(F!(s(P*@/c+_/c,D/_,|/R-Q/=-y.z.<.U.R.*."
        t .= "~-R.d,t._,(.Q+=.:*Y-t)|-K)N,v)',L(l+y(]+H(S*m(P )r)5*m)5+H):+y)H,J)_,p*$-5*K-O*y-a+R-l,1-p,o-m-@-c-g-S..-=.J,{.a"
        t .= ",X.r,0.|+\/$+&/$!(s(P*@/c.>/c.1.}+%.}*V,^-6,^-(+w*J+w)r)7-,)7,y(P!(s(P*@/c.>/c.1.}+%.}*S,O-3,O-&+h*G+h)f(P!+k(D+"
        t .= "3(I*^(V*4(m)m)1)Q)Y)>*+)2*^).+<)4,.)F,y)X-N)p-z*0.H*Q.m*v/2+C/L+p/_,F/k,z/o-D/l-e/c.(/S.L/4.i.i.2.@-x.]-_.t-@/',"
        t .= "v/,,N/),).y+b.h+5.E*j-s*K-?*5,~*(,$*#+C*'*g*4*5*B)s*U)Z*l)F+-)7+O).+v)+,=).,\)7,v)D-0)S-U+R,(+R,5,7.M,7-o),-H(l,"
        t .= "w(V,F(I!(s(P*@/c+3/c*V,_-m,_.J/c/</c-o(P,|(P-~+w*I+w)f(P!(s(P*@/c+3/c)f(P!*9(D)o(G)N(P)1(~(s(t(^)1(N)N)&)y)8)Y)Q"
        t .= ")A)p)1*;),*Z)0*u)=+1)Q+D)n+R*5+]*],^/c-Q/c,N*R,@)x,))I+g(|+K(c++(R*b(G!(s(P*@/c+3/c*M,0*P,0.-/c/*/c,E,x.$(P-.(P+"
        t .= "f,F*8*v)f(P!(s(P*@/c+3/c)s)7,v)7,i(P!(s(P*@/c+B/c+{+m,6*@,:*@-%+m/2/c04/c.g(P-w(P.h,V.r-)/#-\/0.4/<.a/8.a.D-*,9)"
        t .= ":+h):++-**p.a*l.a*f.3*_-[*X-)*P,V)a(P!(s(P*@/c+3/c,n++-=)X-A)X-N*d-_+s.I/c/9/c-l(P,z(P+A-,*q.^*m.^*~-Q*N,E)c(P!+"
        t .= "^(D+*(I*X(W*1(n)k)5)R)])@*1)5*f)1+F)7,5)H-#)d-h*/.J*M.o*o/3+9/M+b/~,2/k,_/o-3/k-\/~.&/M.D/3.^.n.r.H/%-x/.-H/1,n/"
        t .= "+,$.u+5.Y*L.3)i-p)D-N)%-)(f,\(S,1(H +b),,))/,I)9,h)J-5)m-W*>-s*q.,+O.9,..=,g.9-H.--|-s.L-^.f-D.x-$/(,[/,,9/)+t.z"
        t .= "+U.j+-.G*f-v*J-C*6,f*),+*%+L*)*k*5*7*J)g*^)M*y);+=)0!(s(P*@/c,C/c,|/_-S/S-}/>.;/(.M.h.W.F.[-y.W-G.K,v.6,P-u,1-S+"
        t .= "s-++_,Y+R,(+J+M+G*?+G)f(P *L,++P,+,$,.,N,5,r,B-4,S-K,i-\-*-f-J-i-o-e.6-X.R-C.f-&.u,\.},0/%+&/%!+b)*,))-,I)7,h)G-"
        t .= "5)j-W*<-s*o.,+M.9,-.=,g.9-H.--|-s.L-^.f-D.x-$/(,[/,,9/)+t.z+U.j+-.G*f-v*J-C*6,f*),+*%+L*)*j*5*6*J)e*^)K*y)9+=). "
        t .= "-T&d,z&h,J&u+{'/+V'M+:'t+%(J*Y(W*7(j)u)))])I)D)})6*^)1+F)7,5)H-#)d-h*/.J*M.o*o/3+9/M+b/~,2/k,_/o-3/k-\/~.&/M.D/3"
        t .= ".^.n.r.H/%-x/.-H/1,n/,,&.v+;.]*S.:)r-y)N-Z)/-7(p,m([,E(L+u(E,((+,<'p,V'_-''O-Y'J-u'L.5'Q.:&o-t&g!(s(P*@/c,>/c,w/"
        t .= "_-N/S-w/@.5/+.G.l.Q.L.U.%.R-U.G-..6,g-y,I-Q,)-#+l,J+\-b(P,j(P+Y+U*B+U)f(P *O,9+W,9,(,<,O,C,p,P-1,b-G,x-W-7-~-U-c"
        t .= "-v-_.<-R.U-=.h,|.v,W.},+/%+&/%!+&(D*V(G*-(Q)a(a)=(x(x):(\)]):*-)Z)a*&)D*D)6*e).+-)++S)/+t):,6)M,M)f,Z*),_*L,Y*m,"
        t .= "H+.,.+F+h+]*w,0*P,M*0,n)z-.)p-L)m-o)p.4)y.S*,.o*L/9*u/V+:/d+]/l,(/o,N/l,r/c-8/U-d/7.,.n-T.@-9.\,s.r,M/'+}/,+[/(+"
        t .= "=.x+&.f*p.P*e.7*a-x*d-~*l-L*z-;+:-#+[,h,L,;,v+x-:+W-H+=-Q*z-T*W-Q*2-G)j-7)K,{).,a(r,A(^+x(P+Q(G!*@(P+Z.{)R.{)_/c"
        t .= ".c/c.V.{,M.{+3(P!+](D+.(G*~(Q*<(b)y(x)b);)Q)^)G*-)D*])G+/)N+_*=/c+0/c*@+X*9+.*7*d*;*9*E)p*W)S*p)=+7)0+a),,*)1,L)"
        t .= "@,k)Z-%)u-7*<-F*f-R+=.H/c/9/c.B+:.2*S-x)v-^)I-@)%,y(f,T(S,-(H!*'(P)G/c*;/c*V+c*_*R*f)A*j)A+C*R+w+c-v/c.o/c+)(P!)"
        t .= "T(P)]/c*R/c*H+f*D*W*>)G*B)G*q*W+D+f-2/c-y/c.'+f.(*X.()G.,)G.V*X/$+f0W/c1I/c.L(P-D(P-=,u->-e-@.Y-<.Y,x-g,W,u*Z(P!"
        t .= "(,(P*r,8)a/c*Z/c+7-k+D-?+R,j+U,j+w-?,<-n-Y/c.P/c+t,2-3(P,:(P+Y*R+J+)+:+]+7+]*l+'*I*N)$(P!*%(P*X+?)H/c*=/c*j-\*z,"
        t .= "p+0,(+3,(+~,p,3-]-T/c.L/c+K+?*r(P!(O(P(Y)$-;.}){.}*./c.K/c.A/5)b)7-A)7-2(P!(X&n*N0<,A0<,:/j+$/j)A'@*V'@*K&n!*e&f"
        t .= ")M0>*&0>+@&f!'z&n()'@)='@*}/j)h/j)p0<+e0<)o&n!)H+Z+$/q+b/q->+Z,Y+Z+s-V+F/%+C/%*o-V*/+Z!(,'/(7'a-9'a-/'/!,Q.h+(0V"
        t .= "+j1,-&/1!*M(D*%(I)^(X)B(r)-)9({)e(w*>(|+')2+e)L,C)m,u*:-C*f-a++-p+K-x+m-{,7-v,X-g,s-P-,-2-0-2-C-o.&-o,{(P,<(P,D)"
        t .= "=,@)=+v(v+L(\*z(J *i))+4)/+[)@,')],L*+,x,N,b,o,J-*,0-7+p-;+M-6++-&*f,h*J,H*2+{){+O)o*{)k*J)n*$)v)_*()G*;)7*P),!+"
        t .= ")(D*_(I*>(X*#(o)j)2)g)2)S(P(o(P*G0@+90@*m.8*W-3*Y-3+#-N+L-e+w-v,H-{,p-v-7-g-S-N-h-+-u,[-y,&-s+=-c*Z-I)|-()J,\(|,"
        t .= "/(^+j(O+J(G +&))+I).+k)>,0)W,L)w,d*D,v*p-&+D-*+v-',A,z,~,m,x,[--,E-8,,-;+c-6+=-&*p,h*L,G)y)q*3)P*L):*f)-!*r(D*L("
        t .= "G**(Q)g(a)L(w)6)8)')Y(x*%(u*Q(z+7)0+s)J,N)m,|*:-G*h-c+?-u+s-{,@-w,b-j-#-W-;-@,i,k,V-$,C-1,.-9+n-<+O-8+0--*n,u*S,"
        t .= "\*<,>*(+v)t+O)k+&)h*V)k*-)u)g**)L*@)9*])-+%))+D),+~)6+z)D,6)T,X(},;(i+s(V+H(I!*M(D*%(I)^(X)B(r)-)9({)e(w*>(|+')2"
        t .= "+e)L,C)m,u*:-C*f-a++-p+K-x+m-{,6-v,V-g,p-Q-*-4---4-=.8-c0@.U0@,{(P,<(P,D)=,@)=+v(v+L(\*z(J *i))+4)/+[)@,&)],L*+,"
        t .= "x,N,b,o,J-*,0-7+p-;+M-6++-&*f,h*J,H*2+{){+O)o*{)k*J)n*$)v)_*()G*;)7*P),!+#(D*U(G*0(Q)k(b)O(y)8);)')^(x*+(u*Y(x++"
        t .= ")$+T)1+{)K,T)m-&*9-J*e-e+9-u+h-{,/-x,L-q,d-d-&-I-9-%-D,V-H,&-G+f-B+K-<+5-7+$)g+$)d*X)f*5)n)s){)[*0)G*D)9*h)++5)&"
        t .= "+R))+o)3,/)@,G)P,e(x,E(d+{(T+P(H )o+X,]+X,~+o,b,-,~,H,Y,b,M,x,<-/,#-:+_->+<-9*v-+*V,n*:,O*$,)!({(P)u-1)6-1)A-j*'"
        t .= "-o*7.e*D/8*V/^*m/}+.0:+P0G+v0L,40J,J0F,q04,V/X,>/d+{/i+f/f+U/^+E/P+4/3+).g*s-o+z-o+n-1*f-1)l(P!*E&*)q&/)D&=(v&R("
        t .= "Q&m(u'G)8'1)Y&z)|&m*H&i*o&m+5&z+P'4+f'P+w'r,((?,A)L+u)*+L(k*|(Z*N(U*((Z)a(h)D)%)3)=)&)[(z)}(w*J(|+0)1+l)K,H)k,x*"
        t .= "7-D*c-b+7-u+g-{,0-v,Q-g,l-P-&-2-)-2-<-o-{-o,p(9,d'g,S'@,>&y,$&]+~&G+=&7*p&- *g):+0)?+W)O,#)j,G*4,r,N,[,o,D-*,*-7"
        t .= "+j-;+H-6+'-'*c,i*H,J*1,%)z+V)o+))k*U)n*1)u)n*()W*9)G*N)=!(o(P*G0@+90@*d-f*T-)*X-)+&-I+O-c+y-u,I-{,n-w-1-m-G-[-U-"
        t .= "B-^-%-a,]-_,=-Y+u,v(P,*(P,f+k,j+},l,0,n,I,k,d,b,y,T--,@-6,&-9+c-4+A-$+(,n*h,X*J,<)~(P!(o(P)u-o*g-o)~(P *Z.y*H.|*"
        t .= "8/)*-/8*)/K*-/b*:/u*M0&*c0**v0'++/y+5/k+9/W+5/@+'/.*p.}!'z&-'d&.'Q&2'/&@'H&y'\&p'g&m'v&l(,&o(;&w(H')(V'G(b'm)v-o"
        t .= "*h-o)T'n)I'B)9&x)%&X(f&@(F&2 *W.y*E.|*5/)**/8*&/K**/b*8/u*J0&*~0**s0'+'/y+2/k+6/W+2/@+%/.*m.}!(o(P*G0@+90@*4+$*6"
        t .= "+$,y-o-v-o+j+Z-)(P,6(P+4+,)z)p)~(P!)b(D)F(H)1(T)%(g(|)()#);)')R*G0@+90@)r)N)q)C)p);)t)-*&))*,))*6),*7(L)}(F!(o(P"
        t .= ")u-o*Y-o*R-&*V-&*}-G+K-c+s-u,?-{,b-x,}-o-7-_-J-A-T,w.'-C.T-a.q-p/1-x/J-{/o-w01-m0G-[0V-B0_-%0b,]0~,=0Z+u/w(P/*(P"
        t .= "/g+k/k+}/m,0/o,I/l,d/d,y/U--/B-6/(-9.s-7.~-0.J-$.1,n-q,X-U,<,k(P+z(P,[+k,^+},a,0,c,I,~,d,X,y,J--,6-6+x-9+_-4+>-$"
        t .= "+%,n*f,X*J,<)~(P!(o(P)u-o*Y-o*R-&*V-&+$-G+M-c+w-u,I-{,n-w-1-m-G-[-U-B-^-%-a,]-_,=-Y+u,v(P,*(P,f+k,j+},l,0,n,I,k,"
        t .= "d,b,y,T--,@-6,&-9+c-4+A-$+(,n*h,X*J,<)~(P!*n(D*H(G*'(Q)e(a)K(x)6)9)()[(z*&(w*Q(|+8)2+u)L,O)m-#*:-H*f-d+;-u+l-{,7"
        t .= "-x,X-n,v-^-5-G-I-+-X,d-a,>-d+n-_+,-N*J-4)p,n)A,F(w+t([+D(J *v))+9)-+U)8+q)J,/)c,E*%,X*H,f*o,n+=,q+i,n,7,e,X,V,t,"
        t .= "A-,,(-8+d-<+G-8+*--*j,v*P,]*:,?*(+w)t+P)l+')i*V)l*-)u)g*))L*>)9*W)-!(F&9)u-o*Y-o*S-/*V-/*|-L+K-e+v-u,H-{,p-v-7-g"
        t .= "-S-M-h-+-u,Z-y,&-s+=-c*Z-I)|-()J,\(|,/(^+j(O+J(G+)(D*~(I*@(X*%(n)j)/)h)/)V'})7&9 +&))+I).+k)>,0)W,L)w,d*D,v*p-&+"
        t .= "D-*+v-',A,z,~,m,x,[--,E-8,,-;+c-6+=-&*p,h*L,F)y)o*3)O*L)9*f)-!+~&9,&'},D)>,B)>+v(w+L(\*z(J*M(D*%(I)^(X)B(r)-)9({"
        t .= ")e(w*>(|+')2+e)L,C)m,u*:-C*f-a++-p+K-x+m-{,7-v,X-g,s-P-,-2-0-2-C-o.&-o,R&9 *i))+4)/+[)@,&)],L*+,x,N,b,o,J-*,0-7+"
        t .= "p-;+M-6++-&*f,h*J,H*2+{){+O)o*{)k*J)n*$)v)_*()G*;)7*P),!(o(P)u-o*Y-o*N,m*R,m*q-;+:-]+T-m+p-x,2-{,J-y,~-r,E-.,2-4"
        t .= "+v-6+^-3+E-(+,,r*n,Y*W,;*B+r)~(P!*=(D)x(G)X(P)9(^(w(q(_),(L)E(|)k):)O)X)8)y))*C)$*^)'*v).+1);+A)L+L)_+O)u+J*2+;*"
        t .= "H+)*V*j*g*I*z)z+:)Y+X)J+n)@,+)=,E)C,m)S-5)m-S*2-i*Y-v+(-{+T-w+{-i,C-T,a-9,3,l+y-#+a-2+F-<+'-?*j-=*U-5*D-)*6,t*.,"
        t .= "b*+,N*.,;*7,+*F+x+&+S+K+=+i+',#*n,1*X,:*@,=*$,:)b,2)H,%)0+d(m+?(V*n(I!*S(D*-(G)j(R)T(d)F(z)=)9):)U)<)q)?*0)x-1)1"
        t .= "-1)<-j*--o*Q/?+7/?*w-o,<-o,0-1*i-1*0*,*-)c*0)I*;)6*N)+*k)'++),+C)6+T(Z+B(S+-(L*o(F!*E(D){(H)^(S)H(e)9(})0)@)-)b)"
        t .= "/*()5*J)s-o*e-o*(*T*$*C)}*4){)v*#)[*,)F*:)7*N).*h)++,)0+M)@+f)Q,&)g,B*(-,-o-x-o,r(P,3(P,;)?,7)?+i(y+@(^*p(J!)w(P"
        t .= ")0-o)|-o*E*g*L)y*S)1*W)1*z)y+D*g,x-o-j-o*x(P!)^(P);-o*,-o*<*b*>)y*?)5*C)5*~)y*}*b,G-o-7-o-H*b-K)y-M)5-Q)5-l)y..*"
        t .= "b/R-o0?-o-s(P,o(P,a+I,~,5,^,},Z,},<,5+z+I*_(P!($(P*H+A)H-o*;-o*e,^*t,4+'+g+++g+J,4+i,^,c-o-[-o+I+0,Q(P+](P+1)g*|"
        t .= "*9*i*f*e*f*D*:){)h(x(P!(J&5(>&6(0&8'm&C(+&|(=&u(O&s(g&v)#'&)9'7)X'Z)s(,**(O)2-o*#-o*I*o*R*(*Y)9*])9+%*'+J*o,{-o-"
        t .= "l-o*_('*E'U*('-)d&e)B&K(v&:!(F(P(N(|,%-1)Y-1)f-o-7-o-/-B)X)3,E)3,9(P!)|&n)~&p)J&v)9'&)-'5)&'J)$'c)&(&)-(I)?)9)S*"
        t .= "')Y*F)[*_)X*s)M++)A+4).+:(p+<({+n)?+q)V+z)g,-)t,>*',b*6-e*=.9*F.k*R/?*~/b*r/{+/0/+L09+q0<,D0<,:/j+{/j+c/g+P/~+B/"
        t .= "S+7/A+./)+'.g*t-i*d,i*X,>*F+x*/+a)k+T)k+P*$+F*2+9*:+'*<*n*:*Q*4*0)})?)k(P)e(1)c'q)f'[)o'L*$'C*?'@*W'@*M&n!)T%g)T"
        t .= "0f*-0f*-%g!'w&n(%'@(?'@(W'B(j'J(x'V)('h)1($)8(B)G)?)V*@)c*l)t+2*0+I*O+V*O+Z*:+d*,+q*%,(*#,<*%,X*+,z*=-j*O.X*U.x*"
        t .= "W/8*T/O*L/^*</g)|/j)c/j)m0<*>0<*Z0:*q03+'0(+3/t+:/~+</G+:/)+3.a*|-p*h-'*b,b*~,I*c,6*n,$*z+v+2+p+K+n+@+<*|+9*d+0*"
        t .= "S+#*F*m*9*H**)E*$(p)u(=)i'j)Z'G)G'/)1&z(n&q(J&n!,0+C+q+F+Y+P+/+n*c,1*P,;*<,>*',:)o,0)^+x)M+\(}+x)3,9)F,P)[,a)z,q"
        t .= "*>,v*X,s*p,i+?,K+f,-+y,#,2+{,G,$,Z,.,l,A,|,]-L,A-1+t,n+Y,O+H!)^)|)6*J*o,/)6-o)^.<+<,W,u.<-C-o+d,/-C*J,u)|+<+b"
    } else if (font = "SI") {
        t .= "!)b*n*P/r+~/r+H._*O*n )](D)E(H)1(V)%(i(|)')')F)9)b)J)q)])z)t)}*1)y*D)k*P)W*T)>*N(z*=(^*,(P)t(G!)q,n*,._*=/r+L/r+"
        t .= "4._*^,n +|,n,7._,H/r-W/r-?._,i,n!(t(P)W*^(e*^(v+L)m+L*;,u)H,u)Z-c*R-c+//]+r/]+:-c,O-c-,/]-o/]-7-c.)-c-r,u,{,u,R+"
        t .= "L-E+L-4*^,;*^+X(P*q(P+T*^*>*^)[(P *U+L+k+L,9,u+#,u!*$'=*9(I)j(W)C(l(z)+([)J)C*1)])p){)W*D)F*l)@+/)C+H)L+])[+m)n+"
        t .= "w**+z*E+u*h+e+++M+F+1+_*N,4*2,N)v,l)f-4)a-^)g.3)w.^*8/'*]/D+-/W+~/~+s0h,b0h,N/Z,p/M-4/;-Q/#-j.b-%.%,k.>,Q.S,4.~+"
        t .= "q.e+W.b+A.[+/.N*{.<*s.(*p-k*u-L+*-2+A,v+],_,@,0,\+o,t+N-%+5-,*t-.*T-+*2-$)m,r)O,U)),0(e+m(U+L(K+'(E*n'=!*V+A*2+F"
        t .= ")m+T)S+m)>,1)2,W).-')4-g)E.I)V.n)k/3**/N*H/c*i/o+3/s+X/n+w/~,7/G,K/(,W.],[.2,U-M,D,k,3,F+y,&+_+f+A+Q*{+E *\,(*p,"
        t .= "++',4+7,C+K,b+[-/+d-[+g./+d.T+Y.r+O/%+@/.+-/1*t/.*b/%*R.q*>.R*..+*%-Y)}-**%,~*0,B*:,4*I,+ *$(D/</s0#/s*f(D .x(D."
        t .= "T(I.4(W-u(p-~)4-T)Z-P**-V*j-g+L-x+q.2,6.L,Q.j,f/0,r/U,v/z,q0>,c0Y,J0m,+0y+~0}+50w*P0f)n0U)I0@))0&(i/c(T/B(H /#)+"
        t .= "/7)./I)7/Y)F/m)e/}*20+*^0.+20++W/{+u/q,(/b,1/O,4/;,1/),(.t+t.~+U.P+..G*\.D*-.G)c.R)E.\)7.k).!+4-e+7-C+>,{+l->,8-"
        t .= "],L-t,X.3,\.P,Y.b,R.r,D.|,1/$+u.{+~.q+N._+@.G+7.+ *X(D*&(I)V(W)3(p(t)5(d)[(_*,(b*N(i*n(v+/)4+S)U+s)z,4*G,M*9-+*4"
        t .= "-a*7.)*?.J*N.i*k/5+6/S+S/b+r/j,8/m,\/i,z/^-7/L-H/4-S.r-V.Q-S.1-J-n-<-S,y-/,T,j+Z,1+q+b,2+9,P*n,q*J-9*t-W+E-q+u.."
        t .= ",L/5,L.p+h.L++.%*L-S)p-m)_.,)Q.E)F.[)>.0(D-_(S-4(i,e),,9(k+e(V+2(H )l*8)o){)w)e**)S*<)F*R)>*l);+7)?+])M,))c+V*=+"
        t .= ".*v*f+Y*D+>*)*|)r*\!)q,n*,._*=/r+L/r+4._*^,n!)k&T)U'=)C(0)5)')1)y)4*j)=+W)M,A)b-))|-i*A.N*{/P+e0T,I03+c/2+/./*b-"
        t .= "+*E,&*4*y*.)p*/)C*2(n*?'i*I'<*V&p!(h&T(*&v(j'w)C(z)k*#*-+)*>,0*D-9*@.<*4/A**/m)x09*b0T*x/k+0.y+=.'+A-0+>,?+5+R+&"
        t .= "*h*l*%*R)?*2([)R'X!*H,s)y-?*f.B)f.v*$/O+//.+L0A,+0=,#/'-4/5-=.X,-.5,S-*+z,g+A-g!*t)X*t+c)%+c)%,U*v,U*v.]+k.]+k,U"
        t .= "-a,U-a+c+j+c+j)X!(@&V(3'8(T'E(o'U)+'g)C(,)Q(N)7(R(}(^(o(q(j)/(o)K)$)e)4)r)G)z)])})r){*()s*6)g*D)M*H)+*B(P*1'{)o'"
        t .= "O)I')(v&i!(r*o)'+c+T+c+C*o!)G(D)/(H(w(V(k(i(g)'(m)F)#)b)5)q)H)z)_)})w)y*.)k*:)W*>)>*8(z*((^)r(P)^(G!'e&f,00>,z0>"
        t .= "(R&f!*k(D*F(H*&(S)d(e)K)%)7)E)))k({*;(x*l(z+P)',1)3,h)D-A)Y-o)q.=*1.a*N/$*n/;+3/M+U/W+w/[,@/W,~/L,}/9-;.z-N.Y-]."
        t .= "3-e-b-h-1-f,M-^+m-Q+5-A*]--*/,p)a,V)>,9({+u(d+T(R+2(H *q)=+,)@+@)J+U)[+p*#,.*Q,C+,,R+i,],P,~-9,^-~,X.&,N.@,?.S,,"
        t .= "._+p.c+Z.~+F.U+1.D*q-|*X-M*C,r*4,4*)+M*&*d*(*>*.)y*9)_*H)L*Z)A!(f(P(x)L*I)L+E.3*-.3*;.w*g/%+3/0+W/>+w/O,m/O+Y)L,"
        t .= "y)L,h(P!(D(P(P)3)>)q*$*M*^+$+4+Q+]+|+},H,:,o,H-:,M-a,J-y,C.4,6.F,%.U+i.]+N.~+1.\*o.Q*R.?*4.')Z.g*,/.*Y/G+,/V+[/["
        t .= ",)/X,L/P,l/A-+/--F.g-V.@-[-m-W-A-L,s-9,K,y,$,X+V,0+-+\*[+'***F)P-))P,s(P!*\(D*4(G)i(Q)C(b(|(x(^)9(D)Y)-*6)I)r)i)"
        t .= "W*4)F*\)@+&)C+G)N+a)_+v)v,'*5,+*T,'*q+v+.+a+C+K+O+.+X*c+]*6+_*F,R*s,T+>,Z+],c+v,o,/-#,=-3,J-N,N-j,L.&,D.9,8.J,&."
        t .= "V+k.^+P.~++.[*a.L*:.3)~.y*2/:*~/M+3/W+c/[,;/W,g/I-0/3-K.o-[.K-~-|-\-U-Q-2->,n-#,S,Z,=,-,+,-,',M+s,g+a,|+K-/+3-8*"
        t .= "r-;*U-8*.--)e,w)E,~)),C(n+}(\+W(N+-(G!,D(P+=(P+^*?(\*?(j+.,G/O-h/O,v+8-i+8-X*?,e*? *#+8+n+8,1,t,A-[,Q.D,M.D,&-g+"
        t .= "Y-1!*_(D*7(G)l(Q)I(b))(x(h)8(N)X)8*5)Q)q)o)W**)J*D)C*b)@+*)D+K)Q+g)g+}*),0*M,5*v,2+;,)+V+u+j+a+x+H,&++,)*l,'*V+}"
        t .= "*?+s)}+e)S,,*G/O-w/O-e.P+7.P*g,j+-,v+T,z,&,u,N,g,q,P-+,8-:+v-C+T-F+--B*W-6*+-#)^,d)<,E(z+}(b+V(R+.(G!*1*c*4*=*<)"
        t .= "x*J)]*])J*t)>+3):+S)?+n)P,))i,:*,,D*M,H*o,F+1,>+J,2+_+|+n+g+w+N+z+5+v*s+k*^+_*H+L*2+4*1*z +-(D*d(G*C(P*%(~)f(u)P"
        t .= ")4)?)S)2)v)+*A)(*k),+c):,U)P-?)n-|*7.U*b/#++/<+R/M+{/X,K/[,n/X-2/O-M/A-n/%.+.b-@.)-/.@,w.Q,~.\,D._,$.[+a.P+D.<+)"
        t .= "-}*l-[*W-2*G,^*;,)*\,F+%,Z+J,g+i,k,9,f,_,X-$,A-7,*-E+h-M+G-P*{-M*S-D*,-4)b,z)@,~)#,B(f+{(S+U(H!)c(P*')c*J*m*s+o+"
        t .= "I,j,(-_,n.P)Y.P)k/O.C/O.5.f-S.),z-G,P,d,,,'+i+C+Q*^+4)Y*w(P!+#(D*P(H*#(V)U(l)3)1)#)K(t)j(q*3(v*^)*+*)A+K)_+h*&,$"
        t .= "*L,7*L,;*3,X)|,v)q-;)m-_)p.()y.H*..d*B.}*Z/6*v/F+K/V,$/[,M/W,t/K-=/8-Y.v-f._-n.C-q.#-m-W-b-4-P,p-*,I,T,(,T,$,s+e"
        t .= "-3+E-B++-K*j-N*J-K*%-@)_-/)A,s)',X(l,8([+](J +{,G,=,~,X-#,e-:,m-S,p-o,n.,,f.A,Z.R,I._,4.f+w.i+_.f+H.^+3.P+#.=*t."
        t .= "%*q-d*t-I*}-2+1,z+P,~ +*)5+H)8+d)A+})Q,5)g,B*',F*G,B*d,4*|+{+6+a+J+A+]*z+q*U+V*6+6*'*y)y*])v*>)y)}*()e*9)Q*O)A*h"
        t .= ")8!*@-0*B,n*J,U*V,@*f,1*{,(+9,%+R,)+o,4,*,A,@,T,V,m,W-',W-<,T-b,L.',>.B,+.U+o.a+U.e+6.~*v.O*_.6*N-s*D-R *<(D)t(G"
        t .= ")U(P);(^(u(z(])=)G)v)X)~)l)O*()D*C)@*c)D+&)P+C)c+^*$+w*F,0*n,@+B,M+w,-+Y+c+E+>+8*y+4*N+9*(+G)c+_)P+v)C,8);,Y)8-$"
        t .= ");-L)D-s)T.=)i._*(.|*F/9*h/L+2/W+Z/[,$/X,E/O,c/?,}/*-8.k-I.L-V.)-]-^-~-4-],P-V+p-I+8-8*~,}*1,d)c,F)?,&(|+](d+6(R"
        t .= "*h(H!*(,7)k,;)X,H)L,\)H,u)N-9)_-U)q-d*)-m*@-p*X-k*j-^*v-J*z-1*t,m*d,R*S,C*?,: )G(D)/(H(w(V(k(i(g)'(m)F)#)b)5)q)H"
        t .= ")z)_)})w)y*.)k*:)W*>)>*8(z*((^)r(P)^(G!*(,7)k,;)X,H)L,\)H,u)N-9)_-U)q-d*)-m*@-p*X-k*j-^*v-J*z-1*t,m*d,R*S,C*?,: "
        t .= "(@&V(3'8(T'E(o'U)+'g)C(,)Q(N)7(R(}(^(o(q(j)/(o)K)$)e)4)r)G)z)])})r){*()s*6)g*D)M*H)+*B(P*1'{)o'O)I')(v&i!-a)n)#+"
        t .= "c)#,U-a.J-a-L+\,a*8,1*8,-+\+Y-a*n!)%,w)%-i-a-i-a,w )%*N)%+@-a+@-a*N!)%)n)%*n+*+Y,N,-,N,1+*,a)%-L)%.J-c,U-c+c!*+*"
        t .= "s*3+F*C+m*Y,3*r,P+M-'+f-?+z-W,,-s,1.6,,.U+x.m+~.|+A/&+)/#*m.u*W.g*B.T)e/7*,/T*S/j*}/x+N/}+}/y,K/l,l/W-+/:-:.q-?."
        t .= "G-:-u---P,r-0,X,n+z,8+_+x+G+Z+5+8+,*k *1(D)t(H)a(V)U(i)Q)')W)F)h)b)y)q*2)z*I)}*a)y*t)k+$)W+()>*}(z*l(^*\(P*H(G!,"
        t .= "R&d+t&h+>&t*g'.*:'K)n'o)M(@)5(u)&)U(|*=)%+&)1+g)E,J)a-(*'-\*N.0*z.Y+O.{,(/=,^/Q-;/^-u/b.Y/^/6/P/h/:08.w0[.S0x.)1"
        t .= "1-U1=,|1A,E1>+~13+'0|*P0e*&0J)^0*)C/b)0/=)$.q({.P)%.4)3-y)K-m)k-j)k-S)Q-7)<,t).,T)),5)-+t):+[)O+G)k+;*2+7*Z+;+,+"
        t .= "G+X+Y,&+q,J,4,j,V-',{-6-H-;-e-6-|-%.4,e.6,e.E-3/--3.V*i.R*N.R*7.V*$.~)p.p)h/*)e/>)h/R)q/g*$/z*800*R0?*r0K+;0R+e0"
        t .= "T,90Q,e0I-30;-Z0'-}/g.@/F.Y.x.l.H.w-k.{-?.x,o.m,D.\+v.D+O.'++-_*e-8*I,g*2,7){+_)q+()m*J)q)m)});*6(k*P(F*p((+9'k+"
        t .= "a'[,/'P,['M-,'Q-W'].$'p.B'4-f&w-/&i ,i)o,|)r-4)|-G*2-[*K-},*-r,<-f,H-Y,N-J,P-4,M,{,D,h,6,P+t,>+Q,2++,.*b,2*@,>*("
        t .= ",Q)t!+0,Q*Z+I,K+I,D,Q,>-Z,8.f,4.f+a-[ 'q(P+c/a--/a-s(P,^(P,Q*R*2*R)2(P!(p(P*</a,B/a-#/]-V/Q.&/=.?/(.Q.j.[.L._.)."
        t .= "Z-].L-:.5,v-s,]-P,I-*,<-),8-J,--f+z-}+g.4+P.>+4.B*n.>*?.2)r-x)O-])3-;(w,p(f,D(Z+p(R+>(P *q,~+f,~,<,c,c,n-&-#-;-:"
        t .= "-H-T-L-s-I./-?.C-..S,q._,R.f,,.h+=.h *6)I+>)I+p)L,?)V,b)g,|*$-0*C-5*i-1+*-'+B,p+U,W+c,7+l+l+o*b+o!+h(D+8(H*h(S*B"
        t .= "(e)|)#)~)B)K)g);*7)1*g).+@)1+u)9,N)G-%)Z-T)r.$*4.L*T.p*y/3+E/L+q/^,C/i,t/m-=/j-^/a-{/Q.G/2.e.d-v.+-b.F-K.Z-1.g,n"
        t .= ".k,N.h,/._+m.P+G.2+%-e*f-6*R,]*E,&*A+H*E*p*Q*C*e)y*z)c+9)S+X)I+})F,D)J,d)U-')f-D)|-s)7-N(v,|(\,[(O,5(G!(p(P*</a+"
        t .= "f/a,L/]-)/Q-Y/<.'.z.G.V.^.*.k-R.p,r.k,#.\+7.D*S.#)w-T)J-#)%,F(e+b(U*x(P *7)L*v)L+J)P+u)\,B)p,d*1-&*S-=*}-O+R-Z,."
        t .= "-],k-Z-9-Q-\-C-{-/.8,f.Q,;.~+c.e+;.e!(p(P*</a.G/a.5.a+:.a*r,g-D,g-2+g*a+g*7)P-:)P-((P!(p(P*</a.G/a.5.a+:.a*o,V-A"
        t .= ",V-/+V*^+V*&(P!+r(D+:(I*c(V*9(m)o)1)S)Y)>*,)2*~).+@)1+u)9,N)G-%)[-T)s.%*5.M*V.p*{/3+I/L+v/^,K/i-#/m-J/j-l/a.0/Q."
        t .= "W/2.u.d.+.+-q.F-Z.Z->.g,x.k,V.h,6._+s.P+J.2+'-e*g-6*R,]*E,&*A+H*E*p*Q*D*f)y*{)b+;)R+])H,))E,D)G,\)N,r)X-))d-I+H,"
        t .= "++H,<,E._,E.$),-W(l-)(W,P(I!(p(P*</a+M/a*r,i-d,i.>/a/O/a.'(P,q(P-R+f*~+f*&(P!(p(P*</a+M/a*&(P!*B(D)x(G)U(P)6(_(u"
        t .= "(s(^)0(K)M)4*1)E)p)])Y){)K*B)F*^)J*v)U+/)g+@*&+N*F+X*m,U/a-f/a,e*\,V*%,?)O,+)2+n(t+S(~+3(P*j(G!(p(P*</a+M/a*m,J*"
        t .= "q,J.#/a/?/a,_,n.<(P-'(P+j,**O*h*&(P!(p(P*</a+M/a*8)P-,)P,u(P!(p(P*</a+Y/a,2,+,E*c,I*c-/,+/-/a0I/a.|(P-q(P.W+y.b,"
        t .= "O.p-+/#-~/1.5/..5.9,W,B)5+k)5+5,W*{.5*w.5*r-_*l-)*d,O*\+y)x(P!(p(P*</a+K/a,p+R-;){-?){-E*T-K+3-R+m-\,I.</a/I/a-|"
        t .= "(P,n(P+J,^+$.7*{.7*n-$*f,F*\+k)|(P!+e(D+1(I*^(V*5(n)n)3)R)[)?*/)3*e)/+F)2+{):,S)H-))f-n*2.P*R.r*t/5+?/M+h/_,8/i,"
        t .= "d/m-=/h-l/[.9/C.\/#.w.V//.'/;-L/?,k/<,6/4+^/&+-.c*C.<)a-w)?-U(|-/(d,b(R,7(H +k)F,-)I,H)Q,b)_-+)}-I*I-c*w-w+O.(,+"
        t .= ".,,c.(->-x-l-f.8-S.N-=.^,}.h,^.k,B.h,'.~+h.R+D.4+%-h*f-:*S,b*G,+*C+N*G*s*Q*E*d)y*v)c+1)S+L)I!(p(P*</a,J/a-*/]-_/"
        t .= "Q-}/C.;/1.P.v._.[.h.:.k-p.g-;.Z,h.D,@.'+{-_+a-5+M,b+?,0+7+V+4*V+4*&(P *h,/+_,/,9,3,e,?--,R-G,n-V-6-[-a-W.$-L.=-:"
        t .= ".O,|.\,\.c,6.f+;.f!+k)C,-)F,H)N,b)\-+)z-I*F-c*t-w+M.(,).,,c.(->-x-l-f.8-S.N-=.^,}.h,^.k,B.h,'.~+h.R+D.4+%-h*f-:*"
        t .= "S,b*G,+*C+N*G*q*Q*A*d)v*v)~+1)P+L)F -~&]-&&b,M&o+z'++S'K+3'u*v(N*G(b)z)&)Z)O)B*&)4*~)/+F)2+{):,S)H-))f-n*2.P*R.r"
        t .= "*t/5+?/M+h/_,8/i,d/m-=/h-l/[.9/C.\/#.w.V//.'/;-L/?,k/:+}/)+7.k*P.H)q-y)@-G(s-#(_,X(P,0(G,@(0,S'y,l'k-:'^-g'Z.,'\"
        t .= ".H'b.N&j.*&~!(p(P*</a,G/a-'/]-[/Q-y/D.7/3.L.y.[._.d.@.g-w.d-L.Z-%.J,].4,@-j+y-?+~,j+N-{(P,c(P+_+A*Y+A*&(P *k,<+c"
        t .= ",<,;,@,e,L-+,a-D,|-R-B-W-h-S.)-I.@-7.Q,x.],Y.d,2.f+;.f!+)(D*Y(G*0(Q)c(~)>(w(w):(X)~)K*A)k)x*5)]*_)K+2)E+R)H+n)Q,"
        t .= "+)_,=)s,H*0,L*M,G*i,6+%+x+:+X+P*n+z*G,<*',^)r,z)i-?)f-c)i.*)s.J*(.h*=/)*W/@*v/S+=/a+b/j,./m,T/j,x/a-?/S-m/4.8.h-"
        t .= "N.)-3.C,p.X,O.f,(.k+f.h+M._+9.P++.=*}.)*z-n+%-R+6-;+Q-&+r,k,],A-+,#-I+]-V+C-^+$-a*\-^*7-T)o-C)N-,)1,l(s,J(_,%(P+"
        t .= "V(G!*7(P+L.~)M.~)_/a.n/a.\.~,].~+H(P!+h(D+5(G*d(R*>(b)z(z)a)=)P)c)E*4)B*g)F+<)N+o*9/a+J/a*\+_*U+7*S*m*V*F*_*&*n)"
        t .= "g+*)U+G)J+l)F,2)K,P)Y,k)p,}*.-1*M->*t-I+G.</a/K/a.W+G.F*^.1*$-r)P-T)*-1(i,f(T,<(H!*$(P)E/a*Z/a*p+w*v*h*{)X+$)X+U"
        t .= "*h,*+w-s/a/2/a+K(P!)K(P)[/a*n/a*_+}*X*n*P)_*T)_+&*n+R+}-1/a.3/a.9+}.6)_.:)_.a*n/-+}0P/a1]/a.h(P-;(P-9,H-9,l-;-7-"
        t .= "?.+-;.+,y-9,Y,H*v(P!(,(P*m,6)_/a*{/a+L.$+X-Q+e,x+i,x,0-Q,N.&-V/a.n/a,:,0-Q(P,5(P+~*=+R*o+C+I+@+I*w*n*V*:)D(P!*$("
        t .= "P*U+5)G/a*[/a+%-k+3-#+A,6+E,6,?-l-O/a.h/a+f+5+5(P!(M(P([)6,u.a)p.a*'/a.R/a.E.{*.)P-O)P-<(P!(R&n*H0<,K0<,A/\+2/\)"
        t .= "T'N*b'N*U&n!*P&f)K0>*70>+=&f!()&n(6'N)C'N*}/\)o/\)z0<,#0<*-&n!)C+V*{/q+u/q-S+V,V+V+z-<+M.g+J.g*x-<*A+V!(&'((4'h-"
        t .= "5'h-('(!,R.g*y0Y+z1C-9/@!*I(D)|(I)Z(Y)>(r)));(w)g(s*A(x++).+j)H,H)i,z*6-G*b-f+(-t+H-}+j.%,2-{,R-m,l-X-%-;-'-;-<-"
        t .= "t.7-t-0(P,3(P,8)9,5)9+l(t+C(Z*s(J *u)A+:)F+[)U+|)n,@*9,h,G,V,b,B,u,,-%+p-(+U-$+;,u+#,c*\,>*B+i*2+1*,*P*.*/*5)o*@"
        t .= ")[*N)M*~)D!+4(D*l(I*N(W*4(m){).)y).)d(P(f(P*>0:+N0:++.B*n-?*p-?+9-Y+_-m,,-{,T.%,|-{-C-l-_-R-t-/.&,].*,(.$+?-o*Z-"
        t .= "U)|-4)K,h(},;(^+v(P+V(G +-)A+H)E+c)O+{)a,7)y,K*:,\*\,l+8,r+u,p,:,i,U,^,i,O,w,=-%,(-(+e-$+E,r+$,[*a,<*7)}*H)b*\)O"
        t .= "*r)E!*v(D*O(G*,(Q)g(b)K(x)4):)#)](t*)(q*V(w+;)-+v)G,Q)j-%*9-K*i-h+C-z+z.%,I-{,l-n-.-[-E-D,d,^,S,o,B,{,/-'+s-)+V-"
        t .= "&+;,v*|,f*[,B*@+o*/+9*)*Z*,*8*4)v*B)_*U)N*n)C+1)@+L)C+e)K,3)f,a(},B(i+y(V+O(I!*I(D)|(I)Z(Y)>(r)));(w)g(s*A(x++)."
        t .= "+j)H,H)i,z*6-G*b-f+(-t+H-}+j.%,1-{,O-n,h-Y,{-?-#-?-1.B-S0:.c0:-0(P,3(P,8)9,5)9+l(t+C(Z*s(J *u)A+:)F+[)U+{)n,@*9,"
        t .= "h,G,V,b,B,u,,-%+p-(+U-$+;,u+#,c*\,>*B+i*2+1*,*P*.*/*5)o*@)[*N)M*~)D!+%(D*V(G*0(R)j(c)M(z)5)>)$)a(t*/(q*^(t+0({+Y"
        t .= ")-,%)I,Y)l-+*:-O*h-j+<-{+l.%,4-},S-u,l-h-.-L-C-'-N,V-R,&-P+c-K+E-D+,->*v*#*v)|*U*%*8*,){*@)^*Z)K*y)?+A);+[)>+v)G"
        t .= ",4)T,J)b,r(x,Q(d,*(T+W(H *,+_,O+_,R+s,T,-,P,O,B,l,4,|+z-*+_--+B-)+&,x*f,e*N,K*:,*!(x(P)n,z)/,z)?-o*%-t*0.R*=/&*P"
        t .= "/O*j/q+.01+U0A,'0F,B0D,[0?--0-,d/<,N/F,1/K+q/F+[/7+K.x+@.U+4-t,6-t,%,z*},z*-(P!*H&3)u&8)G&F(w&[(N&w)#'e)@'P)~'>*"
        t .= "''2*L'.*m'1+/'<+I'M+]'d+m(&+x(H,6)L+m),+E(n*w(_*L(Z*%(_)^(m)A)+)/)C(})a(v*)(s*Q(x+7)-+s)G,N)g-#*3-J*_-g+3-z+d.%,"
        t .= "+-{,J-m,e-X,x-;,{-;-5-t.1-t-((I,v't,d'K,M'(,1&f+k&P+E&@*v&6 *s)X+7)\+X)i+y*%,<*G,a,G,O,b,;,u,&-%+j-(+P-%+7,v*z,e"
        t .= "*Z,B*B+q*1+=*,*_*.*A*5*)*@)q*N)c*_)[!(f(P*>0:+N0:+#-{*k-4*o-4+;-Q+b-j,0-{,[.%-%-|-C-r-Y-_-h-G-q-(-t,_-s,>-l+u-.("
        t .= "P+y(P,Z+g,~,),b,@,^,\,R,o,?,{,$-$+e,z+H,m+(,V*^,3)w(P!(f(P)n-t+#-t)w(P *a.p*J.t*6/#*(/5*#/M*(/h*80$*P03*k08+'04+"
        t .= ";0*+I/s+N/[+I/?+9/)*}.u!(&&8'U&='+&L'M'?'b'6'y'3(6'8(H'H(U'b(~(,)o-t+$-t)p(*)c'W)Q'/);&h)%&S(g&D(I&; *^.p*G.t*3/"
        t .= "#*%/5){/M*%/h*60$*M03*h08+$04+80*+F/s+K/[+F/?+6/)*z.u!(f(P*>0:+N0:*P+E*T+E,w-t.9-t,)+X-C(P,2(P+9*t*4)n)w(P!)p(D)"
        t .= "V(F)A(N)1(Z(}(s(x)9(z)Q)$)m*>0:+N0:*3)h*2)]*1)U*3)I*9)B*B)@*J)A*T)C*R(N*8(G!(f(P)n-t*j-t*f-/*j-/+5-N+]-h,*-z,R.%"
        t .= ",t-}-5-u-I-g-]-I-i-%.:-J.e-g/4-z/].%0'-|0D-r0Z-_0j-G0s-(0v,_0t,>0n+u00(P.z(P/[+g/a,)/c,@/_,\/T,o/A,{/'-$.l,z.Q,m"
        t .= ".1,V-h,3-%(P+p(P,P+g,V,),X,@,T,\,I,o,7,{+x-$+b,z+G,m+&,V*^,3)w(P!(f(P)n-t*j-t*f-/*j-/+6-N+_-h,.-z,[.%-%-|-C-r-Y-"
        t .= "_-h-G-q-(-t,_-s,>-l+u-.(P+y(P,Z+g,~,),b,@,^,\,R,o,?,{,$-$+e,z+H,m+(,V*^,3)w(P!*s(D*L(G*)(R)e(c)I(z)3)=)$)_(u*+(r"
        t .= "*V(u+)(|+T).+{)I,V)l-)*:-N*h-i+=-z+o.%,;-},_-s-#-b-?-J-U---d,f-n,?-q+n-n+A-g*q-Z*I-?)n,w)@,N(v+{(Z+J(J +$)@+>)C+"
        t .= "V)M+m)^,2*&,J*T,Z+/,_+k,],2,U,O,I,f,8,w,#-&+d-)+K-&+2,w*v,f*V,C*>+q*-+;*(*Z***8*2)v*>)_*O)N*e)C!(?&D)n-t*j-t*h-8"
        t .= "*k-8+5-T+\-k,*-{,T.%,|-{-C-k-_-Q-t-..&,].*,(.$+?-o*Z-U)|-4)K,h(},;(^+v(P+V(G+4(D*n(H*P(V*7(j)}))){)))k'{)O&D +-)"
        t .= "A+H)E+c)O+{)a,7)y,K*:,\*\,l+8,r+u,p,:,i,U,^,i,O,w,=-%,(-(+e-$+E,r+$,[*a,<*7){*H)~*\)O*r)D!+S&D+q'{,8):,6):+l(t+C"
        t .= "(Z*s(J*I(D)|(I)Z(Y)>(r)));(w)g(s*A(x++).+j)H,H)i,z*6-G*b-f+(-t+H-}+j.%,2-{,R-m,l-X-%-;-'-;-<-t.7-t,d&D *u)A+:)F+"
        t .= "[)U+{)n,@*9,h,G,V,b,B,u,,-%+p-(+U-$+;,u+#,c*\,>*B+i*2+1*,*P*.*/*5)o*@)[*N)M*~)D!(f(P)n-t*j-t*b,p*f,p+*-?+O-a+i-r"
        t .= ",)-},F.%,a.#,w-w,S,t,>,z,%,|+i,y+R,p+;,~+%,K*j,/*V+h)w(P!*@(D)|(G)\(O)<(^(y(p(_),(J)G)/){)H)_)e)K*()=*H)9*i)=+))"
        t .= "K+8)X+@)g+C)y+>*4+.*F*x*S*~*b*B*s)u+2)U+Q)E+g);,&)8,B);,_)C,y)P-7)l-U*5-m*_-{+2.%+a-{,/-m,T-V,s-9,6,\+},n+g,}+M-"
        t .= ",+1-/*n-+*V,x*G,d*B,L*E,<*N,.*\+}+;+Z+j+=,1*z,A*c,J*I,M*+,J)h,B)L,4)3+p(o+I(X*u(I!*\(D*2(H)m(S)U(f)D)$):)A)7)a)9"
        t .= "*#)=*@)o,z)*,z):-o**-t*Q/B+P/B+6-t,Q-t,@,z+#,z*L*<*I)t*L)\*V)K*h)A+')>+?)B+U)K+i(Z+U(S+=(L*|(F!*>(D)t(H)V(S)@(e)"
        t .= "0)#)')A)$)e)&*,),*O)j-t*z-t*?*]*9*@*7*)*;)h*F)U*Y)I*t)E+3)J+P)X+o)p,7*6,y-t..-t-((P,,(P,0);,,);+a(w+9(\*i(J!)s(P"
        t .= ")0-t*@-t*Z+%*~*6*d)F*h)F+/*6+R+%,v-t.*-t+;(P!)Y(P)<-t*K-t*S+#*S*8*R)L*V)L*r*8+4+#,K-t-R-t-_+#-~*8-a)L-e)L.$*8.@+"
        t .= "#/R-t0[-t.9(P,o(P,f++,f+s,e,a,a,a,F+s,*++*{(P!(&(P*F+E)H-t*Z-t+#,n+0,D+=+w+A+w+^,D+z,n,c-t-{-t+l+-,p(P+](P+8)Y+)"
        t .= "***s*V*o*V*R*,*1)Z)?(P!(_&<(Q&=(@&A'{&N(B'A(T'9(f'7)*'=)H'P)c'm)y(7*-(U)3-t*C-t*b+2*f*j*j*D*n)U*r)U+9*D+\+2,{-t."
        t .= "--t+*(6*f'_*F'5*%&l)\&Q)3&A!(F(P(R)2+e,z)S,z)d-t-G-t-;-6*')J,X)J,G(P!*$&n)a&p)J&w)9'')-'8)%'M)#'g)%(+)+(L)=)9)P)"
        t .= "})V*?)X*V)U*j)J*})>+,)++2(m+5({+u)?+y)W,')h,4)y,N*',i*/-;*4-e*:.6*C.g*O/<*_/~*r/y+.0/+N09+t0<,P0<,C/\,-/\+s/Z+b/"
        t .= "S+U/H+K/8+C.}+=.b+/-i*{,m*s,M*h,2*Z+x*A+a){+T)z+P*5+G*D+9*N+&*Q*i*O*M*J*,*8)A*((V)}(8){'z*#'g**'Y*9'Q*Q'N*e'N*Y&"
        t .= "n!)Q%g)Q0f*;0f*;%g!(#&n(0'N(F'N(['P(l'W(y'a)('q)0(,)6(G)E)?)S*<)\*])f*x)s+2*2+I*S+V*T+Z*=+d*.+r*%,*)},A*$,]**,}*"
        t .= ":-i*L.S*Q.q*S//*P/C*I/Q*:/Y)}/\)i/\)u0<*O0<*m0:+*03+;0'+G/r+N/]+P/C+N/%+H.^+5-q+#-,*x,j*v,S*z,@+),.+5,$+H+x+a+u+"
        t .= "S+5+4+2*w+)*f*v*U*\*L*A*D)o*?)D*9(s*0(B*$'n)o'J)\'1)D&{)%&q(Z&n!,5+<+u+?+]+H+4+e*j,&*W,/*C,2*/,.)x,$)g+l)W+S(z+x"
        t .= ")3,<)H,U)^,g*%,x*G,}*b,z*z,q+H,T+m,8,%,/,9,,,M,0,_,:,p,M-%,f-],A-J+}-5+d,z+R,W+A!)k)u)5*P*h,/)5-h)k.C+C,e,v.C-Q-"
        t .= "h+y,/-Q*P,v)u+C+T"
    } else if (font = "BI") {
        t .= "!)h*|*N/q+|/q+_.N*g*| )i(D)L(I)5(X)'(p(})3)%)K)/)c)=)x)Q*.)i*9*)*=*F*8*\*(*k)j*p)M*m)5*d(x*U(c*A(R*)(H!)n,O*(.N*"
        t .= ":/q+f/q+J.N*l,O ,8,O,M.N,_/q.0/q-o.N-6,O!(r(P)S*V(b*V(w+T)n+T*7,m)F,m)\-k*S-k+./],$/]+I-k,R-k--/]-}/]-H-k.8-k.#,"
        t .= "m-,,m,c+T-T+T-?*V,G*V+f(P*p(P+Q*V*H*V)g(P *d+T+m+T,6,m+-,m!)|'=*6(K)g(X)?(m(v)-(V)M)O*E)h***+)m*L)]*q)W+/)Y+E)~+"
        t .= "V)k+c){+j*2+m*H+h*g+Y+'+B+?+&+U*E,**),E)m,d)^-,)Y-V)\-|)f.D)v.c*2/$*W/B+*/W+^/a+q0i,q0i,\/Y--/G-U/,-z.a-$-o,j.,,"
        t .= "R.>,6.K+u.O+V.J+?.<+/.&+*-f+/-K+?-3+U,w+q,b,R,2,n+r-)+Q-9++->*Y-;*2-1)i,|)I,f),,I(n,)([+_(N+5(F*{'=!*Y+A*5+F)o+U"
        t .= ")R+m)=,2)/,X)*-*)--W)5.')B.O)T.s)k/7**/Q*I/d*k/o+5/s+Z/n+{/_,</G,R/',_.\,d./,a-],Y-2,L,e,:,A,#+}+c+c+E+P+#+E *b,"
        t .= "8*z,=+3,N+E,h+R-1+Z-Y+].,+Z.M+Q.f+H.r+<.z+,.|*p.w*[.f*J.L*<.(*4-[*1--*4,g*=,N*L,= *'(D/:/s0//s*w(D /,(D.c(I.B(X."
        t .= "%(p-k)5-])[-X*--[*Z-c+*-p+R.'+v.>,:.X,T.w,g/>,r/c,v0-,q0N,b0j,J1%,*12+_17+214*~1,*50z)h0h)D0Q)%06(f/s(S/Q(H /5);"
        t .= "/M)@/a)Q/s)k0%*40-*\00+/0-+P0$+i/v+u/j+}/Z,$/C+z/.+i.x+O.j++.b*^._*0.b)j.k)Q.z)@!+C-b+E-F+K-'+s-@,:-[,K-o,U.+,X."
        t .= "D,T.Z,H.g,4.k+|.h+j._+Z.P+M.=+F.$ *b(D*8(G)o(O)O(])4(q(t)7(c)^(^*0(~*R(h*q(t+1)1+U)P+u)s,4*?,L*1-)*,-^*/.&*8.G*F"
        t .= ".e*f/2+3/Q+R/_+s/h,</k,d/g-*/[-E/G-X/,-c.h-g.C-d.$-\-b-N-H-1-%,i,a+r,*,-+c,F+A-$*~-C+,-_+U-v,%.0,S/Q,S/3+r.l+7.E"
        t .= "*Y-t*#.L)d.d)[.y)U.C(D-|(N-Y(\,q)',D(h+p(T+=(H *-*?*2)}*B)e*Q)Y*d)R*z)P+>)S+^)\+})j+B*T+'*z*k+F*R+0*>*t*1*[!)n,O"
        t .= "*(.N*:/q+f/q+J.N*l,O!)h&S)R'<)?(.)1)&)-)x)0*i)9+V)H,@)]-()w-i*<.M*w/Q+b0U,V0-+q/*+=.'*q-#*V+y*E*t*@)n*A)C*D(o*P'"
        t .= "m*Y'B*d&w!)#&S(/&{(o(#)H)&)o***/+/*@,4*E-:*A.:*6/;*-/g)|02*x0U+3/l+G.z+T.'+Y-1+V,@+M+S+>*h+)*&*j)?*J([)j'W!*G,R)"
        t .= "n-(*^./)Z.f)y/L+./*+N0B,:0<,2.}-I/0-S.E,@-z,f,k,%,F+C-I!*q)T*q+Y)%+Y)%,_*r,_*r.b+|.b+|,_-n,_-n+Y+z+Y+z)T!(C&K(5'"
        t .= ";(X'H(v'X)3'k)M(/)[(P)=(V)%(d(o(z(j)<(m)S(u)h)()|);*1)Q*:)l*=***:*>*2*N*$*Z)k*b)S*d)7*~(e*V(:*D'n**'J)f'+)A&l(r&"
        t .= "X!(q*g)++m+_+m+J*g!)S(D)7(I(|(X(m(p(h)3(k)K(t)c)()x);*.)T*9)o*=*1*8*G*(*U)j*Z)M*W)5*N(y*?(d*+(R)n(H!'f&f+n0>,n0>"
        t .= "(d&f!*s(D*N(H*,(R)i(e)N)#)8)C)()k(y*=(v*r(y+Z)&,=)3,v)E-M)Z-z)s.F*4.h*R/(*r/>+9/N+Z/W+|/Z,F/V,g/K-+/9-E.{-\.Z-k."
        t .= "3-u-_-x-*-u,B-m+_-~+'-N*O-9)},{)V,_)5,A(u+}(~+[(P+:(G *|)R+3)U+D)^+U)l+n*0,)*Z,<+1,J+k,S,O,V-8,T-\,O-x,F.2,:.@,+"
        t .= ".I+t.L+b.I+Q.@+?.2+'-m*l-C*Y,k*K,2*B+M*?*d*A*A*F*%*O)k*[)]*j)U!(c(P(y)c*F)c+9-v){-v*1.q*b.z+1/++U/;+x/N-(/N+t)c-"
        t .= "3)c,x(P!(C(P(R)C)9)z)v*Q*Q+$+&+O+N+x+n,C,+,h,9-2,>-W,9-v,*.4+v.?+c.G+L.I+2.F*t.;*Z.+*?-q)X.e*+/,*Z/E+-/U+]/Z,-/W"
        t .= ",R/N,s/@-5/+-K.m-[.P-e./-h-e-d-;-Z,n-H,H-0,#,m+Y,H+3+d*Q*v)h-<)h-&(P!*d(D*=(G)q(P)I(~)$(v(^)8(@)[)<*G)W*()w)k*?)"
        t .= "\*a)W+&)Z+B)b+Y)o+i*&+t*<+w*U+t*o+i+)+W+;+:+H*{+N*[+R*5+S*H,Y*q,[+9,_+U,f+u,v,.-/,9-G,=-~,8-|,).6+l.D+K.I+4.F*v."
        t .= ">*].2*A-{)Z.x*//:*^/M+3/W+d/Z,?/U,m/G-9/0-P.t-a.Z-k.=-n-w-k-Q-~-/-O,l-6,Q,n,;,A,(,A,$,~+q,y+^-1+I-?+0-G*p-J*T-F*"
        t .= ",-<)c-))C,l)(,O(m,,([+~(N+6(G!,Y(P+7(P+V*4(X*4(k+9,4/N-}/N-2+C-{+C-f*4,x*4 *=+C+k+C,&,Z,7-E,G.1,C.1+y-R+P,s!*g(D"
        t .= "*@(G)v(P)Q(~)/(u(j)7(M)[)H*F)b*(*$)k*E)\*j)W+,)[+G)e+_)w+s*4,#*Q,'*t,$+4+x+J+k+[+Z+g+D+o+++q*o+p*[+k*F+c*)+T)Q,#"
        t .= "*D/N../N-r.6+I.6+&,o+D,y+c,|,5,w,^,i-%,R-;,:-J+x-S+V-V+/-R*X-F*,-1)_,r)<,R(z,.(b+a(R+7(G!*K*c*M*B*U*'*a)l*q)\+))"
        t .= "R+>)O+Z)T+q)c,()y,4*:,<*X,?*t,;+=,.+W+{+c+j+k+U+m+@+j+'+~*h+M*L+/*K*v +7(D*l(G*I(Q**(~)i(v)R)5)?)U)2)y)**E)'*p),"
        t .= "+h)9,Y)P-C)o.$*:.V*f/$+>/B+u/T,U/Z,{/W-A/M-]/=-u/+.-.r.<.^-A-p-2.*,z.:,e.D,L.G,'.A+_.1+?-o+#-H*g,q*W,4*u,N+;,~+]"
        t .= ",l+z,p,J,l,o,^-5,H-H,0-V+o-^+M-a+%-^*X-T*1-E)g-/)D,p)&,P(g,-(T+a(H!)Y(P)y)_*@*f*h+c+=,Z+t-K,Y.6)S.6)j/N.R/N.A.S-"
        t .= "Y-k,|-(,P,?,,+U+j*k+S*&+0(P!+((D*U(H*&(U)W(k)4)/)#)J(s)i(p*2(u*\)'+')?+G)\+c)}+y*F,0*F,4*-,R)v,p)k-6)g-Z)j.#)t.D"
        t .= "*).~*>.y*X/3*v/D+N/U,)/Z,T/V-#/K-G/7-e.v-t.^-}.B.%-|-|-W-r-5-~,r-;,J,f,*,f,&-++g-E+E-S+,-Z*j-]*K-Y*&-O)~-=)A-%)'"
        t .= ",c(m,B([+e(J ,(,Q,?,g,S-&,a-E,f-h,b.*,U.@,G.K,5.R+z.T+\.O+B.?+5./+--v+*-_+--H+4-5+A-$+],h +2)H+W)N+w)_,-)r,8*.,;"
        t .= "*J,7*b,-*w+v+-+Q+G+#+b*a+K*J+/*9*h*4*B*:)}*L)a*])S*s)K!*W-**\,b*i,G*w,;+-,3+A,1+W,4+o,>,.,Q,J,o,K-',K-;,I-\,A-w,"
        t .= "6.2,&.B+n.L+X.O+<.J+%.;*n.%*b-e*Z-G *B(D)w(G)W(R):(a)#(t(j)-(Z)A)V*.)e)u)w)e*1)[*J)W*o)]+7)m+W*.+s*U,/+,,?+i+|+P"
        t .= "+Z+=+9+2*w+.*M+3*'+@)b+W)N+n)@,/)8,Q)5,y)8-G)B-n)Q.8)g.Z*&.x*F/7*j/J+5/V+_/Z,+/W,N/M,n/=-./(-E.h-W.I-d.%-l-Y-o-."
        t .= "-j,6-]+E-F*\-')z,])H,0(z+Y(\*}(J!*1,&)p,+)Y,:)K,R)F,p)I--)R-E)a-Z)u-k*2-v*M-z*j-u+%-e+3-L+8-/+5,r+,,[*x,F*d,4*L,"
        t .= "* )S(D)7(I(|(X(m(p(h)3(k)K(t)c)()x);*.)T*9)o*=*1*8*G*(*U)j*Z)M*W)5*N(y*?(d*+(R)n(H!*1,&)p,+)Y,:)K,R)F,p)I--)R-E)"
        t .= "a-Z)u-k*2-v*M-z*j-u+%-e+3-L+8-/+5,r+,,[*x,F*d,4*L,* (C&K(5';(X'H(v'X)3'k)M(/)[(P)=(V)%(d(o(z(j)<(m)S(u)h)()|);*1"
        t .= ")Q*:)l*=***:*>*2*N*$*Z)k*b)S*d)7*~(e*V(:*D'n**'J)f'+)A&l(r&X!-n)a)#+Z)#,_-n.W-n-B+z,~*T,2*T,.+z+Z-n*x!)%,r)%-x-n"
        t .= "-x-n,r )%*@)%+F-n+F-n*@!)%)a)%*x*u+Z,?,.,?,2*u,~)%-B)%.W-p,_-p+Z!*,+'*4+S*D+y*Y,=*q,X+I-*+_-?+q-U,#-m,'.,,#.F+q."
        t .= "Z+].f+B.j+).f*j.Y*P.C)f/6*1/U*X/k+'/y+S/},+/y,V/k,{/U-6/?-E/%-O.c-R.A-M-q-@-M-,-.,n,n,7,=+x,$+a+c+O+C+E*x *;(D)y"
        t .= "(I)c(X)T(p)O)3)R)K)[)c)j)x*#*.*;*9*V*=*s*8+.*(+<)j+A)M+>)5+5(y+'(d*n(R*V(H!,_&\+y&a+;&q*\'0**'U)h'r)O(:);(a),)2)"
        t .= "#)b({*<)$+')0+i)E,L)a-,*(-a*P.6*}.a+S/),-/G,e/\-D/i.%/m.g/h/G/[/{/D0M/%0r.[15.01J-[1W-'1[,J1W+b1L+'1:*O0}*$0_)[0"
        t .= ">)?/s),/L({.}(w.\(|.>)/..)>-})P-u)g-q)g-[)M-?)9,{)+,\)&,;)*+x)8+^)M+J)k+>*2+:*[+>+.+J+[+],*+v,P,9,o,\---&-<-O-A-"
        t .= "k-<.(-+.:,k.<,k.K-9/C-9.k*l.f*M.h*5.q*$/%)t/;)q/W)w/s*/03*N0J*y0U+A0\+j0^,<0X,y0F-W03-y/s.</Q.U/(.h.R.s-s.w-I.t,"
        t .= "z.i,P.X,(.A+].$+9-]*t-6*Y,f*B,7*1+_*&+**#*L*')o*3)>*H(n*c(K+((.+M'r+t'b,B'X,k'U--'W-M'^-l'i.,'w.P'-.&&u-X&g-/&_ "
        t .= ",x){--*#-=*,-M*;-_*Q.#,&-r,7-d,B-R,E-6,?,x,,,c+l,R+L,H+),E*c,H*F,R*1,b*$!+>,E*q+J,G+J,C,E,?-I,;.Q,7.Q+i-K 'm(P+Y"
        t .= "/_-G/_.-(P,T(P,L*>*@*>)N(P!(l(P*9/_,J/_-,/[-a/O.2/;.M/&.~.h.k.I.o.%.k-\.^-;.H,w.,,\-e,G-=,8-;,4-\,)-x+v.4+c.D+M."
        t .= "N+3.Q*p.M*@.@)r.*)O-i)3-G(w,z(f,7(U+H(P +2,e+s,e,A,h,b,q,z-$-0-7-;-N->-i-;-}-3.2-%.@,k.I,Q.O,1.Q+R.Q *T)^+N)^+y)"
        t .= "a,B)j,^)y,s*3-$*L-(*k-%+),w+=,h+M,T+Y,9+a+t+c*z+c!+o(D+?(H*n(R*G(d*%(})c)B)K)g);*8)0*i)-+D)0+{)9,T)G-+)[-Z)t.**6"
        t .= ".Q*X.s*}/5+J/L+u/],G/h,w/k-A/h-b/_.&/O.B/;.Z.|.o.^-l-q-Y./-D.A-..K,p.O,H.I+}.8+[-y+>-W+&--*n,Z*c,'*_+M*c*y*m*Q+$"
        t .= "*0+7)x+N)j+k)b,1)_,N)c,j)m-+)}-E*6.#)9-\(y-/(^,f(P,?(G!(l(P*9/_+m/_,S/[-1/O-b/;.0.z.R.W.i.+.w-Q.|,p.y,2.p+U.b*|."
        t .= "N*N.,)r-\)F-+)#,M(d+j(U+'(P *V)c+$)c+M)f+r)p,:*&,Y*=,s*[-.+%->+R-H,+-K,g-H-2-A-R-4-m,|.',^.<,9.H+j.L+P.L!(l(P*9/"
        t .= "_.O/_.9.G+O.G+3,o-R,o-<+W*x+W*V)h-H)h-2(P!(l(P*9/_.O/_.9.G+O.G+0,]-N,]-8+E*t+E*@(P!+y(D+@(H*h(V*<(l)q)1)T)Y)>*,)"
        t .= "1*b)-+D)0+{)9,T)G-+)\-Z)u.**8.Q*Z.s+%/5+N/L+{/],O/h-&/k-N/h-r/_.8/O.T/;.l.|/&.^.$-q-k./-U.A-=.L,z.O,S.K,0.>+i.(+"
        t .= "L-g+3-E*z,z*k,O*b+}*_+M*c*y*m*Q+%*0+7)w+P)i+n)a,6)^,])d,n)k,})t->+>,.+>,C,S.p,S.4)--f(m-5(X,Z(I!(l(P*9/_+g/_+3,s"
        t .= "-\,s.3/_/a/_.:(P,f(P-D+V*v+V*@(P!(l(P*9/_+g/_*@(P!*J(D*%(G)](P);(^(x(r(^)/(H)L)A*D)R*,)i)s**)d*J)_*f)d+#)r+7*0+G"
        t .= "*Q+S*},M/_-{/_,|*e,m*-,T)U,?)7,&(w+c(b+A(Q*v(G!(l(P*9/_+g/_+2,d+5,d-t/_/T/_,x,d.T(P,{(P+n+i*f*Y*@(P!(l(P*9/_+g/_"
        t .= "*V)h-<)h-&(P!(l(P*9/_+o/_,C,C,T+),X+)-9,C/'/_0^/_/6(P-l(P.G+B.X,..m,|.x-E/'-f/$-f..,+,K)1+o)1+?,+++-f+'-f+#-3*x,"
        t .= "T*q+u*h+B*4(P!(l(P*9/_+c/_,r+w-:*C->*C-C*y-I+[-O,?-Y,y.0/_/W/_.0(P,b(P+R,7+1-m+--m+(-4*|,T*u+r*k+9*9(P!+m(D+8(I*"
        t .= "c(V*:(m)q)2)S)Z)?*.)2*e).+G)1,$):,Y)I-0)\-_)u..*6.T*W.u*z/6+E/M+n/^,=/h,h/k-=/g-h/\.4/J.V/1.r.l/..F/?-v/I-D/L,h/"
        t .= "I,0/@+V/1+$.y*P.~*&.D)[.$):-[(y-5(b,g(Q,=(G +t)_,<)d,])t,|*2-=*T-T*|-g+O-r,(-v,_-s-4-i-]-Y.#-D.;-(.J,b.O,@.J+y.:"
        t .= "+Z-|+=-[+&-2*n,_*c,,*_+P*b*{*l*R*|*0+7)s+S)d!(l(P*9/_,Q/_-3/[-h/N.,/@.G/..\.r.m.V.w.4.z-h.u-/.h,Y.Q,0.3+j-i+O-?+"
        t .= ";,k+,,9+$+^*|*l*|*@(P +(,3+m,3,?,7,d,A-',R-=,k-J-/-N-T-K-o-A.)-1.9,w.D,\.K,;.M+P.M!+t)Z,8)^,U)j,r*$-1*@-H*a-[+--"
        t .= "j+Y-s,--v,_-s-4-i-]-Y.#-D.;-(.J,b.O,@.J+y.:+Z-|+=-[+&-2*n,_*c,,*_+P*b*x*l*M*|*,+7)n+S)_ -l&V--&[,O&j+y''+Y'@+='_"
        t .= "+%((*l(S*@(i)v)-)W)U)@**)3*b).+G)1,$):,Y)I-0)\-_)u..*6.T*W.u*z/6+E/M+n/^,=/h,h/k-=/g-h/\.4/J.V/1.r.l/..F/?-v/I-D"
        t .= "/L,h/H,%/;+B/'*c.f*..D)[-x)3-L(o,y(W,G(I,_(.-%'w-L'm-t'i.<'k.['r.a&f.N&~.9&Z.$&W!(l(P*9/_,O/_-1/[-g/O.+/A.E/0.[."
        t .= "t.k.Y.u.9.x-n.u-C.l,w.^,T.I,6.'+o-Z+U--+A.7(P,](P+d+.*o+.*@(P +*,@+o,@,A,D,e,N-',~-<,x-H-9-L-Z-I-s-@.,-0.:,v.E,["
        t .= ".K,:.M+P.M!+-(D*^(G*4(Q)g(~)@(x(v)<(U)c)\*U)y*4*B)u*i)d+7)^+Q)~+h)g+{)r,.*&,7*8,:*N,5*f,&*x+h+/+I+D*f+j*>,-){,P)"
        t .= "l,l)c-1)~-W)c-{)n.B*$.b*:/#*V/;*v/O+?/_+f/h,4/k,Z/h-#/_-G/P-v/1.D.c-H-m-..*,n.>,P.K,..O+p.M+\.F+K.:+;.$+6-d+;-M+"
        t .= "L-;+f-),-,n,m,G-/,4-F+y-W+c-c+I-k+*-m*b-j*<-_)s-O)Q-7)3,v(u,T(~,-(P+](G!*/(P+>.F)I.F)_/_.x/_.a.F,l.F+](P!+s(D+=("
        t .= "H*i(R*A(d){(|)a)A)O)h)D*;)@*q)A+.)E+I)M,$*5/_+c/_*w+f*q+?*o*u*q*S*y*7+*)|+<)l+V)b+w)_,:)c,T)p,j**,}*J-3*u-@+Q.1/"
        t .= "_/\/_.k+S.Z*h.D*,.*)V-g).-C(k,v(U,J(H!){(P)D/_*x/_+.,/+2*}+5)o+9)o+g*},9,/-o/_/P/_+k(P!)B(P)Y/_+//_*u,7*l+)*a)w*"
        t .= "e)w+5+*+_,7-//_.H/_.J,7.G++.C)w.G)w.l++/5,70H/_1p/_/)(P-2(P-6+w-7,>-9,f-?-Y-;-Y,y,h,[+w+6(P!(,(P*h,4)^/_+@/_+a.7"
        t .= "+k-c+x-,+|-,,B-c,_.8-S/_///_,[,.-m(P,0(P+f*(+Y*\+L+6+H+6+'*[*b*')c(P!*$(P*R++)E/_*x/_+9-x+E-1+R,C+V,C+}-2,K-z-K/"
        t .= "_/(/_,%+++Q(P!(K(P(])G,U.G)e.G)|/_.Z/_.I.g*T)h-^)h-F(P!(M&n*C0<,U0<,G/N+?/N)g'\*n'\*_&n!*;&f)J0>*G0>+9&f!(3&n(B'"
        t .= "\)H'\*|/N)v/N*)0<,;0<*E&n!)=+R*w/q,-/q-g+R,R+R,%-#+U.O+Q.O+%-#*R+R!'|&|(0'n-2'n,}&|!,R.g*n0\,-1X-K/M!*E(D)x(I)V("
        t .= "Y)9(s)%)<(s)i(o*D(t+.)*+m)D,L)e-#*2-L*~-k+%-y+E.'+g.*,-.&,L-s,f-_,x-D,z-D-5-y.G-y-?(P,+(P,-)6,*)6+a(r+:(Y*l(I +&"
        t .= ")Y+@)]+[)i+n)v,$*.,5*G,X,A,J,V,:,e,',m+q,p+[,m+E,d+1,T*p,4*Z+e*L+3*G*U*I*:*N*$*V)n*i)^!+?(D*y(H*\(V*C(j*1)**/)*)"
        t .= "t(P(^(P*505+c05+B.L+)-J++-J+M-b+q-u,;.&,~.*-..%-P-p-l-V.&-2.2,~.6,*.0+@-{*\-a)}-@)K,s(},F(^,&(P+a(G +5)Y+L)\+a)e"
        t .= "+v)u,6*:,L*d,Z+;,_+t,],4,X,J,O,[,<,k,%,p+h,m+M,b+2,P*u,2*O*-*\)s*l)d*})\!*y(D*V(G*5(O)q(\)V(n)?)+)+)G(x)h(p*1(m*"
        t .= "Z(s+>))+y)C,T)g-'*7-N*i-l+2-z+X.',%.*,Q.%,v-r-8-^-O-H,^,R,O,~,@,j,0,p+w,r+^,o+F,f+/,V*m,6*V+h*H+7*C*]*E*A*L*)*X)"
        t .= "q*h)c*})Z+<)W+T)Y+i)a,0)w,i)#,J(j,&(V+d(L+C(F!*E(D)x(I)V(Y)9(s)%)<(s)i(o*D(t+.)*+m)D,L)e-#*2-L*~-k+%-y+E.'+g.*,,"
        t .= ".&,H-u,~-a,q-I,t-I-%.L-C05.q05-?(P,+(P,-)6,*)6+a(r+:(Y*l(I +&)Y+@)]+[)i+m)v,$*.,5*G,X,A,J,V,:,e,',m+q,p+[,m+E,d+"
        t .= "1,T*p,4*Z+e*L+3*G*U*I*:*N*$*V)n*i)^!+'(D*W(H*0(R)i(d)K(|)2)@({)e(q*3(m*b(p+4(x+])*,*)F,^)k-0*:-T*i-o+?.$+p.*,:.'"
        t .= ",Y-z,t-l-.-Y-?-C-L-)-X,X-\,&-Z+_-S+?-K+#-D*n*9*n*:*G*D*(*V)m*n)]+.)S+M)P+e)S+})[,N)s-#(x,\(d,3(T+^(H *D+g,B+g,F+"
        t .= "w,G,.,C,J,8,b,,,m+v,u+_,w+H,t+1,k*v,\*b,G*Q,,!(t(P)h,i)(,i)=-s*#-y*).?*6.p*J/A*f/f+.0(+J06+j0>,30A,X0>,{05-B0&,q"
        t .= ".{,\/*,A//,(/++p.|+f.o+].\+W.D+P-y,K-y,6,i+9,i*G(P!*L&;)z&@)K&M(v&c(J'&)+(&)H'm)g'\*-'Q*O'M*m'P++'X+A'e+T'x+b(4+"
        t .= "m(P,,)M+e)/+?(s*r(e*J(~)}(e)[(s)=)/)+)H(y)e(r*.(o*W(t+=))+y)B,T)c-)*.-O*Z-m+/.$+a.*,'.&,E-s,^-_,p-D,s-D---y.A-y-"
        t .= ";(X--(&,u'U,\'1,>&n+v&X+N&H*}&> +$)t+>)w+Y*'+t*;,2*Z,Q,A,C,V,2,e+|,m+k,p+J,j+,,W*m,:*X+o*K+A*G*i*K*F*V*-*h)y!(^("
        t .= "P*505+c05+=.4+'-?++-?+N-Z+s-q,A.%,l.*-7.&-U-w-k-e-{-L.)-,.,,a.*,>.$+u-A(P+n(P,N+d,T,#,V,8,S,N,I,^,9,h,#,k+g,g+O,"
        t .= "\+4,H*q,+*1(P!(^(P)g-y+9-y*1(P *g.h*L.l*4.x*'/*){/;)x/O){/d*(/w*60-*H0:*\0B*r0E+20A+K04+W0'+_/r+a/^+^/H+V/5+I/$+"
        t .= "7.r+#.k!(-&B'W&G'@&N'(&X'Q'~'f'W'}'S(8'X(H'f(S(#(^(F)h-y+;-y*/(@)}'k)j'@)P&v)/&Z(o&M(P&E *f.h*K.l*3.x*&/*)z/;)w/"
        t .= "O)z/d*'/w*50-*G0:*[0B*q0E+10A+I04+V0'+]/r+~/^+]/H+U/5+G/$+6.r*}.k!(^(P*505+c05*l+f*p+f,u-y.W-y,B+V-](P,/(P+?*b*I"
        t .= ")l*1(P!*#(D)^(G)D(P)1(^)$(q(x).(u)J(w)f(|*,*505+c05*M*&*L)v*K)n*L)c*Q)\*^)W*f)W*p)Y*l(O*M(H*:(E!(^(P)g-y*{-y*y-7"
        t .= "*}-7+F-U+m-n,;.$,e.*-,.'-G-z-[-m-o-Q-}-..K-Q.v-m/E.$/o.*0:.&0W-w0n-e0}-L1+-,1.,a1,,>1&+u0C(P.p(P/P+d/U,#/X,8/U,N"
        t .= "/K,^/<,h/&,k.o,g.X,\.>,H-{,+-9(P+f(P,F+d,L,#,N,8,K,N,B,^,3,h+y,k+e,g+O,\+4,H*q,+*1(P!(^(P)g-y*{-y*y-7*}-7+G-U+o-"
        t .= "n,>.$,l.*-7.&-U-w-k-e-{-L.)-,.,,a.*,>.$+u-A(P+n(P,N+d,T,#,V,8,S,N,I,^,9,h,#,k+g,g+O,\+4,H*q,+*1(P!*x(D*O(H**(R)d"
        t .= "(d)G(|)1)?({)b(q*.(n*Z(q+-(y+Y)+,&)G,\)k-/*:-T*j-o+@.$+s.*,=.',_-z,}-k-=-X-S-A-e-%-r,_-z,<-}+o-z+A-r*p-e*H-I)m-%"
        t .= ")?,V(u,&(Z+P(J +,)W+B)Z+W)c+j)q,(*6,<*_,J+5,N+l,L,-,F,E,<,X,/,g+x,o+c,r+M,o+9,f+%,X*g,8*S+j*F+9*B*]*D*A*J*)*T)q*"
        t .= "a)c*r)Z!(9&N)g-y*{-y*|-@+$-@+G-\+m-r,:.%,~.*-..%-P-p-l-V.&-2.2,~.6,*.0+@-{*\-a)}-@)K,s(},F(^,&(P+a(G+?(D*|(H*~(T"
        t .= "*H(f*5)$*3)$*%'y)g&N +5)Y+L)\+a)e+v)u,6*:,L*d,Z+;,_+t,],4,X,J,O,[,<,k,%,p+h,m+M,b+2,P*u,2*O*,*\)r*l)d*})\!+G&N+c"
        t .= "'y,-)6,+)6+b(r+;(Y*m(I*E(D)x(I)V(Y)9(s)%)<(s)i(o*D(t+.)*+m)D,L)e-#*2-L*~-k+%-y+E.'+g.*,-.&,L-s,f-_,x-D,z-D-5-y.G"
        t .= "-y,u&N +&)Y+@)]+[)i+m)v,$*.,5*G,X,A,J,V,:,e,',m+q,p+[,m+E,d+1,T*p,4*Z+e*L+3*G*U*I*:*N*$*V)n*i)^!(^(P)g-y*{-y*u,t"
        t .= "*y,t+=-D+b-g+|-w,=.',Y.*,j.),x.(-2-{,~,~,H,f,/,h+i,b+J,P+6,=*},#*i+^*1(P!*D(D)p(J)?(](z(p(_)-(H)I)<*0)V)p)q)]*1)"
        t .= "Q*L)M*g)P+#)[+2)j+7)|+1*5*|*E*~*V*:*l)p+*)Q+I)@+a)6+|)3,>)6,\)>,x)M-7)k-W*6-p*d.%+<.*+m.$,=-o,c-W-)-9,:,N+k,m+T,"
        t .= "w+;,z*},w*i,l*\,]*X,K*[,=*d,0*r,&+O+a+w+H,>++,O*n,Y*R,\*1,Y)m,P)Q,B)7,.({+p(h+S(X*}(I!*e(D*8(H)o(T)T(i)B)))7)H)3"
        t .= ")l)5*0);*P)f,i)$,i)8-s*&-y*P/E+h/E+O-y,e-y,P,i+7,i*g*J*f*9*e*)*h)o*r)~+')W+=)T+R)W+f)_,#(Z+h(S+M(L+.(F!*6(D)l(H)"
        t .= "N(S)8(e)()#(z)C(w)i(y*0)$*T)b-y+4-y*U*e*O*K*M*6*P){*Z)k*i)a+$)^+:)b+R)n+k*',,*C,l-y.?-y-8(P,$(P,&)8+})8+Y(v+1(\*"
        t .= "b(J!)p(P)1-y*^-y*o+<*s*L*u)[*y)[+?*L+~+<,t-y.D-y+X(P!)U(P)=-y*i-y*j+?*h*R*d)c*h)c+(*R+E+?,P-y-l-y-t+?-u*R-t)c-x)"
        t .= "c.7*R.Q+?/S-y0w-y.Y(P,n(P,j*j,k+U,l,E,h,E,N+U,4*j+:(P!(((P*D+H)I-y*x-y+;-#+G,T+S,*+W,*+q,T,/-#,b-y.>-y,2+)-3(P+]"
        t .= "(P+>)L+0)w*}*H*y*H*^)w*A)L)~(P!(t&D(e&F(R&J(>&P(-&X(W'_(i'W(|'U)<'Z)U'i)m($*$(B*0([)5-y*b-y*y+O*|+-+$*a+')p++)p+"
        t .= "L*~+m+O,z-y.I-y+N(E++'i*c'<*@&s)u&Y)J&I!(F(P(U)B+K,i)N,i)b-y-U-y-F-**P)~,j)~,U(P!*(&n)c&p)J&x)8')),':)$'P(}'j)$("
        t .= "-))(N);)9)M)y)S*8)U*M)Q*b)G*u):+$)'+*(j+-(|+})?,&)W,/)h,<)y,U*(,o*--2*0-M*6.&*:.C*@.c*M/8*]/^*p/x+.0.+O09+w0<,\0"
        t .= "<,L/N,9/N+y/J+g/=+[/&+R.^+D-i+6,q+-,N*|,2*n+w*R+a*.+S*.+O*F+F*X+8*b+$*f*d*d*I*_***O)A*?([*:(>*8('*:'q*@'e*M'^*b'"
        t .= "\*s'\*e&n!)M%g)M0f*H0f*H%g!(*&n(:'\(M'\(h'~(z'm)+())4(L)B)A)P*9)Y*\)e*x)s+3*4+I*X+W*X+[*@+d*.+r*$,+){,F)},a*'-%*"
        t .= "7-i*G.N*L.k*N/'*L/9*F/E*9/L*$/N)n/N)|0<*_0<+$0:+=02+O0&+Z/p+b/Z+d/@+b.|+].[+K-q+9-1+3,r+1,]+5,H+?,6+L,,+_,%+w+}+"
        t .= "e+-+G+*+0*|*z*n*h*U*^*;*Y)x*V)]*P))*L(g*F(F*9'q**'L)p'1)W&{)7&q(j&n!,:+5+{+8+c+A+:+[*p+w*^,$*J,'*1+|)u+i)a+J(v+y"
        t .= ")1,@)H,Z)a,m*+-#*O-)*j-&+',x+P,^+u,B,,,:,?,7,X,=,o,P-(,o-n,@-X+y-A+_-)+L,^+;!)w)m)4*U*a,.)4-b)w.J+J,r,w.J-~-b,2,"
        t .= ".-~*U,w)m+J+F"
    }
    return t
}
; ======================================================= letters of any size ====
; The game writes nearly everything with one family of letters (Source Sans, SIL Open
; Font License). Their outlines are in LetterShapes, so any word can be drawn at any
; size and compared with what's on screen, whatever fonts Windows has.
; fonts: R plain, I italic, SI half bold italic, BI bold italic
class Letters {
    static wide := 0, made := Map(), shapes := Map(), bits := 0
    ; how far a word goes, in pixels
    static Width(text, font, size) {
        if !this.wide {
            this.wide := Map()
            for line in StrSplit(LetterWidths(), "|") {
                m := Map(), s := SubStr(line, 4)
                loop StrLen(s) // 2
                    m[A_Index = 96 ? Chr(0xD7) : Chr(31 + A_Index)] := ((Ord(SubStr(s, A_Index * 2 - 1, 1)) - 65) * 26 + Ord(SubStr(s, A_Index * 2, 1)) + 135) / 1000
                this.wide[Trim(SubStr(line, 1, 2))] := m
            }
        }
        if (font = "M")
            return StrLen(text) * 0.6 * size
        w := 0, m := this.wide[font]
        loop parse text
            w += m.Has(A_LoopField) ? m[A_LoopField] : 0.5
        return w * size
    }
    ; Draws a word and works out what to compare: light where the letters are, dark
    ; right around them. Everything further away doesn't count. half: drawn half a pixel
    ; to the right.
    static Make(text, font, size, half := 0) {
        id := font Round(size * 100) (half ? "+" : "=") text
        if this.made.Has(id)
            return this.made[id]
        if !this.bits {
            this.bits := []
            loop 256 {
                n := A_Index - 1, v := 0
                while n
                    v += n & 1, n >>= 1
                this.bits.Push(v)
            }
        }
        up := Ceil(size * 0.8) + 2, w := Ceil(this.Width(text, font, size)) + 8, h := up + Ceil(size * 0.27) + 2
        ; drawn 8 times bigger in plain black and white, then averaged
        row := (w * 8 + 31) // 32 * 4, bi := Buffer(48, 0)
        NumPut("uint", 40, "int", w * 8, "int", -h * 8, "ushort", 1, "ushort", 1, bi), NumPut("uint", 0xFFFFFF, bi, 44)
        dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr"), bmp := DllCall("CreateDIBSection", "ptr", 0, "ptr", bi, "uint", 0, "ptr*", &p := 0, "ptr", 0, "uint", 0, "ptr")
        oldB := DllCall("SelectObject", "ptr", dc, "ptr", bmp, "ptr")
        ; white inside, no outline, holes stay empty
        DllCall("SelectObject", "ptr", dc, "ptr", DllCall("GetStockObject", "int", 0, "ptr"), "ptr"), DllCall("SelectObject", "ptr", dc, "ptr", DllCall("GetStockObject", "int", 8, "ptr"), "ptr"), DllCall("SetPolyFillMode", "ptr", dc, "int", 2)
        pen := half ? 28 : 24
        loop parse text
            this.Draw(dc, font, A_LoopField, pen, up * 8, size * 8), pen += this.Width(A_LoopField, font, size * 8)
        DllCall("GdiFlush")
        ink := []
        loop h {
            y := A_Index - 1
            loop w {
                i := p + y * 8 * row + A_Index - 1, v := 0
                loop 8
                    v += this.bits[NumGet(i, "UChar") + 1], i += row
                ink.Push(v / 64)
            }
        }
        DllCall("SelectObject", "ptr", dc, "ptr", oldB), DllCall("DeleteObject", "ptr", bmp), DllCall("DeleteDC", "ptr", dc)
        ; how much each spot counts: 1 on and next to a letter, 0 away from it
        px := [], py := [], pv := [], pw := []
        loop h {
            y := A_Index - 1
            loop w {
                x := A_Index - 1, i := y * w + x + 1, v := m := ink[i]
                if (x && y && x < w - 1 && y < h - 1)
                    m := Max(m, ink[i - 1], ink[i + 1], ink[i - w], ink[i + w], 0.29 * Max(ink[i - w - 1], ink[i - w + 1], ink[i + w - 1], ink[i + w + 1]))
                if (m > 0.15)
                    px.Push(x - 3), py.Push(y - up), pv.Push(v), pw.Push(m)
            }
        }
        t := this.Pack(px, py, pv, pw, 1)
        t.wide := this.Width(text, font, size), t.x0 := Min(px*), t.x1 := Max(px*), t.y0 := Min(py*), t.y1 := Max(py*)
        ; long words also get a rough version, to skip most places quickly
        t.small := t.n > 260 ? this.Pack(px, py, pv, pw, t.n // 44) : 0
        ; three sure light spots and three sure dark ones, for an even quicker look
        t.on := this.Most(t.t, 1), t.off := this.Most(t.t, -1)
        return this.made[id] := t
    }
    ; Fills one letter. x, y: where it starts on its line
    static Draw(dc, font, letter, x, y, size) {
        if !this.shapes.Has(font)
            this.shapes[font] := StrSplit(LetterShapes(font), "!"), font = "M" ? this.shapes[font][64] := ".B+|.Q,q*2,q*$+|" : 0      ; (_ is the minus as the game draws it)
        n := letter = "×" ? 96 : Ord(letter) - 31, all := this.shapes[font]
        if (n < 1 || n > all.Length || all[n] = "")
            return
        parts := StrSplit(all[n], " "), pts := Buffer(StrLen(all[n]) * 2 + 8), lens := Buffer(parts.Length * 4), at := 0, f := size / 1000
        for i, one in parts {
            loop StrLen(one) // 4
                k := A_Index * 4 - 3, NumPut("int", Round(x + this.Num(one, k) * f), "int", Round(y - this.Num(one, k + 2) * f), pts, at), at += 8
            NumPut("int", StrLen(one) // 4, lens, i * 4 - 4)
        }
        DllCall("PolyPolygon", "ptr", dc, "ptr", pts, "ptr", lens, "int", parts.Length)
    }
    static Num(s, i) => ((a := Ord(SubStr(s, i, 1))) = 126 ? 61 : a - 35) * 91 + ((b := Ord(SubStr(s, i + 1, 1))) = 126 ? 61 : b - 35) - 500
    static Pack(px, py, pv, pw, step) {
        t := {n: 0, x: [], y: [], v: [], w: [], t: [], sum: 0, at: Map()}, tot := norm := 0, i := 1
        while (i <= px.Length) {
            t.x.Push(px[i]), t.y.Push(py[i]), t.v.Push(pv[i]), t.w.Push(pw[i]), t.sum += pw[i], tot += pv[i] * pw[i], i += step
        }
        t.n := t.x.Length, mean := tot / t.sum
        for i, v in t.v
            norm += t.w[i] * (v - mean) ** 2
        norm := Sqrt(Max(norm, 0.0001))
        for i, v in t.v
            t.t.Push(t.w[i] * (v - mean) / norm)
        return t
    }
    static Most(list, sign) {
        used := Map(), out := []
        loop Min(3, list.Length) {
            top := -1000
            for i, v in list
                if (v * sign > top && !used.Has(i))
                    top := v * sign, pick := i
            used[pick] := 1, out.Push(pick)
        }
        return out
    }
    ; How well does the word fit here? 1 is perfect, above 0.6 is a match. x is where
    ; its first letter starts, y the line it stands on. ch: 0 blue, 1 green, 2 red
    static Fit(c, t, x, y, ch := 1) {
        if (x + t.x0 < 0 || y + t.y0 < 0 || x + t.x1 >= c.w || y + t.y1 >= c.h)
            return 0
        at := t.at.Has(c.stride) ? t.at[c.stride] : this.Places(t, c.stride)
        p := c.ptr + y * c.stride + x * 4 + ch, on := t.on, off := t.off
        if (NumGet(p + at[on[1]], "UChar") + NumGet(p + at[on[2]], "UChar") + NumGet(p + at[on[3]], "UChar")
            - NumGet(p + at[off[1]], "UChar") - NumGet(p + at[off[2]], "UChar") - NumGet(p + at[off[3]], "UChar") < 36)
            return 0
        if (t.small && this.Score(c, t.small, p) < 0.3)
            return 0
        return this.Score(c, t, p)
    }
    static Score(c, t, p) {
        at := t.at.Has(c.stride) ? t.at[c.stride] : this.Places(t, c.stride)
        a := s := q := 0, tt := t.t, tw := t.w
        loop t.n
            v := NumGet(p + at[A_Index], "UChar"), a += v * tt[A_Index], k := v * tw[A_Index], s += k, q += k * v
        q -= s * s / t.sum
        return q < t.sum * 90 ? 0 : a / Sqrt(q)
    }
    static Places(t, stride) {
        a := []
        loop t.n
            a.Push(t.y[A_Index] * stride + t.x[A_Index] * 4)
        return t.at[stride] := a
    }
    ; best fit within a pixel or two
    static Near(c, t, x, y, ch := 1, rx := 1, ry := 0) {
        x := Round(x), y := Round(y), best := {s: 0, x: x, y: y}
        loop rx * 2 + 1 {
            dx := (A_Index & 1 ? -1 : 1) * (A_Index // 2)
            loop ry * 2 + 1 {
                dy := (A_Index & 1 ? -1 : 1) * (A_Index // 2)
                if ((s := this.Fit(c, t, x + dx, y + dy, ch)) > best.s)
                    best := {s: s, x: x + dx, y: y + dy}
            }
        }
        return best
    }
    ; looks for a word in a part of the picture
    static Find(c, text, font, size, x0, x1, y0, y1, ch := 1, enough := 0.93) {
        t := this.Make(text, font, size), best := {s: 0, x: 0, y: 0, wide: t.wide}
        y := Round(y0)
        while (y <= y1) {
            x := Round(x0)
            while (x <= x1) {
                if ((s := this.Fit(c, t, x, y, ch)) > best.s)
                    best := {s: s, x: x, y: y, wide: t.wide}
                x++
            }
            if (best.s > enough && y > best.y)
                break
            y++
        }
        return best
    }
}
LetterWidths() => (
    "R  AADLISLLLLYAPTBXDZDZIKLLBXEHBXFULLLLLLLLLLLLLLLLLLLLBXBXLLLLLLIRYXNGOYOHPZMPLIQBRKCLKUOPLAUHRFRWOCRWOFMWMYRDMDWOMBKQNBDZFUDZLLLONELSNPJWNRLKDOLSNGBUBVLJCDYFNJNENRNRFRILFINGKHTYJMKHIRDZBPDZLLLL"
    . "|I  AADEHZKTKUWTOSBQDNDPHVKUBQDVBQFKKUKUKUKUKUKUKUKUKUKUBQBQKUKUKUIBXQLYOTNMPCLRKNOYQGCAJWNVKCTLQDQRNMQRNRLULYQALKVKLIKBMADOFKDOKTKXMFMZMYJBMXKVDEMTMLBLBMKQBWXBMNMDMXMZFMHUEVMQJOTNIVJOICDMBFDPKUKU"
    . "|SI AAEDKALHLIXMPSCPEGEIINLICPEGCPFELILILILILILILILILILICPCPLILILIITYQMRPENVPOMDLDPKQWCVKOOSKVUDQPRFODRFOMMGMJQOMOWDMMLAMHEHFEEHLHKWMONGNHJFNCLCEBNAMXBZCALPCKXPNBMMNGNGGHIFFQMZKOUIKAKOITEFBREILILI"
    . "|BI AAFBLYLULXYFQRDNEZFBJELXDNEQDNEZLXLXLXLXLXLXLXLXLXLXDNDNLXLXLXJKZQNKPOODQAMPLSPVRKDQLFPOLOUURBRSOTRSPGMRMURBNQWWNPLXMNFAEZFALUKVMWNONPJJNILKEXNINJCNCPMNCXYDNOMVNPNOHCIQGLNHLNVCLELNJJEYCDFBLXLX")

; ================================================================= the hotbar ====
; The game leaves empty slots out and puts the rest in the middle, so the seventh box can
; be slot 9. That's why the small number in every box is read.
class Slots {
    static cap := Grabber(), boxes := []
    ; how big everything is, compared to a window that's 2560 wide
    static k => (HotLines.Length = 2 ? (HotLines[2] - HotLines[1]) / 67 : RodW ? RodW / 67 : HotU ? HotU : View.w / 2560)
    ; all the boxes from left to right: {key, x (where it starts, on screen), n}
    static Look() {
        k := this.k, k := Abs(k - 1) < 0.03 ? 1 : k, pitch := 68.8 * k, c := this.cap, tall := Round(70 * k), fx := Max(0, Round(View.w / 2 - pitch * 4.6))
        c.Grab(View, fx, View.h - tall, Min(View.w - fx, Round(pitch * 9.2)), tall), best := [], sum := 0
        ; the outline shows where the boxes are. Without one there are two ways: an even number of them or an odd one
        for start in HotLines.Length ? [HotLines[1]] : [View.w / 2, View.w / 2 + pitch / 2] {
            out := [], s := 0
            loop 17 {
                x := start + (A_Index - 9) * pitch
                if (x < fx - 3 || x + pitch > fx + c.w + 8)
                    continue
                if (d := this.Number(c, x - fx, k))
                    out.Push({key: d.key, x: Round(x), s: d.s}), s += d.s
            }
            ; the numbers get bigger from left to right
            i := out.Length
            while (i > 1) {
                if (Integer(out[i].key) <= Integer(out[i - 1].key))
                    s -= Min(out[i].s, out[i - 1].s), out.RemoveAt(out[i].s < out[i - 1].s ? i : i - 1), i := Min(i, out.Length + 1)
                i--
            }
            if (s > sum)
                sum := s, best := out
        }
        return this.boxes := this.Fill(best, pitch)
    }
    ; A long name can cover the number. The boxes stand in the middle of the window, so it's
    ; known where there has to be one, and often its number too
    static Fill(list, pitch) {
        if !(n := list.Length)
            return list
        half := Max(list[n].x + pitch - View.w / 2, View.w / 2 - list[1].x), left := View.w / 2 - half, out := []
        loop Round(half * 2 / pitch) {
            x := left + (A_Index - 1) * pitch, at := A_Index, hit := 0
            for b in list
                if (Abs(b.x - x) < pitch * 0.3)
                    hit := b
            out.Push(hit ? hit : {key: "", x: Round(x), s: 0})
        }
        for i, b in out {
            if (b.key != "")
                continue
            before := after := 0
            loop i - 1
                if (out[A_Index].key != "")
                    before := out[A_Index].key + 0, from := A_Index
            loop out.Length - i
                if (!after && out[i + A_Index].key != "")
                    after := out[i + A_Index].key + 0, to := i + A_Index
            ; only if there's just one number that fits
            if (after && after - before = (before ? to - from : to))
                b.key := String(after - (to - i))
        }
        i := out.Length
        while i {
            if (out[i].key = "")
                out.RemoveAt(i)
            i--
        }
        return out
    }
    ; the small number of the box that starts at x, 0 if there's none
    static Number(c, x, k) {
        best := {s: 0.68}
        ; it can also stand between two pixels, and then a 3 looks like an 8
        for half in [0, 1] {
            loop parse "123456789" {
                t := Letters.Make(A_LoopField, "R", Round(12.2 * k, 2), half)
                for y in [13, 12, 14]
                    for dx in [5, 6, 4, 7]
                        if ((s := Letters.Fit(c, t, Round(x + dx * k), Round(y * k), 1)) > best.s)
                            best := {s: s, key: A_LoopField}
            }
            if (best.s > 0.93)
                break
        }
        return best.HasProp("key") ? best : 0
    }
    ; the key of what's in your hand, "" if nothing is, or if the number can't be read
    static Held() {
        if (HotbarState() = "hidden" || HotLines.Length != 2)
            return ""
        k := this.k, x := HotLines[1], c := this.cap
        c.Grab(View, Max(0, x - 4), View.h - Round(70 * k), Round(76 * k), Round(70 * k))
        if ((d := this.Number(c, x - c.ox, k)) && d.s > 0.85)
            return d.key
        ; not clear? Then the numbers of the other boxes help
        for b in this.Look()
            if (Abs(b.x - x) < 9 * k)
                return b.key
        return d ? d.key : ""
    }
    ; where a slot's box starts, 0 if it's empty
    static Place(key) {
        for b in this.Look()
            if (b.key = key)
                return b.x
        return 0
    }
    ; How well these words fit into a box, one per line, from 0 to 1
    static Fits(b, words) {
        k := this.k, k := Abs(k - 1) < 0.03 ? 1 : k, c := this.cap, mid := b.x - c.ox + 34.4 * k, sum := all := 0, top := c.h - 66 * k
        for w in words
            all += w != ""
        for i, w in words {
            if (w = "")
                continue
            hit := 0, y0 := 36.2 + 15 * (i - (words.Length + 1) / 2)
            for size in [13, 12.75, 13.25, 12.5, 12, 11.5] {
                t := Letters.Make(w, "R", Round(size * k, 2)), x := Round(mid - t.wide / 2)
                for dy in [0, -1, 1, -2, 2]
                    if ((s := Letters.Near(c, t, x, Round(top + (y0 + dy) * k), 1, 3).s) > hit)
                        hit := s
                if (hit > 0.85)
                    break
            }
            sum += hit / all
            if (hit < 0.45)
                break
        }
        return sum
    }
}
; Finds an item in the hotbar by its name: "GPS", or "Equipment" and "Bag" on two
; lines. Returns its key and where its box starts, or 0.
SlotOf(words*) {
    best := 0, top := 0.66
    for b in Slots.Look()
        if ((s := Slots.Fits(b, words)) > top)
            top := s, best := {slot: b.key, x: b.x, s: s}
    return best
}
; the same with several ways to write it, each one a list of lines
SlotOfAny(names) {
    best := 0, list := Slots.Look()
    for words in names
        for b in list
            if ((s := Slots.Fits(b, words)) > (best ? best.s : 0.66))
                best := {slot: b.key, x: b.x, s: s}
    return best
}
; everything in the hotbar that the macro can use: name -> {slot, x}
Tools() {
    static all := [["GPS", [["GPS"]]], ["Snow globe", [["Magical", "Snow", "Globe"], ["Magical", "Snowglobe"], ["Snow", "Globe"]]], ["Whistle", [["Traveler's", "Whistle"], ["Travelers", "Whistle"]]], ["Harpoon gun", [["Harpoon"], ["Harpoon", "Gun"]]]
        , ["Equipment Bag", [["Equipment", "Bag"]]], ["Magic Mirror", [["Magic", "Mirror"]]], ["Bottomless Present", [["Bottomless", "Present"]]], ["Glider", [["Glider"], ["Cloud", "Glider"]]], ["Quest Book", [["Quest", "Book"]]], ["Bestiary", [["Bestiary"]]]]
    out := Map(), list := Slots.Look()
    for t in all {
        best := 0
        for words in t[2]
            for b in list
                if (!best && (s := Slots.Fits(b, words)) > 0.66)
                    best := {slot: b.key, x: b.x}
        if best
            out[t[1]] := best
    }
    return out
}

; ================================================================ bait line ====
; "Current Bait: Squid [x1,222]" stands above the hotbar while you hold your rod.
; The name is compared with the names of all baits, so it can't be misread.
class BaitLine {
    static cap := Grabber(), from := 0, left := ""
    static half := 330
    static size => 19.75 * Compass.k
    static row => Round(109 * Compass.k)
    ; the name of the bait, "?" if there is one with an unknown name, "" if there's none.
    ; left: how many there are, or ""
    static Name() {
        this.left := ""
        c := this.cap, c.Grab(View, View.w // 2 - this.half, View.h - this.row - 27, this.half * 2, 40)
        t := Letters.Make("Current Bait:", "I", this.size), best := {s: 0.55}
        ; first where it was the last time
        if this.from
            best := Letters.Near(c, t, this.from, 27, 1, 1, 1)
        if (best.s < 0.6) {
            best := {s: 0.55, x: 0, y: 0}, x := 4
            while (x < this.half - 50) {
                for y in [27, 26, 28]
                    if ((s := Letters.Fit(c, t, x, y)) > best.s)
                        best := {s: s, x: x, y: y}
                x++
            }
            if !best.x
                return ""
        }
        this.from := best.x, this.left := ""
        pen := best.x + Letters.Width("Current Bait: ", "I", this.size), y := best.y, gap := Letters.Width(" ", "I", this.size)
        open := Letters.Make("[", "I", this.size), top := 0.5, name := "?"
        for n in this.All() {
            wide := Letters.Width(n, "BI", this.size)
            if (pen + wide > c.w - 24 || Letters.Near(c, open, pen + wide + gap, y, 1, 2).s < 0.55)
                continue
            u := Letters.Make(n, "BI", this.size)
            for ch in [1, 0, 2]
                if ((s := Letters.Near(c, u, pen, y, ch, 1, 0).s) > top)
                    top := s, name := n
        }
        if (name != "?")
            this.left := this.Count(c, pen + Letters.Width(name, "BI", this.size) + gap, y)
        return name
    }
    ; the number in "[×1,222]" that starts here. "" if it can't be read
    static Count(c, x, y) {
        size := this.size, x += Letters.Width("[×", "I", size), n := ""
        loop 9 {
            m := Gps.Digit(c, "0123456789", x, y, 0, size, "I"), ch := m.ch
            if (m.s < 0.6) {
                ; the end, or a comma?
                m := Letters.Near(c, Letters.Make(",", "I", size), x, y), e := Letters.Near(c, Letters.Make("]", "I", size), x, y, 1, 2).s
                if (n = "" || Max(m.s, e) < 0.55)
                    break
                if (e > m.s)
                    return Integer(n)
                ch := ","
            } else
                n .= ch
            x += Letters.Width(ch, "I", size) + 0.5 * (m.x - Round(x))
        }
        return ""
    }
    ; every bait it knows, and the ones you typed in yourself
    static All() {
        static known := 0
        if !known
            known := StrSplit(BaitNames(), "|")
        out := known
        for n in StrSplit(Cfg["BaitList"], "|", " ")
            if (n != "" && !HasItem(known, n))
                out := out.Clone(), out.Push(n)
        return out
    }
}
HasItem(list, v) {
    for i, x in list
        if (x = v)
            return i
    return 0
}
BaitNames() => (
    "Ant|Astrolure|Aurora Bait|Bagel|Barnacle Cluster|Beach Ball|Beached Pearl|Beetle Grub|Berry Vine|Bio-Infused Coral|Black Licorice|Blackwater Leech|"
    . "Blue Ghost Firefly|Bread Crumbs|Cacti Pulp|Candy Cane Cluster|Candy Corn|Candy Corn Cluster|Carrot Sticks|Centipede|Chitin Pellets|Chocolate Fish|Coal|"
    . "Colossal Ink Bait|Cookie Crumble|Coral|Corn|Corvid Algae|Cranberry Cluster|Crawlurion|Cricket|Crustacean Mix|Crystal Bananas|Deep Coral|Dragonfly|"
    . "Earthworm|Ember Berries|Firefly|Fish Head|Flakes|Frostnova Bait|Frozen Larva|Fruitcake Flakes|Gale Grub|Garbage|Gingerbread Grub|Glass Beetle|"
    . "Glitched Beetle|Glowworm|Gobstopper|Golden Coin|Golden Shrimp Bait|Golden Tentacle|Golden Worm|Gombak Bent-Winged Firefly|Gourd Bites|Gummy Fish|"
    . "Gurt Flakes|Hallow-Pop|Hangman's Hook|Holly Berry|Hourglass Bait|Ice Flakes|Insect|Instant Catcher|Kraken Tentacle|Krill|Lagoon Leech|Licorice|"
    . "Loopy Five Firefly|Lucky|Luminous Flakes|Luminous Larva|Lushrooms|Maggot|Magnet|Marshmallow Chicks|Meteor|Minnow|Mist Worms|Mistletoe Cluster|Moonhaze|"
    . "Nectar|Neuro Slug|Night Shrimp|Nightmare Larva|Noctic Larva|Northstar Bait|Nullbit|Obsidian-Bone|Peppermint Worm|Phantom Leech|Phosphor Jelly|"
    . "Pumpkin Pieces|Rapid Catcher|Sapphire Krill|Seaweed|Shady Larva|Shark Head|Shrimp|Singularity|Small Pebbles|Snail|Snare|Sour Gummy Worm|"
    . "Sour Jelly Candy|Squid|Stag Beetle|Star|Starlight Worm|Stud Bait|Super Flakes|Taco|Taffy Pieces|Toxic Jelly Core|Trench Grubs|Truffle Worm|"
    . "Tryhard Worm|UFO|Umbrella|Weird Algae|Whale Bait|Worm")

; ============================================================== switching bait ====
; Uses the baits on your list from top to bottom. When one is used up, it opens the
; Equipment Bag, looks for the next one and presses Equip under it.
global Baits := NewBaits()
NewBaits() => {out: Map(), tries: 0, next: 0, was: "", told: false, gone: 0, left: ""}
BaitList() {
    out := []
    for n in StrSplit(Cfg["BaitList"], "|", " ")
        if (n != "")
            out.Push(n)
    return out
}
; before a cast, with the rod in your hand.  False if it was interrupted
BaitTurn() {
    if (!Cfg["BaitAuto"] || !BaitList().Length || A_TickCount < Baits.next)
        return true
    if (!WaitForHotbar(3000) || !TakeRodOut())
        return false
    ; the line can still be on its way back after a catch
    now := ""
    loop 6 {
        if ((now := BaitLine.Name()) != "")
            break
        if !Nap(130)
            return false
    }
    list := BaitList()
    if (now = "None")
        now := ""
    if (now != "" && (n := BaitLine.left != "" ? BaitLine.left : Reader.Bait()) != "")
        Baits.left := n
    left := Baits.left = "" ? 999 : Baits.left
    if (now = "" && Baits.was != "" && !Baits.out.Has(Baits.was)) {
        ; there were many left a moment ago? Then look again first
        if (++Baits.gone < (left < 15 ? 1 : 3)) {
            Baits.next := A_TickCount + 2000
            return true
        }
        Baits.out[Baits.was] := 1
        AddLog("Out of " Baits.was)
    }
    ; with only a few left it looks before every cast
    Baits.gone := 0, Baits.next := A_TickCount + (now = "" || left <= 30 ? 0 : 20000)
    loop list.Length + 1 {
        want := ""
        for n in list
            if !Baits.out.Has(n) {
                want := n
                break
            }
        if (want = "") {
            if !Baits.told {
                Baits.told := true
                AddLog("All baits on your list are used up" (now = "" ? "" : ". Staying with " now))
                if Cfg["TellBait"]
                    Discord.Say("All baits on your list are used up", now = "" ? "The macro keeps fishing without bait." : "Staying with " now ".", 0xF08A7E)
            }
            Baits.next := A_TickCount + 600000
            return true
        }
        if (now = want) {
            Baits.was := now, Baits.tries := 0
            return true
        }
        r := PickBait(want)
        if (r = "interrupted")
            return false
        if (r = "ok") {
            AddLog("Switched to " want (now = "" ? "" : " (it was " now ")"))
            if (Cfg["TellBait"] && Baits.was != "")
                Discord.Say("Switched bait to " want, now = "" ? Baits.was " was used up." : "It was " now ".", 0x7CCB62)
            Baits.was := want, Baits.tries := 0, Baits.next := 0, Baits.left := ""
            Stats.bait := Stats.baitSeen := "", Stats.baitGone := 0, Stats.baitTold := false, Stats.baitAt := 0
            return true
        }
        if (r = "none") {
            Baits.out[want] := 1
            AddLog("No " want " in your Equipment Bag")
            continue
        }
        ; the bag didn't open, or its words couldn't be read
        AddLog("Couldn't switch to " want ": " r)
        Baits.next := A_TickCount + (++Baits.tries >= 3 ? 1800000 : 90000)
        return true
    }
    return true
}
; how many baits are left, or ""
BaitLeft() {
    BaitLine.Name()
    return BaitLine.left != "" ? BaitLine.left : Reader.Bait()
}
; Is there another bait on the list for when this one is used up?
MoreBait() {
    for n in BaitList()
        if (!Baits.out.Has(n) && n != Baits.was)
            return true
    return false
}
; Opens the bag and presses Equip under this bait. "ok", "none" if you don't have it,
; "interrupted", or what went wrong.
PickBait(name) {
    global HeldOther
    SetStatus("Switching bait to " name)
    SeeHotbar()
    if !(p := SlotOf("Equipment", "Bag"))
        return "there's no Equipment Bag in your hotbar"
    HeldOther := true
    if !HoldSlot(p.slot, p.x)
        return Alive() ? "the Equipment Bag didn't come out" : "interrupted"
    r := EquipBait(name)
    if (r != "ok" && r != "none" && r != "interrupted")
        KeepScreen("bait", ReadWords(0.05, 0.05, 0.93, 0.85, 1))
    if (r = "interrupted" || !BackToRod())
        return "interrupted"
    if (r != "ok")
        return r
    ; the line above the hotbar shows if it really worked
    loop 14 {
        if !Nap(150)
            return "interrupted"
        if ((now := BaitLine.Name()) = name)
            return "ok"
    }
    KeepScreen("bait")
    return now = "" ? "the game doesn't show it" : "the game still shows " now
}
EquipBait(name, panel := BaitPanel) {
    box := 0
    loop 7 {
        if !Nap(400)
            return "interrupted"
        if (box := panel())
            break
        ; nothing opened by itself? Then use the bag like any other item
        if (A_Index = 3 && !WinText.off) {
            lines := ReadWords(0.05, 0.05, 0.93, 0.85, 1)
            if (!FindWords(lines, "Search") && !FindWords(lines, "Equip") && !FindWords(lines, "Fishing Rods") && !ClickItem())
                return "interrupted"
        }
    }
    if !box
        return WinText.off ? "Windows can't read text here" : "couldn't find the list in your Equipment Bag"
    ; is it already showing? Then search for it, then turn the wheel
    if ((r := PressEquip(box, name, &before)) != "")
        return r
    if box.search {
        if (!ClickAt(box.x + box.w * 0.5, box.y + box.h / 2) || !Nap(200) || !PasteText(name) || !Nap(700))
            return "interrupted"
        r := PressEquip(box, name, &found)
        ; a rod's name can stand in two lines. But when only one rod is left, it's that one
        if (r = "" && box.HasProp("rods") && (all := FindWords(found, "Equip", true)).Length = 1 && all[1].gap = 0) {
            if (!ClickAt(all[1].mx, all[1].my) || !Nap(450))
                return "interrupted"
            r := "ok"
        }
        ; let go of the search box, and leave it empty like it was
        Tap("Enter")
        if (!Nap(150) || !ClickAt(box.x + box.w * 0.5, box.y + box.h / 2) || !Nap(150))
            return "interrupted"
        Send "^a{Backspace}{Enter}"
        if !Nap(350)
            return "interrupted"
        if (r != "")
            return r
        ; the search left nothing over, so it isn't in there
        if (FindWords(before, "Equip") && !FindWords(found, "Equip"))
            return "none"
    }
    last := 0, same := 0
    loop 90 {
        MoveMouse(box.x + box.w * 0.5, box.y + 260)
        Click "WheelDown 2"
        if !Nap(260)
            return "interrupted"
        if ((r := PressEquip(box, name, &seen)) != "")
            return r
        same := Alike(last, seen) ? same + 1 : 0, last := seen
        if (same >= 3)
            break
    }
    return last && FindWords(last, "Equip") ? "none" : "couldn't read the names in your Equipment Bag"
}
; The search box above the baits is the one furthest to the right. The bag can also show
; bobbers and lanterns there, then the tab for the baits is clicked first.
BaitPanel() {
    lines := ReadWords(0.3, 0.05, 0.68, 0.8, 1), best := 0
    if (FindWords(lines, "Bobbers") && (tab := FindWords(lines, "Baits"))) {
        if (!ClickAt(tab.mx, tab.my) || !Nap(350))
            return 0
        lines := ReadWords(0.3, 0.05, 0.68, 0.8, 1)
    }
    for f in FindWords(lines, "Search", true)
        if (f.x > View.w * 0.45 && (!best || f.x > best.x))
            best := f
    if best
        return {x: best.x - 8, y: best.y - 6, w: 250, h: best.h + 12, search: true}
    ; something is written in the box? Then from the title above it
    for word in ["Baits", "Bait"]
        for f in FindWords(lines, word, true)
            if (f.x > View.w * 0.45 && f.gap = 0 && (!best || f.y < best.y))
                best := f
    return best ? {x: best.mx - 125, y: best.y + best.h + 12, w: 250, h: 30, search: false} : 0
}
; Looks for the name and presses the button right below it. "" if it isn't showing.
PressEquip(box, name, &lines := 0) {
    lines := ReadWords(Max(0, box.x - 40) / View.w, box.y / View.h, Min(View.w - box.x, box.HasProp("wide") ? box.wide : 360) / View.w, Min(View.h - box.y - 80, 760) / View.h, 2)
    n := 0
    for f in FindWords(lines, name, true)
        if (!n && WholeName(lines, f, name))
            n := f
    if !n
        return ""
    ; the nearest button, and what it really says: "Unequip" has "Equip" in it
    best := 0
    for word in ["Equip", "Equipped", "Unequip"]
        for f in FindWords(lines, word, true)
            if (f.my > n.my + 8 && f.my < n.my + 130 && Abs(f.mx - n.mx) < 130 && (!best || f.my < best.my - 6 || f.my < best.my + 6 && f.gap < best.gap))
                best := f, best.word := word
    if !best {
        ; it's cut off at the bottom: one more turn of the wheel
        MoveMouse(n.mx, n.my)
        Click "WheelDown"
        return Nap(300) ? "" : "interrupted"
    }
    if (best.word != "Equip")
        return "ok"
    if (!ClickAt(best.mx, best.my) || !Nap(450))
        return "interrupted"
    return "ok"
}
; "Coral" is also a part of "Deep Coral", and that's another bait
WholeName(lines, f, name) {
    all := BaitLine.All()
    for r in RodList()
        if (r.name = name) {
            all := []
            for q in RodList()
                all.Push(q.name)
            break
        }
    for n in all
        if (n != name && InStr(n, name))
            for g in FindWords(lines, n, true)
                if (Abs(g.my - f.my) < 8 && g.x < f.x + f.w && f.x < g.x + g.w)
                    return false
    return true
}
; keeps a picture of the game when something didn't work, at most a few each day
KeepScreen(why, lines := 0) {
    static n := 0
    if (++n > 25 || !View.hwnd)
        return ""
    try {
        dir := A_ScriptDir "\problems\" why, file := dir "\" FormatTime(, "MMdd-HHmmss") ".jpg"
        DirCreate dir
        shot := Grabber(), shot.Grab(View, 0, 0, View.w, View.h)
        SavePng(shot.Picture(), file)
        ; and what was read there
        if lines {
            text := ""
            for l in lines
                text .= l.text "`t" (l.words.Length ? Round(l.words[1].x) "," Round(l.words[1].y) " " Round(l.words[1].h) : "") "`r`n"
            FileAppend text, StrReplace(file, ".jpg", ".txt")
        }
        return file
    }
    return ""
}

; ================================================================== compass ====
; The compass at the top of the game shows which way the camera looks. Here that's a
; number: west is 0 (that way X goes up), south 90 (Z goes up), east 180, north 270.
class Compass {
    static names := [["W", 0], ["SW", 45], ["S", 90], ["SE", 135], ["E", 180], ["NE", 225], ["N", 270], ["NW", 315]]
    static cap := Grabber(), last := "", at := 0
    ; measured in a window that's 1369 high. In another one everything can be bigger
    static k := 1
    static size => 13.5 * this.k
    static reach => 106.7 * this.k
    static half => Round(124 * this.k)
    static line => Round(16 * this.k)
    ; the heading, or "" if the compass isn't there
    static Read() {
        this.cap.Grab(View, View.w // 2 - this.half, 0, this.half * 2, Round(26 * this.k))
        h := ""
        if (this.last != "" && A_TickCount - this.at < 2500)
            h := this.Near(this.last, 34)
        if (h = "")
            h := this.Search()
        if (h != "")
            this.last := h, this.at := A_TickCount
        else if (View.h > 900 && View.h != 1369 && A_TickCount - this.at > 3000)
            ; never seen for a while: maybe it's as much bigger as the window is
            this.k := this.k = 1 ? View.h / 1369 : 1
        return h
    }
    static Letter(name) => Letters.Make(name, "I", this.size)
    ; how well a name fits when the camera looks this way.  &off: where it really is
    static Check(i, h, rx, &x) {
        n := this.names[i], t := this.Letter(n[1]), d := Turn(n[2] - h)
        if (Abs(d) > 52)
            return -1
        m := Letters.Near(this.cap, t, this.half + this.reach * Sin(d * 0.0174533) - t.wide / 2, this.line, 1, rx, 1)
        x := m.x + t.wide / 2 - this.half
        return m.s
    }
    static Near(was, range) {
        best := 0, top := 0.62
        for i, n in this.names {
            d := Turn(n[2] - was)
            if (Abs(d) > 40)
                continue
            s := this.Check(i, was, Round(range * 1.86 * this.k * Cos(d * 0.0174533)), &x)
            if (s > top && Abs(x) < 90 * this.k)
                top := s, best := i, at := x
        }
        if !best
            return ""
        ; After a turn by 45 degrees, the W of "SW" stands where the "W" was. So the next
        ; name must be at its place too.
        h := Turn(this.names[best][2] - ASin(at / this.reach) * 57.29578), side := at > 0 ? -1 : 1
        if (this.Check(Mod(best - 1 + side + 8, 8) + 1, h, 2, &x) < 0.55)
            return ""
        return this.Exact(h)
    }
    ; looks for any of the four letters, then finds out which name it belongs to
    static Search() {
        c := this.cap, best := "", top := 0
        for ch in ["W", "S", "N", "E"] {
            t := this.Letter(ch), x := this.half - Round(88 * this.k)
            while (x < this.half + 80 * this.k) {
                if ((s := Letters.Fit(c, t, x, this.line)) > 0.7 || s > 0.4 && (s := Letters.Near(c, t, x, this.line, 1, 0, 1).s) > 0.7)
                    for i, n in this.names
                        if (at := InStr(n[1], ch)) {
                            mid := x - (at = 2 ? Letters.Width(SubStr(n[1], 1, 1), "I", this.size) : 0) + this.Letter(n[1]).wide / 2 - this.half
                            if (Abs(mid) > 92 * this.k)
                                continue
                            h := n[2] - ASin(mid / this.reach) * 57.29578, sum := this.Check(i, h, 2, &z) + 0.08 * StrLen(n[1])
                            ; its neighbors must be there too
                            for side in [-1, 1]
                                sum += 0.5 * Max(0, this.Check(Mod(i - 1 + side + 8, 8) + 1, h, 2, &z))
                            if (sum > top)
                                top := sum, best := h
                        }
                x++
            }
        }
        return top > 1 ? this.Exact(Turn(best)) : ""
    }
    ; two names give a better answer than one
    static Exact(h) {
        sum := all := 0
        for i, n in this.names
            if ((s := this.Check(i, h, 2, &x)) > 0.6 && Abs(x) < 92 * this.k)
                w := Cos(ASin(x / this.reach)) ** 2 * s, sum += w * Turn(n[2] - ASin(x / this.reach) * 57.29578 - h), all += w
        return all ? Mod(h + sum / all + 720, 360) : ""
    }
}
; the shorter way around: -180 to 180
Turn(d) => Mod(Mod(d + 180, 360) + 360, 360) - 180

; ====================================================================== GPS ====
; While the GPS is in your hand, the game shows "XYZ: 2674.1, 130.2, -641.9" above
; the hotbar. The X was red there, which made it easy to find. Since the winter update
; it's "XYZ:  17326.8, 146.6, -14251.8 | 00.0 s/s", all white and in Roboto Mono.
class Gps {
    static cap := Grabber(), size := 0, mono := 0, tries := 0, triedAt := 0, fit := 0, row := 0, from := 0, text := "", x := 0, y := 0, z := 0, at := 0, half := 190, tall := 118, wait := 0, hard := false, mid := "", mids := [], odd := 0, words := false
    ; reads the coordinates. False if they aren't on screen
    static Read() {
        if this.words
            return this.ByWords()
        c := this.cap, c.Grab(View, View.w // 2 - this.half, View.h - 180, this.half * 2, this.tall)
        if this.ReadMono(c)
            return true
        if this.mono
            return false
        if (!this.size && Cfg["GpsLook"] != "")
            v := StrSplit(Cfg["GpsLook"], "/"), this.size := v[1] / 100, this.row := Integer(v[2])
        if (!this.size && !this.Learn(c))
            return false
        if !(r := this.Look(c)) {
            ; the line can move when another one shows up below it
            if (!(m := this.Start(c, this.size, 14, this.tall - 6)) || Abs(m.y - this.row) < 2)
                return false
            this.row := m.y
            if !(r := this.Look(c))
                return false
        }
        if !this.Centered(r)
            return false
        this.x := r.v[1], this.y := r.v[2], this.z := r.v[3], this.text := r.text, this.from := r.from, this.at := A_TickCount
        return true
    }
    ; The new line: every letter is equally wide there, so it's clear where each one is
    static ReadMono(c) {
        m := this.mono, k := View.h / 1369, a := {s: 0}, usual := Round(this.tall - 25 * k)
        if m {
            ; where it was, then anywhere on that line, then on all others
            size := m.size, a := Letters.Near(c, Letters.Make("XYZ:", "M", size), m.x, m.y, 1, 2, 1)
            if (a.s < 0.72)
                a := Letters.Find(c, "XYZ:", "M", size, 4, 110, m.y - 1, m.y + 1, 1, 0.9)
            if (a.s < 0.72 && Mod(this.tries++, 4) = 0)
                a := Letters.Find(c, "XYZ:", "M", size, 4, 110, 14, this.tall - 6, 1, 0.9)
        } else if (A_TickCount - this.triedAt > 250) {
            ; How big it is: try the most likely one every time, and one of the others. It's
            ; nearly always on the same line, so only now and then look everywhere
            wide := Mod(this.tries++, 5) = 4
            for part in [1, [0.97, 1.03, 0.94, 1.06, 0.91, 1.1][Mod(this.tries, 6) + 1]] {
                b := Letters.Find(c, "XYZ:", "M", Round(12.6 * k * part, 2), 4, 110, wide ? 14 : usual - 5, wide ? this.tall - 6 : usual + 5, 1, 0.9)
                if (b.s > a.s)
                    a := b, size := Round(12.6 * k * part, 2)
                if (a.s > 0.9)
                    break
            }
            this.triedAt := A_TickCount
        }
        if (a.s < 0.72)
            return false
        y := a.y, pitch := 0.6 * size, col := 6, v := [], sum := 0, n := 0, text := ""
        loop 3 {
            one := "", dot := false
            loop 8 {
                pen := a.x + col * pitch, old := SubStr(this.text, StrLen(text one) + 1, 1), b := {s: 0, ch: ""}
                ; most of the numbers stay the same from one look to the next
                if IsNumber(old) {
                    q := Letters.Near(c, Letters.Make(old, "M", size), pen, y)
                    if (q.s > 0.93 && !this.Bigger(c, old, q, size, "M"))
                        b := q, b.ch := old
                }
                if (b.s = 0)
                    b := this.Digit(c, "0123456789" (one = "" ? "-" : ""), pen, y, 0, size, "M")
                if (one = "" && b.s < 0.9 && (q := Letters.Near(c, Letters.Make("_", "M", size), pen, y)).s > b.s)
                    b := q, b.ch := "-"
                if (!dot && IsNumber(SubStr(one, -1)) && b.s < 0.9) {
                    q := Letters.Near(c, Letters.Make(".", "M", size), pen, y)
                    if (q.s > b.s)
                        b := q, b.ch := ".", dot := true
                }
                ; (a little arrow of the game can be in front of the minus)
                if (b.s < (b.ch = "-" ? 0.35 : 0.5))
                    return false
                one .= b.ch, col++, sum += b.s, n++
                if (dot && b.ch != ".")
                    break
            }
            if !RegExMatch(one, "^-?\d{1,5}\.\d$")
                return false
            ; a comma and a space, or a space and a line at the end
            pen := a.x + (col + (A_Index = 3)) * pitch, sign := A_Index = 3 ? "|" : ","
            if (Letters.Near(c, Letters.Make(sign, "M", size), pen, y).s < 0.4 && Letters.Near(c, Letters.Make(sign, "M", size, 1), pen, y).s < 0.4)
                return false
            v.Push(Number(one)), text .= one (A_Index < 3 ? "," : ""), col += 2
        }
        if (sum / n < 0.65)
            return false
        this.mono := {x: a.x, y: y, size: size}, this.fit := sum / n
        this.x := v[1], this.y := v[2], this.z := v[3], this.text := text, this.at := A_TickCount
        return true
    }
    ; If the game ever writes this line in another way: what Windows reads there. That's
    ; slower, so it's only used when nothing else works.
    static ByWords() {
        for l in ReadWords(0.3, 0.78, 0.4, 0.17, 2) {
            t := RegExReplace(l.text, "^.*:(?=[^:]*$)"), n := []
            for from, to in Map("O", "0", "o", "0", "l", "1", "I", "1", "S", "5", "B", "8")
                t := StrReplace(t, from, to, true)
            t := RegExReplace(t, "(?<=\d) ?\. ?(?=\d)", "."), pos := 1
            while (at := RegExMatch(t, "-? ?\d+(\.\d)?", &m, pos))
                n.Push(Number(StrReplace(m[0], " "))), pos := at + m.Len[0]
            if (n.Length = 3 && RegExMatch(l.text, "i)[xyz]\W")) {
                this.x := n[1], this.y := n[2], this.z := n[3], this.text := t, this.at := A_TickCount
                return true
            }
        }
        return false
    }
    ; at the known height: first where it was, then anywhere on that line
    static Look(c) {
        if (this.from && this.Xy(c, this.from, this.row, this.size) > 0.5 && r := this.Line(c, this.from, this.row, this.size))
            return r
        m := this.Start(c, this.size, this.row - 1, this.row + 1, false)
        return m ? this.Line(c, m.x, m.y, this.size) : 0
    }
    ; finds the X and the Y. One is red and the other green, so most places can be
    ; skipped quickly
    static Start(c, size, y0, y1, colors := true) {
        t := Letters.Make("X", "SI", size), u := Letters.Make("Y", "SI", size), best := 0, top := 0.56, a := [], b := []
        loop 3
            i := t.on[A_Index], a.Push(t.y[i] * c.stride + t.x[i] * 4), i := u.on[A_Index], b.Push(u.y[i] * c.stride + (u.x[i] + Round(t.wide)) * 4)
        a1 := a[1], y := Max(Ceil(size * 0.7), y0)
        while (y <= y1) {
            x := 4, p := c.ptr + y * c.stride + 16
            while (x < this.half - 20) {
                if (!colors || ((v := NumGet(p + a1, "UInt")) >> 16 & 255) - Max(v >> 8 & 255, v & 255) > 2 && this.Tint(p, a, 16) > 28 && this.Tint(p, b, 8) > 2)
                    if (Letters.Fit(c, t, x, y, 2) > 0.45 && (s := this.Xy(c, x, y, size)) > top)
                        top := s, best := {x: x, y: y, s: s}
                x++, p += 4
            }
            y++
        }
        return best
    }
    ; how red (16) or green (8) the three surest spots of a letter are
    static Tint(p, spots, bit) {
        sum := 0
        for o in spots
            v := NumGet(p + o, "UInt"), m := v >> bit & 255, sum += m - Max(bit = 16 ? v >> 8 & 255 : v >> 16 & 255, v & 255)
        return sum
    }
    static Xy(c, x, y, size) {
        a := Letters.Fit(c, Letters.Make("X", "SI", size), x, y, 2)
        return a < 0.4 ? 0 : (a + Letters.Near(c, Letters.Make("Y", "SI", size), x + Letters.Width("X", "SI", size), y).s) / 2
    }
    ; the three numbers. Every letter has to fit, or it doesn't count
    static Line(c, x, y, size) {
        pen := x + Letters.Width("XYZ: ", "SI", size), text := "", sum := 0, n := 0, commas := 0, dot := false
        loop 32 {
            last := SubStr(text, -1), done := dot && SubStr(text, -2, 1) = ".", best := {s: 0, ch: ""}
            ; most of the numbers stay the same from one look to the next
            if (n && !done && IsNumber(was := SubStr(this.text, StrLen(text) + 1, 1))) {
                m := Letters.Near(c, Letters.Make(was, "SI", size), pen, y)
                if (m.s > 0.9 && !this.Bigger(c, was, m, size))
                    best := m, best.ch := was
            }
            if (best.s = 0) {
                if !done
                    best := this.Digit(c, (last = "" || last = "," ? "-" : "") "0123456789", pen, y, n ? 0 : 1, size)
                if (best.s < 0.7 && IsNumber(last))
                    loop parse (dot ? "" : ".") (commas < 2 ? "," : "")
                        if ((m := Letters.Near(c, Letters.Make(A_LoopField, "SI", size), pen, y)).s > best.s - 0.05)
                            m.s := Max(m.s, best.s), m.ch := A_LoopField, best := m
            }
            if (best.s < 0.5)
                break
            if !n
                y := best.y             ; can be one lower than the X
            text .= best.ch, sum += best.s, n++
            pen += Letters.Width(best.ch, "SI", size) + 0.5 * Max(-1, Min(1, best.x - Round(pen)))
            if (best.ch = ",")
                commas++, dot := false, pen += Letters.Width(" ", "SI", size)
            else if (best.ch = ".")
                dot := true
        }
        text := RTrim(text, ".,"), off := this.Off(x, text, size)
        ; The line always has its middle at the same place. If it's too long for that, the
        ; last "number" was only something white behind it
        if (this.mid != "")
            while (off - this.mid > 3.3 && StrLen(text) > 5)
                text := RTrim(SubStr(text, 1, -1), ".,"), off := this.Off(x, text, size)
        v := StrSplit(text, ",")
        if (v.Length != 3 || !IsNumber(v[1]) || !IsNumber(v[2]) || !IsNumber(v[3]) || sum / n < 0.6 || Abs(v[1]) > 99999 || Abs(v[3]) > 99999)
            return 0
        return {v: [Number(v[1]), Number(v[2]), Number(v[3])], text: text, from: x, s: sum / n, n: n, off: off}
    }
    ; Is the middle of the line where it always is? Three different positions show where
    ; that is. If it never fits any more, it learns that again.
    static Centered(r) {
        if (this.mid != "" && Abs(r.off - this.mid) > 3.3) {
            if (++this.odd > 9)
                this.mid := "", this.mids := [], this.odd := 0
            return false
        }
        this.odd := 0
        if (this.mid = "" && r.text != this.text) {
            this.mids.Push(r.off), near := sum := 0
            for m in this.mids
                if (Abs(m - r.off) < 1.8)
                    near++, sum += m
            if (near >= 3)
                this.mid := sum / near
            else if (this.mids.Length > 8)
                this.mids.RemoveAt(1)
        }
        return true
    }
    ; how far the middle of the line is away from the middle of the window
    static Off(x, text, size) => x + Letters.Width("XYZ: " StrReplace(text, ",", ", "), "SI", size) / 2 - this.half
    ; the number that fits best
    static Digit(c, set, x, y, ry, size, font := "SI") {
        all := Map(), best := {s: 0, ch: ""}
        loop parse set {
            m := Letters.Near(c, Letters.Make(A_LoopField, font, size), x, y, 1, 1, ry), m.ch := A_LoopField, all[m.ch] := m
            if (m.s > best.s)
                best := m
        }
        if (best.s < 0.4)
            return best
        ; not clear? The letters can also sit between two pixels
        if (best.s < 0.9) {
            near := best.s - 0.25
            for ch, m in all
                if (m.s > near && (h := Letters.Near(c, Letters.Make(ch, font, size, 1), x, m.y)).s > m.s) {
                    h.ch := ch, h.half := 1, all[ch] := h
                    if (h.s > best.s)
                        best := h
                }
        }
        first := best, top := 0
        for ch, m in all
            if (ch != first.ch && m.s > Max(top, first.s - 0.17) && this.More(c, first.ch, ch, first, size, font) >= 0.75)
                top := m.s, best := m
        return best
    }
    ; A 3 is a part of an 8. So if a 3 fits: are the other strokes of an 8 there too?
    ; Returns how many of them have the color of the letters, from 0 to 1.
    static More(c, a, b, at, size, font := "SI") {
        static lists := Map()
        id := a b font size "/" c.stride
        if !lists.Has(id) {
            t := Letters.Make(a, font, size), u := Letters.Make(b, font, size), near := Map(), out := []
            loop t.n
                near[t.y[A_Index] * 1000 + t.x[A_Index]] := 1
            loop u.n
                if (u.v[A_Index] > 0.7 && !near.Has(u.y[A_Index] * 1000 + u.x[A_Index]))
                    out.Push(u.y[A_Index] * c.stride + u.x[A_Index] * 4)
            lists[id] := {spots: out, on: t.on, t: t}
        }
        l := lists[id]
        if (l.spots.Length < 3)
            return 0
        p := c.ptr + at.y * c.stride + at.x * 4, r := g := b := 0
        for i in l.on
            v := NumGet(p + l.t.y[i] * c.stride + l.t.x[i] * 4, "UInt"), r += (v >> 16 & 255) / 3, g += (v >> 8 & 255) / 3, b += (v & 255) / 3
        same := 0
        for o in l.spots
            v := NumGet(p + o, "UInt"), same += Abs((v >> 16 & 255) - r) + Abs((v >> 8 & 255) - g) + Abs((v & 255) - b) < 110
        return same / l.spots.Length
    }
    static Bigger(c, ch, at, size, font := "SI") {
        loop parse "8069"
            if (A_LoopField != ch && this.More(c, ch, A_LoopField, at, size, font) >= 0.75)
                return true
        return false
    }
    ; The first time, it tries many sizes to find out how big the text is. hard: also
    ; when the X isn't red. That takes several seconds
    static Learn(c) {
        if (A_TickCount < this.wait)
            return false
        good := 0, top := 0, size := 15
        while (size < 27) {
            if ((m := this.Start(c, size, 14, this.tall - 6, !this.hard)) && (r := this.Line(c, m.x, m.y, size)) && r.s * r.n > top)
                top := r.s * r.n, good := {size: size, y: m.y, s: r.s}
            ; this one is clearly it, unless the next one is even better
            else if (good && good.s > 0.8)
                break
            size += 0.5
        }
        this.wait := A_TickCount + 4000
        ; then the exact size and height: where all the numbers fit best
        if good {
            near := good.size, y := good.y
            loop 5 {
                size := near + (A_Index - 3) * 0.25
                for dy in [0, -1, 1]
                    if ((m := this.Start(c, size, y + dy, y + dy, false)) && (r := this.Line(c, m.x, m.y, size)) && r.s * r.n > top)
                        top := r.s * r.n, good := {size: size, y: m.y}
            }
        }
        if !good
            return false
        this.size := good.size, this.row := good.y
        PutSetting("GpsLook", Round(good.size * 100) "/" good.y)
        return true
    }
}

; ============================================================= where you are ====
; Your place from the GPS, and which way the camera looks from the compass.
class Me {
    static x := 0, y := 0, z := 0, h := 0, at := 0, odd := 0
    static Look() {
        if (!Gps.Read() || (h := Compass.Read()) = "")
            return false
        ; one odd number doesn't count: you can't be 60 steps further a moment later
        past := A_TickCount - this.at, far := Sqrt((Gps.x - this.x) ** 2 + (Gps.z - this.z) ** 2)
        if (past < 1500 && far > 12 + past * 0.25 && !(this.odd && Sqrt((Gps.x - this.odd.x) ** 2 + (Gps.z - this.odd.z) ** 2) < 30)) {
            this.odd := {x: Gps.x, z: Gps.z}
            return false
        }
        this.x := Gps.x, this.y := Gps.y, this.z := Gps.z, this.h := h, this.at := A_TickCount, this.odd := 0
        return true
    }
    ; looks until it works
    static Wait(ms := 2500) {
        end := A_TickCount + ms
        loop {
            if this.Look()
                return true
            if (A_TickCount > end || !Nap(40))
                return false
        }
    }
    static Far(p) => Sqrt((p.x - this.x) ** 2 + (p.z - this.z) ** 2)
    ; the direction to a place, in compass degrees
    static To(p) => Angle(p.x - this.x, p.z - this.z)
    static Text() => this.Coords(this)
    static Coords(p) => "X " Round(p.x) "  Y " Round(p.y) "  Z " Round(p.z)
}
; direction of a step: 0 is west (X goes up), 90 is south (Z goes up)
Angle(dx, dz) {
    if (dx = 0 && dz = 0)
        return 0
    a := Abs(dx) >= Abs(dz) ? ATan(dz / dx) * 57.29578 : (dz > 0 ? 90 : -90) - ATan(dx / dz) * 57.29578
    if (Abs(dx) >= Abs(dz) && dx < 0)
        a += 180
    return Mod(a + 360, 360)
}
WayName(h) => ["W", "SW", "S", "SE", "E", "NE", "N", "NW"][Mod(Round(h / 45), 8) + 1]

; the keys that are held down for walking and driving
class Keys {
    static down := Map()
    ; from now on exactly these keys are held
    static Hold(list*) {
        for k in this.down.Clone()
            if !HasItem(list, k)
                this.Up(k)
        for k in list
            if (!this.down.Has(k) && Alive()) {
                this.down[k] := 1
                Send "{" k " down}"
            }
    }
    static Up(k) {
        if this.down.Has(k)
            this.down.Delete(k)
        Send "{" k " up}"
    }
    static Release() {
        for k in this.down.Clone()
            this.Up(k)
    }
    static Press(k, ms) {
        if !Alive()
            return
        Send "{" k " down}"
        Sleep ms
        Send "{" k " up}"
    }
}

; The camera turns with the arrow keys. How fast is measured on the way. If they don't
; do anything, it drags with the right mouse button instead.
class Camera {
    static rate := 0.12, pull := 0.4, mouse := false, duds := 0, wrong := 0
    static Turn(e, most := 400) {
        was := Compass.last
        if this.mouse {
            px := Round(Max(-260, Min(260, e / this.pull)))
            MoveMouse(View.w * 0.62, View.h * 0.35)
            if !Alive()
                return
            DllCall("mouse_event", "uint", 8, "int", 0, "int", 0, "uint", 0, "ptr", 0), Sleep(20)
            loop 10
                DllCall("mouse_event", "uint", 1, "int", Round(px * A_Index / 10) - Round(px * (A_Index - 1) / 10), "int", 0, "uint", 0, "ptr", 0), Sleep(7)
            Sleep 20
            DllCall("mouse_event", "uint", 16, "int", 0, "int", 0, "uint", 0, "ptr", 0)
            amount := px
        } else {
            ms := Max(12, Min(most, Abs(e / this.rate)))
            right := (e > 0) = (this.rate > 0)
            Keys.Press(right ? "Right" : "Left", ms)
            amount := right ? ms : -ms
        }
        if (Abs(amount) < 50 || was = "")
            return
        Sleep 45
        ; it knows about where to look now
        if (!this.mouse && was != "")
            Compass.last := Mod(was + this.rate * amount + 720, 360)
        if ((now := Compass.Read()) = "")
            return
        d := Turn(now - was)
        if (Abs(d) < 1.5) {
            if (++this.duds >= 4)
                this.mouse := !this.mouse, this.duds := 0
            return
        }
        this.duds := 0, seen := d / amount, old := this.mouse ? this.pull : this.rate
        ; the other way around? Only believe that when it happens again and again
        if (seen * old < 0) {
            if (++this.wrong < 4)
                return
            new := seen
        } else
            new := old * 0.6 + seen * 0.4
        this.wrong := 0
        if this.mouse
            this.pull := new
        else if (Abs(seen) > 0.03 && Abs(seen) < 0.6)
            this.rate := new
    }
}
; turns the camera until it looks this way
TurnTo(h, close := 4) {
    loop 45 {
        if !Alive()
            return false
        if ((now := Compass.Read()) = "") {
            if !Nap(80)
                return false
            continue
        }
        if (Abs(e := Turn(h - now)) <= close)
            return true
        Camera.Turn(e)
        if !Nap(50)
            return false
    }
    return false
}

; Takes the GPS out. "" if you hold it, else what's wrong.
HoldGps() {
    global HeldOther
    if ((Gps.words || Gps.size || Cfg["GpsLook"] != "") && Gps.Read())
        return ""
    if !WaitForHotbar(6000)
        return "interrupted"
    if !HeldOther {
        if !TakeRodOut()
            return "interrupted"
        if !Nap(150)
            return "interrupted"
        SeeHotbar()
    }
    if !(p := SlotOf("GPS"))
        return "there's no GPS in your hotbar"
    HeldOther := true
    if !HoldSlot(p.slot, p.x)
        return Alive() ? "the GPS didn't come out" : "interrupted"
    ; the letters have the size that it knows, or it finds out how big they are, or
    ; Windows reads them
    before := Gps.words
    for way in before ? ["words", "learn"] : ["known", "learn", "words"] {
        if (way = "known" && !Gps.size && Cfg["GpsLook"] = "")
            continue
        if (way = "learn")
            Gps.size := 0, Cfg["GpsLook"] := ""
        Gps.words := way = "words" && !WinText.off
        loop way = "known" ? 10 : 4 {
            Gps.wait := 0, Gps.hard := way = "learn" && A_Index = 4
            if Gps.Read() {
                Gps.hard := false
                if (Gps.words && !before)
                    AddLog("The GPS looks different than I know it. Windows reads it now, that's a bit slower")
                return ""
            }
            if !Nap(way = "known" ? 130 : 300)
                return "interrupted"
        }
    }
    Gps.hard := Gps.words := false
    KeepScreen("gps")
    return "couldn't read the coordinates"
}

; ==================================================================== walking ====
; Goes along the points, always looking where it is. The keys for the right direction
; are pressed at once, and the camera turns along. If it doesn't get any closer, it
; jumps, then goes around on one side and then on the other.
; Returns "ok", "stuck", "lost" (no coordinates) or "interrupted".
WalkPath(path, last := 1.7, patience := 9, from := 1) {
    i := from, best := 1000000, bestAt := A_TickCount, tries := 0, aside := 0, asideTo := 0, hopAt := 0
    Me.at := A_TickCount
    while (i <= path.Length) {
        if !Alive() {
            Keys.Release()
            return "interrupted"
        }
        if !Me.Look() {
            gone := A_TickCount - Me.at
            if (gone > 700)
                Keys.Hold()
            if (gone > 2500 && (bad := HoldGps()) != "") {
                if (bad = "interrupted")
                    return "interrupted"
                if (gone > 9000)
                    return "lost"
            }
            Sleep 25
            continue
        }
        p := path[i], d := Me.Far(p), done := d < (i = path.Length ? last : 2.4)
        ; also when it went past it
        if (!done && i < path.Length && d < 6) {
            q := path[i + 1], done := (Me.x - p.x) * (q.x - p.x) + (Me.z - p.z) * (q.z - p.z) > 0
        }
        if done {
            if (p.jump && i < path.Length)
                Hop()
            i++, best := 1000000, bestAt := A_TickCount, tries := 0, aside := 0
            continue
        }
        if (d < best - 0.6)
            best := d, bestAt := A_TickCount
        else if (A_TickCount - bestAt > 1100 && A_TickCount > aside) {
            if (++tries > patience) {
                Keys.Release()
                return "stuck"
            }
            ; 1 jump, 2 jump to the right, 3 to the left, then further and further around
            bestAt := A_TickCount + 500, side := tries & 1 ? -1 : 1
            if (tries = 1)
                Hop()
            else {
                asideTo := Me.To(p) + side * (tries < 4 ? 62 : tries < 7 ? 95 : 140), aside := A_TickCount + 350 + tries * 170
                bestAt := aside + 300, best := d + 6, hopAt := A_TickCount + 200
            }
        }
        if (hopAt && A_TickCount > hopAt)
            hopAt := 0, Hop()
        Steer(A_TickCount < aside ? asideTo : Me.To(p), d, i = path.Length)
    }
    Keys.Release()
    return Alive() ? "ok" : "interrupted"
}
Hop() {
    Keys.Press("Space", 70)
}
; Walks this way for a moment. d is how far it is to the next point.
Steer(to, d := 50, end := false) {
    e := Turn(to - Me.h), k := Mod(Round(e / 45) + 8, 8) + 1
    sets := [["w"], ["w", "d"], ["d"], ["s", "d"], ["s"], ["s", "a"], ["a"], ["w", "a"]]
    ; the last steps are short, so that it doesn't walk too far
    if (end && d < 5) {
        if (Abs(e) > 14)
            Keys.Hold(), Camera.Turn(e, 200)
        else
            Keys.Hold("w"), Sleep(Round(Max(25, Min(140, d * 38)))), Keys.Hold(), Sleep(70)
        return
    }
    Keys.Hold(sets[k]*)
    if (Abs(e) > 3.5)
        Camera.Turn(e, Abs(e) > 60 ? 260 : 110)
    else
        Sleep 20
}
; the point of a path that's closest
ClosestOn(path, &far) {
    far := 1000000, at := 1
    for i, p in path
        if ((d := Me.Far(p)) < far)
            far := d, at := i
    return at
}

; Steers a boat. A boat answers late: what you press now still turns it a second later, and
; the coordinates only show that afterwards. So this keeps in mind which keys were pressed
; and how much of that can't be seen yet. How fast the boat turns, how late it answers, and
; which key is which side, it learns on the way.
class Helm {
    static rate := 60, lags := [0.22, 0.33, 0.45, 0.6], lag := 2, fits := [], keys := [], marks := [], sum := 0
    static Reset() => (this.keys := [], this.marks := [], this.sum := 0)
    ; the key that's held from now on: 1 = D, -1 = A, 0 = none
    static Hold(key, t) {
        if (this.keys.Length && this.keys[this.keys.Length].k = key)
            return
        if this.keys.Length
            this.keys[this.keys.Length].to := t
        this.keys.Push({k: key, from: t, to: 0})
        while (this.keys.Length > 1 && t - this.keys[1].to > 6000)
            q := this.keys.RemoveAt(1), this.sum += q.k * (q.to - q.from) / 1000
    }
    ; For how many seconds were the keys held? all: altogether. late: how much of it can't
    ; be seen yet, if the boat answers this late
    static Held(t, c, &all, &late) {
        all := this.sum, late := 0
        for q in this.keys {
            if !q.k
                continue
            a := (t - (q.to ? q.to : t)) / 1000, b := (t - q.from) / 1000
            all += q.k * (b - a), late += q.k * ((a + 2 * c) * Exp(-a / c) - (b + 2 * c) * Exp(-b / c))
        }
    }
    ; Where it will point if no key is held from now on. head: where it goes now
    static Soon(head, t, learn) {
        if !this.fits.Length
            for c in this.lags
                this.fits.Push({xx: 0, xy: 0, yy: 0})
        mark := {t: t, h: head, s: []}, best := this.lag, left := 0
        for i, c in this.lags {
            this.Held(t, c, &all, &late), mark.s.Push(all - late)
            if (i = this.lag)
                left := late
        }
        if learn {
            this.marks.Push(mark)
            while (this.marks.Length > 2 && t - this.marks[2].t > 900)
                this.marks.RemoveAt(1)
            m := this.marks[1], dh := Turn(head - m.h), ds := mark.s[this.lag] - m.s[this.lag]
            if ((Abs(ds) > 0.12 || Abs(dh) > 8) && Abs(dh) < 150) {
                off := []
                for i, f in this.fits
                    d := mark.s[i] - m.s[i], f.xx := f.xx * 0.98 + d * d, f.xy := f.xy * 0.98 + d * dh, f.yy := f.yy * 0.98 + dh * dh, off.Push(f.yy - f.xy ** 2 / Max(0.01, f.xx))
                for i, o in off
                    if (o < off[best] && o < off[this.lag] * 0.85 && this.fits[i].xx > 1.5)
                        best := i
                f := this.fits[best], r := (f.xy + 60 * 0.6) / (f.xx + 0.6), this.lag := best
                this.rate := r >= 0 ? Max(18, Min(220, r)) : Min(-18, Max(-220, r))
            }
        } else
            this.marks := []
        return head + this.rate * left
    }
}
; ==================================================================== driving ====
; Drives along the points. It always aims at a place further along the way, so it stays on
; the line. Where the boat points is seen from where it moves.
; Returns the same as WalkPath.
SailPath(path, from := 1) {
    if !path.Length
        return "ok"
    trail := [], tries := 0, back := 0, backKey := "a", slow := 0, line := Track(path, from), Helm.Reset(), Me.at := A_TickCount
    loop {
        if !Alive() {
            Keys.Release()
            return "interrupted"
        }
        if !Me.Look() {
            gone := A_TickCount - Me.at
            if (gone > 900)
                Keys.Hold(), Helm.Hold(0, A_TickCount)
            if (gone > 3000 && HoldGps() = "interrupted")
                return "interrupted"
            if (gone > 12000)
                return "lost"
            Sleep 15
            continue
        }
        t := A_TickCount, trail.Push({x: Me.x, z: Me.z, t: t})
        while (trail.Length > 2 && t - trail[2].t > 220)
            trail.RemoveAt(1)
        a := trail[1], far := Me.Far(a), v := t > a.t ? far / (t - a.t) * 1000 : 0
        ; the end of the way?
        left := line.Go(Me), ahead := Me.Far(line.end)
        if (ahead < Max(12, v * 0.3) || left < Max(9, v * 0.25) && ahead < 50)
            break
        ; backwards for a moment, to get free
        if (t < back) {
            Keys.Hold("s", backKey), slow := t, Helm.Reset()
            Sleep 40
            continue
        }
        if (v > 6)
            slow := t
        else if (slow = 0)
            slow := t + 2500
        else if (t - slow > 3200) {
            if (++tries > 9) {
                Keys.Release()
                ; close enough to swim?
                return ahead < 90 ? "ok" : "stuck"
            }
            back := t + 1500 + tries * 300, backKey := tries & 1 ? "a" : "d", slow := back + 1500
            continue
        }
        want := 0, bend := 0
        if (far > 1.6 && v > 5) {
            head := Angle(Me.x - a.x, Me.z - a.z), aim := line.Ahead(Max(45, v * 1.35)), at := {x: Me.x + (Me.x - a.x) / Max(0.05, (t - a.t) / 1000) * 0.15, z: Me.z + (Me.z - a.z) / Max(0.05, (t - a.t) / 1000) * 0.15}
            e := Turn(Angle(aim.x - at.x, aim.z - at.z) - Helm.Soon(head, t, v > 18))
            if (Abs(e) > Max(3, Abs(Helm.rate) * 0.05))
                want := e * Helm.rate > 0 ? 1 : -1
            q := line.Ahead(v * 1.6 + 40), bend := Turn(Me.To(q) - head) * 0.0174533
        } else
            Helm.marks := []
        ; sharp turns need less speed, and so does the end
        limit := Max(24, Min(140, Sqrt(50 * ahead), Abs(Helm.rate) * 0.0174533 * 34 / Max(0.02, 1 - Cos(bend)))), keep := v > limit * 1.12 ? ["s"] : v > limit ? [] : ["w"]
        if want
            keep.Push(want = 1 ? "d" : "a")
        Keys.Hold(keep*), Helm.Hold(want, A_TickCount)
        Sleep 10
    }
    ; Slow down, but don't go backwards. n is the direction it was going in
    Keys.Hold("s"), end := A_TickCount + 2600, was := {x: Me.x, z: Me.z, t: A_TickCount}, n := {x: (Me.x - a.x) / Max(0.1, far), z: (Me.z - a.z) / Max(0.1, far)}
    while (A_TickCount < end) {
        if !Nap(70)
            break
        if !Me.Look()
            continue
        if (((Me.x - was.x) * n.x + (Me.z - was.z) * n.z) / Max(1, A_TickCount - was.t) * 1000 < 12)
            break
        was := {x: Me.x, z: Me.z, t: A_TickCount}
    }
    Keys.Release()
    return Alive() ? "ok" : "interrupted"
}
; The line through the points, and how far along it you are
class Track {
    __New(path, from := 1) {
        this.p := [], this.at := [], sum := 0
        for i, q in path
            if (i >= from - 1) {
                if (this.p.Length)
                    sum += Sqrt((q.x - this.p[this.p.Length].x) ** 2 + (q.z - this.p[this.p.Length].z) ** 2)
                this.p.Push(q), this.at.Push(sum)
            }
        this.long := sum, this.done := 0, this.end := this.p[this.p.Length], this.seg := 1
    }
    ; finds the closest place on the line, but never goes back. Returns how much is left
    Go(me) {
        best := 1000000, n := this.p.Length, at := this.done
        loop Min(4, n - this.seg) {
            i := this.seg + A_Index - 1, a := this.p[i], b := this.p[i + 1], dx := b.x - a.x, dz := b.z - a.z, len := dx * dx + dz * dz
            if (len < 0.01)
                continue
            k := Max(0, Min(1, ((me.x - a.x) * dx + (me.z - a.z) * dz) / len)), s := this.at[i] + k * Sqrt(len)
            d := Sqrt((a.x + k * dx - me.x) ** 2 + (a.z + k * dz - me.z) ** 2) + Max(0, s - this.done - 60) * 0.35
            if (s >= this.done - 1 && d < best)
                best := d, at := s, seg := i
        }
        if (best < 1000000)
            this.done := Max(this.done, at), this.seg := seg
        return this.long - this.done
    }
    ; the place this far further along
    Ahead(far) {
        s := Min(this.long, this.done + far), i := this.seg
        while (i < this.p.Length - 1 && this.at[i + 1] < s)
            i++
        if (this.p.Length < 2)
            return this.end
        a := this.p[i], b := this.p[i + 1], len := this.at[i + 1] - this.at[i], k := len < 0.01 ? 1 : Max(0, Min(1, (s - this.at[i]) / len))
        return {x: a.x + (b.x - a.x) * k, z: a.z + (b.z - a.z) * k}
    }
}
; Gets into the boat. The seat is close to where it was the last time.
GetIn(at) {
    if InBoat()
        return "ok"
    for s in [[0, 0], [5, 0], [-5, 0], [0, 5], [0, -5], [9, 9], [-9, 9], [9, -9], [-9, -9], [16, 0], [0, 16], [-16, 0], [0, -16], [22, 14], [14, 22], [-22, 14], [-14, 22], [22, -14], [14, -22], [-22, -14], [-14, -22]] {
        r := WalkPath([{x: at.x + s[1], z: at.z + s[2], jump: false}], 2.4, 3)
        if (r = "interrupted" || r = "lost")
            return r
        loop 2 {
            Me.Wait(600), p := {x: Me.x, y: Me.y, z: Me.z}
            Keys.Press("e", A_Index = 1 ? 110 : 1200)
            loop 5 {
                if !Nap(130)
                    return "interrupted"
                if InBoat()
                    return "ok"
            }
            ; no speed to be seen, but did E move you?
            if (!Seat.seen && Me.Wait(600) && (A_Index = 2 || Me.Far(p) > 0.6 || Abs(Me.y - p.y) > 0.6) && Seat.Feel()) {
                Seat.felt := true
                return "ok"
            }
            if !Alive()
                return "interrupted"
        }
        if (A_Index = 2)
            KeepScreen("seat")
        ; talking to the boat person again by mistake?
        if (A_Index < 6 && !EndTalk())
            return "interrupted"
    }
    return "couldn't get into the boat"
}
EndTalk() {
    if (no := FindWords(ReadWords(0.3, 0.2, 0.69, 0.62, 1), "Nevermind"))
        return ClickAt(no.mx, no.my) && Nap(700)
    return Alive()
}
GetOut() {
    loop 6 {
        if !InBoat()
            return "ok"
        Hop()
        if !Nap(700)
            return "interrupted"
        if Seat.felt {
            Seat.felt := Seat.Feel()
            if !Alive()
                return "interrupted"
            continue
        }
        loop 4 {
            if !InBoat()
                return "ok"
            if !Nap(150)
                return "interrupted"
        }
    }
    return "couldn't get out of the boat"
}
; In a boat, the game shows "Speed: 55 S/ps" right above the coordinates. One look can
; miss it, so it takes three until you're really out of the boat. raw: just this look
InBoat(raw := false) {
    static was := false, miss := 0
    now := SpeedLine()
    if now
        miss := 0, Seat.seen := true
    if raw
        return now
    if Seat.felt
        return true
    if (!now && was && ++miss < 3)
        return true
    return was := now
}
; Can't the speed be read? Then this feels if you sit in a boat: on foot, A and D move you
; to the side right away, but a boat that stands still only turns.
class Seat {
    static felt := false, seen := false
    static Feel() {
        ; it has to stand still first
        loop 12 {
            if !Me.Wait(1500)
                return false
            p := {x: Me.x, z: Me.z}
            if (!Nap(200) || !Me.Wait(1500))
                return false
            if (Me.Far(p) < 0.8)
                break
        }
        for k in ["a", "d"] {
            p := {x: Me.x, z: Me.z}, Keys.Press(k, 280)
            if (!Nap(170) || !Me.Wait(1500) || Me.Far(p) > 1.7)
                return false
        }
        return true
    }
}
SpeedLine() {
    static cap := Grabber(), look := 0, next := 0, was := false, sure := 0, lost := 0, turn := 0, looks := [["I", 1], ["I", 1.04], ["I", 1], ["SI", 1], ["I", 1], ["I", 0.96], ["I", 1], ["SI", 1.04], ["I", 1], ["SI", 0.96]]
    half := 110
    if (look && !Gps.words) {
        cap.Grab(View, View.w // 2 - half, View.h - 215, half * 2, 160)
        for y in [look.y, look.y - 1, look.y + 1]
            if ((m := LineHas(cap, "Speed:", look.font, look.size, look.x - 18, look.x + 18, y)).s > 0.55) {
                look.x := m.x, look.y := m.y, sure++, lost := 0
                return was := true
            }
        was := false
    }
    ; the slower looks: not more often than this
    if (A_TickCount < next)
        return was
    next := A_TickCount + 700, was := false
    if (Gps.size && !Gps.words) {
        ; the first time it doesn't know how big the text is: about like the coordinates
        cap.Grab(View, View.w // 2 - half, View.h - 215, half * 2, 160), row := Gps.row + 35, best := 0, top := 0.62
        for font in look ? [look.font] : ["I", "SI"]
            for part in look ? [look.size / Gps.size] : [1, 1.03, 0.97, 1.07, 1.11, 1.15]
                for y in [row - 40, row + 16] {
                    m := Letters.Find(cap, "Speed:", font, Gps.size * part, 18, 80, Max(20, y), Min(154, y + 24), 1, 0.9)
                    if (m.s > top)
                        top := m.s, best := {x: m.x, y: m.y, font: font, size: Gps.size * part}
                }
        if best {
            look := best, lost := 0
            return was := true
        }
        if look {
            ; not there for a while? It may have been the wrong thing, so start over
            if (++lost >= (sure > 3 ? 8 : 2))
                look := 0, sure := 0, lost := 0
            return false
        }
    } else if (Gps.mono && !Gps.words) {
        ; The coordinates have a new look. The speed is about as big as it always was, but it
        ; can be a bit higher or lower. One size at a time, because that's a lot to look through
        cap.Grab(View, View.w // 2 - half, View.h - 215, half * 2, 160), q := looks[Mod(turn++, looks.Length) + 1], next := A_TickCount + (look ? 700 : 350)
        size := look ? look.size : 19.5 * View.h / 1369 * q[2], font := look ? look.font : q[1], m := Letters.Find(cap, "Speed:", font, size, 18, 80, 40, 152, 1, 0.9)
        if (m.s > 0.62) {
            look := {x: m.x, y: m.y, font: font, size: size}, lost := 0
            return was := true
        }
        if (look && ++lost >= (sure > 3 ? 8 : 2))
            look := 0, sure := 0, lost := 0
    }
    ; and what Windows reads there
    for l in ReadWords(0.4, 0.78, 0.2, 0.17, 2)
        if RegExMatch(l.text, "i)speed\W*\d|\d *S ?/ ?ps")
            return was := true
    return false
}

; --------------------------------------------------------------- the boat person
; Talks to the Shipwright, opens the list of boats and presses Spawn under yours.
; Never presses Purchase.
GetBoat() {
    if WinText.off
        return "Windows can't read text here"
    home := {x: Me.x, z: Me.z}
    for s in [[0, 0], [2, 0], [-2, 0], [0, 2], [0, -2], [4, 4], [-4, -4], [4, -4], [-4, 4]] {
        if (A_Index > 1) {
            r := WalkPath([{x: home.x + s[1], z: home.z + s[2], jump: false}], 1.6, 2)
            if (r = "interrupted" || r = "lost")
                return r
        }
        Keys.Press("e", A_Index & 1 ? 110 : 1200), hit := 0
        loop 10 {
            if !Nap(350)
                return "interrupted"
            lines := ReadWords(0.3, 0.08, 0.69, 0.74, 1)
            if (hit := FindWords(lines, "see my ships"))
                break
            if (hit := BoatMenu(lines))
                break
            ; somebody else is talking, so waiting longer doesn't help
            if (A_Index > 4 && FindWords(lines, "Nevermind"))
                break
        }
        if !hit {
            if (A_Index < 3)
                KeepScreen("boat person", lines)
            ; somebody else is talking? Then end that
            if !EndTalk()
                return "interrupted"
            continue
        }
        if FindWords(lines, "see my ships") {
            ClickAt(hit.mx, hit.my), open := 0
            loop 8 {
                if !Nap(300)
                    return "interrupted"
                if (open := BoatMenu(ReadWords(0.3, 0.08, 0.4, 0.86, 1)))
                    break
            }
            if !open
                continue
        }
        return SpawnBoat()
    }
    return "the boat person didn't answer"
}
; is the list of boats open?
BoatMenu(lines) {
    for word in ["Boats", "Steering", "Acceleration"]
        if (f := FindWords(lines, word))
            return f
    return 0
}
; Closes the list again: a click on its X, which is right of the title
CloseMenu() {
    lines := ReadWords(0.3, 0.05, 0.45, 0.5, 1)
    for l in lines
        for w in l.words
            if (RegExMatch(w.text, "^\W*[xX×]\W*$") && w.x > View.w * 0.55 && ClickAt(w.x + w.w / 2, w.y + w.h / 2))
                return Nap(300)
    return Alive()
}
SpawnBoat() {
    want := Trim(Cfg["Boat"]), mine := Map(), last := 0, same := 0, again := false
    MoveMouse(View.w * 0.5, View.h * 0.5)
    ; back to the top of the list
    loop 25
        Click("WheelUp"), Sleep(15)
    loop 170 {
        if !Nap(260)
            return "interrupted"
        lines := ReadWords(0.3, 0.08, 0.4, 0.86, 2)
        for b in BoatsIn(lines) {
            mine[b.name] := b.speed
            if (want = "" || Plain(b.name) != Plain(want) && EditGap(Plain(b.name), Plain(want)) > StrLen(Plain(want)) * 0.25)
                continue
            if !SureSpawn(b.x, b.y) {
                KeepScreen("boats", lines)
                return "wasn't sure about the button of your " want
            }
            if !ClickAt(b.x, b.y)
                return "interrupted"
            loop 10 {
                if !Nap(300)
                    return "interrupted"
                if (FindWords(ReadWords(0.25, 0.68, 0.5, 0.24, 1), "Spawned") || !BoatMenu(ReadWords(0.3, 0.08, 0.4, 0.86, 1)))
                    return "ok"
            }
            KeepScreen("boats", ReadWords(0.2, 0.05, 0.6, 0.9, 1))
            return "pressed Spawn, but nothing happened"
        }
        same := Alike(last, lines) ? same + 1 : 0, last := lines
        if (same >= 2) {
            ; the end of the list. No boat chosen, or it isn't there: take your fastest one
            if (again || !mine.Count) {
                KeepScreen("boats", lines)
                break
            }
            again := true, asked := want, top := -1
            for n, v in mine
                if (v > top)
                    top := v, want := n
            if (asked = "")
                PutSetting("Boat", want)
            AddLog((asked = "" ? "Taking" : "Couldn't find your " asked ", so I'm taking") " your fastest boat: " want)
            MoveMouse(View.w * 0.5, View.h * 0.5), same := 0, last := 0
            loop 120
                Click("WheelUp"), Sleep(10)
            continue
        }
        MoveMouse(View.w * 0.5, View.h * 0.5)
        Click "WheelDown 2"
    }
    ; close the list again
    CloseMenu()
    return want = "" ? "found no boat of yours" : "found no " want " with a Spawn button"
}
; Your boats that are showing right now: the ones with a Spawn button.
; Above it are the numbers, and the name is the biggest line above those.
BoatsIn(lines) {
    out := [], top := 0
    ; the title of the list isn't a boat
    for f in FindWords(lines, "Boats", true)
        if (f.gap = 0 && (!top || f.y < top))
            top := f.y + f.h
    for f in FindWords(lines, "Spawn", true) {
        speed := 0, sy := 0, name := "", tall := 0
        for l in lines {
            if !l.words.Length
                continue
            w := l.words[1], dy := f.my - (w.y + w.h / 2)
            if (dy > 0 && dy < View.h * 0.14 && RegExMatch(l.text, "i)speed\W*(\d+)", &m) && w.y > sy)
                ; "180S/ps" can be read as "1805/ps"
                speed := Integer(StrLen(m[1]) > 1 && SubStr(m[1], -1) = "5" && !RegExMatch(l.text, "i)\d ?s") ? SubStr(m[1], 1, -1) : m[1]), sy := w.y
        }
        if !sy
            continue
        for l in lines {
            if !l.words.Length
                continue
            w := l.words[1], high := 0
            for q in l.words
                high := Max(high, q.h)
            if (w.y > top && w.y < sy - 6 && w.y > sy - View.h * 0.085 && w.x > View.w * 0.35 && w.x < f.mx + 60 && !RegExMatch(l.text, "i)speed|steering|accel|purchase|spawn|C\$") && high > tall)
                tall := high, name := Trim(RegExReplace(l.text, "[^\w' .-]"))
        }
        if (name != "")
            out.Push({name: name, speed: speed, x: f.mx, y: f.my})
    }
    return out
}
; Does the button really say Spawn, and not Purchase? Compared letter by letter.
SureSpawn(x, y) {
    cap := Grabber(), cap.Grab(View, x - 70, y - 22, 140, 44), best := Map("Spawn", 0, "Purchase", 0)
    for word in ["Spawn", "Purchase"]
        for font in ["R", "SI", "I", "BI"]
            for size in [9, 10, 11, 12, 13, 14, 15, 16, 17, 18] {
                t := Letters.Make(word, font, size), px := Round(70 - t.wide / 2)
                for py in [18, 20, 22, 24, 26, 28, 30]
                    best[word] := Max(best[word], Letters.Near(cap, t, px, py, 1, 3, 1).s)
            }
    ; can't tell: then what Windows read counts
    return best["Purchase"] < 0.62 || best["Spawn"] > best["Purchase"]
}
; Presses E at a door and waits until you're somewhere else
UseDoor() {
    home := {x: Me.x, z: Me.z}
    for s in [[0, 0], [0, 0], [2, 0], [0, 2], [-2, 0], [0, -2], [4, 0], [0, 4], [-4, 0], [0, -4], [4, 4], [-4, 4]] {
        if (A_Index > 2) {
            r := WalkPath([{x: home.x + s[1], z: home.z + s[2], jump: false}], 1.6, 2)
            if (r = "interrupted" || r = "lost")
                return r
        }
        Keys.Press("e", A_Index & 1 ? 110 : 1200)
        loop 14 {
            if !Nap(170)
                return "interrupted"
            ; two looks have to agree
            if (Gps.Read() && Sqrt((Gps.x - home.x) ** 2 + (Gps.z - home.z) ** 2) > 45) {
                if (IsSet(px) && Sqrt((Gps.x - px) ** 2 + (Gps.z - pz) ** 2) < 12) {
                    Me.at := 0
                    return Nap(500) ? "ok" : "interrupted"
                }
                px := Gps.x, pz := Gps.z
            }
        }
    }
    KeepScreen("door")
    return "the door didn't open"
}

; ======================================================= snow globe and whistle ====
; The Magical Snow Globe shows a ring of places, always in the same order. The Traveler's
; Whistle shows cards with places of the region you're in.
class Travel {
    static ring := ["Moosewood", "North Pole", "Gingerbread Town", "Tinsel Timberlands", "Northstar Castle", "Winter Village", "Merrylight Meadow"]
    ; one word of each that stands on a line of its own
    static word := Map("Moosewood", "Moosewood", "North Pole", "North Pole", "Gingerbread Town", "Gingerbread", "Tinsel Timberlands", "Timberlands", "Northstar Castle", "Northstar", "Winter Village", "Winter Village", "Merrylight Meadow", "Merrylight")
    ; about where the globe puts you. The macro notes the exact places when it gets there
    static about := Map("Moosewood", [400, 134, 240], "North Pole", [17330, 146, -14260], "Gingerbread Town", [14767, 152, -14032], "Tinsel Timberlands", [14610, 148, -15970], "Merrylight Meadow", [14543, -23, -11645])
    static known := 0, missing := Map()
    ; {x, y, z}, or 0 if nobody has been there yet
    static Where(name) {
        if !this.known {
            this.known := Map()
            for n in this.ring {
                v := ""
                try v := IniRead(IniFile, "Arrivals", n, "")
                if RegExMatch(v, "^(-?[\d.]+)/(-?[\d.]+)/(-?[\d.]+)$", &m)
                    this.known[n] := {x: Number(m[1]), y: Number(m[2]), z: Number(m[3])}
                else if this.about.Has(n)
                    this.known[n] := {x: this.about[n][1], y: this.about[n][2], z: this.about[n][3]}
            }
        }
        return this.known.Has(name) ? this.known[name] : 0
    }
    static Note(name, p) {
        this.Where(name), this.known[name] := {x: p.x, y: p.y, z: p.z}
        try IniWrite Trim1(p.x) "/" Trim1(p.y) "/" Trim1(p.z), IniFile, "Arrivals", name
    }
    ; the place of the globe that's closest to a spot: {name, far}, or 0
    static Closest(p) {
        best := 0
        for name in this.ring
            if ((w := this.Where(name)) && !(p.HasProp("y") && Abs(w.y - p.y) > 200) && (d := Sqrt((w.x - p.x) ** 2 + (w.z - p.z) ** 2)) < (best ? best.far : 100000))
                best := {name: name, far: d}
        return best
    }
    static HasGlobe() => SlotOfAny([["Magical", "Snow", "Globe"], ["Magical", "Snowglobe"], ["Snow", "Globe"]])
    static HasWhistle() => SlotOfAny([["Traveler's", "Whistle"], ["Travelers", "Whistle"]])

    ; Goes to a place with the globe. "ok", "interrupted", or what went wrong
    static Globe(name) {
        global HeldOther
        if WinText.off
            return "Windows can't read text here"
        SetStatus("Going to " name " with the snow globe")
        if (!WaitForHotbar(6000) || !(HeldOther || TakeRodOut()))
            return "interrupted"
        if !(p := this.HasGlobe())
            return "there's no snow globe in your hotbar"
        HeldOther := true
        if !HoldSlot(p.slot, p.x)
            return Alive() ? "the snow globe didn't come out" : "interrupted"
        was := {x: Me.x, z: Me.z}, lines := 0
        loop 4 {
            if (!ClickItem() || !Nap(700))
                return "interrupted"
            loop 7 {
                if (lines := this.RingOpen())
                    break
                if !Nap(250)
                    return "interrupted"
            }
            if lines
                break
        }
        if !lines {
            KeepScreen("globe")
            return "the snow globe didn't open"
        }
        if !(q := this.InRing(lines, name)) {
            KeepScreen("globe", lines)
            this.Shut(p)
            return "the snow globe doesn't have " name " yet"
        }
        ; with the mouse on it, its name stands in the middle
        loop 3 {
            MoveMouse(q.x, q.y)
            if !Nap(350)
                return "interrupted"
            now := this.Middle()
            if (now = "" || now = name)
                break
            ; not that one? Then go around the ring until it is
            loop 7 {
                q := this.Place(A_Index), MoveMouse(q.x, q.y)
                if !Nap(300)
                    return "interrupted"
                if ((now := this.Middle()) = name)
                    break
            }
            if (now != name) {
                KeepScreen("globe", lines)
                this.Shut(p)
                return "couldn't find " name " in the snow globe"
            }
        }
        if (!ClickAt(q.x, q.y) || !Nap(2500))
            return "interrupted"
        r := this.Arrive(was, name, 16000)
        if (r = "ok")
            this.Note(name, Me)
        else
            KeepScreen("globe", ReadWords(0.1, 0.1, 0.8, 0.8, 1))
        return r
    }
    ; closes the ring or the window again: the item goes back
    static Shut(p) {
        Tap(p.slot)
        Nap(500)
    }
    static RingOpen() {
        lines := ReadWords(0.2, 0.06, 0.6, 0.88, 1)
        for w in ["Choose a destination", "Click to travel", "Magical Snowglobe"]
            if FindWords(lines, w)
                return lines
        ; or at least three of the places
        n := 0
        for name, w in this.word
            n += FindWords(lines, w) ? 1 : 0
        return n >= 3 ? lines : 0
    }
    ; the middle of the n-th place in the ring
    static Place(n) {
        a := ((n - 1) * 360 / 7 - 90) * 0.0174533
        return {x: View.w / 2 + Cos(a) * View.h * 0.288, y: View.h / 2 + Sin(a) * View.h * 0.288}
    }
    ; where a place of the ring stands, 0 if it isn't there
    static InRing(lines, name) {
        for f in FindWords(lines, this.word[name], true)
            if (Abs(f.mx - View.w / 2) > View.h * 0.1 || Abs(f.my - View.h / 2) > View.h * 0.2)
                return {x: f.mx, y: f.my}
        ; can't read it: then where it always is. But the last one shows ??? until it's unlocked
        n := HasItem(this.ring, name), q := this.Place(n)
        for l in lines
            for w in l.words
                if (InStr(w.text, "??") && Abs(w.x + w.w / 2 - q.x) < View.h * 0.08 && Abs(w.y + w.h / 2 - q.y) < View.h * 0.08)
                    return 0
        return q
    }
    ; the name of the place under the mouse, "" if it can't be read
    static Middle() {
        lines := ReadWords(0.33, 0.43, 0.34, 0.12, 1)
        for name in this.ring
            if FindWords(lines, name)
                return name
        return ""
    }
    ; waits until you're somewhere else, with the GPS in your hand
    static Arrive(was, name, ms) {
        end := A_TickCount + ms, there := this.Where(name)
        loop {
            bad := HoldGps()
            if (bad = "interrupted")
                return bad
            if (bad = "" && Me.Wait(1500)) {
                ; two looks have to agree
                if (Me.Far(was) > 60 || there && Me.Far(there) < 60) {
                    at := {x: Me.x, z: Me.z}
                    if !Nap(700)
                        return "interrupted"
                    Me.at := 0
                    if (Me.Wait(1500) && Me.Far(at) < 40)
                        return "ok"
                }
            } else if !Alive()
                return "interrupted"
            if (A_TickCount > end)
                return bad != "" ? bad : name " was chosen, but you're still at the same place"
            if !Nap(400)
                return "interrupted"
        }
    }

    ; The same with the whistle. The place is a card, and there's a page of cards for every region
    static Whistle(name) {
        global HeldOther
        if WinText.off
            return "Windows can't read text here"
        SetStatus("Going to " name " with the whistle")
        if (!WaitForHotbar(6000) || !(HeldOther || TakeRodOut()))
            return "interrupted"
        if !(p := this.HasWhistle())
            return "there's no Traveler's Whistle in your hotbar"
        HeldOther := true
        if !HoldSlot(p.slot, p.x)
            return Alive() ? "the whistle didn't come out" : "interrupted"
        was := {x: Me.x, z: Me.z}, lines := 0
        loop 4 {
            if (!ClickItem() || !Nap(700))
                return "interrupted"
            loop 6 {
                if (lines := this.CardsOpen())
                    break
                if !Nap(250)
                    return "interrupted"
            }
            if lines
                break
        }
        if !lines {
            KeepScreen("whistle")
            return "the whistle didn't open"
        }
        ; first the page that's open, then all the others
        tabs := this.Tabs(lines), tab := 0
        loop tabs.Length + 1 {
            if (A_Index > 1) {
                tab := tabs[A_Index - 1]
                if (!ClickAt(tab.x, tab.y) || !Nap(600))
                    return "interrupted"
            }
            last := 0
            loop 7 {
                lines := this.CardsOpen()
                if (lines && (card := this.Card(lines, name))) {
                    if (card.y = "") {
                        KeepScreen("whistle", lines), this.Shut(p)
                        return "the whistle can't go to " name " from here" (card.why = "" ? "" : " (`"" card.why "`")")
                    }
                    if (!ClickAt(card.x, card.y) || !Nap(2500))
                        return "interrupted"
                    return this.Arrive(was, name, 16000)
                }
                ; more cards to the right?
                if (last && lines && Alike(last, lines))
                    break
                last := lines
                MoveMouse(View.w * 0.5, View.h * 0.5)
                loop 3
                    Click("WheelDown"), Sleep(40)
                if !Nap(350)
                    return "interrupted"
            }
        }
        KeepScreen("whistle", lines)
        this.Shut(p), this.missing[name] := 1
        return "the whistle doesn't have " name
    }
    static CardsOpen() {
        lines := ReadWords(0.03, 0.12, 0.95, 0.7, 1)
        return FindWords(lines, "within your current region") || FindWords(lines, "Teleport freely") || FindWords(lines, "Traveler's Whistle") ? lines : 0
    }
    ; the pages on the right: every short line there
    static Tabs(lines) {
        out := []
        for l in lines {
            if !l.words.Length
                continue
            w := l.words[1], e := l.words[l.words.Length]
            if (w.x > View.w * 0.78 && StrLen(Plain(l.text)) > 3 && w.y > View.h * 0.24)
                out.Push({x: (w.x + e.x + e.w) / 2, y: w.y + w.h / 2, text: l.text})
        }
        return out
    }
    ; Which place is that click for? The name of the card above the button, "" if it's none
    static CardAt(lines, x, y) {
        if (x > View.w * 0.79 || y < View.h * 0.3)
            return ""
        for l in lines {
            if !l.words.Length
                continue
            w := l.words[1], e := l.words[l.words.Length], mx := (w.x + e.x + e.w) / 2
            if (Abs(mx - x) < View.w * 0.05 && w.y > View.h * 0.26 && w.y < View.h * 0.45 && RegExMatch(l.text, "([A-Z][A-Za-z' -]{2,30})", &m))
                return Trim(m[1])
        }
        return ""
    }
    ; and in the ring: the place that's closest to the click
    static RingAt(x, y) {
        best := "", top := View.h * 0.11
        for name in this.ring
            if ((d := Sqrt(((q := this.Place(A_Index)).x - x) ** 2 + (q.y - y) ** 2)) < top)
                top := d, best := name
        return best
    }
    ; The card with this name: {x, y} of its button. y is "" if it's locked, why: what it says
    static Card(lines, name) {
        for f in FindWords(lines, name, true) {
            if (f.mx > View.w * 0.79 || f.y < View.h * 0.26 || f.y > View.h * 0.45)
                continue
            for b in FindWords(lines, "Teleport", true)
                if (Abs(b.mx - f.mx) < View.w * 0.06 && b.y > f.y + View.h * 0.2)
                    return {x: b.mx, y: b.my}
            why := ""
            for l in lines
                if (l.words.Length && l.words[1].y > View.h * 0.55 && Abs(l.words[1].x + (l.words[l.words.Length].x + l.words[l.words.Length].w - l.words[1].x) / 2 - f.mx) < View.w * 0.06)
                    why .= (why = "" ? "" : " ") l.text
            return {x: f.mx, y: "", why: why}
        }
        return 0
    }
}

; ============================================================ finding a way alone ====
; Walks to a place without knowing the way: straight ahead, and where it can't get through,
; it remembers that spot and plans a way around it. The map is a grid of small squares.
class Finder {
    static cell := 4, trail := [], shut := 0, x0 := 0, z0 := 0
    ; Returns "ok", "stuck", "lost" or "interrupted". What it walked is in trail, without the
    ; detours
    static Go(goal, close := 3, most := 0) {
        r := this.Search(goal, close, most)
        try this.trail := this.Clean(this.trail)
        return r
    }
    ; The shortest way over the squares where it really was
    static Clean(trail) {
        if ((n := trail.Length) < 4)
            return trail
        size := this.cell, seen := Map(), cells := []
        for p in trail {
            q := Floor((p.x - this.x0) / size) "," Floor((p.z - this.z0) / size), cells.Push(q)
            if !seen.Has(q)
                seen[q] := {x: p.x, z: p.z, jump: p.jump}
            else {
                ; the point that's closest to the middle of the square
                o := seen[q], v := StrSplit(q, ","), mx := this.x0 + (v[1] + 0.5) * size, mz := this.z0 + (v[2] + 0.5) * size
                if ((p.x - mx) ** 2 + (p.z - mz) ** 2 < (o.x - mx) ** 2 + (o.z - mz) ** 2)
                    o.x := p.x, o.z := p.z
                o.jump := o.jump || p.jump
            }
        }
        a := StrSplit(cells[1], ","), b := StrSplit(cells[n], ",")
        if !(path := this.Plan(a[1] + 0, a[2] + 0, b[1] + 0, b[2] + 0, this.shut, Map(), seen))
            return trail
        out := [{x: trail[1].x, z: trail[1].z, jump: false}]
        for q in path
            if (A_Index > 1 && A_Index < path.Length && seen.Has(q := q[1] "," q[2]))
                out.Push(seen[q])
        out.Push({x: trail[n].x, z: trail[n].z, jump: false})
        return out
    }
    static Search(goal, close, most) {
        this.trail := trail := [], this.shut := blocked := Map(), maybe := Map(), size := this.cell
        this.x0 := x0 := Me.x, this.z0 := z0 := Me.z, began := A_TickCount, most := most ? most : Min(420, 60 + Me.Far(goal) / 4)
        path := 0, planAt := 0, mark := {x: Me.x, z: Me.z, t: A_TickCount}, calm := {x: Me.x, z: Me.z, t: A_TickCount}, hops := 0, cleared := 0, aim := by := goal, row := 0, bump := 0, past := []
        Me.at := A_TickCount
        loop {
            if !Alive() {
                Keys.Release()
                return "interrupted"
            }
            if !Me.Look() {
                gone := A_TickCount - Me.at
                if (gone > 700)
                    Keys.Hold()
                if (gone > 2500 && (bad := HoldGps()) != "") {
                    if (bad = "interrupted")
                        return "interrupted"
                    if (gone > 9000)
                        return "lost"
                }
                Sleep 25
                continue
            }
            now := A_TickCount, d := Me.Far(goal)
            if (d < close) {
                Keys.Release()
                return Alive() ? "ok" : "interrupted"
            }
            if (now - began > most * 1000) {
                Keys.Release()
                return "stuck"
            }
            if (!trail.Length || Me.Far(trail[trail.Length]) > 1.5)
                trail.Push({x: Me.x, z: Me.z, jump: false, t: now})
            cx := Floor((Me.x - x0) / size), cz := Floor((Me.z - z0) / size), here := cx "," cz
            if maybe.Has(here)
                maybe.Delete(here)
            ; Moving another way than the keys say? Then it slides along something, so it's known
            ; where that is
            want := this.Want()
            if (want = "" || past.Length && Abs(Turn(past[past.Length].want - want)) > 14)
                past := []
            if (want != "") {
                past.Push({x: Me.x, z: Me.z, t: now, want: want})
                while (past.Length > 2 && now - past[2].t > 200)
                    past.RemoveAt(1)
                o := past[1]
                if (now - o.t >= 200 && Me.Far(o) > 1.4 && Abs(e := Turn((went := Angle(Me.x - o.x, Me.z - o.z)) - want)) > 30 && Abs(e) < 86) {
                    ; it stands beside the way you really went, on the side you wanted to go to
                    a := (went + (e < 0 ? 90 : -90)) * 0.0174533
                    loop 4 {
                        q := Floor((Me.x + Cos(a) * (0.8 + A_Index) - x0) / size) "," Floor((Me.z + Sin(a) * (0.8 + A_Index) - z0) / size)
                        if (q != here) {
                            if !blocked.Has(q)
                                blocked[q] := 1, path := 0
                            break
                        }
                    }
                }
            }
            ; only going back and forth? Then the next squares of the plan don't work
            if (Me.Far(calm) > 7)
                calm := {x: Me.x, z: Me.z, t: now}
            else if (now - calm.t > 3500 && path) {
                for i, p in path
                    if (i > 1 && Max(Abs(p[1] - cx), Abs(p[2] - cz)) = 1)
                        blocked[p[1] "," p[2]] := 1
                calm := {x: Me.x, z: Me.z, t: now}, path := 0
            }
            ; moving at all?
            if (Me.Far(mark) > 1.7)
                mark := {x: Me.x, z: Me.z, t: now}, hops := 0
            else if (now - mark.t > ((near := bump && now - bump.t < 15000 && Me.Far(bump) < 30) ? 290 : 420)) {
                if (hops < (near ? Me.Far(bump) < 1.5 && row > 1 : 2)) {
                    ; a step or something low? Jump over it
                    hops++, mark.t := now
                    if trail.Length
                        trail[trail.Length].jump := true
                    Hop()
                } else {
                    ; A wall. Remember it. Several times in a row at the same wall? Then it's
                    ; probably longer than what was touched, so the next plan stays away from it
                    row := near ? row + 1 : 1
                    a := Me.To(aim) * 0.0174533, n := 0, b := near && Me.Far(bump) > 3 ? Me.To(bump) * 0.0174533 - 1.5708 : a, bump := {x: Me.x, z: Me.z, t: now}
                    loop 4 {
                        q := Floor((Me.x + Cos(a) * (0.8 + A_Index) - x0) / size) "," Floor((Me.z + Sin(a) * (0.8 + A_Index) - z0) / size)
                        if (q != here && !blocked.Has(q)) {
                            blocked[q] := 1, n++
                            break
                        }
                    }
                    ; right at the edge of a square: then what's beside it is closed too
                    if !n
                        for side in [0.6, -0.6]
                            q := Floor((Me.x + Cos(a + side) * 4 - x0) / size) "," Floor((Me.z + Sin(a + side) * 4 - z0) / size), q != here ? blocked[q] := 1 : 0
                    loop Min(14, row * row) {
                        i := A_Index
                        for side in [1, -1] {
                            q := Floor((Me.x + Cos(a) * 3 - Sin(b) * i * side * size - x0) / size) "," Floor((Me.z + Sin(a) * 3 + Cos(b) * i * side * size - z0) / size)
                            if (q != here && !blocked.Has(q))
                                maybe[q] := 1
                        }
                    }
                    hops := 0, path := 0, past := []
                    if !near
                        Steer(Me.To(aim) + 180), Nap(120)
                    Me.Look(), mark := {x: Me.x, z: Me.z, t: A_TickCount}
                }
                continue
            }
            ; a new plan: now and then, and when there's none
            if (!path || now - planAt > 1500 && !this.OnPath(path, cx, cz) || by != goal && Me.Far(by) < 70) {
                if !path
                    Keys.Hold()
                ; far away? Then it only plans the next part
                for turn_ in d > 420 ? [0, 25, -25, 50, -50] : [0] {
                    a := (Me.To(goal) + turn_) * 0.0174533, by := d > 420 ? {x: Me.x + Cos(a) * 300, z: Me.z + Sin(a) * 300} : goal
                    if (path := this.Plan(cx, cz, Floor((by.x - x0) / size), Floor((by.z - z0) / size), blocked, maybe))
                        break
                }
                ; thinking takes a moment too, that's not standing still
                planAt := mark.t := A_TickCount, calm.t += planAt - now, past := []
                if !path {
                    ; closed in? Some of it may have been a mistake
                    if (++cleared > 3) {
                        Keys.Release()
                        return "stuck"
                    }
                    this.shut := blocked := Map(), maybe := Map(), mark.t := A_TickCount
                    continue
                }
            }
            aim := this.Aim(path, cx, cz, x0, z0, blocked, by)
            Steer(Me.To(aim), Max(6, Me.Far(aim)))
        }
    }
    ; the direction the keys that are held should take you, "" if there are none
    static Want() {
        f := Keys.down.Has("w") - Keys.down.Has("s"), r := Keys.down.Has("d") - Keys.down.Has("a")
        return f || r ? Mod(Me.h + (f ? r * (f > 0 ? 45 : 135) + (f < 0 && !r ? 180 : 0) : r * 90) + 360, 360) : ""
    }
    static OnPath(path, cx, cz) {
        for p in path
            if (Abs(p[1] - cx) <= 1 && Abs(p[2] - cz) <= 1)
                return true
        return false
    }
    ; the farthest place on the path that can be reached in a straight line
    static Aim(path, cx, cz, x0, z0, blocked, goal) {
        near := 1, d0 := 1000000, size := this.cell
        for i, p in path
            if ((d := (p[1] - cx) ** 2 + (p[2] - cz) ** 2) <= d0)
                d0 := d, near := i
        i := Min(path.Length, near + 16)
        while (i > near) {
            last := i = path.Length, x := last ? goal.x : x0 + (path[i][1] + 0.5) * size, z := last ? goal.z : z0 + (path[i][2] + 0.5) * size
            far := Sqrt((x - Me.x) ** 2 + (z - Me.z) ** 2), ok := true
            loop Floor(far / 1.6) {
                k := A_Index * 1.6 / far, px := Me.x + (x - Me.x) * k, pz := Me.z + (z - Me.z) * k
                ; you're about two steps wide
                for off in [[0, 0], [1.1, 0], [-1.1, 0], [0, 1.1], [0, -1.1]]
                    if (blocked.Has(q := Floor((px + off[1] - x0) / size) "," Floor((pz + off[2] - z0) / size)) && !(A_Index < 3)) {
                        ok := false
                        break 2
                    }
            }
            if ok
                return {x: x, z: z}
            i--
        }
        i := Min(path.Length, near + 1)
        return i = path.Length ? goal : {x: x0 + (path[i][1] + 0.5) * size, z: z0 + (path[i][2] + 0.5) * size}
    }
    ; The shortest way over the squares that aren't closed: a list of [x, z], or 0.
    ; seen: only over these, if there's a choice
    static Plan(sx, sz, gx, gz, blocked, maybe, seen := 0) {
        room := 45, ax := Min(sx, gx) - room, bx := Max(sx, gx) + room, az := Min(sz, gz) - room, bz := Max(sz, gz) + room, w := bx - ax + 1
        cost := Map(), from := Map(), done := Map(), heap := [], keys := [], start := (sz - az) * w + sx - ax, end := (gz - az) * w + gx - ax
        shut := Map(), slow := Map(), been := Map()
        for list in seen ? [blocked, maybe, seen] : [blocked, maybe]
            for q in list
                if (v := StrSplit(q, ",")) && (x := v[1] + 0) >= ax && x <= bx && (z := v[2] + 0) >= az && z <= bz
                    (list = blocked ? shut : list = maybe ? slow : been)[(z - az) * w + x - ax] := 1
        if shut.Has(end)
            shut.Delete(end)
        cost[start] := 0, this.Push(heap, keys, 0, start), steps := 0
        while heap.Length {
            k := this.Pop(heap, keys)
            if done.Has(k)
                continue
            done[k] := 1
            if (k = end)
                break
            if (++steps > 9000)
                return 0
            x := Mod(k, w), z := k // w, c := cost[k]
            for m in [[1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1], [1, 1, 1.414], [1, -1, 1.414], [-1, 1, 1.414], [-1, -1, 1.414]] {
                nx := x + m[1], nz := z + m[2]
                if (nx < 0 || nz < 0 || nx >= w || nz > bz - az)
                    continue
                n := nz * w + nx
                if (done.Has(n) || shut.Has(n))
                    continue
                ; not through between two closed corners
                if (m[3] > 1 && (shut.Has(z * w + nx) || shut.Has(nz * w + x)))
                    continue
                ; close to something closed is a bit longer
                e := c + m[3] * (shut.Has(n + 1) || shut.Has(n - 1) || shut.Has(n + w) || shut.Has(n - w) ? 1.5 : 1) + (slow.Has(n) ? 5 : 0) + (seen && !been.Has(n) ? 6 : 0)
                if (!cost.Has(n) || e < cost[n] - 0.0001) {
                    cost[n] := e, from[n] := k
                    dx := Abs(nx - gx + ax), dz := Abs(nz - gz + az)
                    this.Push(heap, keys, e + Max(dx, dz) + 0.414 * Min(dx, dz), n)
                }
            }
        }
        if !done.Has(end)
            return 0
        path := [], k := end
        loop {
            path.InsertAt(1, [Mod(k, w) + ax, k // w + az])
            if (k = start || !from.Has(k))
                break
            k := from[k]
        }
        return path
    }
    ; a heap: the smallest number is always on top
    static Push(h, ks, v, k) {
        h.Push(v), ks.Push(k), i := h.Length
        while (i > 1 && h[j := i // 2] > v)
            h[i] := h[j], ks[i] := ks[j], i := j
        h[i] := v, ks[i] := k
    }
    static Pop(h, ks) {
        top := ks[1], v := h.Pop(), k := ks.Pop(), n := h.Length, i := 1
        while (n && (j := i * 2) <= n) {
            if (j < n && h[j + 1] < h[j])
                j++
            if (h[j] >= v)
                break
            h[i] := h[j], ks[i] := ks[j], i := j
        }
        if n
            h[i] := v, ks[i] := k
        return top
    }
}

; =============================================================== the way back ====
; A way is a list of steps, saved as text:  walk 360,255 352.5,268j|boat|walk ...|sit|
; sail 338,440 ...|out|walk ...|door|walk ...|    A "j" means: jump there. There's also
; "globe North Pole", "whistle Vertigo", and "find": go there without knowing the way.
ParseWay(text) {
    out := []
    for part in StrSplit(text, "|", " ") {
        if (part = "")
            continue
        bits := StrSplit(part, " "), s := {do: bits.RemoveAt(1), path: [], name: ""}
        if (s.do = "globe" || s.do = "whistle")
            s.name := Trim(SubStr(part, StrLen(s.do) + 1))
        else
            for b in bits
                if RegExMatch(b, "^(-?[\d.]+),(-?[\d.]+)(j?)$", &m)
                    s.path.Push({x: Number(m[1]), z: Number(m[2]), jump: m[3] = "j"})
        out.Push(s)
    }
    return out
}
WayText(steps) {
    out := ""
    for s in steps {
        out .= (out = "" ? "" : "|") s.do (s.HasProp("name") && s.name != "" ? " " s.name : "")
        for p in s.path
            out .= " " Trim1(p.x) "," Trim1(p.z) (p.jump ? "j" : "")
    }
    return out
}
Trim1(v) => RegExReplace(Format("{:.1f}", v), "\.0$")
; The place where you fish: {x, y, z, h}, or 0
Spot() => (v := StrSplit(Cfg["Spot"], "/")).Length = 4 ? {x: Number(v[1]), y: Number(v[2]), z: Number(v[3]), h: Number(v[4]), jump: false} : 0
; The way that leads there: the one you showed it, or the one that's built in
WayHere() {
    text := ""
    if (Cfg["SpotName"] = "")
        return 0
    try text := IniRead(IniFile, "Ways", Cfg["SpotName"], "")
    if (text != "")
        return {text: text, own: true}
    return Cfg["SpotName"] = "Carrot Garden" ? {text: CarrotWay(), own: false} : 0
}
; all the ways to your spot: the one you showed it, the one it found itself, and a built-in one
MyWays() {
    out := [], name := Cfg["SpotName"]
    if (name = "")
        return out
    for part in [["own", "Ways"], ["found", "Found ways"], ["walked", "Found walks"]] {
        text := ""
        try text := IniRead(IniFile, part[2], name, "")
        if (text != "" && (steps := ParseWay(text)).Length)
            out.Push({key: part[1], steps: steps})
    }
    if (name = "Carrot Garden")
        out.Push({key: "guide", steps: ParseWay(CarrotWay())})
    return out
}

; ------------------------------------------------------------- which way to take ----
class Route {
    ; about how many seconds these steps take
    static Time(steps, at := 1, from := 1) {
        sum := 0
        for i, s in steps {
            if (i < at)
                continue
            switch s.do {
                case "walk", "sail":
                    for j, p in s.path
                        if (j > (i = at ? from : 1))
                            q := s.path[j - 1], sum += Sqrt((p.x - q.x) ** 2 + (p.z - q.z) ** 2) / (s.do = "walk" ? 16 : 55)
                case "boat": sum += 14
                case "globe", "whistle": sum += 13
                case "find": sum += 12
                default: sum += 4
            }
        }
        return sum
    }
    ; Everything that could lead from here to your spot, the quickest first. What didn't work
    ; before is in "tried". goal can be 0: then only a way that ends there helps
    static List(goal, ways, has, tried) {
        out := [], find := {do: "find", path: [], name: ""}
        Add(key, steps, sec, at := 1, from := 1) {
            if !tried.Has(key)
                out.Push({key: key, steps: steps, sec: sec, at: at, from: from})
        }
        Flat(a, b) => Sqrt((a.x - b.x) ** 2 + (a.z - b.z) ** 2)
        ; straight ahead, if it isn't far and not deep below
        if (goal && (d := Me.Far(goal)) < 900 && Abs(Me.y - goal.y) < 200)
            Add("find", [find], 8 + d * 1.25 / 16)
        for w in ways {
            steps := w.steps, near := 45, on := 0, start := 0, tail := 0
            ; where it ends, and how far that is from your own place
            if (goal && steps[steps.Length].path.Length) {
                p := steps[steps.Length].path, tail := Flat(p[p.Length], goal)
                if (tail > 900)
                    continue
                tail := tail > 10 ? 6 + tail * 1.25 / 16 : 0
            }
            tail += w.key = "own" ? -20 : w.key = "guide" ? 5 : -5
            for i, s in steps {
                if !s.path.Length
                    continue
                if !start
                    start := s.path[1]
                if (s.do = "walk" && (j := ClosestOn(s.path, &far)) && far < near)
                    near := far, on := i, from := j
            }
            ; already somewhere on it?
            if on
                Add(w.key " on", steps, this.Time(steps, on, from) + near / 16 + tail, on, from)
            if (steps[1].do = "globe" || steps[1].do = "whistle") {
                if (steps[1].do = "globe" ? has.globe : has.whistle)
                    Add(w.key, steps, this.Time(steps) + tail)
                continue
            }
            if !start
                continue
            if ((d := Me.Far(start)) < 450)
                Add(w.key, steps, this.Time(steps) + d * 1.25 / 16 + tail)
            ; the snow globe brings you to its start
            else if (has.globe && (g := Travel.Closest(start)) && g.far < 600) {
                all := [{do: "globe", path: [], name: g.name}]
                all.Push(steps*)
                Add(w.key " globe", all, this.Time(all) + g.far * 1.25 / 16 + tail)
            }
        }
        if !goal
            return this.Sort(out)
        ; the places of the snow globe that are close to your spot. Where two of them are isn't
        ; known until you've been there once, so those come last
        if has.globe {
            close := 100000
            for name in Travel.ring
                if ((p := Travel.Where(name)) && Abs(p.y - goal.y) < 200) {
                    close := Min(close, d := Flat(p, goal))
                    if (d < 2600)
                        Add("globe " name, [{do: "globe", path: [], name: name}, find], 21 + d * 1.25 / 16)
                }
            for name in Travel.ring
                if (!Travel.Where(name) && goal.x > 9000)
                    Add("globe " name, [{do: "globe", path: [], name: name}, {do: "find", path: [], name: "", far: 900}], close > 900 ? 60 : 400)
        }
        if (has.whistle && Cfg["SpotName"] != "" && SubStr(Cfg["SpotName"], 1, 7) != "My spot" && !Travel.missing.Has(Cfg["SpotName"]))
            Add("whistle", [{do: "whistle", path: [], name: Cfg["SpotName"]}, find], 60)
        return this.Sort(out)
    }
    static Sort(list) {
        for i, a in list {
            j := i
            while (j > 1 && list[j - 1].sec > a.sec)
                list[j] := list[j - 1], j--
            list[j] := a
        }
        return list
    }
    ; the steps in words
    static Say(steps, at := 1) {
        static words := Map("walk", "walk", "boat", "boat", "sit", "boat", "sail", "boat", "out", "boat", "door", "door", "find", "find the way on foot")
        out := "", last := ""
        for i, s in steps {
            if (i < at || s.do = "walk" && (!s.path.Length || i < steps.Length && steps[i + 1].do = "sit"))
                continue
            w := s.do = "globe" ? "snow globe to " s.name : s.do = "whistle" ? "whistle to " s.name : words.Has(s.do) ? words[s.do] : s.do
            if (w != last)
                out .= (out = "" ? "" : ", ") (last := w)
        }
        return out
    }
    ; What it would do from anywhere, for the Way back page and the log. The quickest first
    static Plan() {
        goal := Spot(), list := [], globe := Kit.Has("Snow globe"), whistle := Kit.Has("Whistle"), name := Cfg["SpotName"], out := []
        for w in MyWays()
            list.Push({sec: this.Time(w.steps), text: (w.key = "own" ? "The way you showed it: " : w.key != "guide" ? "Its own steps from last time: " : "A rough way from a guide: ") this.Say(w.steps)})
        if (goal && globe && (g := Travel.Closest(goal)) && g.far < 2600)
            list.Push({sec: 21 + g.far * 1.25 / 16, text: "Snow globe to " g.name ", then about " Commas(Max(10, Round(g.far, -1))) " steps on foot"})
        if (goal && whistle && name != "" && SubStr(name, 1, 7) != "My spot" && !Travel.missing.Has(name))
            list.Push({sec: 60, text: "The whistle, if it has " name})
        for w in this.Sort(list)
            out.Push(w.text)
        return out
    }
}

; Goes back to your spot after getting back into the game. "ok", "interrupted", or
; what went wrong.
GoBack() {
    goal := Spot(), ways := MyWays()
    if (!goal && !ways.Length)
        return "nobody showed me where your spot is yet"
    SetStatus("Taking the GPS out")
    if ((bad := HoldGps()) != "")
        return bad
    if !Me.Wait(4000)
        return Alive() ? "couldn't read the coordinates or the compass" : "interrupted"
    AddLog("Going back to " (Cfg["SpotName"] = "" ? "your spot" : Cfg["SpotName"]) " from " Me.Text())
    Trip.log := [], Trip.done := [], Trip.began := A_TickCount, tried := Map(), why := "", boat := 0
    has := {globe: Travel.HasGlobe() ? 1 : 0, whistle: Travel.HasWhistle() ? 1 : 0}
    ; still in a boat? Then on with it, if one of the ways goes by here
    if InBoat() {
        for q in ways
            for i, s in q.steps
                if (s.do = "sail" && s.path.Length && (j := ClosestOn(s.path, &far)) && far < (boat ? boat.far : 600))
                    boat := {key: q.key " boat", steps: q.steps, sec: 0, at: i, from: j, far: far}
        if (!boat && GetOut() = "interrupted")
            return "interrupted"
    }
    loop 8 {
        if boat
            w := boat, boat := 0
        else if (goal && Me.Far(goal) < 70 && Abs(Me.y - goal.y) < 40 && !tried.Has("here"))
            w := {key: "here", steps: [], sec: 0, at: 1, from: 1}
        else {
            list := Route.List(goal, ways, has, tried)
            if !list.Length
                return why != "" ? why : "there's no way that I know from " Me.Text()
            w := list[1]
        }
        tried[w.key] := 1
        if w.steps.Length
            AddLog("The way: " Route.Say(w.steps, w.at))
        r := RunWay(w, goal)
        if (r = "ok" && goal)
            r := LastSteps(goal)
        if (r = "height") {
            why := "the right place, but " Round(Abs(Me.y - goal.y)) " steps too " (Me.y > goal.y ? "high" : "low")
            ; only a way that somebody showed it can lead up there. The rest ends here again
            left := false
            for o in Route.List(goal, ways, has, tried)
                RegExMatch(o.key, "^(own|guide)") ? left := true : tried[o.key] := 1
            if left {
                AddLog("That's " why ". Trying another way")
                continue
            }
            AddLog("That's " why ". Fishing from here anyway"), r := "ok", w.key := "here"
        }
        if (r = "ok") {
            if (goal && w.key != "here")
                Trip.Keep(goal)
            return goal ? Face(goal) : "ok"
        }
        if (r = "interrupted")
            return r
        if InStr(r, "not it") {
            ; the globe went somewhere new, but that's far from your spot. Now it knows where that is
            why := "none of the places in the snow globe is close to your spot", tried.Delete(w.key)
            AddLog(w.steps[1].name " is " Round(Me.Far(goal)) " steps away from your spot")
        } else
            why := r, AddLog("That way didn't work: " r)
        ; its own way from last time isn't good any more
        for part in [["found", "Found ways"], ["walked", "Found walks"]]
            if (InStr(w.key, part[1]) = 1)
                try IniDelete IniFile, part[2], Cfg["SpotName"]
        Me.at := 0
        if ((bad := HoldGps()) != "")
            return bad
        if !Me.Wait(4000)
            return Alive() ? "lost the coordinates" : "interrupted"
    }
    return why
}
; goes one way, step by step
RunWay(w, goal) {
    static words := Map("walk", "Walking back", "boat", "Asking for your boat", "sit", "Getting into the boat", "sail", "Sailing back", "out", "Getting out of the boat", "door", "Opening the door", "globe", "Snow globe", "whistle", "Whistle", "find", "Finding the way")
    steps := w.steps, at := w.at, from := w.from, was := {x: Me.x, z: Me.z}
    while (at <= steps.Length) {
        s := steps[at], name := s.HasProp("name") ? s.name : ""
        if !words.Has(s.do) {
            at++
            continue
        }
        SetStatus(words[s.do] (steps.Length > 1 ? "  (" at " of " steps.Length ")" : ""))
        r := "ok"
        switch s.do {
            case "walk": r := WalkStep(s.path, from)
            case "boat": r := GetBoat()
            case "sit": r := GetIn(s.path.Length ? s.path[1] : was)
            case "sail": r := SailPath(s.path, from)
            case "out": r := GetOut()
            case "door": r := UseDoor()
            case "globe": r := Travel.Globe(name)
            case "whistle": r := Travel.Whistle(name)
            case "find": r := !goal ? "ok" : s.HasProp("far") && Me.Far(goal) > s.far ? "not it" : FindSpot(goal)
        }
        Keys.Release()
        Trip.Note(s.do (name = "" ? "" : " " name) ": " r)
        if (r = "interrupted" || !Alive())
            return "interrupted"
        if (r != "ok")
            return (r = "lost" ? "lost the coordinates" : r != "stuck" ? r : s.do = "sail" ? "got stuck with the boat" : "got stuck while walking") ", at " Me.Text()
        ; what's before a jump with the globe isn't needed the next time
        if (s.do = "globe")
            Trip.done := []
        if (s.do != "walk" && s.do != "find")
            Trip.done.Push({do: s.do, path: s.do = "sail" || s.do = "sit" ? s.path : [], name: name})
        was := {x: Me.x, z: Me.z}, at++, from := 1
    }
    return "ok"
}
; Follows the points. Where something is in the way now, it finds a way around it
WalkStep(path, from) {
    n := path.Length
    if !n
        return "ok"
    if (Me.Far(path[from]) > 30) {
        r := Finder.Go(path[from], 4), Trip.Trail()
        if (r = "interrupted" || r = "lost")
            return r
    }
    loop 5 {
        if ((r := WalkPath(path, 1.7, 9, from)) != "stuck") {
            Trip.Walked(path, from, n)
            return r
        }
        at := Max(from, ClosestOn(path, &far)), to := Min(n, at + 2)
        Trip.Walked(path, from, at)
        ; the next points one after another, until it gets to one of them
        loop 3 {
            r := Finder.Go(path[to], 2.5, 50), Trip.Trail()
            if (r != "stuck" || to = n)
                break
            to := Min(n, to + 3)
        }
        if (r != "ok" || to = n)
            return r
        from := to
    }
    return "stuck"
}
; goes to your spot without knowing the way
FindSpot(goal) {
    if ((d := Me.Far(goal)) > 2700)
        return "your spot is still " Round(d) " steps away from there"
    if (d < 6)
        return "ok"
    r := Finder.Go(goal, 5), Trip.Trail()
    return r = "stuck" && Me.Far(goal) < 40 ? "ok" : r
}
; the last steps to your own place. "height" when you're above or below it
LastSteps(goal) {
    SetStatus("Going to your exact place")
    if !Me.Wait()
        return Alive() ? "lost the coordinates" : "interrupted"
    if (Me.Far(goal) > 45 && (r := FindSpot(goal)) != "ok")
        return r = "stuck" ? "got stuck " Round(Me.Far(goal)) " steps before your spot" : r = "lost" ? "lost the coordinates" : r
    r := WalkPath([goal], 1.1)
    if (r = "stuck" && Me.Far(goal) > 6) {
        r := Finder.Go(goal, 2.5, 60), Trip.Trail()
        if (r = "ok" && (r := WalkPath([goal], 1.1)) = "stuck")
            r := "ok"
    }
    if (r = "interrupted")
        return r
    if (r = "lost")
        return "lost the coordinates"
    if (r = "stuck" && Me.Far(goal) > 6)
        return "got stuck right before your place, at " Me.Text()
    if (!Nap(300) || !Me.Wait())
        return Alive() ? "lost the coordinates" : "interrupted"
    return Abs(Me.y - goal.y) > 10 ? "height" : "ok"
}
; looks at the water like you did
Face(goal) {
    if !TurnTo(goal.h)
        return Alive() ? "couldn't turn the camera" : "interrupted"
    Trip.Note("there, looking " WayName(Compass.last))
    ; one tiny step, so that you face the water too
    Keys.Press("w", 55)
    return Nap(200) ? "ok" : "interrupted"
}
class Trip {
    static due := false, busy := false, noted := false, kit := false, tries := 0, rests := 0, carrots := 0, log := [], began := 0, done := []
    static Note(text) => this.log.Push(Round((A_TickCount - this.began) / 1000, 1) " s  " text " at " Me.Text())
    ; what it really walked: the points it followed, and those of the way that it found
    static Walk() {
        if (!this.done.Length || this.done[this.done.Length].do != "walk")
            this.done.Push({do: "walk", path: [], name: "", found: false})
        return this.done[this.done.Length]
    }
    static Walked(path, a, b) {
        w := this.Walk()
        loop b - a + 1
            w.path.Push(path[a + A_Index - 1])
    }
    static Trail() {
        w := this.Walk(), w.found := true
        for p in Finder.trail
            w.path.Push(p)
    }
    ; If it had to find a part of the way itself, it keeps that for the next time
    static Keep(goal) {
        found := false, n := 0
        if (!this.done.Length || !RegExMatch(first := this.done[1].do, "^(globe|whistle|walk)$"))
            return
        for s in this.done
            if (s.do = "walk")
                found := found || s.found, n += s.path.Length
        if (!found || !n)
            return
        this.Walk().path.Push(goal), steps := []
        for s in this.done
            steps.Push({do: s.do, name: s.name, path: s.do = "walk" ? Shorten(s.path, 1.5) : s.path})
        if ((name := Cfg["SpotName"]) = "") {
            name := NewName(goal.x, goal.z), PutSetting("SpotName", name)
            try IniWrite Trim1(goal.x) "/" Trim1(goal.z), IniFile, "Way ends", name
        }
        try IniWrite WayText(steps), IniFile, first = "walk" ? "Found walks" : "Found ways", name
    }
}
; Notes where you fish, with the GPS. Done once after each start.
NoteSpot() {
    static told := false
    if !Cfg["WayBack"]
        return true
    SetStatus("Looking where you are")
    bad := HoldGps()
    if (bad = "interrupted")
        return false
    if (bad = "" && Me.Wait(1500)) {
        old := Spot(), far := old ? Me.Far(old) : 0
        text := Trim1(Me.x) "/" Trim1(Me.y) "/" Trim1(Me.z) "/" Round(Me.h)
        if (!old || far > 12 || Cfg["SpotName"] = "") {
            ; a place without a name, far away from the old one, isn't the old one
            name := PlaceName(Me.x, Me.y, Me.z)
            PutSetting("SpotName", name = "" && far < 90 ? Cfg["SpotName"] : name)
        }
        PutSetting("Spot", text)
        AddLog("You fish at " Me.Text() ", looking " WayName(Me.h) (Cfg["SpotName"] = "" ? "" : " (" Cfg["SpotName"] ")"))
        plan := Route.Plan()
        if (plan.Length || !told)
            AddLog(plan.Length ? "If you get disconnected, it goes back like this. " plan[1] : "I don't know a way back to this place yet. See the Way back page")
        told := true
    } else if !told {
        told := true
        AddLog(InStr(bad, "no GPS") ? "No GPS in your hotbar, so I can't note where you are. It costs 100 C$ next to the pond in Moosewood" : "Couldn't note where you are: " (bad = "" ? "no coordinates" : bad))
    }
    return BackToRod()
}
; The name of a place: where one of your own ways ends, a place of the snow globe, or a
; known area. Coordinates from guides, December 2026: x, y, z and how far around it counts.
PlaceName(x, y, z) {
    for name, p in WayEnds()
        if (Sqrt((p.x - x) ** 2 + (p.z - z) ** 2) < 90)
            return name
    best := "", top := 1
    for name in Travel.ring
        if (name != "Moosewood" && (p := Travel.Where(name)) && Abs(p.y - y) < 250 && (d := Sqrt((p.x - x) ** 2 + (p.z - z) ** 2) / 800) < top)
            top := d, best := name
    for p in [["Carrot Garden", 1267, -625, -1066, 260], ["Moosewood", 460, 135, 240, 260], ["Mushgrove Swamp", 2520, 130, -740, 420], ["Roslit Bay", -1500, 135, 700, 420], ["Terrapin Island", -150, 130, 1950, 330], ["Snowcap Island", 2650, 150, 2450, 360]
        , ["Sunstone Island", -930, 130, -1120, 300], ["Forsaken Shores", -2550, 135, 1550, 380], ["Statue of Sovereignty", 25, 160, -1010, 230], ["Ancient Isle", 5880, 125, 250, 480], ["Earmark Island", 1230, 130, 575, 140], ["Castaway Cliffs", 690, 135, -1693, 300]
        , ["Cursed Isle", 1860, 135, 1210, 300], ["Desolate Deep", -790, 130, -3100, 420], ["Drylands", -6200, 180, -1500, 700], ["Everturn Forest", 2365, 130, -2330, 420], ["Grand Reef", -3530, 130, 550, 420], ["Lost Jungle", -2680, 154, -2078, 480], ["Scoria Reach", -4781, 138, -1378, 480]
        , ["Tidefall", 3223, 130, 850, 380], ["Treasure Island", 8582, 175, -17304, 500], ["Boreal Pines", 21400, 135, 4123, 700], ["Northern Expedition", 20000, 133, 5300, 700], ["Vertigo", -110, -515, 1040, 420], ["Atlantis", -4300, -580, 1800, 600], ["Lower Deep", -194, 130, -4669, 420]
        , ["Harvester's Spike", -1260, 135, 1550, 140], ["The Arch", 1100, 130, -1250, 140], ["Birch Cay", 1650, 130, -2350, 140], ["Haddock Rock", -500, 125, -505, 140]]
        if (Abs(p[3] - y) < 250 && (d := Sqrt((p[2] - x) ** 2 + (p[4] - z) ** 2) / p[5]) < top)
            top := d, best := p[1]
    return best
}
; where your own ways end: name -> {x, z}
WayEnds() {
    out := Map()
    try for line in StrSplit(IniRead(IniFile, "Way ends"), "`n", "`r")
        if RegExMatch(line, "^(.+?)=(-?[\d.]+)/(-?[\d.]+)$", &m)
            out[m[1]] := {x: Number(m[2]), z: Number(m[3])}
    return out
}
; a name for a place that has none
NewName(x, z) {
    ends := WayEnds(), name := "My spot", n := 1
    while (ends.Has(name) && Sqrt((ends[name].x - x) ** 2 + (ends[name].z - z) ** 2) >= 90)
        n++, name := "My spot " n
    return name
}

; =========================================================== time and weather ====
; The game shows them as small white icons at the bottom right, over your level. How they
; look was taken from 160 pictures of the game: 24 x 24 numbers, how white each spot is
class Sky {
    static time := "", weather := "", row := 0, cap := Grabber(), list := 0
    static Text := (
        "Fog=11111111111111000011110011111111111110011110000011111111136776311000000011111111699999961110000011111116974223796100000011111469711110179400000011"
        . "127998211101028700000011289631100001017952000011695111100000006999610002871111010000002348950003960000000000000001881013960000000000000000692012881000"
        . "000000000000692001696100000000000001881010189743333333333348940000016999999999999999500000000245555555445541000000000111111111100000000000001899999999"
        . "9805800000000005666665656402400000000000000000000000000000000001850799999998000000000000630577777776000000000000000000000000000000|Rain=11111111111111"
        . "111111001111111111111111111100011111111001111111111100111111111101011111011111111011111100011110100011110025411352103520035211101029721496115850068410"
        . "100027851288313882048720000015972159611695017940000012784128831388204872000011597215961168512794000010278412883038821487100001159721596116950179400010"
        . "127841288303881048710011115972059611695017940001002784028830388104871001001497105860069501794000000278402883038810487100000048500584006930168100000015"
        . "3001420015200240000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000|Storm=1111111110000000000011111111110"
        . "011000000000011111111101002577520000011111100100168755786100011111100000583000038500011111100146930000003920011111013886400000000660011101029510000000"
        . "000485210001076000000000000367961001192000000133320000286000291000000499830000039100292000001899700000019200184000004998200000029100048200018994000000"
        . "068000006863259997663223682000000378999999989998720000000000478999300000000000000000002995000000000000000000005960000000000000000000018700000000000000"
        . "00000004810000000000000000000007200000000000000000000023000000000000000000000010000000000000000|Wind=2222222211111121111121112222222211211111111111112"
        . "222222211211111111111112222222212221257631111111222222211112899984111112112111111117952488111112111111111115611179211112111111111111111278111102255555"
        . "555555555796111001399999999999999972100001233333333333333200000001255555555555554544300001399999999999999999982001255555555554444444698101233333333332"
        . "000000069201399999999998500000069201255555555558920000488001111111111104940000983001111100049727930000410001101000017999700000000000000000001564100000"
        . "00000100000000000000000000000000000000000000000000000000000000000000000000000|Day=11111111000000000000100011111000001640000000000011111000001960000000"
        . "000011111001101851100011000011157310011111111156200010168510111111111388300000125201134553200143100000001012588998741000000000000127875446884000000000"
        . "001158731112487200000000010277311111158500000023300386111111138700233169910395001111128700599223300385100111138700233100000277200111158500000000000048"
        . "621012587200000000000026885457984100000000000002588998741011000000024200134543201143100000168510000000001388300000056300000100000156200000011000001850"
        . "0000110000000000000019600000000000000000000017400000000000|Night=0010000000000000000000000000000000000000000000000000000002356666531000000000000147888"
        . "999984000000000001588643359841000000000016874100278510000000000158620000586100000000000487200002883000000000002784100014861000000000003872000016840000"
        . "000000004851010018830000000000005940000018820000000000005940000019710000000000005940000018820000000000004851000017820000000000003872000016830010000000"
        . "001785100004851000000000000487200002883000000000000159620000587200000000000016874100278510000000000001588643359951000000000000147888999984000000000000"
        . "00134566653100000000000000000000000000000|Clear=444444443333333333333332444444433333333333332222444343333333333333222222456333333332222222222222369733"
        . "333455554322222222337973326899988732222222333797324664457883222221333379732222221587312110333237962222222379511100332348996222222148610000323789879621"
        . "111127800000237876426962111116920000269522212686111105987400288321111268611000357830296211111126861000002760296211111101686000000680187211111110168500"
        . "000590178411111000006850000670148864200000003895000540114889999999999999500000111245555544444446850000100000000000000000585000000000000000000000056000"
        . "000000000000000000000000")
    static Load() {
        this.list := Map()
        for line in StrSplit(this.Text, "|") {
            kv := StrSplit(line, "="), v := [], sum := 0
            loop parse kv[2]
                v.Push(Number(A_LoopField)), sum += v[A_Index]
            mean := sum / v.Length, sq := 0
            for i, q in v
                v[i] := q - mean, sq += v[i] * v[i]
            this.list[kv[1]] := {v: v, len: Sqrt(sq)}
        }
    }
    ; how well does an icon fit with its middle at x, y? 1 = exactly. step 2 looks at a quarter of the spots
    static Fit(name, x, y, k, step := 1) {
        t := this.list[name], c := this.cap, s := ss := st := tt := n := 0, j := 0
        while (j < 24) {
            i := 0, py := Round(y + (j * 2 - 23) * k)
            while (i < 24) {
                px := Round(x + (i * 2 - 23) * k), v := 0
                if (px >= 0 && py >= 0 && px < c.w && py < c.h)
                    v := NumGet(c.ptr + py * c.stride + px * 4, "UInt") >> 8 & 255
                q := t.v[j * 24 + i + 1], s += v, ss += v * v, st += v * q, tt += q * q, n++
                i += step
            }
            j += step
        }
        d := (ss - s * s / n) * tt
        return d > 0 ? st / Sqrt(d) : 0
    }
    ; true if the icons were there. They aren't during a cast or a fight
    static Look() {
        if !this.list
            this.Load()
        k := HotK(), w := Round(230 * k), h := Round(330 * k), c := this.cap
        c.Grab(View, View.w - w, View.h - h, w, h), x := w - 95 * k, best := {s: 0.8}
        if this.row
            for name in ["Day", "Night"]
                for d in [0, -1, 1]
                    if ((s := this.Fit(name, x, this.row + d, k)) > best.s)
                        best := {s: s, name: name, y: this.row + d}
        if !best.HasProp("name") {
            ; how high they stand depends on what's written below them
            y := Round(30 * k), few := {s: 0.55}
            while (y < h - 80 * k) {
                for name in ["Day", "Night"]
                    if ((s := this.Fit(name, x, y, k, 2)) > few.s)
                        few := {s: s, y: y}
                y += 2
            }
            if few.HasProp("y")
                for name in ["Day", "Night"]
                    for d in [0, -1, 1, -2, 2]
                        if ((s := this.Fit(name, x, few.y + d, k)) > best.s)
                            best := {s: s, name: name, y: few.y + d}
        }
        if !best.HasProp("name")
            return false
        this.row := best.y, this.time := best.name, top := 0.62, what := "Something else"
        for name in ["Fog", "Rain", "Wind", "Storm", "Clear"]
            for d in [0, -1, 1]
                if ((s := this.Fit(name, x - 53 * k, best.y + d, k)) > top)
                    top := s, what := name
        this.weather := what
        return true
    }
}

; ================================================================ rod swapping ====
; Another rod at night or in some weather. Rods are changed in the Equipment Bag, so that's
; done between two casts, and the name in the hotbar shows if it really worked
class Swap {
    static next := 0, tries := 0, main := "", seen := ""
    static Reset() => (this.next := 0, this.tries := 0, this.main := "", this.seen := "")
    static Same(a, b) => a != "" && Plain(a) = Plain(b)
    static Want() {
        if (Cfg["SwapWet"] != "" && Sky.weather = Cfg["SwapWhen"])
            return Cfg["SwapWet"]
        if (Cfg["SwapNight"] != "" && Sky.time = "Night")
            return Cfg["SwapNight"]
        return Cfg["SwapDay"] != "" ? Cfg["SwapDay"] : this.main
    }
    ; false if it was interrupted
    static Turn() {
        if (!Cfg["Swap"] || A_TickCount < this.next)
            return true
        if (Cfg["SwapDay"] = "" && Cfg["SwapNight"] = "" && Cfg["SwapWet"] = "")
            return true
        if (this.main = "" && Rod.name != "" && !this.Same(Rod.name, Cfg["SwapNight"]) && !this.Same(Rod.name, Cfg["SwapWet"]))
            this.main := Rod.name
        this.next := A_TickCount + 20000
        if !Sky.Look()
            return true
        want := this.Want()
        if (want = "" || this.Same(want, Rod.name)) {
            this.seen := "", this.tries := 0
            return true
        }
        ; only when it's still so at the next look
        if (this.seen != want) {
            this.seen := want, this.next := A_TickCount + 4000
            return true
        }
        r := this.Equip(want)
        if (r = "interrupted")
            return false
        if (r = "ok")
            AddLog("Switched to " RodTitle() " (" StrLower(Sky.time) ", " StrLower(Sky.weather) ")"), this.tries := 0, this.next := A_TickCount + 20000
        else
            AddLog("Couldn't switch to " want ": " r), this.next := A_TickCount + (++this.tries >= 3 ? 1800000 : 120000)
        return true
    }
    static Equip(name) {
        global HeldOther
        if (!WaitForHotbar(3000) || !TakeRodOut())
            return "interrupted"
        SetStatus("Switching to " name), SeeHotbar()
        if !(p := SlotOf("Equipment", "Bag"))
            return "there's no Equipment Bag in your hotbar"
        HeldOther := true
        if !HoldSlot(p.slot, p.x)
            return Alive() ? "the Equipment Bag didn't come out" : "interrupted"
        r := EquipBait(name, (*) => this.Panel())
        if (r != "ok" && r != "interrupted")
            KeepScreen("rods", ReadWords(0.02, 0.05, 0.96, 0.85, 1))
        if (r = "interrupted" || !BackToRod())
            return "interrupted"
        if (r = "none")
            return "it isn't in your Equipment Bag"
        if (r != "ok")
            return r
        ; does the hotbar say so too?
        loop 16 {
            if !Nap(250)
                return "interrupted"
            if (HotbarState() = "out")
                SeeRod()
            if this.Same(Rod.name, name)
                return "ok"
        }
        KeepScreen("rods")
        return "the hotbar still says " (Rod.name = "" ? "something else" : Rod.name)
    }
    ; the search box over your rods: the one furthest to the left
    static Panel() {
        lines := ReadWords(0.02, 0.05, 0.9, 0.8, 1), best := 0
        for f in FindWords(lines, "Search", true)
            if (!best || f.x < best.x)
                best := f
        if (best && best.x < View.w * 0.55)
            return {x: best.x - 8, y: best.y - 6, w: 250, h: best.h + 12, search: true, wide: Round(View.w * 0.42), rods: true}
        for word in ["Fishing Rods", "Rods"]
            for f in FindWords(lines, word, true)
                if (f.gap = 0 && f.x < View.w * 0.6 && (!best || f.y < best.y))
                    best := f
        return best ? {x: best.x - 8, y: best.y + best.h + 12, w: 250, h: 30, search: false, wide: Round(View.w * 0.42), rods: true} : 0
    }
}
; ================================================================ auto enchant ====
; You stand at the Keepers Altar at night, with the rod and the relics in the hotbar. The relic
; is held, E opens a question in the middle of the screen ("Would you like to enchant your
; Seraphic Rod using Enchant Relic?"), and after a click on Enchant the result stands there in
; big letters. The hotbar shows it over the rod's name too. The next relic only goes in when
; the last result was read, so a good one can't be overwritten
class Altar {
    static used := 0, now := "", waited := false, last := -99999, was := 0, nothing := 0
    static Reset() => (this.used := 0, this.now := "", this.waited := false, this.last := -99999, this.was := 0, this.nothing := 0)
    static Relics := Map("Enchant", [["Enchant", "Relic"]], "Exalted", [["Exalted", "Relic"]], "Cosmic", [["Cosmic", "Relic"]], "Twisted", [["Twisted", "Relic"]])
    static Can := Map("Enchant", "Abyssal|Blessed|Breezed|Chaotic|Chronos|Clever|Controlled|Divine|Flashline|Ghastly|Hasty|Hunter|Insight|Long|Lucky|Momentum|Mutated|Noir|Quality|Resilient|Sacrificial|Scavenger|Scrapper|Sea King|Steady|Storming|Swift|Unbreakable|Wormhole"
        , "Exalted", "Anomalous|Ferocious|Herculean|Immortal|Mystical|Piercing|Quantum|Sea Overlord", "Cosmic", "Cryogenic|Glittered|Overclocked|Sea Prince|Tenacity|Tryhard|Vicious|Wise", "Twisted", "Fractured|Greed|Pharaoh's Curse|Putrid|Rage|Weak|Wobbly")
    ; What the game writes below the name, in a few words that only fit that one. For names in
    ; colors that are hard to read, like the dark purple Hunter
    static Signs := Map("Abyssal", "abyssal", "Blessed", "shiny.*sparkl", "Breezed", "wind[ys]", "Chaotic", "chaotic", "Chronos", "fr[eo]+z|stop.*time", "Clever", "2\W?25", "Controlled", "^\W*increases? control by", "Ghastly", "translucent"
        , "Hasty", "^\W*increases? lure speed by \d+\W*$", "Hunter", "^\W*increases? disturbance by", "Insight", "purified|1\W5.*xp", "Momentum", "^\W*perfect catch", "Noir", "albino|darkened", "Sacrificial", "sanguine", "Scavenger", "relics|rare find", "Scrapper", "\bbait"
        , "Storming", "electric", "Swift", "^\W*increases? lure speed by \d+\W+progress speed by", "Wormhole", "locations?\b"
        , "Anomalous", "anomalous", "Ferocious", "disturbance", "Quantum", "subspace", "Piercing", "slash|stab", "Cryogenic", "fr[eo]+z", "Glittered", "shiny|sparkl", "Tenacity", "perfect catch", "Vicious", "disturbance", "Wise", "xp")
    static List() => StrSplit(this.Can[Cfg["WishRelic"]], "|")
    static Wanted() {
        out := Map(), out.CaseSense := "Off"
        for n in StrSplit(Cfg["WishWant"], "|", " ")
            if (n != "")
                out[n] := 1
        return out
    }
    ; the ones that this relic can really bring
    static Goal() {
        out := [], want := this.Wanted()
        for n in this.List()
            if want.Has(n)
                out.Push(n)
        return out
    }
    ; one of them, in a name like "Clever Vicious"
    static Has(enchant) {
        for n in this.Goal()
            if InStr(" " enchant " ", " " n " ")
                return n
        return ""
    }
    ; could one of them be in there, badly read?
    static Maybe(s) {
        s := Plain(s)
        for n in this.Goal() {
            q := Plain(n), k := StrLen(q)
            loop Max(1, StrLen(s) - k + 2)
                if (EditGap(SubStr(s, A_Index, k), q) <= Max(1, k * 0.4))
                    return n
        }
        return ""
    }
    static Toggle(name) {
        want := this.Wanted(), text := ""
        if want.Has(name)
            want.Delete(name)
        else
            want[name] := 1
        for n in want
            text .= (text = "" ? "" : "|") n
        PutSetting("WishWant", text)
    }
    static Relics_(n) => n (n = 1 ? " relic" : " relics")
    static End(why, good := false) {
        said := this.used ? this.Relics_(this.used) " used" : ""
        if this.used {
            Discord.Say(good ? why : "Enchanting stopped", (good ? "" : why "`n") said, good ? 0x7CCB62 : 0xFFB84D, "", true)
            try SoundPlay good ? "*64" : "*48"
        }
        StopMacro(why, false)
        if (said != "")
            AddLog(said)
    }
    static Names() {
        text := ""
        for n in this.Goal()
            text .= (A_Index = 1 ? "" : A_Index = this.Goal().Length ? " or " : ", ") n
        return text
    }
    ; one relic. The main loop calls this again and again
    static Run() {
        if !this.Goal().Length
            return this.End("Click the enchants you want in the list on the Enchant page first")
        if WinText.off
            return this.End("Windows can't read text on this PC, and enchanting needs that")
        if !this.was {
            SetStatus("Reading your rod")
            if !WaitForHotbar(3000)
                return
            if !(st := this.Rod())
                return
            if !st.ok
                return this.End("Couldn't read the rod in slot " Cfg["RodSlot"] " of your hotbar for sure" (st.text = "" ? "" : " (`"" st.text "`")") ", so no relic was used")
            if ((hit := this.Has(st.enchant)) != "")
                return this.End("Your rod already has " hit)
            this.was := {title: "", sign: "", hot: st.enchant, text: ""}, this.now := st.text, this.rodName := RegExReplace(st.text, "^.*?(?=\S+ \S+$)")
            AddLog("Enchanting your " st.text ". You want: " this.Names())
        }
        if (this.used >= Cfg["WishMost"])
            return this.End("Stopped after " this.Relics_(this.used) ", like you set it")
        while (Sky.Look() && Sky.time = "Day") {
            SetStatus("Waiting for the night")
            if !this.waited
                this.waited := true, AddLog("The altar only works at night. Waiting for it")
            if !Nap(5000)
                return
        }
        SetStatus("Relic " this.used + 1)
        if !this.Offer()
            return
        ; ---- what came out?
        if !(r := this.Result())
            return
        if (r.kind = "same") {
            ; the altar was still recharging, or it brought the same one again
            if (++this.nothing >= 4)
                return this.End("Nothing changes at the altar anymore, so I stopped")
            return
        }
        this.used++, this.nothing := 0
        if (r.kind = "odd") {
            KeepScreen("altar", r.lines)
            return this.End("Couldn't read what relic " this.used " brought, so I stopped before the next one. Have a look")
        }
        this.now := r.name, AddLog("Relic " this.used ": " r.name)
        if (r.kind = "hit")
            return this.End("Got it: " r.name " after " this.Relics_(this.used), true)
    }

    ; ---- the hotbar: the rod's box, also while something else is in your hand
    static RodText() {
        x := RodX, k := Slots.k
        for b in Slots.Look()
            if (b.key = Cfg["RodSlot"])
                x := b.x
        return x ? Roll.BoxText(x, Round(67 * k)) : ""
    }
    ; {ok, text, enchant}, 0 if it was interrupted
    static Rod() {
        was := "", st := {ok: false, text: "", enchant: ""}
        loop 14 {
            v := this.Parse(this.RodText()), p := Plain(v.text)
            if (p != "")
                st := v
            if (StrLen(p) > 3 && EditGap(p, was) < 2 && (this.Has(v.enchant) != "" || this.Maybe(v.head) = "")) {
                v.ok := true
                return v
            }
            was := p
            if !Nap(180)
                return 0
        }
        return st
    }
    static Parse(text) {
        words := Trim(RegExReplace(RegExReplace(RegExReplace(text, "m)^\s*\d\s*$"), "\s+", " "), "^\s*\d\s+")), name := enchant := "", s := Plain(words)
        if (s != "")
            MatchRod(text, &name, &enchant)
        ; what stands in front of the rod's name
        head := name = "" ? s : SubStr(s, 1, Max(0, StrLen(s) - StrLen(Plain(name))))
        for n in this.Goal()
            if (enchant = "" && StrLen(head) > 3 && InStr(head, Plain(n)))
                enchant := n
        return {ok: false, text: words, enchant: enchant, head: head}
    }

    ; ---- the altar
    ; The question is a box with a bright frame, exactly in the middle of the screen. Words can't be
    ; trusted here, since the old result stands over them. So this looks for the four lines of the
    ; frame: brighter than what's inside, over their whole length. How big the box is compared to
    ; the hotbar was measured in a clip of the game
    static Question(wide := false) {
        for k in wide ? [Slots.k, 1, 0.8, 0.9, 1.15, 1.3, 0.7, 1.5] : [Slots.k]
            if (q := this.Frame(k))
                return q
        return 0
    }
    static cap := Grabber()
    static Frame(k) {
        c := this.cap, w := 2 * Round(200 * k), h := 2 * Round(126 * k), c.Grab(View, Round(View.w / 2) - w // 2, Round(View.h / 2) - h // 2, w, h)
        cx := w // 2, cy := h // 2, d := Max(3, Round(7 * k)), xs := [], ys := []
        x := -120 * k
        while (x < 120 * k)
            xs.Push(Round(cx + x)), x += 6 * k
        top := this.Line(c, xs, cy - 112 * k, cy - 88 * k, d, true)
        if (top.f < 0.85)
            return 0
        y := top.at + 12 * k
        while (y < top.at + 70 * k)
            ys.Push(Round(y)), y += 4 * k
        l := this.Line(c, ys, cx - 188 * k, cx - 162 * k, d, false), r := this.Line(c, ys, cx + 162 * k, cx + 188 * k, -d, false)
        if (l.f < 0.75 || r.f < 0.75 || Abs(l.at + r.at - 2 * cx) > 9 * k)
            return 0
        low := this.Line(c, xs, cy + 88 * k, cy + 114 * k, -d, true)
        if (top.f + l.f + r.f + low.f < 3.2 || Abs(top.at + low.at - 2 * cy) > 22 * k)
            return 0
        half := (r.at - l.at) / 2, my := Round(View.h / 2) + (low.f > 0.7 ? (top.at + low.at) / 2 - cy : 4 * k)
        return {x: View.w / 2 + 0.436 * half, y: my + 0.335 * half, no: View.w / 2 - 0.436 * half, w: half * 2}
    }
    ; the row (or column) from a to b where most spots are brighter than the ones d further in
    static Line(c, spots, a, b, d, row) {
        best := {f: 0, at: 0}, at := Round(a)
        while (at <= b) {
            n := 0
            for s in spots {
                x := row ? s : at, y := row ? at : s
                if (this.Light(c, x, y) - this.Light(c, row ? x : x + d, row ? y + d : y) > 14)
                    n++
            }
            if (n / spots.Length > best.f)
                best := {f: n / spots.Length, at: at}
            at++
        }
        return best
    }
    static Light(c, x, y) => (v := NumGet(c.ptr + y * c.stride + x * 4, "uint"), Max(v >> 16 & 255, v >> 8 & 255, v & 255))
    static Says() => StrLower(StrReplace(AllText(ReadWords(0.28, 0.72, 0.44, 0.16, 1.5)), "`n", " "))
    ; true when a relic was offered: {the click on Enchant was taken}
    static Offer() {
        tries := 0
        loop {
            if !(p := SlotOfAny(this.Relics[Cfg["WishRelic"]])) {
                if (!Nap(900) || !(p := SlotOfAny(this.Relics[Cfg["WishRelic"]]))) {
                    if Alive()
                        this.End(this.used ? "No " Cfg["WishRelic"] " Relic left in your hotbar" : "Put your " Cfg["WishRelic"] " Relics into the hotbar first")
                    return false
                }
            }
            ; (E without a relic in your hand would switch the altar to something else)
            if !HoldSlot(p.slot, p.x) {
                if Alive()
                    this.End("The relic didn't come out")
                return false
            }
            ; it needs about three seconds to recharge
            if ((wait := this.last + 3500 - A_TickCount) > 0 && !Nap(wait))
                return false
            q := this.Question()
            if !q {
                Keys.Press("e", 120), end := A_TickCount + 2000
                while (!q && A_TickCount < end) {
                    if !Nap(90)
                        return false
                    q := this.Question(tries > 1)
                }
            }
            if !q {
                if InStr(says := this.Says(), "recharg") {
                    if !Nap(900)
                        return false
                    if (++tries < 12)
                        continue
                }
                if (++tries < 5) {
                    if !Nap(500)
                        return false
                    continue
                }
                KeepScreen("altar", ReadWords(0.1, 0.08, 0.86, 0.86, 1))
                this.End("The altar didn't ask anything. Stand right at the Keepers Altar at night, so that E and `"Enchant`" show up")
                return false
            }
            ; it's still growing for a moment
            if !Nap(260)
                return false
            wide := tries > 1, q := (again := this.Question(wide)) ? again : q
            ; the right relic? (only readable as long as no old result stands over it)
            text := StrLower(StrReplace(AllText(ReadWords(0.36, 0.38, 0.28, 0.13, 2)), "`n", " "))
            for kind in ["Exalted", "Cosmic", "Twisted"]
                if (Cfg["WishRelic"] != kind && InStr(text, StrLower(kind) " relic")) {
                    ClickAt(q.no, q.y), this.End("The altar wants to use " (kind = "Exalted" ? "an " : "a ") kind " Relic, so I stopped")
                    return false
                }
            loop 4 {
                if !ClickAt(q.x + (A_Index - 1) * 3, q.y)
                    return false
                end := A_TickCount + 1100
                while (A_TickCount < end) {
                    if !Nap(80)
                        return false
                    if !this.Question(wide) {
                        this.last := A_TickCount
                        return true
                    }
                }
            }
            KeepScreen("altar", []), this.End("The altar didn't take the click on Enchant")
            return false
        }
    }

    ; ---- the result
    ; one look at everything that shows it: {title, sign, hot, text, hit, lines}
    static Look() {
        lines := ReadWords(0.3, 0.45, 0.4, 0.085, 1.5), title := this.Title(lines)
        if (title = "")
            title := this.Title(BrightWords(0.36, 0.455, 0.28, 0.075))
        text := Trim(StrReplace(AllText(low := ReadWords(0.03, 0.535, 0.94, 0.055, 1)), "`n", " "))
        for l in low
            lines.Push(l)
        fits := this.Fits(text), rod := this.Parse(this.RodText()), hit := ""
        for v in [title, rod.enchant, fits.Length = 1 ? fits[1] : ""]
            if (hit = "" && v != "")
                hit := this.Has(v)
        return {title: title, sign: fits.Length = 1 ? fits[1] : "", fits: fits, hot: rod.enchant, text: text, hit: hit, lines: lines, head: rod.head}
    }
    static Title(lines) {
        best := 0, name := ""
        for e in EnchantList()
            if (f := FindWords(lines, e.name, false, StrLen(e.plain) > 5 ? 1 : 0)) && f.h > 24 * Slots.k && (!best || f.gap < best.gap || f.gap = best.gap && StrLen(e.name) > StrLen(name))
                best := f, name := e.name
        return name
    }
    static Fits(text) {
        out := []
        for n in this.List()
            if (this.Signs.Has(n) && RegExMatch(text, "i)" this.Signs[n]))
                out.Push(n)
        return out
    }
    ; {kind: hit, new, odd or same, name, lines}, 0 if it was interrupted
    static Result() {
        SetStatus("Relic " this.used + 1 ". Waiting for the result"), w := this.was, id := "", same := 0, hits := 0, odd := 0, n := 0, asked := false
        while (A_TickCount - this.last < 7000) {
            if !Nap(n ? 120 : 900)
                return 0
            n := this.Look()
            if (n.hit != "") {
                ; seen twice is sure. Nothing is spent meanwhile
                if (++hits >= 2)
                    return {kind: "hit", name: n.hit, lines: n.lines}
                continue
            }
            v := n.title != "" && n.title != w.title ? n.title : n.hot != "" && n.hot != w.hot ? n.hot : n.sign != "" && n.sign != w.sign ? n.sign : ""
            if (v != "") {
                same := v = id ? same + 1 : 1, id := v
                ; one of yours has the same kind of description? Then only the name counts
                if (same >= 2 && (n.title != "" || !this.Risky(n))) {
                    this.was := {title: n.title, sign: n.sign, hot: n.hot != "" ? n.hot : w.hot, text: n.text}
                    return {kind: "new", name: v, lines: n.lines}
                }
            } else if (StrLen(Plain(n.text)) > 12 && StrLen(Plain(n.text)) < 160 && EditGap(SubStr(Plain(n.text), 1, 40), SubStr(Plain(w.text), 1, 40)) > 12)
                odd++
            ; something new, but nothing says clearly what it is?
            if (odd && !asked && id = "" && A_TickCount - this.last > 2600) {
                asked := true, v := this.Letter()
                if (v = "no") {
                    this.was.text := n.text
                    return {kind: "new", name: "none of yours", lines: n.lines}
                }
                if (v != "")
                    return {kind: "hit", name: v, lines: n.lines}
            }
        }
        if hits
            return {kind: "hit", name: n.hit = "" ? "one of yours" : n.hit, lines: n.lines}
        if (id != "" || odd > 2)
            return {kind: "odd", lines: n.lines}
        return {kind: "same"}
    }
    ; Letter by letter in the hotbar: is it one of yours? Only counts if the rod's own name is
    ; recognized the same way. Returns the name, "no", or "" if it can't tell
    static Letter() {
        if (this.RodText() = "" && !Roll.cap.w)
            return ""
        sure := 0
        for w in StrSplit(this.rodName, " ")
            if (StrLen(w) > 3)
                sure := Max(sure, this.Fit(w))
        top := 0, name := ""
        for n in this.Goal()
            if ((s := this.Fit(InStr(n, " ") ? StrSplit(n, " ")[2] : n)) > top)
                top := s, name := n
        return top > 0.8 ? name : sure > 0.8 && top < 0.65 ? "no" : ""
    }
    static Fit(word) {
        c := Roll.cap, k := c.w / 66, best := 0
        for size in [11.5, 11.25, 11.75, 11] {
            t := Letters.Make(word, "R", Round(size * k, 2))
            if (t.wide <= c.w)
                for ch in [0, 1, 2]
                    best := Max(best, Letters.Find(c, word, "R", Round(size * k, 2), 2, c.w - t.wide - 1, 9 * k, 60 * k, ch, 0.4).s)
        }
        return best
    }
    static rodName := ""
    static Risky(n) {
        for v in n.fits
            for g in this.Goal()
                if (v = g)
                    return true
        return false
    }
}
; Text in any color: how bright a spot is in its strongest color counts
BrightWords(x0, y0, w, h) {
    if WinText.off
        return []
    fx := Round(View.w * x0), fy := Round(View.h * y0), c := Grabber(), c.Grab(View, fx, fy, Round(View.w * w), Round(View.h * h)), y := 0
    while (y < c.h) {
        p := c.ptr + y * c.stride, end := p + c.w * 4
        while (p < end) {
            v := NumGet(p, "uint"), m := 255 - Max(v >> 16 & 255, v >> 8 & 255, v & 255)
            NumPut("uint", m * 0x10101, p), p += 4
        }
        y++
    }
    try lines := WinText.Lines(Enlarge(c, 1.5))
    catch as e {
        WinText.Failed(e)
        return []
    }
    for l in lines
        for q in l.words
            q.x := q.x / 1.5 + fx, q.y := q.y / 1.5 + fy, q.w /= 1.5, q.h /= 1.5
    return lines
}

PageEnchant(d) {
    y := 72
    Head(d, 28, &y, "Your relics")
    SegRow4(d, 28, &y, "WishRelic", ["Enchant", "Exalted", "Cosmic", "Twisted"])
    NumRow(d, 28, &y, "Relics to use", "It never uses more than this", "WishMost", 5)
    y += 8
    Head(d, 28, &y, "What you need")
    for t in ["Your rod and the relics in the hotbar", "Stand at the Keepers Altar, so that E shows up", "Night. By day it waits for it"]
        d.Text(t, 28, y, 404, 15, Ink.snow), y += 24
    y += 8
    d.Text("A new enchant replaces the old one in the same place.", 28, y, 404, 14, Ink.miss), y += 21
    d.Text("Cosmic Relics fill the second place, the others the first.", 28, y, 404, 14, Ink.fog)
    if (Altar.used || Altar.now != "")
        d.Text(Altar.now (Altar.used ? ", " Altar.used (Altar.used = 1 ? " relic" : " relics") " used" : ""), 28, 490, 404, 14, Ink.lantern, 2)
    d.Text("Enchants", 468, 72, 300, 19, Ink.snow, 3), n := Altar.Goal().Length
    if !n
        d.Box(468, 97, 404, 24, Ink.cap, 5)
    d.Text(n ? "It stops at the first one you get." : "Click the ones you want here first", n ? 468 : 480, 100, 392, 14, n ? Ink.fog : Ink.dark, n ? 1 : 2)
    want := Altar.Wanted(), rows := 15
    d.Box(468, 126, 404, 352, Ink.dock, 6)
    for i, n in Altar.List() {
        cx := 474 + (i - 1) // rows * 197, ry := 131 + Mod(i - 1, rows) * 23, on := want.Has(n), id := "wish" n
        if (Ui.over = id)
            d.Box(cx, ry, 192, 23, Ink.field, 4)
        d.Box(cx + 6, ry + 4, 15, 15, on ? Ink.cap : Ink.hot, 4)
        if on
            d.Check(cx + 6, ry + 4, 15, Ink.dark)
        d.Text(n, cx + 30, ry + 3, 155, 14, on ? Ink.snow : Ink.fog, on ? 2 : 1)
        Zone(id, cx, ry, 192, 23, ((m, *) => Altar.Toggle(m)).Bind(n))
    }
    all := Altar.List().Length
    d.Text(n ? "About 1 in " RegExReplace(Round(all / n, 1), "\.0$") " relics brings one of them." : "Nothing chosen yet.", 468, 490, 404, 14, Ink.snow)
}
; four choices next to each other
SegRow4(d, x, &y, key, names) {
    d.Box(x, y, 404, 32, Ink.field, 5)
    for i, n in names {
        on := Cfg[key] = n, id := key i, bx := x + (i - 1) * 101
        if on
            d.Box(bx, y, 101, 32, Ink.cap, 5)
        d.Text(n, bx, y + 6, 101, 14, on ? Ink.dark : Ui.over = id ? Ink.snow : Ink.fog, 2, 1)
        Zone(id, bx, y, 101, 32, ((k, v, *) => PutSetting(k, v)).Bind(key, n))
    }
    y += 46
}

PageSwap(d) {
    y := 72
    Head(d, 28, &y, "Swap rods")
    SwitchRow(d, 28, &y, "Swap by itself", "It needs the Equipment Bag in your hotbar", Cfg["Swap"], (*) => PutSetting("Swap", !Cfg["Swap"]))
    for r in [["Your main rod", "Empty: the one you start with", "SwapDay"], ["At night", "Empty: no other rod", "SwapNight"], ["In this weather", "Empty: no other rod", "SwapWet"]] {
        RowText(d, 28, &y, r[1], r[2])
        bx := 220, by := y - 51, key := r[3]
        d.Box(bx, by, 212, 32, Ui.over = key "v" ? Ink.hot : Ink.field, 5)
        if (Ui.typing != key)
            d.Text(Cfg[key] = "" ? "Type its name" : Cfg[key], bx + 12, by + 7, 192, 14, Cfg[key] = "" ? Ink.fog : Ink.snow, Cfg[key] = "" ? 1 : 2)
        Zone(key "v", bx, by, 212, 32, ((k, a, b, *) => TypeIn(k, a, b, 212)).Bind(key, bx, by))
    }
    SegRow4(d, 28, &y, "SwapWhen", ["Rain", "Storm", "Fog", "Wind"])

    y := 72
    Head(d, 468, &y, "In the game now")
    d.Text(Sky.time = "" ? "Not seen yet" : Sky.time ", " StrLower(Sky.weather), 468, y, 404, 22, Sky.time = "" ? Ink.fog : Ink.lantern, 2), y += 40
    for t in ["The macro reads the time and the weather from the small", "icons at the bottom right of the game.", "", "It swaps between two casts, and looks at the hotbar", "afterwards to see if it really has the right rod.", "", "The weather comes first, then the night."]
        d.Text(t, 468, y, 404, 14, Ink.fog), y += 21
}
; a rod's name, the way the game writes it. "" is fine too
RodNamed(v) {
    v := Trim(RegExReplace(v, "[=|\r\n]"))
    if (v = "")
        return ""
    best := 0.34, hit := v, p := Plain(v)
    for r in RodList() {
        gap := EditGap(r.plain, p) / Max(1, StrLen(r.plain))
        if (StrLen(p) > 3 && InStr(r.plain, p))
            gap := Min(gap, (SubStr(r.plain, -StrLen(p)) = p ? 0.05 : 0.1) + StrLen(r.plain) * 0.002)
        if (gap < best)
            best := gap, hit := r.name
    }
    return hit
}
; Is there something to look for? If not, the window comes up and says it
Chosen(job) {
    if (job = "wish" && !Altar.Goal().Length)
        why := "Click the enchants you want first", page := "Enchant"
    else if (job = "roll" && Roll.Goal() = "")
        why := "Choose what your fish should have first", page := "Appraise"
    else
        return true
    SetStatus(why), AddLog(why), Slot.saidAt := A_TickCount
    if TabIn.on
        return false
    try SoundPlay "*48"
    OpenPage(page)
    Slot.Front()
    return false
}
; ============================================================ your phone ====
; A small web page for your own phone: the game as a live picture that you can tap, and the
; buttons of the macro. It runs as a second copy of this program next to the one that fishes,
; so a picture never gets in the way of a fight.
; Only phones and PCs in your own network get an answer, and only with the secret link.
class Phone {
    static port := 8377, pid := 0, startedAt := 0, note := "", msg := 0x5F3
    static File => A_Temp "\FischMacro-phone.txt"
    ; ---- in the macro: keep the second copy running as long as it's wanted
    static Keep() {
        static turn := 0
        ; the other window, or the bot itself, may have changed these
        if !Mod(++turn, 4)
            for k in ["Phone", "Bot", "PhoneKey", "BotCode", "BotOwner"] {
                v := Clean(k, IniRead(IniFile, "Settings", k, Defaults[k]))
                if (v != Cfg[k])
                    Cfg[k] := v, Ui.dirty := true, k = "BotOwner" && v != "" || k = "BotCode" ? 0 : this.Again()
            }
        on := (Cfg["Phone"] || Cfg["Bot"]) && (TabIn.on || !Slot.Find()), alive := this.pid && ProcessExist(this.pid)
        if (!on && alive)
            ProcessClose(this.pid), this.pid := 0
        else if (on && !alive && A_TickCount - this.startedAt > 5000) {
            this.startedAt := A_TickCount
            if (Cfg["PhoneKey"] = "")
                PutSetting("PhoneKey", this.NewKey())
            if (Cfg["BotCode"] = "")
                PutSetting("BotCode", Random(100000, 999999))
            DllCall("SetWindowTextW", "ptr", A_ScriptHwnd, "str", "Fisch Macro (hidden)")
            try Run('"' A_ScriptFullPath '" /phone ' A_ScriptHwnd ' "' this.File '"', A_ScriptDir, , &p), this.pid := p
        }
        if on
            this.Write()
    }
    static Again() {
        if (this.pid && ProcessExist(this.pid))
            ProcessClose(this.pid)
        this.pid := 0, this.startedAt := 0
    }
    ; what the page shows, written once a second
    static Write() {
        static was := ""
        Per(v) => (n := PerHour(v)) = "" ? 0 : Round(n)
        text := State "`n" JobName() "`n" Status "`n" Stats.caught "`n" Per(Stats.xp) "`n" Per(Stats.money) "`n" Stats.level "`n" RodTitle() "`n" (Lost ? 1 : 0)
        loop Min(6, LogLines.Length)
            text .= "`n" (IsObject(LogLines[A_Index]) ? LogLines[A_Index].text : LogLines[A_Index])
        if (text = was)
            return
        was := text
        try {
            f := FileOpen(this.File ".new", "w", "UTF-8-RAW"), f.Write(text), f.Close()
            FileMove(this.File ".new", this.File, 1)
        }
    }
    ; what was pressed on the phone
    static Do(n) {
        global Lost
        if (n = 1) {
            if (State != "run")
                StartMacro(State = "stopped" ? Job : "")
        } else if (n = 2 || n = 5) {
            if (State = "run")
                PauseMacro()
        }
        if (n = 3)
            StopMacro("Stopped")
        else if (n = 4) {
            AddLog("Joining the game again, from your phone")
            if !FindRoblox() {
                ; it has to be open before the macro can start, so open it first
                this.join := A_TickCount, OpenGame(), SetTimer(() => this.Joined(), 2000)
                return
            }
            if (State != "run")
                StartMacro(State = "stopped" ? Job : "")
            if (State = "run")
                Trip.noted := Cfg["Spot"] != "", Lost := {why: "", code: "", at: A_TickCount, working: false}
        }
    }
    static join := 0
    static Joined() {
        if (A_TickCount - this.join > 240000)
            SetTimer(, 0)
        else if (FindRoblox() && State != "run") {
            SetTimer(, 0), StartMacro(State = "stopped" ? Job : "")
            if (State = "run") {
                Trip.noted := Cfg["Spot"] != "", r := WaitForGame(210)
                if (r = "in" && Cfg["WayBack"] = 1 && Cfg["Spot"] != "")
                    Trip.due := true
            }
        }
    }
    static NewKey() {
        b := Buffer(20, 0), DllCall("bcrypt\BCryptGenRandom", "ptr", 0, "ptr", b, "uint", 20, "uint", 2), s := ""
        loop 20
            s .= SubStr("abcdefghijkmnpqrstuvwxyz23456789", (NumGet(b, A_Index - 1, "uchar") & 31) + 1, 1)
        return s
    }
    ; your PC's own addresses in the network. Tailscale's start with 100
    static Addresses() {
        home := [], far := []
        for a in SysGetIPAddresses() {
            if RegExMatch(a, "^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.")
                far.Push(a)
            else if RegExMatch(a, "^(192\.168\.|10\.|172\.(1[6-9]|2\d|3[01])\.)")
                RegExMatch(a, "^192\.168\.(56|137|99)\.|\.1$") ? home.Push(a) : home.InsertAt(1, a)
        }
        return {home: home, far: far}
    }
    static Link(a) => "http://" a ":" this.port "/" Cfg["PhoneKey"] "/"
    ; lets phones in your own network through Windows' firewall, only for this one door
    static Firewall() {
        cmd := 'netsh advfirewall firewall delete rule name="Fisch Macro phone" & netsh advfirewall firewall add rule name="Fisch Macro phone" dir=in action=allow protocol=TCP localport=' this.port ' remoteip=LocalSubnet,100.64.0.0/10 profile=any'
        try RunWait('*RunAs "' A_ComSpec '" /c "' cmd '"', , "Hide"), this.note := "Your phone may come in now"
        catch
            this.note := "Windows' question was declined"
        Ui.dirty := true
    }
}

; ---- the second copy itself
class PhoneServer {
    static parent := 0, file := "", key := "", sock := 0, list := [], view := {hwnd: 0, x: 0, y: 0, w: 0, h: 0}, picAt := 0, pic := 0, held := Map(), bad := 0, badAt := 0
    static Open() {
        DllCall("SetWindowTextW", "ptr", A_ScriptHwnd, "str", "Fisch Macro phone (hidden)")
        ProcessSetPriority("Normal"), A_IconHidden := true, this.parent := Integer(A_Args[2]), this.file := A_Args[3], this.key := Cfg["PhoneKey"]
        CoordMode("Mouse", "Screen"), SendMode("Input"), SetMouseDelay(-1), SetKeyDelay(-1)
        OnExit((*) => (this.LetGo(true), 0))
        SetTimer(() => DllCall("IsWindow", "ptr", this.parent) ? this.LetGo() : ExitApp(), 300)
        if Cfg["Phone"]
            DllCall("ws2_32\WSAStartup", "ushort", 0x202, "ptr", Buffer(512, 0)), SetTimer(() => this.Listen(), 1500), this.Listen(), SetTimer(() => this.Turn(), 15)
        if Cfg["Bot"]
            Bot.Open()
    }
    ; the macro in the Tab out window may still have the door for a moment, so it tries again
    static Listen() {
        if this.sock
            return
        s := DllCall("ws2_32\socket", "int", 2, "int", 1, "int", 6, "ptr"), a := Buffer(16, 0)
        NumPut("ushort", 2, "ushort", DllCall("ws2_32\htons", "ushort", Phone.port, "ushort"), a)
        DllCall("ws2_32\setsockopt", "ptr", s, "int", 0xFFFF, "int", -5, "int*", 1, "int", 4)
        if (DllCall("ws2_32\bind", "ptr", s, "ptr", a, "int", 16) || DllCall("ws2_32\listen", "ptr", s, "int", 16)) {
            DllCall("ws2_32\closesocket", "ptr", s)
            return
        }
        DllCall("ws2_32\ioctlsocket", "ptr", s, "int", 0x8004667E, "uint*", 1), this.sock := s
    }
    static Mine(ip) {
        a := ip & 255, b := ip >> 8 & 255
        return a = 127 || a = 10 || a = 192 && b = 168 || a = 172 && b >= 16 && b < 32 || a = 100 && b >= 64 && b < 128
    }
    static Turn() {
        static busy := false
        if (busy || !this.sock)
            return
        busy := true
        try {
            loop 8 {
                a := Buffer(16, 0), c := DllCall("ws2_32\accept", "ptr", this.sock, "ptr", a, "int*", 16, "ptr")
                if (c = -1)
                    break
                if (!this.Mine(NumGet(a, 4, "uint")) || this.list.Length > 24) {
                    DllCall("ws2_32\closesocket", "ptr", c)
                    continue
                }
                DllCall("ws2_32\ioctlsocket", "ptr", c, "int", 0x8004667E, "uint*", 1)
                this.list.Push({s: c, text: "", out: 0, pos: 0, at: A_TickCount})
            }
            i := this.list.Length
            while (i > 0) {
                c := this.list[i]
                if (!this.Serve(c) || A_TickCount - c.at > 15000)
                    DllCall("ws2_32\shutdown", "ptr", c.s, "int", 1), DllCall("ws2_32\closesocket", "ptr", c.s), this.list.RemoveAt(i)
                i--
            }
        }
        busy := false
    }
    ; one step for one visitor. false when it's done
    static Serve(c) {
        static b := Buffer(4096)
        if !c.out {
            n := DllCall("ws2_32\recv", "ptr", c.s, "ptr", b, "int", 4096, "int", 0)
            if (n = 0)
                return false
            if (n < 0)
                return DllCall("ws2_32\WSAGetLastError") = 10035
            c.text .= StrGet(b, n, "CP0")
            if (StrLen(c.text) > 8000)
                return false
            if !InStr(c.text, "`r`n`r`n")
                return true
            c.out := this.Answer(c.text), c.pos := 0
        }
        while (c.pos < c.out.Size) {
            n := DllCall("ws2_32\send", "ptr", c.s, "ptr", c.out.Ptr + c.pos, "int", Min(65536, c.out.Size - c.pos), "int", 0)
            if (n < 0)
                return DllCall("ws2_32\WSAGetLastError") = 10035
            c.pos += n
        }
        return false
    }
    static Pack(kind, body, code := "200 OK") {
        if !IsObject(body)
            b := Buffer(StrPut(body, "UTF-8") - 1), StrPut(body, b, b.Size, "UTF-8")
        else
            b := body
        head := "HTTP/1.1 " code "`r`nContent-Type: " kind "`r`nContent-Length: " b.Size "`r`nCache-Control: no-store`r`nReferrer-Policy: no-referrer`r`nX-Frame-Options: DENY`r`nX-Content-Type-Options: nosniff`r`nConnection: close`r`n`r`n"
        out := Buffer(StrLen(head) + b.Size), StrPut(head, out, StrLen(head), "CP0")
        DllCall("RtlMoveMemory", "ptr", out.Ptr + StrLen(head), "ptr", b, "uptr", b.Size)
        return out
    }
    static Answer(text) {
        if (!RegExMatch(text, "^(GET|POST) /([a-z0-9]+)/([a-z]*)(?:\?(\S*))? HTTP", &m) || this.key = "" || !(m[2] == this.key)) {
            ; somebody's trying links? Then nobody gets an answer for a while
            if (A_TickCount - this.badAt > 60000)
                this.bad := 0
            this.badAt := A_TickCount, this.bad++
            return this.Pack("text/plain", "Nothing here", "404 Not Found")
        }
        if (this.bad > 60)
            return this.Pack("text/plain", "Too many wrong links. Wait a minute", "429 Too Many Requests")
        if (m[3] = "" && m[1] = "GET")
            return this.Pack("text/html; charset=utf-8", PhonePage())
        if (m[3] = "pic")
            return (p := this.Picture()) ? this.Pack("image/jpeg", p) : this.Pack("text/plain", "no picture", "503 Service Unavailable")
        if (m[3] = "now")
            return this.Pack("text/plain; charset=utf-8", this.Now())
        if (m[3] = "do" && m[1] = "POST") {
            q := Map()
            for part in StrSplit(m[4], "&")
                kv := StrSplit(part, "=", , 2), q[kv[1]] := kv.Length > 1 ? kv[2] : ""
            return this.Pack("text/plain; charset=utf-8", this.Do(q))
        }
        return this.Pack("text/plain", "Nothing here", "404 Not Found")
    }
    static Now() {
        try return FileRead(this.file, "UTF-8")
        return "stopped`nfishing`nThe macro doesn't answer`n0`n0`n0`n`n`n0"
    }
    static State => StrSplit(this.Now(), "`n", "`r")[1]
    ; ---- the picture: Roblox, or the whole screen when it isn't open
    static Where() {
        if (hwnd := FindRoblox()) {
            try {
                if (WinGetMinMax("ahk_id " hwnd) = -1)
                    WinRestore("ahk_id " hwnd)
                WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
                if (w > 100 && h > 100)
                    return this.view := {hwnd: hwnd, x: x, y: y, w: w, h: h}
            }
        }
        return this.view := {hwnd: 0, x: 0, y: 0, w: A_ScreenWidth, h: A_ScreenHeight}
    }
    static Picture(wide := 960, lines := false) {
        if (!lines && this.pic && A_TickCount - this.picAt < 120)
            return this.pic
        v := this.Where(), w := Min(wide, v.w), h := Max(1, Round(v.h * w / v.w)), g := Grabber(), g.Make(w, h)
        sdc := DllCall("GetDC", "ptr", 0, "ptr"), DllCall("SetStretchBltMode", "ptr", g.dc, "int", 4), DllCall("SetBrushOrgEx", "ptr", g.dc, "int", 0, "int", 0, "ptr", 0)
        ok := DllCall("StretchBlt", "ptr", g.dc, "int", 0, "int", 0, "int", w, "int", h, "ptr", sdc, "int", v.x, "int", v.y, "int", v.w, "int", v.h, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", 0, "ptr", sdc)
        if !ok
            return 0
        ; thin lines every 10 %, for "tap 40 70" in Discord
        if lines
            loop 9 {
                x := Round(w * A_Index / 10), y := Round(h * A_Index / 10)
                DllCall("PatBlt", "ptr", g.dc, "int", x, "int", 0, "int", 1, "int", h, "uint", 0x550009), DllCall("PatBlt", "ptr", g.dc, "int", 0, "int", y, "int", w, "int", 1, "uint", 0x550009)
            }
        this.pic := this.Jpeg(g), this.picAt := A_TickCount
        return this.pic
    }
    static Jpeg(g) {
        Gdip.Start(), bmp := g.Picture(), img := 0
        DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", bmp, "ptr", 0, "ptr*", &img), DllCall("DeleteObject", "ptr", bmp)
        DllCall("ole32\CreateStreamOnHGlobal", "ptr", 0, "int", 1, "ptr*", &st := 0)
        id := Buffer(16), DllCall("ole32\CLSIDFromString", "str", "{557CF401-1A04-11D3-9A73-0000F81EF32E}", "ptr", id)
        ; quality 58: small enough to be quick
        q := Buffer(4), NumPut("uint", 58, q), set := Buffer(8 + 16 + 4 + 4 + A_PtrSize, 0), NumPut("uint", 1, set)
        DllCall("ole32\CLSIDFromString", "str", "{1D5BE4B5-FA4A-452D-9CDD-5DB35105E7EB}", "ptr", set.Ptr + 8), NumPut("uint", 1, "uint", 4, "ptr", q.Ptr, set, 24)
        r := DllCall("gdiplus\GdipSaveImageToStream", "ptr", img, "ptr", st, "ptr", id, "ptr", set), DllCall("gdiplus\GdipDisposeImage", "ptr", img), out := 0
        if !r {
            DllCall("ole32\GetHGlobalFromStream", "ptr", st, "ptr*", &h := 0)
            ComCall(12, st, "ptr", stat := Buffer(80, 0), "uint", 1), n := NumGet(stat, 8 + A_PtrSize - 8 + 8, "int64")
            p := DllCall("GlobalLock", "ptr", h, "ptr"), out := Buffer(n), DllCall("RtlMoveMemory", "ptr", out, "ptr", p, "uptr", n), DllCall("GlobalUnlock", "ptr", h)
        }
        ObjRelease(st)
        return out
    }
    ; ---- what was pressed
    static Tell(n) => DllCall("PostMessageW", "ptr", this.parent, "uint", Phone.msg, "ptr", n, "ptr", 0)
    static Do(q) {
        c := q.Get("c", ""), jobs := Map("start", 1, "pause", 2, "stop", 3, "join", 4, "take", 5)
        if jobs.Has(c) {
            this.Tell(jobs[c])
            return "ok"
        }
        if (c = "up") {
            this.LetGo(true)
            return "ok"
        }
        ; the rest moves the game itself, and that can't be while the macro does it
        if (this.State = "run")
            return "busy"
        N(k) => RegExMatch(q.Get(k, ""), "^-?\d{1,4}(\.\d{1,5})?$") ? Number(q[k]) : 0
        v := this.Where()
        if v.hwnd
            try WinActivate("ahk_id " v.hwnd)
        if (c = "tap" || c = "right") {
            x := Round(v.x + Max(0, Min(1, N("x"))) * (v.w - 1)), y := Round(v.y + Max(0, Min(1, N("y"))) * (v.h - 1))
            this.To(x, y), Sleep(50), Click(c = "right" ? "Right Down" : "Down"), Sleep(60), Click(c = "right" ? "Right Up" : "Up")
            return "ok"
        }
        if (c = "look") {
            ; turns the camera, like dragging with the right button
            dx := Max(-1, Min(1, N("x"))) * v.w * 0.6, dy := Max(-1, Min(1, N("y"))) * v.h * 0.6
            this.To(Round(v.x + v.w / 2), Round(v.y + v.h * 0.4)), Click("Right Down"), Sleep(30)
            loop 10
                DllCall("mouse_event", "uint", 1, "int", Round(dx / 10), "int", Round(dy / 10), "uint", 0, "ptr", 0), Sleep(12)
            Click("Right Up")
            return "ok"
        }
        if (c = "key" && RegExMatch(k := q.Get("k", ""), "^(w|a|s|d|e|g|Space|Enter|Escape|[1-9])$")) {
            if (q.Get("hold", "") = "1") {
                ; held as long as the phone says so again every moment
                if !this.held.Has(k)
                    Send("{" k " down}")
                this.held[k] := A_TickCount
            } else
                Send("{" k " down}"), Sleep(70), Send("{" k " up}")
            return "ok"
        }
        return "?"
    }
    static To(x, y) {
        MouseMove(x, y, 0), DllCall("mouse_event", "uint", 1, "int", 1, "int", 1, "uint", 0, "ptr", 0), DllCall("mouse_event", "uint", 1, "int", -1, "int", -1, "uint", 0, "ptr", 0)
    }
    ; no more word from the phone? Then no key stays down
    static LetGo(all := false) {
        for k, at in this.held.Clone()
            if (all || A_TickCount - at > 900)
                this.held.Delete(k), Send("{" k " up}")
    }
}

; ================================================== commands in your Discord channel ====
; Your own bot reads the channel of your webhook. Only the one who wrote the code from the
; Phone page is listened to. Works from anywhere, also without being in your network
class Bot {
    static token := "", channel := "", last := "", q := 0, kind := "", since := 0, nextAt := 0, out := [], me := "", wait := 0, target := "Fisch Macro/Discord bot"
    static Token_(new := unset) {
        if IsSet(new) {
            if (new = "") {
                DllCall("advapi32\CredDeleteW", "str", this.target, "uint", 1, "uint", 0)
                return
            }
            c := Buffer(80, 0), b := Buffer(StrPut(new, "UTF-16"), 0), StrPut(new, b, "UTF-16"), name := "bot"
            NumPut("uint", 1, c, 4), NumPut("ptr", StrPtr(this.target), c, 8), NumPut("uint", b.Size - 2, c, 32), NumPut("ptr", b.Ptr, c, 40), NumPut("uint", 2, c, 48), NumPut("ptr", StrPtr(name), c, 72)
            return DllCall("advapi32\CredWriteW", "ptr", c, "uint", 0)
        }
        if !DllCall("advapi32\CredReadW", "str", this.target, "uint", 1, "uint", 0, "ptr*", &p := 0)
            return ""
        n := NumGet(p, 32, "uint"), v := n ? StrGet(NumGet(p, 40, "ptr"), n // 2, "UTF-16") : "", DllCall("advapi32\CredFree", "ptr", p)
        return v
    }
    ; the number of the bot is written in the first part of its token
    static Id(token) {
        s := StrSplit(token, ".")[1], n := 0
        while Mod(StrLen(s), 4)
            s .= "="
        DllCall("crypt32\CryptStringToBinaryW", "str", s, "uint", 0, "uint", 1, "ptr", 0, "uint*", &n, "ptr", 0, "ptr", 0)
        b := Buffer(n + 1, 0), DllCall("crypt32\CryptStringToBinaryW", "str", s, "uint", 0, "uint", 1, "ptr", b, "uint*", &n, "ptr", 0, "ptr", 0)
        v := StrGet(b, n, "CP0")
        return RegExMatch(v, "^\d{15,22}$") ? v : ""
    }
    static Open() {
        this.token := this.Token_()
        if (this.token = "" || Cfg["Webhook"] = "")
            return
        SetTimer(() => this.Pump(), 250)
    }
    static Ask(kind, way, path, body := 0, edge := "") {
        try {
            q := ComObject("Msxml2.ServerXMLHTTP.6.0"), q.setTimeouts(8000, 8000, 12000, 15000), q.open(way, Discord.host "/api/v10" path, true)
            if (kind != "hook")
                q.setRequestHeader("Authorization", "Bot " this.token)
            q.setRequestHeader("User-Agent", "DiscordBot (FischMacro, 1)")
            if body
                q.setRequestHeader("Content-Type", edge = "" ? "application/json" : "multipart/form-data; boundary=" edge), q.send(body)
            else
                q.send()
            this.q := q, this.kind := kind, this.since := A_TickCount
        } catch
            this.nextAt := A_TickCount + 15000
    }
    static Pump() {
        if this.q {
            done := false
            try done := this.q.readyState = 4
            if !done {
                if (A_TickCount - this.since > 25000) {
                    try this.q.abort()
                    this.q := 0, this.nextAt := A_TickCount + 10000
                }
                return
            }
            code := 0, text := ""
            try code := this.q.status, text := this.q.responseText
            q := this.q, kind := this.kind, this.q := 0, this.nextAt := A_TickCount + 2500
            if (code = 429) {
                this.nextAt := A_TickCount + 1000 * Max(2, Min(120, RegExMatch(text, '"retry_after":\s*([\d.]+)', &m) ? Ceil(Number(m[1])) : 10))
                return
            }
            if (code = 401 || code = 403 || code = 404) {
                this.Said(code = 401 ? "Discord doesn't take this token. Make a new one" : kind = "hook" ? "The webhook link doesn't work anymore" : "The bot can't see your webhook's channel. Invite it first"), this.nextAt := A_TickCount + 60000
                return
            }
            if (code < 200 || code > 299) {
                this.nextAt := A_TickCount + 15000
                return
            }
            if (kind = "send")
                (this.out.Length && this.out.RemoveAt(1)), this.nextAt := A_TickCount + 700
            else if (kind = "hook")
                this.channel := RegExMatch(text, '"channel_id":\s*"(\d+)"', &m) ? m[1] : ""
            else if (kind = "read")
                this.Took(Json.Read(text))
            return
        }
        if (A_TickCount < this.nextAt)
            return
        if (this.channel = "")
            return this.Ask("hook", "GET", "/webhooks/" Cfg["Webhook"])
        if this.out.Length {
            m := this.out[1], edge := m.pic ? "----FischMacro" A_TickCount : ""
            if (m.tries++ > 3) {
                this.out.RemoveAt(1)
                return
            }
            return this.Ask("send", "POST", "/channels/" this.channel "/messages", this.Body(m, edge), edge)
        }
        this.Ask("read", "GET", "/channels/" this.channel "/messages?limit=" (this.last = "" ? 1 : "10&after=" this.last))
    }
    ; for the Phone page in the macro's window
    static Said(text) {
        static was := ""
        if (text != was)
            was := text, IniWrite(text, IniFile, "Settings", "BotNote")
    }
    static Took(list) {
        if !(list is Array)
            return
        first := this.last = ""
        ; newest first, so from the end
        i := list.Length
        while (i > 0) {
            m := list[i--]
            if !(m is Map && m.Has("id"))
                continue
            this.last := m["id"], who := m.Get("author", 0)
            if (first || !(who is Map) || who.Get("bot", 0))
                continue
            this.Heard(who.Get("id", ""), Trim(RegExReplace(m.Get("content", ""), "^\s*<@!?\d+>\s*")))
        }
        if first {
            this.Said("Connected. " (Cfg["BotOwner"] = "" ? "Now write the code in the channel" : "It listens to you"))
            if (this.last = "")
                this.last := "0"
        }
    }
    static Heard(id, text) {
        if (text = "")
            return
        text := StrLower(RegExReplace(text, "^[!/.]\s*"))
        if (Cfg["BotOwner"] = "") {
            if (text = Cfg["BotCode"]) {
                Cfg["BotOwner"] := id, IniWrite(id, IniFile, "Settings", "BotOwner"), this.Said("Connected. It listens to you")
                this.Say("Hi! I only listen to you now", this.Help())
            }
            return
        }
        if (id != Cfg["BotOwner"])
            return
        v := StrSplit(RegExReplace(text, "\s+", " "), " ")
        switch v[1] {
            case "start", "pause", "stop", "join", "rejoin":
                PhoneServer.Do(Map("c", v[1] = "rejoin" ? "join" : v[1])), this.Later(v[1] = "rejoin" || v[1] = "join" ? "Joining again. That takes a minute or two" : "")
            case "pic", "picture", "screen":
                this.Say("", this.Line(), true)
            case "status", "stats":
                this.Say("", this.Line())
            case "take":
                PhoneServer.Tell(5), this.Later("The macro is paused, so you can tap and press keys")
            case "tap", "click":
                if (v.Length < 3 || !IsNumber(v[2]) || !IsNumber(v[3]))
                    return this.Say("", "Like this: ``tap 40 70``. That's 40 % from the left and 70 % from the top. The lines in the picture are 10 % apart.", true)
                this.Did(PhoneServer.Do(Map("c", "tap", "x", String(Round(v[2] / 100, 4)), "y", String(Round(v[3] / 100, 4)))))
            case "key", "press":
                k := v.Length > 1 ? v[2] : "", k := k = "space" ? "Space" : k = "enter" ? "Enter" : k = "esc" || k = "escape" ? "Escape" : k, sec := v.Length > 2 && IsNumber(v[3]) ? Max(0, Min(10, Number(v[3]))) : 0
                r := PhoneServer.Do(Map("c", "key", "k", k, "hold", sec ? "1" : ""))
                if (r = "ok" && sec) {
                    end := A_TickCount + sec * 1000
                    while (A_TickCount < end)
                        PhoneServer.held[k] := A_TickCount, Sleep(50)
                    PhoneServer.LetGo(true)
                }
                if (r = "?")
                    this.Say("", "Keys I know: w a s d e g space enter esc 1-9. ``key w 2`` holds it for 2 seconds.")
                else
                    this.Did(r)
            case "help":
                this.Say("What you can write", this.Help())
        }
    }
    static Did(r) {
        if (r = "busy")
            return this.Say("", "The macro is fishing right now. Write ``take`` first, then you can tap")
        Sleep(900), this.Say("", this.Line(), true)
    }
    ; the macro needs a moment until it did it
    static Later(text) {
        SetTimer(() => this.Say(text, this.Line()), -1800)
    }
    static Help() => "``start``  ``pause``  ``stop``  the macro`n``pic``  what the game looks like now`n``status``  how it's going`n``rejoin``  leave and join the game again`n``take``  pause it and take over`n``tap 40 70``  tap there (in % of the picture)`n``key e``  press a key, ``key w 2`` holds it for 2 seconds"
    static Line() {
        v := StrSplit(PhoneServer.Now(), "`n", "`r")
        while (v.Length < 9)
            v.Push("")
        s := Map("run", "Running", "paused", "Paused", "stopped", "Stopped").Get(v[1], v[1]) (v[1] = "run" ? ": " v[3] : "")
        s .= "`n" Commas(Number("0" v[4])) " caught, " Commas(Number("0" v[5])) " XP and C$" Commas(Number("0" v[6])) " per hour" (v[7] = "" ? "" : "`nLevel " v[7])
        if (v.Length > 9)
            s .= "`n*" v[10] "*"
        return s
    }
    static Say(title, text, pic := false) {
        if (this.out.Length < 8)
            this.out.Push({title: title, text: text, pic: pic, tries: 0}), this.nextAt := Min(this.nextAt, A_TickCount + 300)
    }
    static Body(m, edge) {
        shot := m.pic ? PhoneServer.Picture(1280, true) : 0
        json := '{"allowed_mentions":{"parse":[]},"embeds":[{' (m.title = "" ? "" : '"title":' Discord.Quote(m.title) ",") '"description":' Discord.Quote(m.text) ',"color":8178530' (shot ? ',"image":{"url":"attachment://game.jpg"}' : "") "}]}"
        if (edge = "")
            return Discord.Bytes([json])
        parts := ["--" edge "`r`nContent-Disposition: form-data; name=`"payload_json`"`r`nContent-Type: application/json`r`n`r`n" json "`r`n"]
        if shot
            parts.Push("--" edge "`r`nContent-Disposition: form-data; name=`"files[0]`"; filename=`"game.jpg`"`r`nContent-Type: image/jpeg`r`n`r`n"), parts.Push(shot), parts.Push("`r`n")
        parts.Push("--" edge "--`r`n")
        return Discord.Bytes(parts)
    }
}
; reads what Discord answers
class Json {
    static Read(text) {
        i := 1
        try return this.Value(text, &i)
        return ""
    }
    static Value(s, &i) {
        i := RegExMatch(s, "\S", , i), c := SubStr(s, i, 1)
        if (c = "{" || c = "[") {
            out := c = "{" ? Map() : [], i++
            loop {
                i := RegExMatch(s, "[^\s,]", , i)
                if !i
                    throw Error("cut off")
                if (InStr("}]", SubStr(s, i, 1))) {
                    i++
                    return out
                }
                if (out is Array) {
                    out.Push(this.Value(s, &i))
                    continue
                }
                k := this.Value(s, &i), i := RegExMatch(s, ":", , i) + 1, out[k] := this.Value(s, &i)
            }
        }
        if (c = '"') {
            if (RegExMatch(s, 's)\G"((?:[^"\\]++|\\.)*+)"', &m, i) != i)
                throw Error("cut off")
            i += StrLen(m[0]), t := m[1]
            if !InStr(t, "\")
                return t
            out := "", p := 1
            while (q := InStr(t, "\", , p)) {
                out .= SubStr(t, p, q - p), e := SubStr(t, q + 1, 1), p := q + 2
                if (e == "u")
                    out .= Chr(Integer("0x" SubStr(t, q + 2, 4))), p := q + 6
                else
                    out .= e == "n" ? "`n" : e == "t" ? "`t" : e == "r" ? "`r" : e == "b" || e == "f" ? "" : e
            }
            return out SubStr(t, p)
        }
        if (RegExMatch(s, "\G[^\s,\]}]+", &m, i) != i)
            throw Error("odd")
        i += StrLen(m[0])
        return m[0] = "true" ? 1 : m[0] = "false" || m[0] = "null" ? 0 : Number(m[0])
    }
}

; ---- a QR code for the link, so nobody has to type it. Up to 106 letters
class Qr {
    static last := "", rows := 0
    static Make(text) {
        if (text = this.last)
            return this.rows
        n := StrLen(text), v := 0
        for i, room in [17, 32, 53, 78, 106]
            if (n <= room) {
                v := i
                break
            }
        if !v
            return 0
        data := [19, 34, 55, 80, 108][v], ecc := [7, 10, 15, 20, 26][v], size := 17 + 4 * v, bits := "0100" this.Bits(n, 8)
        loop parse text
            bits .= this.Bits(Ord(A_LoopField), 8)
        bits .= SubStr("0000", 1, Min(4, data * 8 - StrLen(bits)))
        while Mod(StrLen(bits), 8)
            bits .= "0"
        words := []
        loop StrLen(bits) // 8
            words.Push(this.Num(SubStr(bits, A_Index * 8 - 7, 8)))
        while (words.Length < data)
            words.Push(Mod(words.Length - StrLen(bits) // 8, 2) ? 17 : 236)
        ; the numbers that repair a badly read code
        ex := [], lg := Map(), x := 1
        loop 255
            ex.Push(x), lg[x] := A_Index - 1, x := x << 1, x := x > 255 ? x ^ 285 : x
        Times(a, b) => a && b ? ex[Mod(lg[a] + lg[b], 255) + 1] : 0
        gen := [1]
        loop ecc {
            root := ex[A_Index], nxt := []
            loop gen.Length + 1
                nxt.Push((A_Index <= gen.Length ? gen[A_Index] : 0) ^ (A_Index > 1 ? Times(gen[A_Index - 1], root) : 0))
            gen := nxt
        }
        rest := words.Clone()
        loop ecc
            rest.Push(0)
        loop data {
            f := rest[A_Index], at := A_Index
            if f
                for j, g in gen
                    rest[at + j - 1] ^= Times(g, f)
        }
        loop ecc
            words.Push(rest[data + A_Index])
        ; the fixed parts: -1 = still free
        m := []
        loop size {
            line := []
            loop size
                line.Push(-1)
            m.Push(line)
        }
        for c in [[0, 0], [0, size - 7], [size - 7, 0]]
            loop 9 {
                r := A_Index - 2
                loop 9 {
                    q := A_Index - 2, y := c[1] + r, x := c[2] + q
                    if (y >= 0 && x >= 0 && y < size && x < size)
                        m[y + 1][x + 1] := r >= 0 && r < 7 && q >= 0 && q < 7 && (r = 0 || r = 6 || q = 0 || q = 6 || r > 1 && r < 5 && q > 1 && q < 5) ? 1 : 0
                }
            }
        loop size - 16
            i := A_Index + 8, m[7][i] := m[i][7] := Mod(i, 2)
        if (v > 1)
            loop 5 {
                r := A_Index - 3
                loop 5
                    q := A_Index - 3, m[size - 6 + r][size - 6 + q] := Abs(r) = 2 || Abs(q) = 2 || !r && !q ? 1 : 0
            }
        m[size - 7][9] := 1, form := "111011111000100"
        loop 15 {
            b := Integer(SubStr(form, A_Index, 1)), i := A_Index - 1
            m[9][i < 6 ? i + 1 : i = 6 ? 8 : i = 7 ? size - 7 : size - 14 + i] := b
            m[i < 7 ? size - i : i < 9 ? 16 - i + (i = 7 ? 0 : 0) : 15 - i][9] := b
        }
        all := ""
        for w in words
            all .= this.Bits(w, 8)
        k := 1, x := size, up := true
        while (x > 0) {
            if (x = 7)
                x--
            loop size {
                y := up ? size + 1 - A_Index : A_Index
                for q in [x, x - 1]
                    if (m[y][q] = -1)
                        b := k <= StrLen(all) ? Integer(SubStr(all, k, 1)) : 0, k++, m[y][q] := Mod(y + q, 2) ? b : 1 - b
            }
            up := !up, x -= 2
        }
        this.last := text
        return this.rows := m
    }
    static Bits(v, n) {
        s := ""
        loop n
            s := (v & 1) s, v >>= 1
        return s
    }
    static Num(s) {
        v := 0
        loop parse s
            v := v * 2 + A_LoopField
        return v
    }
    static Draw(d, text, x, y, wide) {
        if !(m := this.Make(text))
            return
        n := m.Length, k := Floor(wide / (n + 6) * 2) / 2, pad := (wide - k * n) / 2
        d.Box(x, y, wide, wide, 0xFFFFFFFF, 6)
        for r, line in m {
            c := 1
            while (c <= n) {
                if line[c] {
                    from := c
                    while (c < n && line[c + 1])
                        c++
                    d.Box(x + pad + (from - 1) * k, y + pad + (r - 1) * k, (c - from + 1) * k, k + 0.3, 0xFF000000)
                }
                c++
            }
        }
    }
}

PhonePage() => (
      "<!DOCTYPE html>`n"
    . "<html lang=`"en`"><head><meta charset=`"utf-8`">`n"
    . "<meta name=`"viewport`" content=`"width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover`">`n"
    . "<meta name=`"theme-color`" content=`"#14203a`"><title>Fisch Macro</title>`n"
    . "<style>`n"
    . "*{box-sizing:border-box;-webkit-tap-highlight-color:transparent;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none}`n"
    . "html,body{margin:0;background:#14203a;color:#f1f4f1;font:600 16px/1.35 system-ui,-apple-system,`"Segoe UI`",sans-serif;overscroll-behavior:none}`n"
    . "body{padding:env(safe-area-inset-top) env(safe-area-inset-right) calc(env(safe-area-inset-bottom) + 12px) env(safe-area-inset-left)}`n"
    . "header{display:flex;align-items:center;gap:10px;padding:12px 14px 10px}`n"
    . "#dot{width:12px;height:12px;border-radius:6px;background:#9db0cf;flex:none}`n"
    . "#dot.run{background:#7ccb62}#dot.paused{background:#ffb84d}#dot.stopped{background:#f08a7e}`n"
    . "#say{flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}`n"
    . "#fps{font-size:12px;color:#9db0cf;font-weight:500}`n"
    . "#game{position:relative;background:#0d1628;touch-action:none}`n"
    . "#pic{display:block;width:100%;min-height:150px}`n"
    . "#hit{position:absolute;width:38px;height:38px;margin:-19px;border:3px solid #ffb84d;border-radius:50%;opacity:0;pointer-events:none}`n"
    . "#hit.on{animation:h .5s ease-out}`n"
    . "@keyframes h{from{opacity:1;transform:scale(.4)}to{opacity:0;transform:scale(1.3)}}`n"
    . ".row{display:flex;gap:8px;padding:10px 12px 0}`n"
    . "button{flex:1;min-height:50px;border:0;border-radius:8px;background:#2a4068;color:#f1f4f1;font:inherit;padding:0 8px;touch-action:manipulation}`n"
    . "button:active,button.on{background:#4a6aa5}`n"
    . "button.main{background:#ffb84d;color:#1a1408}`n"
    . "button:focus-visible{outline:3px solid #ffb84d;outline-offset:2px}`n"
    . "#hint{padding:10px 14px 0;color:#9db0cf;font-weight:500;font-size:14px}`n"
    . "#pads{display:none;gap:12px;padding:10px 12px 0}`n"
    . ".mine #pads{display:flex}`n"
    . ".pad{display:grid;grid-template-columns:repeat(3,1fr);gap:6px;flex:1}`n"
    . ".pad button{min-height:54px}.wide{grid-column:span 3}`n"
    . ".nums{display:none;gap:5px;padding:8px 12px 0}.mine .nums{display:flex}`n"
    . ".nums button{min-height:42px;padding:0}`n"
    . "#more{padding:14px 14px 0;font-weight:500;color:#9db0cf;font-size:14px}`n"
    . "#more b{color:#f1f4f1}#log{margin:10px 0 0;padding:0;list-style:none}#log li{padding:4px 0;border-top:1px solid #1d2d4d}`n"
    . "@media (orientation:landscape) and (max-height:520px){`n"
    . "body{display:grid;grid-template-columns:minmax(0,1fr) 250px;grid-template-rows:auto auto auto auto auto 1fr}`n"
    . "#game{grid-column:1;grid-row:1/7;align-self:start}header,.row,#hint,#pads,.nums,#more{grid-column:2}`n"
    . "button{min-height:42px}.pad button{min-height:42px}#pads{flex-direction:column}#pic{max-height:100vh;width:auto;max-width:100%}`n"
    . "}`n"
    . "</style></head><body>`n"
    . "<div id=`"game`"><img id=`"pic`" alt=`"The game`"><div id=`"hit`"></div></div>`n"
    . "<header><span id=`"dot`"></span><span id=`"say`">Connecting</span><span id=`"fps`"></span></header>`n"
    . "<div class=`"row`"><button class=`"main`" data-c=`"start`" id=`"start`">Start</button><button data-c=`"pause`">Pause</button><button data-c=`"stop`">Stop</button></div>`n"
    . "<div class=`"row`"><button id=`"take`">Take over</button><button data-c=`"join`" data-ask=`"Leave the game and join again?`">Rejoin</button></div>`n"
    . "<div id=`"hint`"></div>`n"
    . "<div id=`"pads`">`n"
    . "<div class=`"pad`"><span></span><button data-h=`"w`">W</button><span></span><button data-h=`"a`">A</button><button data-h=`"s`">S</button><button data-h=`"d`">D</button><button class=`"wide`" data-h=`"Space`">Jump</button></div>`n"
    . "<div class=`"pad`"><button data-k=`"e`">E</button><button data-k=`"g`">G</button><button data-k=`"Escape`">Esc</button><button data-k=`"Enter`" class=`"wide`">Enter</button><button id=`"right`" class=`"wide`">Right click</button></div>`n"
    . "</div>`n"
    . "<div class=`"nums`" id=`"nums`"></div>`n"
    . "<div id=`"more`"><div id=`"sum`"></div><ul id=`"log`"></ul></div>`n"
    . "<script>`n"
    . "(function(){`n"
    . "var $=function(i){return document.getElementById(i)},pic=$('pic'),base=location.pathname,state='',mine=false,right=false,n=0,t0=Date.now(),fails=0;`n"
    . "for(var i=1;i<10;i++){var b=document.createElement('button');b.textContent=i;b.dataset.k=i;$('nums').appendChild(b)}`n"
    . "function hint(t){$('hint').textContent=t}`n"
    . "function send(q){return fetch(base+'do?'+q,{method:'POST'}).then(function(r){return r.text()}).then(function(r){`n"
    . "if(r==='busy'){hint('The macro is playing. Press Take over first.')}return r}).catch(function(){hint(`"Your PC didn't answer.`")})}`n"
    . "/* the picture: the next one is asked for when the last one is there */`n"
    . "function next(){var im=new Image(),at=Date.now();`n"
    . "im.onload=function(){pic.src=im.src;fails=0;n++;if(at-t0>3000){$('fps').textContent=(n*1000/(at-t0)).toFixed(0)+' fps';n=0;t0=at}`n"
    . "setTimeout(next,document.hidden?1500:mine?30:220)};`n"
    . "im.onerror=function(){fails++;if(fails>2)hint(`"No picture. Is the macro still open on your PC?`");setTimeout(next,1500)};`n"
    . "im.src=base+'pic?'+at}`n"
    . "next();`n"
    . "function num(v){v=+v||0;return v>=1e6?(v/1e6).toFixed(2)+'M':v>=1e4?(v/1e3).toFixed(0)+'K':v.toLocaleString('en-US')}`n"
    . "function now(){fetch(base+'now').then(function(r){return r.text()}).then(function(s){`n"
    . "var v=s.split('\n'),was=state;state=v[0];$('dot').className=state;`n"
    . "$('say').textContent=state==='run'?(v[2]||'Running'):state==='paused'?'Paused':(v[2]&&v[2]!=='Stopped'&&v[2]!=='Ready'?'Stopped. '+v[2]:'Stopped');`n"
    . "$('start').textContent=state==='paused'?'Resume':'Start';`n"
    . "$('sum').innerHTML='<b>'+num(v[3])+'</b> caught &nbsp; <b>'+num(v[4])+'</b> XP/h &nbsp; <b>C$'+num(v[5])+'</b>/h'+(+v[6]?' &nbsp; level <b>'+num(v[6])+'</b>':'');`n"
    . "var l=$('log');l.textContent='';v.slice(9).forEach(function(x){var e=document.createElement('li');e.textContent=x;l.appendChild(e)});`n"
    . "if(state==='run'&&was!=='run'&&mine)take(false);`n"
    . "}).catch(function(){$('dot').className='';$('say').textContent='Not connected'}).then(function(){setTimeout(now,1200)})}`n"
    . "now();`n"
    . "function take(on){mine=on;document.body.className=on?'mine':'';$('take').className=on?'on':'';`n"
    . "hint(on?'Tap the picture to click. Swipe on it to turn the camera.':'')}`n"
    . "$('take').onclick=function(){if(mine){take(false);return}if(state==='run')send('c=take');take(true)};`n"
    . "$('right').onclick=function(){right=!right;this.className='wide'+(right?' on':'')};`n"
    . "document.querySelectorAll('[data-c]').forEach(function(b){b.onclick=function(){`n"
    . "if(b.dataset.ask&&!b.dataset.sure){b.dataset.sure=1;b.dataset.was=b.textContent;b.textContent='Sure?';setTimeout(function(){delete b.dataset.sure;b.textContent=b.dataset.was},3000);return}`n"
    . "if(b.dataset.c==='start')take(false);send('c='+b.dataset.c);hint(b.dataset.c==='join'?'Joining again. That takes a minute or two.':'')}});`n"
    . "document.querySelectorAll('[data-k]').forEach(function(b){b.onclick=function(){send('c=key&k='+b.dataset.k)}});`n"
    . "/* held keys: said again every moment, so nothing stays down when the phone goes away */`n"
    . "document.querySelectorAll('[data-h]').forEach(function(b){var t=0;`n"
    . "function go(e){e.preventDefault();if(t)return;b.className+=' on';var f=function(){send('c=key&hold=1&k='+b.dataset.h)};f();t=setInterval(f,300)}`n"
    . "function no(){if(!t)return;clearInterval(t);t=0;b.className=b.className.replace(' on','');send('c=up')}`n"
    . "b.addEventListener('pointerdown',go);['pointerup','pointercancel','pointerleave'].forEach(function(x){b.addEventListener(x,no)})});`n"
    . "var from=null,g=$('game');`n"
    . "g.addEventListener('pointerdown',function(e){from={x:e.clientX,y:e.clientY};try{g.setPointerCapture(e.pointerId)}catch(_){}});`n"
    . "g.addEventListener('pointerup',function(e){if(!from)return;var r=pic.getBoundingClientRect(),dx=e.clientX-from.x,dy=e.clientY-from.y,f=from;from=null;`n"
    . "if(!mine){hint(state==='run'?'The macro is playing. Press Take over, then you can tap.':'Press Take over, then you can tap.');return}`n"
    . "if(Math.abs(dx)+Math.abs(dy)>24){send('c=look&x='+(dx/r.width).toFixed(4)+'&y='+(dy/r.height).toFixed(4));return}`n"
    . "var x=(f.x-r.left)/r.width,y=(f.y-r.top)/r.height,h=$('hit');if(x<0||y<0||x>1||y>1)return;`n"
    . "h.style.left=f.x-r.left+'px';h.style.top=f.y-r.top+'px';h.className='';void h.offsetWidth;h.className='on';`n"
    . "send('c='+(right?'right':'tap')+'&x='+x.toFixed(4)+'&y='+y.toFixed(4))});`n"
    . "g.addEventListener('pointercancel',function(){from=null});`n"
    . "document.addEventListener('contextmenu',function(e){e.preventDefault()});`n"
    . "})();`n"
    . "</script></body></html>`n")

PagePhone(d) {
    y := 72
    Head(d, 28, &y, "Your phone")
    SwitchRow(d, 28, &y, "See and control the game", "A page for your phone, in the same Wi-Fi", Cfg["Phone"], (*) => (PutSetting("Phone", !Cfg["Phone"]), Phone.Again()))
    if Cfg["Phone"] {
        a := Phone.Addresses(), ip := a.home.Length ? a.home[1] : a.far.Length ? a.far[1] : ""
        if (Cfg["PhoneKey"] != "" && ip != "") {
            Qr.Draw(d, Phone.Link(ip), 28, y, 196)
            d.Text("Scan this with your", 242, y + 4, 200, 15, Ink.snow, 2), d.Text("phone's camera", 242, y + 24, 200, 15, Ink.snow, 2)
            Button(d, "phonecopy", 242, y + 58, 150, 32, "Copy the link", (*) => (A_Clipboard := Phone.Link(ip), Phone.note := "Copied", Ui.dirty := true))
            Button(d, "phonenew", 242, y + 98, 150, 32, "Make a new link", (*) => (PutSetting("PhoneKey", Phone.NewKey()), Phone.Again(), Phone.note := "The old link doesn't work anymore"))
            Button(d, "phonewall", 242, y + 138, 150, 32, "Page won't open?", (*) => Phone.Firewall())
            d.Text(Phone.note, 242, y + 178, 200, 13, Ink.lantern)
            y += 212
        } else
            d.Text(ip = "" ? "This PC isn't in a network right now." : "One moment", 28, y, 404, 14, Ink.fog), y += 30
        d.Text(a.far.Length ? "Away from home, use your Tailscale link:" : "Away from home it works with the free app Tailscale on", 28, y, 420, 13, Ink.fog)
        d.Text(a.far.Length ? "http://" a.far[1] ":" Phone.port "/... (same ending)" : "your PC and phone, or with the bot on the right.", 28, y + 17, 420, 13, Ink.fog)
        d.Text("Whoever has the link can control your game, so keep it to yourself.", 28, y + 42, 420, 13, Ink.miss)
    } else {
        for t in ["You see the game live and can tap on it, walk, turn the", "camera, and start, pause or stop the macro.", "", "Good for when it got stuck or disconnected."]
            d.Text(t, 28, y, 404, 14, Ink.fog), y += 20
    }

    y := 72, has := Bot.Token_() != "", hook := Cfg["Webhook"] != ""
    Head(d, 468, &y, "Discord, from anywhere")
    SwitchRow(d, 468, &y, "Listen to my commands", "Write start, stop, pic or tap in your channel", Cfg["Bot"], (*) => (PutSetting("Bot", !Cfg["Bot"]), Phone.Again()))
    steps := [["Connect your webhook on the Alerts page", hook], ["discord.com/developers: New Application, then Bot", has], ["There: turn on Message Content Intent, Reset Token, copy it", has], ["Paste it here, then invite the bot to your server", has], ["Write this code in the channel:  " (Cfg["BotCode"] = "" ? "(turn it on first)" : Cfg["BotCode"]), Cfg["BotOwner"] != ""]]
    for s in steps {
        d.Box(468, y + 1, 18, 18, s[2] ? Ink.cap : Ink.field, 9), d.Text(A_Index, 468, y + 2, 18, 12, s[2] ? Ink.dark : Ink.snow, 2, 1)
        d.Text(s[1], 496, y + 1, 400, 14, s[2] ? Ink.fog : Ink.snow), y += 27
    }
    y += 6
    Button(d, "botpaste", 468, y, 128, 34, has ? "New token" : "Paste token", (*) => PasteBot(), has ? "" : "main")
    if has {
        Button(d, "botin", 604, y, 128, 34, "Invite the bot", (*) => InviteBot())
        Button(d, "botbye", 740, y, 132, 34, "Forget it", (*) => ForgetBot())
    }
    y += 46
    d.Text(BotNote(), 468, y, 404, 14, Ink.lantern), y += 28
    d.Text("It only listens to the one who wrote the code. The token is kept", 468, y, 420, 13, Ink.fog), d.Text("in Windows' password storage, never in a file.", 468, y + 17, 420, 13, Ink.fog)
}
BotNote() {
    static at := 0, text := ""
    if (A_TickCount - at > 1500)
        at := A_TickCount, text := Cfg["Bot"] ? IniRead(IniFile, "Settings", "BotNote", "") : ""
    return text
}
PasteBot() {
    v := Trim(A_Clipboard, " `t`r`n`"")
    if !RegExMatch(v, "^[\w-]{20,40}\.[\w-]{4,12}\.[\w-]{25,80}$")
        IniWrite("That's not a bot token. Press Reset Token and copy it", IniFile, "Settings", "BotNote")
    else {
        Bot.Token_(v), A_Clipboard := "", PutSetting("BotOwner", ""), PutSetting("BotCode", Random(100000, 999999)), PutSetting("Bot", 1)
        IniWrite("Token saved. Now invite the bot", IniFile, "Settings", "BotNote"), Phone.Again()
    }
    Refresh()
}
InviteBot() {
    if ((id := Bot.Id(Bot.Token_())) != "")
        try Run("https://discord.com/oauth2/authorize?client_id=" id "&scope=bot&permissions=117760")
}
ForgetBot() {
    Bot.Token_(""), PutSetting("Bot", 0), PutSetting("BotOwner", ""), PutSetting("BotCode", "")
    IniWrite("", IniFile, "Settings", "BotNote"), Phone.Again(), Refresh()
}
; =============================================================== auto appraisal ====
; You hold a fish in front of an appraiser. The macro talks to him, reads what came out,
; and pays for another try until the fish has what you chose. It never pays again before
; it could read the last result.
class Roll {
    static tries := 0, paid := 0, price := 0, top := 0, times := 1, guessed := false, kind := "", now := "", pop := "", said := "", saidAll := "", saidWas := "", cap := Grabber(), began := 0, loose := false
    static Reset() {
        this.tries := this.paid := this.price := this.top := 0, this.times := 1, this.guessed := this.loose := false, this.kind := this.now := this.pop := this.said := this.saidAll := this.saidWas := "", this.began := A_TickCount
    }
    ; ---- what you want
    static Wanted() {
        out := Map(), out.CaseSense := "Off"
        for n in StrSplit(Cfg["RollWant"], "|", " ")
            if (n != "")
                out[n] := 1
        return out
    }
    static Counts(name) => name != "" && (this.Wanted().Has(name) || Cfg["RollTimes"] && Worth(name) >= Cfg["RollTimes"])
    static Mutated() => Cfg["RollTimes"] > 0 || Trim(Cfg["RollWant"], "| ") != ""
    static Goal() {
        text := ""
        for n in this.Wanted()
            text .= (text = "" ? "" : A_Index = this.Wanted().Count && !Cfg["RollTimes"] ? " or " : ", ") n
        if Cfg["RollTimes"]
            text .= (text = "" ? "" : " or ") "any mutation from ×" Cfg["RollTimes"]
        for t in [["RollShiny", "Shiny"], ["RollSpark", "Sparkling"]]
            if Cfg[t[1]]
                text .= (text = "" ? "" : ", and ") t[2]
        return text (Cfg["RollSize"] = "Any" ? "" : (text = "" ? "" : ", and ") Cfg["RollSize"])
    }
    static Good(st) => st.ok && (!Cfg["RollShiny"] || st.shiny) && (!Cfg["RollSpark"] || st.spark) && (Cfg["RollSize"] = "Any" || st.giant || Cfg["RollSize"] = "Big" && st.big) && (!this.Mutated() || this.Counts(st.muta))
    ; chance of one try, for the mutations that count. 0 if that isn't known
    static Chance() {
        p := 0
        for m in Rolls()
            if this.Counts(m.name)
                p += m.odds
        return p / 100
    }

    ; ---- the whole thing, until it's done, stopped or paused
    static Run() {
        if (this.Goal() = "")
            return this.End("Choose what your fish should have first, on the Appraise page")
        if WinText.off
            return this.End("Windows can't read text on this PC, and appraising needs that")
        SetStatus("Looking at the fish in your hand")
        if !(st := this.Read())
            return
        MatchRod(st.text, &rod, &enchant)
        if (!st.ok && rod != "")
            return this.End("That's your rod. Take the fish in your hand, then press Start")
        if !st.ok
            return this.End(st.text = "" ? "Hold the fish in your hand, then press Start" : "Couldn't read the name of what you're holding (`"" st.text "`")")
        if (this.now = "")
            AddLog("Appraising your " st.name ". You want: " this.Goal())
        this.now := st.name
        if this.Good(st)
            return this.End("Your " st.name " already has what you want")
        t := this.Talk()
        if (t.kind = "" && !(t := this.Open()))
            return
        loop {
            if (t.kind = "again" && this.tries) {
                ; what came out?
                SetStatus("Reading the result")
                if !(st := this.Read())
                    return
                ; the game also writes the whole name at the bottom right. That's the new one if it changed
                if (!st.ok && this.said != "" && this.saidAll != this.saidWas) {
                    v := this.Parse(this.said)
                    if v.ok
                        st := v
                }
                hit := this.pop != "" && this.Counts(this.pop), sure := hit && !Cfg["RollShiny"] && !Cfg["RollSpark"] && Cfg["RollSize"] = "Any"
                if !(st.ok || sure) {
                    this.Keep("unread")
                    return this.End("Couldn't read what came out of try " this.tries ", so I stopped before paying again. Have a look")
                }
                ; (the game's own message counts, even if the name in the hotbar was read without it)
                if (hit && st.ok && !this.Counts(st.muta))
                    st.muta := this.pop, st.name := (st.big ? "Big " : "") (st.giant ? "Giant " : "") (st.shiny ? "Shiny " : "") (st.spark ? "Sparkling " : "") this.pop " " st.kind
                if st.ok
                    this.now := st.name
                this.times := (m := st.ok ? st.muta : this.pop) = "" ? 1 : Max(1, Number("0" Worth(m)))
                AddLog("Try " this.tries ": " (st.ok ? st.name : this.pop) (this.price ? " (C$" Commas(this.price) ")" : ""))
                if (this.Good(st) || sure) {
                    this.Keep("got it")
                    return this.End("Got it: " (st.ok ? st.name : this.pop) " after " this.tries (this.tries = 1 ? " try" : " tries"), true)
                }
            }
            if (t.kind = "first") {
                SetStatus("Talking to the appraiser")
                if !(t := this.Choose(t, ["price", "again"], 9000))
                    return
                continue
            }
            ; from here on it costs money
            if (this.tries >= Cfg["RollTries"])
                return this.End("Stopped after " this.tries " tries, like you set it")
            if !(t := this.WithPrice(t))
                return
            if (Cfg["RollSpend"] && this.paid + t.price > Cfg["RollSpend"])
                return this.End("The next try costs C$" Commas(t.price) ", and that would be more than the C$" Commas(Cfg["RollSpend"]) " you allowed")
            SetStatus("Appraising, try " this.tries + 1)
            this.pop := this.said := "", this.saidWas := this.saidAll, pay := t.price
            if !(t := this.Choose(t, ["again"], 25000))
                return
            this.tries++, this.paid += pay, this.price := pay
        }
    }
    static End(why, good := false) {
        spent := this.tries ? this.tries (this.tries = 1 ? " try" : " tries") (this.guessed ? ", about C$" : ", C$") Commas(this.paid) " spent" (this.now = "" ? "" : ". It's a " this.now " now") : ""
        if this.tries
            Discord.Say(good ? why : "Appraising stopped", (good ? "" : why "`n") spent, good ? 0x7CCB62 : 0xFFB84D, "", true)
        if (good || this.tries)
            try SoundPlay good ? "*64" : "*48"
        StopMacro(why, false)
        if (spent != "")
            AddLog(spent)
    }
    ; clicks on an answer and waits for the next question. 0 if it was interrupted or stopped
    static Choose(t, kinds, ms) {
        loop 6 {
            ; (not always on the same dot)
            if !ClickAt(t.x + (A_Index - 1) * 5, t.y + Mod(A_Index - 1, 3) * 2)
                return 0
            clicked := A_TickCount, gone := false
            if !Nap(200)
                return 0
            loop {
                n := this.Talk()
                if (n.kind != t.kind)
                    gone := true
                for k in kinds
                    if (n.kind = k && gone)
                        return Nap(120) ? n : 0
                if (n.kind = "poor") {
                    this.End("You don't have enough coins for the next try")
                    return 0
                }
                ; the result stands at the bottom right, but only for a moment
                if (t.kind != "first" && (p := this.Popup()) != "")
                    this.pop := p
                past := A_TickCount - clicked
                if (gone && past > 3500 && kinds[1] = "price" && n.HasProp("maybe"))
                    return n.maybe
                if (!gone && past > 2600 || past > ms)
                    break
                if !Nap(50)
                    return 0
            }
            ; the game didn't take the click? Then nothing was paid either
            if (gone || n.kind != t.kind)
                break
            t := n
        }
        this.Keep("no answer", n.lines)
        this.End("The appraiser didn't answer" (gone ? "" : " to the click"))
        return 0
    }
    ; presses E and waits for his question
    static Open() {
        SetStatus("Talking to the appraiser")
        loop 2 {
            Keys.Press("e", 110), end := A_TickCount + 5000
            while (A_TickCount < end) {
                if !Nap(120)
                    return 0
                t := this.Talk()
                if (t.kind != "")
                    return Nap(250) ? t : 0
            }
        }
        this.Keep("nobody there", t.lines)
        this.End("I don't see the appraiser's questions. Stand right in front of him with the fish in your hand, so that E shows up")
        return 0
    }
    ; the price has to be read before every try
    static WithPrice(t) {
        kind := t.kind
        loop 8 {
            if (t.kind = kind && t.price = "" && A_Index > 2 && A_Index < 7)
                t.price := this.Closer(t)
            if (t.kind = kind && t.price != "") {
                this.top := Max(this.top, t.price)
                return t
            }
            ; with the mouse on it, the answer looks a bit different
            if (A_Index = 4 && t.HasProp("x"))
                MoveMouse(t.x, t.y)
            if !Nap(150)
                return 0
            t := this.Talk()
        }
        this.Keep("price", t.lines)
        ; It has read others before? Then it counts as more than the highest one. A fish
        ; with a good mutation costs that many times more
        if (t.kind = kind && this.top && t.HasProp("x")) {
            t.price := Round(this.top * 1.3 * this.times), this.guessed := true
            return t
        }
        this.End("Couldn't read the price of the next try, so I stopped")
        return 0
    }
    ; the price once more, but only that line, and bigger
    static Closer(t) {
        if (t.kind = "again")
            return this.PriceIn(StrReplace(AllText(ReadWords(Max(0, t.x / View.w - 0.17), Max(0, t.y / View.h - 0.025), 0.34, 0.05, 2)), "`n", " "))
        all := StrReplace(AllText(ReadWords(Max(0, t.x / View.w - 0.2), Max(0, t.y / View.h - 0.2), 0.4, 0.2, 1.5)), "`n", " ")
        return RegExMatch(all, "i)cost.*", &m) ? this.PriceIn(m[0]) : ""
    }

    ; ---- the conversation
    ; Which question is on the screen, and where to click: {kind: first, price, again, poor or "", x, y, price}
    static Talk() {
        lines := ReadWords(0.2, 0.1, 0.8, 0.72, 1), out := {kind: "", price: "", lines: lines}
        if !lines.Length
            return out
        ; his answers stand below each other. What you said last stands alone, higher up
        last := 0, best := 0
        for f in FindWords(lines, "Nevermind", true, 3)
            if (!last || f.y > last.y)
                last := f
        if !last
            for w in ["How does appraising work", "tell me how to sell a fish", "tell me the price of this", "Who are you"]
                if (!last && f := FindWords(lines, w))
                    last := f
        if last
            for k in [["again", "appraise it again"], ["first", "appraise this fish"]]
                for f in FindWords(lines, k[2], true)
                    if (f.y < last.y - f.h * 0.5 && last.y - f.y < View.h * 0.32 && f.x > last.x - View.w * 0.05 && f.x < last.x + View.w * 0.2 && (!best || f.y > best.y + 4))
                        best := f, out.kind := k[1]
        if best {
            out.x := best.mx, out.y := best.my, out.price := this.PriceIn(this.RowOf(lines, best))
            return out
        }
        all := StrReplace(AllText(lines), "`n", " ")
        if RegExMatch(all, "i)not enough|n.t have enough|can.?t afford") {
            out.kind := "poor"
            return out
        }
        ; "Sure! That'll cost 422 C$. Ready?"  with Yes! and No below
        if !((ask := FindWords(lines, "Ready")) || (ask := FindWords(lines, "That'll cost", false, 3)))
            return out
        for a in this.Below(lines, ask, "yes")
            for b in this.Below(lines, ask, "no")
                if (b.y > a.y + a.h * 0.5 && b.y - a.y < View.h * 0.12 && Abs(b.x - a.x) < View.w * 0.06)
                    out.kind := "price", out.x := a.x + a.w / 2, out.y := a.y + a.h / 2
        ; (your own name often stands over the No. The Yes right below his question is enough)
        if (out.kind = "")
            for a in this.Below(lines, ask, "yes")
                if (a.y - ask.y < View.h * 0.16 && Abs(a.x - ask.x) < View.w * 0.12)
                    out.kind := "price", out.x := a.x + a.w / 2, out.y := a.y + a.h / 2
        ; his question is there, but the Yes can't be read? It always stands at the same place below
        if (out.kind = "" && RegExMatch(all, "i)cost.*", &m) && (v := this.PriceIn(m[0])) != "")
            out.maybe := {kind: "price", price: v, lines: lines, x: View.w / 2 + View.h * 0.093, y: ask.y + ask.h / 2 + View.h * 0.09}
        if (out.kind = "price")
            out.price := RegExMatch(all, "i)cost.*", &m) ? this.PriceIn(m[0]) : ""
        return out
    }
    ; short answers below a question, one wrong letter is fine
    static Below(lines, ask, want) {
        out := []
        for l in lines
            for w in l.words
                if (w.y > ask.y + ask.h && (p := Plain(w.text)) != "" && StrLen(p) <= StrLen(want) + 1 && EditGap(p, want) < 2 && InStr(p, SubStr(want, want = "no" ? 2 : 1, 1)))
                    out.Push(w)
        return out
    }
    ; everything that stands on the same line, from left to right
    static RowOf(lines, f) {
        row := "", all := []
        for l in lines
            for w in l.words
                if (Abs(w.y + w.h / 2 - f.my) < f.h * 0.7 && w.x >= f.x - 4)
                    all.Push(Format("{:06}", Round(w.x)) "`t" w.text)
        if !all.Length
            return ""
        text := ""
        for v in all
            text .= v "`n"
        for v in StrSplit(Sort(RTrim(text, "`n")), "`n")
            row .= StrSplit(v, "`t", , 2)[2] " "
        return row
    }
    ; "149 C$" -> 149, "1.2K C$" -> 1200. "" if there's no price
    static PriceIn(text) {
        ; an O between numbers is a zero, an l is a one
        text := RegExReplace(RegExReplace(text, "(?<=[\d.,])[oO](?=[\d.,\s])", "0"), "(?<![A-Za-z])[lI|](?=[\d.,]*\d)", "1")
        if !RegExMatch(text, "i)(?<![\w.,])(\d[\d.,]*(?: \d{3}\b)*)\s*([KMB]?)\s*[CG€]\s*[$S58]?", &m)
            return ""
        v := StrReplace(m[1], " ")
        ; a dot or comma with three numbers after it only makes a long number easier to read
        v := RegExReplace(v, "[.,](?=\d{3}(\D|$))"), v := RTrim(StrReplace(v, ",", "."), ".")
        return IsNumber(v) ? Round(v * Map("", 1, "K", 1000, "M", 1000000, "B", 1000000000)[StrUpper(m[2])]) : ""
    }

    ; ---- what's in your hand
    ; Reads the name in the box with the white outline until two looks agree. 0 if it was
    ; interrupted, else {ok, name, kind, muta, shiny, spark, big, giant, text}
    static Read() {
        was := "", st := {ok: false, text: ""}
        loop 12 {
            now := this.Parse(this.SlotText())
            if (now.ok && now.name = was)
                return this.Second(now)
            was := now.ok ? now.name : "", st := now.text = "" ? st : now
            if !Nap(A_Index < 4 ? 60 : 250)
                return 0
        }
        st.ok := false
        return st
    }
    static SlotText() => HotbarState() != "out" || HotLines.Length != 2 ? "" : this.BoxText(HotLines[1], HotLines[2] - HotLines[1])
    ; the text in the hotbar's box that starts at x
    static BoxText(x, w) {
        w -= 1, y := Round(HotY(0.95))
        this.cap.Grab(View, x + 1, y, w, Min(w - 3, View.h - y - 1))
        try return WinText.Read(SlotPicture(this.cap))
        catch as e
            WinText.Failed(e)
        return ""
    }
    ; "Shiny / Gusty Ruby / Rasbora / 41.9Kg": what the fish is, and what stands in front of it
    static Parse(text) {
        text := Trim(RegExReplace(RegExReplace(text, "i)[\d.,]+ ?(kg|t)\b"), "[\d•●°]"), " `t`r`n"), s := Plain(text)
        out := {ok: false, text: RegExReplace(text, "\s+", " "), name: "", kind: "", muta: "", shiny: false, spark: false, big: false, giant: false}
        if (StrLen(s) < 3)
            return out
        ; the fish. After the first time it's known
        if (this.kind != "" && !this.loose) {
            if (!(cut := this.Tail(s, Plain(this.kind), 0.34)) && !this.Covered(s, Plain(this.kind), &cut))
                return out
            out.kind := this.kind
        } else {
            ; a rod isn't a fish
            MatchRod(out.text, &rod, &enchant)
            if (rod != "" && !this.FishIn(s, &cut))
                return out
            if !(out.kind := this.FishIn(s, &cut)) && !(out.kind := this.HalfFish(s, &cut))
                return this.Unknown(out, s)
            this.loose := false
        }
        head := SubStr(s, 1, cut - 1)
        ; the words in front of the mutation, one after the other
        loop 4 {
            if (StrLen(head) < 2 || this.MutationIn(head, 0.3) != "")
                break
            best := 0.41
            ; (a "Fallen" isn't a small one)
            for w in [["sparkling", "spark"], ["shiny", "shiny"], ["giant", "giant"], ["small", ""], ["tiny", ""], ["big", "big"]]
                for cut in [n := StrLen(w[1]), n - 1, n + 1]
                    if ((gap := EditGap(SubStr(head, 1, cut), w[1]) / n + (w[2] = "" ? 0.15 : 0)) < best)
                        best := gap, flag := w[2], to := cut
            if (best = 0.41)
                break
            head := SubStr(head, to + 1)
            if (flag != "")
                out.%flag% := true
        }
        if (StrLen(head) > 1) {
            out.muta := this.MutationIn(head)
            ; not a word it knows, or not a clear one? That's only a problem if it could be one of yours
            if (!this.Counts(out.muta) && Plain(out.muta) != head && (Cfg["RollTimes"] || this.Close(head)))
                return out
            if (out.muta = "")
                out.muta := "?" head
        }
        if (this.kind = "")
            this.kind := out.kind
        out.name := (out.big ? "Big " : "") (out.giant ? "Giant " : "") (out.shiny ? "Shiny " : "") (out.spark ? "Sparkling " : "") (out.muta = "" ? "" : SubStr(out.muta, 1, 1) = "?" ? "(" SubStr(out.muta, 2) ") " : out.muta " ") out.kind
        out.ok := true
        return out
    }
    ; The weight can stand over the last word of a long name: "Shiny Colossal Ancient 213.14T".
    ; How many letters of the name are there, 0 if too few
    static Covered(s, want, &cut) {
        n := StrLen(want), m := n - 1, cut := 0
        while (m >= Max(7, Ceil(n * 0.5))) {
            loop m > 11 ? 7 : 4 {
                i := StrLen(s) - m - A_Index + 2
                if (i > 0 && EditGap(SubStr(s, i, m), SubStr(want, 1, m)) <= (m > 11 ? 1 : 0)) {
                    cut := i
                    return m
                }
            }
            m--
        }
        return 0
    }
    ; the only fish that a covered name can be
    static HalfFish(s, &cut) {
        best := 0, found := "", cut := 0
        for f in Book.List() {
            p := Plain(f.name)
            if (StrLen(p) < 10 || !InStr(s, SubStr(p, 2, 4)))
                continue
            m := this.Covered(s, p, &at)
            if (m > best)
                best := m, found := f.name, cut := at
            else if (m && m = best)
                found := ""
        }
        return found
    }
    ; A fish that isn't in the list (a new one from an event): what counts is what stands in front
    static Unknown(out, s) {
        MatchRod(out.text, &rod, &enchant)
        if (rod != "" || StrLen(s) < 5)
            return out
        for w in [["sparkling", "spark"], ["shiny", "shiny"], ["sparkling", "spark"], ["giant", "giant"], ["big", "big"], ["small", ""]]
            if (SubStr(s, 1, StrLen(w[1])) = w[1]) {
                s := SubStr(s, StrLen(w[1]) + 1)
                if (w[2] != "")
                    out.%w[2]% := true
            }
        names := []
        for n in this.Wanted()
            names.Push(n)
        for m in Mutations()
            names.Push(m.name)
        for n in names
            if (StrLen(p := Plain(n)) > StrLen(Plain(out.muta)) && SubStr(s, 1, StrLen(p)) = p && StrLen(s) > StrLen(p) + 2)
                out.muta := n
        if (!this.Counts(out.muta) && this.Close(SubStr(s, 1, 14)))
            return out
        s := SubStr(s, StrLen(Plain(out.muta)) + 1), out.kind := s
        ; the name with its spaces, as it was read
        v := StrSplit(out.text, " "), name := "", i := v.Length
        while (i > 0 && StrLen(Plain(name)) < StrLen(s))
            name := v[i--] (name = "" ? "" : " ") name
        if (Plain(name) = s)
            out.kind := name
        this.loose := true
        out.name := (out.big ? "Big " : "") (out.giant ? "Giant " : "") (out.shiny ? "Shiny " : "") (out.spark ? "Sparkling " : "") (out.muta = "" ? "" : out.muta " ") out.kind, out.ok := true
        return out
    }
    ; where the end of s starts to be this word. 0 if it isn't there
    static Tail(s, want, most) {
        n := Max(1, StrLen(want)), best := most, at := 0
        for extra in [0, 1, -1, 2, -2] {
            i := StrLen(s) - n - extra + 1
            if (i > 0 && (gap := EditGap(SubStr(s, i), want) / n) < best)
                best := gap, at := i
        }
        return at
    }
    ; the fish from the big list whose name this ends with
    static FishIn(s, &cut) {
        best := 0.26, found := "", cut := 0
        for f in Book.List() {
            p := Plain(f.name), n := StrLen(p)
            if (n < 3 || n > StrLen(s) + 2 || !(InStr(s, SubStr(p, 1, 3)) || InStr(s, SubStr(p, -3)) || InStr(s, SubStr(p, n // 2, 3))))
                continue
            for extra in [0, 1, -1] {
                i := StrLen(s) - n - extra + 1
                if (i < 1)
                    continue
                ; the same fit? Then the longer name
                gap := EditGap(SubStr(s, i), p) / n - n * 0.002
                if (gap < best)
                    best := gap, found := f.name, cut := i
            }
        }
        return found
    }
    static MutationIn(s, most := 0.34) {
        best := most, found := ""
        for m in Mutations() {
            if (Abs(StrLen(m.plain) - StrLen(s)) > 3)
                continue
            if ((gap := EditGap(m.plain, s) / StrLen(m.plain)) < best)
                best := gap, found := m.name
        }
        return found
    }
    ; could one of the mutations you want be in there, badly read?
    static Close(s) {
        for n in this.Wanted() {
            p := Plain(n), k := Max(1, StrLen(p))
            if (EditGap(s, p) / k < 0.56)
                return true
            for more in [0, 1, -1]
                loop Max(1, StrLen(s) - k - more + 1)
                    if (EditGap(SubStr(s, A_Index, k + more), p) / k < 0.5)
                        return true
        }
        return false
    }
    ; A second look, letter by letter, in case Windows missed one of yours
    static Second(st) {
        if (!this.Mutated() || this.Counts(st.muta))
            return st
        for n in this.Wanted()
            if this.Drawn(n) {
                st.muta := n, st.name := (st.shiny ? "Shiny " : "") (st.spark ? "Sparkling " : "") n " " st.kind
                break
            }
        return st
    }
    static Drawn(word) {
        c := this.cap, k := c.w / 66
        if (!c.w || InStr(word, " "))
            return false
        for size in [13, 12.5, 12, 11.5, 11, 10.5] {
            t := Letters.Make(word, "R", Round(size * k, 2))
            if (t.wide > c.w)
                continue
            for ch in [0, 1, 2]
                if (Letters.Find(c, word, "R", Round(size * k, 2), 3, c.w - t.wide - 1, 9 * k, 60 * k, ch, 0.86).s > 0.82)
                    return true
        }
        return false
    }
    ; "Mutation Changed ↑ Mosaic" at the bottom right, right after a try
    static Popup() {
        for l in lines := ReadWords(0.7, 0.66, 0.3, 0.14, 2)
            if RegExMatch(l.text, "i)^\W*apprai\w+\s+(.{4,}?)\s*(\(.{0,5})?$", &m)
                this.said := m[1], this.saidAll := Plain(AllText(lines))
        for l in lines
            if RegExMatch(l.text, "i)mutation\s+\w+\W+(?:\w\s+)?(.+)$", &m) {
                n := this.MutationIn(Plain(m[1]))
                if (n = "")
                    n := this.MutationIn(SubStr(Plain(m[1]), 2))
                if (n != "")
                    return n
            }
        return ""
    }
    ; pictures for the problems folder, only a few
    static Keep(why, lines := 0) {
        static n := 0
        if (++n <= 12)
            KeepScreen("appraising", lines ? lines : ReadWords(0.2, 0.1, 0.8, 0.88, 1))
    }
}
; Everything an appraiser can bring out: {name, times, odds in % per try}. From
; fischcalculator.com, December 2026, for the one in Moosewood.
Rolls() {
    static list := 0
    if !list {
        list := []
        for part in StrSplit("Petrified 0.065|Gusty 0.108|Mourned 0.022|Shrouded 0.022|Bioluminescent 0.433|Fallen 0.043|Abyssal 0.108|Mythical 0.022|Spirit 0.033|Greedy 0.033|Boreal 0.043|Crimson 0.065|Entrenched 0.217|Vined 0.087|Fossilized 0.087|Hexed 0.325|Scorched 0.195|Honey 0.065"
            . "|Lunar 0.433|Midas 0.065|Electric 0.325|Silver 0.325|Coral 0.108|Glossy 0.542|Albino 0.65|Darkened 0.65|Frozen 0.217|Mosaic 0.217|Negative 0.65|Translucent 0.433|Amber 0.173|Poisoned 0.108|Decayed 0.108", "|")
            v := StrSplit(part, " "), list.Push({name: v[1], times: Worth(v[1]), odds: Number(v[2])})
    }
    return list
}
; all mutations: {name, plain, times}
Mutations() {
    static list := 0
    if !list {
        list := []
        for part in StrSplit(MutationText(), "|") {
            kv := StrSplit(part, ":", , 2)
            for n in StrSplit(kv[2], ",")
                if (n != "Shiny" && n != "Sparkling")
                    list.Push({name: n, plain: Plain(n), times: Number(kv[1])})
        }
    }
    return list
}
; what a mutation multiplies the price with, 0 if it isn't known
Worth(name) {
    static all := 0
    if !all {
        all := Map(), all.CaseSense := "Off"
        for m in Mutations()
            all[m.name] := m.times
    }
    return all.Has(name) ? all[name] : 0
}

PageAppraise(d) {
    y := 72
    Head(d, 28, &y, "What it should have")
    SwitchRow(d, 28, &y, "Shiny", "Once a fish has it, it stays", Cfg["RollShiny"], (*) => PutSetting("RollShiny", !Cfg["RollShiny"]))
    SwitchRow(d, 28, &y, "Sparkling", "This one stays too", Cfg["RollSpark"], (*) => PutSetting("RollSpark", !Cfg["RollSpark"]))
    SegRow(d, 28, &y, "Size", "How heavy it is for its kind", "RollSize", ["Any", "Big", "Giant"], ["Any", "Big", "Giant"])
    NumRow(d, 28, &y, "Any mutation from ×", Cfg["RollTimes"] ? "Everything worth at least this much" : "0: only the ones you click on the right", "RollTimes", 1)
    y += 8
    Head(d, 28, &y, "When to stop")
    NumRow(d, 28, &y, "Tries", "It stops after this many", "RollTries", 50)
    NumRow(d, 28, &y, "Coins", "It never spends more than this. 0: no limit", "RollSpend", 10000)
    if Roll.tries
        d.Text((Job = "roll" && State != "stopped" ? "Try " : "Last time: ") Roll.tries (Job = "roll" && State != "stopped" ? "" : Roll.tries = 1 ? " try" : " tries") ", C$" Commas(Roll.paid) " spent." (Roll.now = "" ? "" : "  " Roll.now), 28, 490, 404, 14, Ink.lantern, 2)
    else
        d.Text("Hold the fish in front of the appraiser, then press Start.", 28, 490, 404, 14, Ink.fog)

    d.Text("Mutations", 468, 72, 300, 19, Ink.snow, 3), d.Text("Click the ones you want. One of them is enough.", 468, 100, 404, 14, Ink.fog)
    want := Roll.Wanted(), list := []
    ; the ones you typed in yourself, then what the appraiser has
    for n in want {
        known := false
        for m in Rolls()
            known := known || m.name = n
        if !known
            list.Push({name: n, times: Worth(n), odds: 0})
    }
    ; what was already chosen when this page opened stands on top
    for first in [true, false]
        for m in Rolls()
            if (Ui.rolls.first.Has(m.name) = first)
                list.Push(m)
    u := Ui.rolls, rows := 12, tall := 26, y := 126, u.top := Max(0, Min(list.Length - rows, Round(u.top)))
    d.Box(468, y, 404, rows * tall + 8, Ink.dock, 6)
    loop Min(rows, list.Length - u.top) {
        m := list[u.top + A_Index], ry := y + 4 + (A_Index - 1) * tall, on := want.Has(m.name), counts := on || Roll.Counts(m.name), id := "roll" m.name
        if (Ui.over = id)
            d.Box(472, ry, 386, tall, Ink.field, 4)
        d.Box(480, ry + 5, 16, 16, counts ? Ink.cap : Ink.hot, 4)
        if counts
            d.Check(480, ry + 5, 16, Ink.dark)
        d.Text(m.name, 508, ry + 4, 170, 14, counts ? Ink.snow : Ink.fog, counts ? 2 : 1)
        d.Text(m.times ? "×" RTrim(RTrim(Format("{:.2f}", m.times), "0"), ".") : "", 660, ry + 5, 70, 13, Ink.snow, 1, 2)
        d.Text(m.odds ? "1 in " Commas(100 / m.odds) : "typed by you", 740, ry + 5, 112, 13, Ink.fog, 1, 2)
        Zone(id, 472, ry, 386, tall, ((n, *) => ToggleWant(n)).Bind(m.name))
    }
    bar := Max(24, rows * tall * rows / list.Length)
    d.Box(863, y + 4 + (rows * tall - bar) * u.top / Max(1, list.Length - rows), 4, bar, Ink.hot, 2)
    d.Text("From an event? Type its name", 468, 458, 200, 14, Ink.fog)
    d.Box(692, 450, 180, 32, Ui.over = "NewWantv" ? Ink.hot : Ink.field, 5)
    if (Ui.typing != "NewWant")
        d.Text("Name", 704, 457, 160, 14, Ink.fog)
    Zone("NewWantv", 692, 450, 180, 32, (*) => TypeIn("NewWant", 692, 450, 180))
    p := Roll.Chance()
    if p
        d.Text((want.Count + (Cfg["RollTimes"] > 0) > 1 || Cfg["RollTimes"] ? "Together" : "That's") " about 1 in " Commas(1 / p) " per try" (Roll.price ? ", so around C$" Short(Roll.price / p) : "") ".  Chances in Moosewood.", 468, 490, 410, 14, Ink.snow)
    else
        d.Text("The chances are the ones of the appraiser in Moosewood.", 468, 490, 404, 14, Ink.fog)
}
ToggleWant(name) {
    want := Roll.Wanted(), text := ""
    if want.Has(name)
        want.Delete(name)
    else
        want[name] := 1
    for n in want
        text .= (text = "" ? "" : "|") n
    PutSetting("RollWant", text)
}
AddWant(name) {
    name := Trim(RegExReplace(name, "[|=\r\n]"))
    ; written a bit differently? Then the name from the game counts
    for m in Mutations()
        if (m.plain = Plain(name))
            name := m.name
    if (name != "" && !Roll.Wanted().Has(name))
        ToggleWant(name)
}

; ================================================================== harpooning ====
; Stands at one place and shoots fish with a harpoon gun. The aiming dot of the game turns
; red when a shot would hit, so the macro moves the mouse until that happens. Then it
; clicks the PULL! buttons until the fish is out of the water.
class Gun {
    static slot := "", had := false, x := 0, shots := 0, hits := 0, caught := 0, lost := 0, empty := 0, dots := 0, told := false, last := 0, cap := Grabber(), all := Grabber(), tries := 0
    static Reset() {
        this.slot := "", this.had := false, this.x := this.shots := this.hits := this.caught := this.lost := this.empty := this.dots := this.last := this.tries := 0, this.told := false
    }
    ; one round, called again and again by the main loop
    static Turn() {
        global HeldOther
        ; is a fish on the line already?
        if (HotbarState() = "hidden" && this.Button()) {
            this.Fight()
            return
        }
        if (Cfg["GunPresent"] && PresentLeft() = 0 && !NewFish) {
            this.slot := ""
            if (HeldOther && !BackToRod() || !OpenPresent())
                return
        }
        if !this.Take()
            return
        if (p := this.Seek())
            this.Shoot(p)
        else if (State = "run" && Alive() && ++this.empty >= 2) {
            ; two looks over the whole water without a fish
            this.empty := 0
            if (!this.dots && !this.told) {
                this.told := true, AddLog("I can't see the aiming dot of the harpoon gun. Is it in your hand, and are you looking at the water?")
                KeepScreen("harpoon")
            }
            if Cfg["GunTurn"] {
                SetStatus("Nothing in range. Turning around")
                Keys.Press("Right", Round(55 / Max(0.05, Abs(Camera.rate))))
                Nap(250)
            }
        }
    }
    ; gets the gun into your hand
    static Take() {
        global HeldOther, HotSeen
        if (HotbarState() = "hidden" && !WaitForHotbar(4000))
            return false
        if (this.slot != "" && Slots.Held() = this.slot) {
            HotSeen := View.w "x" View.h
            return true
        }
        what := Job = "spear" ? "spear" : "harpoon gun", own := Cfg[Hunt.Key("Slot")]
        SetStatus("Taking the " what " out")
        if (own != "")
            p := {slot: own, x: Slots.Place(own)}
        else if !(p := SlotOfAny(Hunt.Weapons())) {
            if (++this.tries < (this.had ? 60 : 8)) {
                Nap(500)
                return false
            }
            StopMacro("There's no " what " in your hotbar. If it has another name, set its slot on the " (Job = "spear" ? "Spear" : "Harpoon") " page")
            return false
        }
        HeldOther := true
        if !HoldSlot(p.slot, p.x) {
            if (Alive() && ++this.tries >= 6)
                StopMacro("Couldn't take the " what " out of slot " p.slot)
            return false
        }
        this.slot := p.slot, this.x := p.x, this.tries := 0, this.had := true
        if (Slots.Held() = p.slot)
            HotSeen := View.w "x" View.h
        return Nap(450)
    }
    ; Moves the mouse over the water until the dot turns red. Returns the place, or 0
    static Seek() {
        SetStatus("Looking for fish")
        for p in this.Places() {
            if !Alive()
                return 0
            MoveMouse(p.x, p.y)
            Sleep 42
            if (NewFish || LateFish.Length)
                LookAtCatch(true)
            if (this.Dot(p.x, p.y) != "red")
                continue
            ; one more look, so that it isn't just the end of a movement
            Sleep 16
            if (this.Dot(p.x, p.y) = "red") {
                this.empty := 0
                return p
            }
            ; every now and then: still the gun in hand?
            if (Mod(A_Index, 30) = 0 && HotbarState() = "hidden")
                return 0
        }
        return 0
    }
    ; Where to look, the best places first: where the last fish was, then where something has
    ; an outline (the game draws one around every fish in range), then everywhere else
    static Places(tint := 0, least := 0) {
        k := View.h / 1080, c := this.all, x0 := Round(View.w * 0.04), y0 := Round(View.h * 0.07), w := Round(View.w * 0.92), h := Round(View.h * 0.80)
        c.Grab(View, x0, y0, w, h), cell := Round(112 * k), nx := Ceil(w / cell), ny := Ceil(h / cell), sum := []
        loop nx * ny
            sum.Push(0)
        ; thin light lines, brighter than what's beside them on both sides
        y := 4
        while (y < h - 4) {
            p := c.ptr + y * c.stride, x := 0, a := b := d := e := f := 0, row := (y // cell) * nx + 1
            while (x < w) {
                v := NumGet(p, "UInt"), a := b, b := d, d := e, e := f, f := (v >> 8 & 255) * 2 + (v >> 16 & 255) + (v & 255)
                if (d - a > 64 && d - f > 64 && (!tint || Unlike(NumGet(p - 16, "UInt"), tint) < 100))
                    sum[row + (x - 4) // cell]++
                x += 2, p += 8
            }
            y += Max(6, Round(8 * k))
        }
        text := ""
        loop nx * ny {
            i := A_Index - 1, px := x0 + Mod(i, nx) * cell + cell / 2, py := y0 + (i // nx) * cell + cell / 2
            if (px > View.w * 0.96 || py > View.h * 0.88 || sum[A_Index] < least)
                continue
            far := Sqrt((px - View.w / 2) ** 2 + (py - View.h * 0.45) ** 2) / View.h
            near := this.last && A_TickCount - this.last.t < 20000 ? Max(0, 1 - Sqrt((px - this.last.x) ** 2 + (py - this.last.y) ** 2) / (View.h * 0.25)) : 0
            text .= Format("{:09.3f}", 5000 - Min(30, sum[A_Index]) * 10 - near * 250 + far * 60) "`t" Round(px) "`t" Round(py) "`n"
        }
        out := []
        if (this.last && A_TickCount - this.last.t < 20000)
            out.Push({x: this.last.x, y: this.last.y})
        if (text = "")
            return out
        for line in StrSplit(Sort(RTrim(text, "`n")), "`n")
            v := StrSplit(line, "`t"), out.Push({x: Integer(v[2]), y: Integer(v[3])})
        return out
    }
    ; The aiming dot at the mouse: "red" (a shot would hit), "white", or "" if there is none.
    ; It's 11 pixels wide. A Mythic fish glows pink all around it, and pink isn't red
    static Dot(x, y) {
        k := View.h / 1369, r := Round(12 * k), c := this.cap, c.Grab(View, Round(x) - r, Round(y) - r, r * 2 + 1, r * 2 + 1)
        red := white := rx := ry := wx := wy := 0, list := []
        loop c.h {
            j := A_Index - 1, p := c.ptr + j * c.stride
            loop c.w {
                v := NumGet(p, "UInt"), p += 4, a := v >> 16 & 255, g := v >> 8 & 255, b := v & 255
                if (a > 178 && a - g > 105 && a - b > 88 && Abs(g - b) < 46)
                    red++, rx += A_Index - 1, ry += j, list.Push(A_Index - 1, j)
                else if (a > 222 && g > 222 && b > 222)
                    white++, wx += A_Index - 1, wy += j
            }
        }
        d := "", size := 90 * k * k
        if (red >= size * 0.35 && red < size * 2.4 && Abs(rx / red - r) < 6 * k && Abs(ry / red - r) < 6 * k) {
            ; round and full, not a stripe that goes on
            near := 0
            loop list.Length // 2
                near += (list[A_Index * 2 - 1] - rx / red) ** 2 + (list[A_Index * 2] - ry / red) ** 2 < 49 * k * k
            if (near >= red * 0.85)
                d := "red"
        } else if (white >= size * 0.45 && white < size * 2.4 && Abs(wx / white - r) < 5 * k && Abs(wy / white - r) < 5 * k)
            d := "white"
        ; the dot can also be the mouse pointer itself, and that isn't in every picture of the screen
        if (d != "red" && (q := this.Pointer(k)) != "")
            d := q
        if (d != "")
            this.dots++
        return d
    }
    static Red(v) => (v >> 16 & 255) > 178 && (v >> 16 & 255) - (v >> 8 & 255) > 105 && (v >> 16 & 255) - (v & 255) > 88 && Abs((v >> 8 & 255) - (v & 255)) < 46
    static Pointer(k) {
        static pic := 0
        info := Buffer(24, 0), NumPut("uint", 24, info)
        if (!DllCall("GetCursorInfo", "ptr", info) || !(NumGet(info, 4, "uint") & 1) || !(icon := NumGet(info, 8, "ptr")))
            return ""
        if !pic
            pic := Grabber(), pic.Make(64, 64)
        loop 64 * 64
            NumPut("uint", 0x404040, pic.ptr, (A_Index - 1) * 4)
        DllCall("DrawIconEx", "ptr", pic.dc, "int", 0, "int", 0, "ptr", icon, "int", 0, "int", 0, "uint", 0, "ptr", 0, "uint", 3), DllCall("GdiFlush")
        red := white := 0
        loop 32 * 32 {
            i := A_Index - 1, v := NumGet(pic.ptr, ((i // 32) * 2 * 64 + Mod(i, 32) * 2) * 4, "UInt")
            if this.Red(v)
                red++
            else if ((v & 0xE0E0E0) = 0xE0E0E0)
                white++
        }
        return red >= 5 && red > white ? "red" : ""
    }
    ; is a fish on the line?
    static On() => this.Bar() >= 0 || HotbarState() = "hidden" && (b := this.Button()) && b.s >= 0.75
    ; With the gun in your hand, every fish in range gets a glow and an outline in the color of its
    ; rarity. Returns where they are, the biggest first: {x, y, n, pts (places to aim at)}
    static Spots(rare := "", around := 0) {
        static tables := Map(), cap := Grabber()
        if !tables.Has(rare)
            tables[rare] := this.Table(rare)
        k := View.h / 1369, t := tables[rare], c := cap
        if around
            xa := Max(0, around.x - 330 * k), ya := Max(0, around.y - 260 * k), xb := Min(View.w, around.x + 330 * k), yb := Min(View.h, around.y + 260 * k)
        else
            xa := View.w * 0.02, ya := View.h * 0.06, xb := View.w * 0.91, yb := View.h * 0.88
        xa := Round(xa), ya := Round(ya), c.Grab(View, xa, ya, Round(xb) - xa, Round(yb) - ya)
        cell := Round(46 * k), nx := c.w // cell + 1, ny := c.h // cell + 1, n := Buffer(nx * ny * 4, 0), sx := Buffer(nx * ny * 4, 0), sy := Buffer(nx * ny * 4, 0)
        hx := around ? Max(2, Round(3 * k)) : Max(2, Round(4 * k)), hy := around ? hx : Max(3, Round(6 * k)), most := 0
        ; the quest list and the messages stand on the left: letters there have the same colors
        ; An outline is thin. Crystals and plants are the same color all over
        Tinted(q) => (z := NumGet(q, "UInt"), NumGet(t, (z >> 9 & 0x7C00) | (z >> 6 & 0x3E0) | (z >> 3 & 31), "UChar"))
        wide := Round(9 * k), wp := wide * 4, wy := wide * c.stride
        skipX := View.w * 0.33 - xa, skipY := View.h * 0.64 - ya, y := 0
        while (y < c.h) {
            x := y < skipY && skipX > 0 ? Round(skipX) : 0, p := c.ptr + y * c.stride + x * 4, row := (y // cell) * nx
            while (x < c.w) {
                v := NumGet(p, "UInt")
                if (NumGet(t, (v >> 9 & 0x7C00) | (v >> 6 & 0x3E0) | (v >> 3 & 31), "UChar") && x > wide && x < c.w - wide && y > wide && y < c.h - wide && !(Tinted(p - wp) && Tinted(p + wp) && Tinted(p - wy) && Tinted(p + wy)))
                    i := (row + x // cell) * 4, NumPut("int", NumGet(n, i, "int") + 1, n, i), NumPut("int", NumGet(sx, i, "int") + x, sx, i), NumPut("int", NumGet(sy, i, "int") + y, sy, i)
                x += hx, p += hx * 4
            }
            y += hy
        }
        ; cells next to each other are one fish
        seen := Map(), out := [], least := around ? 5 : 3
        loop nx * ny {
            i := A_Index - 1
            if (NumGet(n, i * 4, "int") < least || seen.Has(i))
                continue
            seen[i] := 1, stack := [i], pts := [], all := ax := ay := 0
            while stack.Length {
                q := stack.Pop(), m := NumGet(n, q * 4, "int"), all += m, ax += NumGet(sx, q * 4, "int"), ay += NumGet(sy, q * 4, "int")
                pts.Push({n: m, x: xa + NumGet(sx, q * 4, "int") / m, y: ya + NumGet(sy, q * 4, "int") / m}), qx := Mod(q, nx), qy := q // nx
                for d in [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]] {
                    ex := qx + d[1], ey := qy + d[2], e := ey * nx + ex
                    if (ex >= 0 && ey >= 0 && ex < nx && ey < ny && !seen.Has(e) && NumGet(n, e * 4, "int") >= least)
                        seen[e] := 1, stack.Push(e)
                }
            }
            if (all < 9)
                continue
            o := {x: xa + ax / all, y: ya + ay / all, n: all, pts: [], rare: rare}
            ; the middle of it, and then its fullest parts
            o.pts.Push({x: o.x, y: o.y}), text := ""
            for q in pts
                text .= Format("{:06}", 100000 - q.n) "`t" Round(q.x) "`t" Round(q.y) "`n"
            for line in StrSplit(Sort(RTrim(text, "`n")), "`n") {
                if (A_Index > 5)
                    break
                q := StrSplit(line, "`t"), o.pts.Push({x: Integer(q[2]), y: Integer(q[3])})
            }
            at := out.Length + 1
            while (at > 1 && out[at - 1].n < all)
                at--
            out.InsertAt(at, o)
        }
        return out
    }
    ; which colors count: a yes or no for each of 32 x 32 x 32
    static Table(rare) {
        t := Buffer(32768, 0)
        for one in rare != "" ? [rare] : ["Common", "Uncommon", "Unusual", "Rare", "Legendary", "Mythic", "Secret", "Relic", "Limited", "Apex"] {
            q := Book.Tint(one), a := q >> 16 & 255, g := q >> 8 & 255, b := q & 255, d := Max(a, g, b) - Min(a, g, b) > 90 ? 46 : 22
            r0 := Max(0, a - d) // 8, r1 := Min(255, a + d) // 8, g0 := Max(0, g - d) // 8, g1 := Min(255, g + d) // 8, b0 := Max(0, b - d) // 8, b1 := Min(255, b + d) // 8
            loop r1 - r0 + 1 {
                i := r0 + A_Index - 1
                loop g1 - g0 + 1 {
                    j := g0 + A_Index - 1
                    loop b1 - b0 + 1
                        NumPut("uchar", 1, t, i << 10 | j << 5 | b0 + A_Index - 1)
                }
            }
        }
        return t
    }
    ; Tries the glowing places until the dot turns red. Returns {x, y, rare}, or 0
    static Aim(rare := "", around := 0) {
        tries := 0
        for o in this.Spots(rare, around)
            for p in o.pts {
                if (++tries > (around ? 7 : 26) || !Alive())
                    return 0
                MoveMouse(p.x, p.y), Sleep(28)
                if (this.Dot(p.x, p.y) = "red" || (Sleep(14), this.Dot(p.x, p.y) = "red"))
                    return {x: p.x, y: p.y, rare: rare}
                ; not even a white dot, twice? Then this place is behind a window
            }
        return 0
    }
    ; Shoots, and stays on the fish while it swims: after a shot the gun needs a few seconds to
    ; load, and until then a click does nothing
    static Shoot(p) {
        SetStatus("Shooting"), began := A_TickCount, this.last := {x: p.x, y: p.y, t: began}, this.shots++
        loop {
            HoldMouse(true), Sleep(26), HoldMouse(false), shot := A_TickCount
            while (A_TickCount - shot < 420) {
                if !Nap(16)
                    return true
                if this.On() {
                    this.hits++, this.Fight()
                    return true
                }
            }
            if (A_TickCount - began > 9000)
                return false
            if (this.Dot(p.x, p.y) != "red") {
                ; could be the moment between the hit and the bar
                if (Nap(200) && this.On()) {
                    this.hits++, this.Fight()
                    return true
                }
                if !(q := this.Aim(p.HasProp("rare") ? p.rare : "", p))
                    return false
                p := q
            }
        }
    }
    ; How far the fight is, from 0 to 1, or -1 if there's none. While a fish is on the line a
    ; thin bar stands at the bottom: white as far as you are, black for the rest
    static Bar() {
        static cap := Grabber()
        k := View.h / 1369, half := 251 * k, x0 := Round(View.w / 2 - half - 16 * k), y0 := Round(View.h * 0.9722 - 15 * k), c := cap
        c.Grab(View, x0, y0, Round(half * 2 + 32 * k), Round(30 * k))
        a := Round(16 * k), z := Round(16 * k + half * 2), rows := 0, sum := 0, step := Max(2, Round(4 * k)), y := 1
        White(x, y) => ((v := c.Pixel(x, y)) & 255) > 228 && (v >> 8 & 255) > 228 && (v >> 16 & 255) > 228
        while (y < c.h - 1) {
            if (White(a + Round(5 * k), y) && !White(a - Round(9 * k), y)) {
                x := a + Round(5 * k)
                while (x < z - 2 && White(x, y))
                    x += step
                dark := all := 0, q := x + Round(5 * k)
                while (q < z - 5 * k)
                    v := c.Pixel(q, y), all++, dark += Max(v & 255, v >> 8 & 255, v >> 16 & 255) < 62, q += step * 2
                if (dark >= all * 0.96 && (all > 1 || !White(Round(z + 9 * k), y)))
                    rows++, sum += Min(1, (x - a) / (half * 2))
            }
            y += 2
        }
        ; about 10 pixels high, so not a big white thing
        return rows >= 2 * k && rows <= 8 * k ? sum / rows : -1
    }
    ; A PULL! button on the screen: {x, y, s (how big, 1 = grown up)}, or 0. The letters are what it
    ; looks for: six upright white strokes at the right distances, in a dark round disc with a ring.
    ; The quest list on the left is full of white letters, but they're only a third as high
    static Button() {
        static strokes := [-69, -35, -13, 4, 36, 67]
        c := this.all, x0 := Round(View.w * 0.03), y0 := Round(View.h * 0.03), k := View.h / 1369
        c.Grab(View, x0, y0, Round(View.w * 0.94), Round(View.h * 0.92))
        hop := Max(6, Round(15 * k)) * c.stride, y := Round(30 * k), step := Max(2, Round(4 * k)), end := c.w - Round(20 * k), best := 0
        Lit(v) => (v & 0x808080) = 0x808080 && (v & 255) > 148 && (v >> 8 & 255) > 148 && (v >> 16 & 255) > 148
        while (y < c.h - 30 * k) {
            x := Round(20 * k), p := c.ptr + y * c.stride + x * 4
            while (x < end) {
                if ((NumGet(p, "UInt") & 0x808080) != 0x808080) {
                    x += step, p += step * 4
                    continue
                }
                ; how wide and how high is this stroke?
                a := b := x
                while (a > 0 && x - a < 22 * k && Lit(c.Pixel(a - 1, y)))
                    a--
                while (b < c.w - 1 && b - x < 22 * k && Lit(c.Pixel(b + 1, y)))
                    b++
                if (b - a >= 2 * k && b - a < 20 * k) {
                    m := (a + b) // 2, up := down := y
                    while (up > 0 && y - up < 44 * k && Lit(c.Pixel(m, up - 1)))
                        up--
                    while (down < c.h - 1 && down - y < 44 * k && Lit(c.Pixel(m, down + 1)))
                        down++
                    tall := down - up + 1
                    if (tall >= 14 * k && tall < 46 * k && (r := this.Letters(c, m, (up + down) / 2, tall / 38.5, strokes)))
                        return {x: r.x + x0, y: r.y + y0, s: r.s / k}
                }
                x := Max(b, x) + step, p := c.ptr + y * c.stride + x * 4
            }
            y += hop // c.stride
        }
        return 0
    }
    ; the stroke at x, y could be any of the six. Which one makes it a button?
    static Letters(c, x, y, s, strokes) {
        for o in strokes {
            cx := x - o * s, hits := miss := 0
            if (cx < 80 * s || cx > c.w - 80 * s)
                continue
            for q in strokes {
                hit := false
                for d in [0, -2, 2, -4, 4]
                    if (v := c.Pixel(Round(cx + (q + d) * s), Round(y)), Min(v & 255, v >> 8 & 255, v >> 16 & 255) > 138) {
                        hit := true
                        break
                    }
                hits += hit
                if (!hit && ++miss > 1)
                    break
            }
            if (hits < 5)
                continue
            ; between the strokes it's darker. That's enough to be sure, also when the blue flash of the
            ; last click still lies over the button
            gaps := 0, white := 0
            for q in [4, 36]
                v := c.Pixel(Round(cx + q * s), Round(y)), white += Min(v & 255, v >> 8 & 255, v >> 16 & 255) / 2
            for q in [-81, -25, -5, 20, 52, 80]
                v := c.Pixel(Round(cx + q * s), Round(y - 6 * s)), gaps += white - (v >> 16 & 255) > 45
            if (gaps < 5)
                continue
            ; dark and all the same around the letters
            low := 255, high := 0, bad := 0
            loop 12 {
                w := A_Index * 0.5236 + 0.26, v := c.Pixel(Max(0, Min(c.w - 1, Round(cx + Cos(w) * 87 * s))), Max(0, Min(c.h - 1, Round(y + Sin(w) * 87 * s)))), g := v >> 8 & 255
                low := Min(low, g), high := Max(high, g), bad += (v >> 16 & 255) > 130
            }
            if (bad > 2 || high - low > 120)
                continue
            ; and a lighter ring around that
            ring := 0
            loop 16 {
                w := A_Index * 0.3927, top := 0
                for f in [101, 105, 109]
                    v := c.Pixel(Max(0, Min(c.w - 1, Round(cx + Cos(w) * f * s))), Max(0, Min(c.h - 1, Round(y + Sin(w) * f * s)))), top := Max(top, v & 255, v >> 8 & 255, v >> 16 & 255)
                ring += top > Max(66, low + 18)
            }
            if (ring >= 10)
                return {x: cx, y: y, s: s}
        }
        return 0
    }
    ; Clicks one button after the other, until the bar at the bottom is gone
    static Fight() {
        global Busy, NewFish
        SetStatus("Pulling the fish in"), SettleCatch(), Busy := true, began := seen := barAt := A_TickCount, last := was := 0, n := 0, far := -1, bars := 0, kept := false
        loop {
            if !Alive() {
                Busy := false
                Note2File("log.txt", FormatTime(, "MM-dd HH:mm:ss") "  Stopped pulling after " n " clicks`r`n")
                return
            }
            now := A_TickCount
            if ((p := this.Bar()) >= 0)
                far := p, barAt := now, bars++
            b := this.Button()
            ; It grows for a moment when it shows up. (And the one that was just clicked can still be there)
            if (b && (b.s >= 0.75 || bars && was && Abs(was.s - b.s) < 0.03 && now - was.t > 20) && !(last && Abs(b.x - last.x) + Abs(b.y - last.y) < 40 && now - last.t < 200)) {
                MoveMouse(b.x, b.y), Sleep(18), HoldMouse(true), Sleep(22), HoldMouse(false)
                last := {x: b.x, y: b.y, t: A_TickCount}, seen := A_TickCount, n++, was := 0
                continue
            }
            was := b ? {s: b.s, t: now} : 0
            if (!b && p < 0 && now - Max(seen, barAt) > (n && !bars ? 1700 : 450))
                break
            if (!kept && n && !bars && now - seen > 320)
                kept := true, KeepScreen("pull")
            ; the bar is there but no button for a long time? Then a picture of it helps to find out why
            if (!kept && p >= 0 && now - seen > 3500)
                kept := true, KeepScreen("pull")
            if (now - seen > 20000 || now - began > 180000)
                break
            Sleep 4
        }
        Busy := false
        ; the message at the bottom tells if it was caught
        NoteCatch(), NewFish.gun := true, NewFish.hooked := bars > 2 || n > 2, NewFish.near := far > 0.93, this.last := 0
        Note2File("log.txt", FormatTime(, "MM-dd HH:mm:ss") "  Pulled " n " times in " Round((A_TickCount - began) / 1000, 1) " s" (far < 0 ? ", no bar seen" : ", last seen at " Round(far * 100) "%") "`r`n")
        Nap(120)
    }
    ; what came of the last fight
    static Result(got, hooked := true) {
        if got
            this.caught++, Stats.caught++, Cfg["Lifetime"]++
        else if !hooked
            AddLog("That shot didn't hook a fish")
        else
            this.lost++, Stats.lost++, AddLog("It got away")
    }
}

; ============================================================ harpoon and spear ====
; Two weapons, two ways. By itself: it looks for the fish you chose, goes to it under water
; and gets it. By hand: you dive and hit the fish, and the macro only does the clicking.
;
; With the gun in your hand, the game lights up every fish in range in the color of its rarity.
; That's what it goes by. Sharks of a hunt also have their name over them, with an arrow below.
class Hunt {
    static airTop := 0, round := 0, level := 0, lookAt := 0, low := 0, right := 0, home := 0, any := false, gps := false, px := 0, pz := 0, stepAt := 0, noneAt := 0, pic := [], swim := false, names := false, seen := Map(), told := Map(), turns := 0, airAt := 0, best := 0, readAt := -99999, pokeAt := -99999, pokes := 0, wayAt := 0, side := 1
    static Reset() {
        this.home := this.px := this.pz := this.stepAt := this.noneAt := 0, this.gps := false, this.pic := [], this.swim := true, this.round := this.level := this.airTop := this.right := this.low := this.lookAt := 0, this.names := false, this.seen := Map(), this.told := Map(), this.turns := this.best := this.pokes := 0, this.airAt := A_TickCount, this.readAt := this.pokeAt := -99999
    }
    static On => Job = "gun" || Job = "spear"
    static Spear => Job = "spear"
    static Key(name) => (this.Spear ? "Spear" : "Gun") name
    static ByHand => this.On && Cfg[this.Key("Mode")] = "Manual"
    static Fish => Cfg[this.Key("Fish")]
    static Rare => this.Fish != "" && (f := Book.Get(this.Fish)) ? f.rare : ""
    static Dives => this.Spear || Cfg["GunDive"]
    static Once(id, text) {
        if !this.told.Has(id)
            this.told[id] := 1, AddLog(text)
    }

    ; one round, called again and again by the main loop
    static Turn() {
        global HeldOther
        if this.ByHand
            return this.Manual()
        ; is a fish on the line already?
        if this.Biting() {
            this.Fight()
            return
        }
        if NewFish
            LookAtCatch(true)
        most := Cfg[this.Key("Most")]
        done := this.Fish = "" ? Gun.caught : this.right
        if (most && done >= most && !NewFish) {
            StopMacro("Done, caught " done (this.Fish = "" ? " fish" : " " this.Fish))
            return
        }
        ; standing still and shooting what comes by, like before
        if (!this.Dives && this.Fish = "")
            return Gun.Turn()
        if (Cfg["GunPresent"] && PresentLeft() = 0 && !NewFish) {
            Gun.slot := ""
            if (HeldOther && !BackToRod() || !OpenPresent())
                return
        }
        if (this.Dives && !this.home) {
            ; where it starts, to stay around there. (With a way back it was noted a moment ago)
            this.gps := A_TickCount - Me.at < 15000 || HoldGps() = "" && Me.Wait(800)
            if !Alive()
                return
            this.home := {x: Me.x, z: Me.z}
        }
        if !Gun.Take()
            return
        if (this.Dives && !this.Air())
            return
        if (t := this.Choose(Sight.Tags())) {
            this.turns := 0
            this.Chase(t)
        } else if (!this.Spear && (p := Gun.Aim(this.Rare)))
            this.turns := 0, Gun.Shoot(p)
        else if (this.Spear && (l := Gun.Spots(this.Rare)).Length)
            this.turns := 0, this.Chase(l[1])
        else
            this.Search()
    }

    ; ------------------------------------------------------------------ by hand ---
    ; Never touches the mouse or a key until a fish is on the line
    static Manual() {
        static downAt := 0, hitAt := -99999, was := false, twice := 0
        InstallMouseHook
        SetStatus(this.Spear ? "Your turn: poke a fish" : "Your turn: shoot a fish")
        end := A_TickCount + 1500
        while (A_TickCount < end) {
            if !Alive()
                return
            ; (the second half: pressed and let go of since the last look)
            t := A_TickCount, now := GetKeyState("LButton", "P"), quick := DllCall("GetAsyncKeyState", "int", 1, "short") & 1
            if (now && !was)
                downAt := t
            if (now || quick)
                hitAt := t
            was := now
            if !this.Spear {
                ; The bar at the bottom says that a fish is on the line. Without it: a button, twice in a row
                sure := Gun.Bar() >= 0
                if (!sure && t - hitAt < 3500)
                    twice := (b := Gun.Button()) && b.s >= 0.75 ? twice + 1 : 0, sure := twice >= 2
                if sure {
                    twice := 0
                    MouseGetPos &x, &y
                    Gun.hits++, Gun.Fight(), hitAt := -99999
                    ; and the mouse goes back to where you had it
                    if Alive()
                        MouseMove x, y, 0
                    DllCall("GetAsyncKeyState", "int", 1, "short")
                    return
                }
            } else if (now && t - downAt > 170 && this.SpearOut() || t - hitAt < 1600 && this.Biting(true)) {
                ; you poked and the hotbar went away, or you keep the button down on a fish
                this.Spam(now && !this.Biting(true)), hitAt := -99999
                was := GetKeyState("LButton", "P"), downAt := A_TickCount, DllCall("GetAsyncKeyState", "int", 1, "short")
                return
            }
            if NewFish
                LookAtCatch(t - hitAt > 1500)
            Sleep 6
        }
    }
    ; Is it the spear that's in your hand? Your rod or a compass shouldn't get all those clicks
    static SpearOut() {
        static key := "", yes := false
        if ((now := Slots.Held()) = "")
            return false
        if (now != key || Cfg["SpearSlot"] != "")
            key := now, yes := Cfg["SpearSlot"] != "" ? now = Cfg["SpearSlot"] : (p := SlotOfAny(this.Weapons())) ? p.slot = now : now != Cfg["RodSlot"]
        return yes
    }
    ; The names, as they stand in the hotbar. One item of a list is one line there
    static Weapons() {
        static guns := [["Harpoon"], ["Harpoon", "Gun"], ["Harpoon Gun"], ["Crystal", "Crasher"], ["Frost Biter"], ["Frost", "Biter"], ["Great", "Dream", "Waker"], ["Great Dream", "Waker"], ["Trident", "Striker"], ["Relic", "Piercer"], ["Titanic", "Scalder"], ["Cusk Shot"], ["Cusk", "Shot"]], spears := 0
        if !this.Spear
            return guns
        if !spears {
            spears := [["Mini Spear"], ["Coral Spear"], ["Royal Spear"], ["", "Spear"], ["", "", "Spear"]]
            for n in ["Flimsy", "Mini", "Steady", "Barbed", "Coral", "Withered", "Royal", "Poseidon's"]
                spears.Push([n, "Spear"])
        }
        return spears
    }

    ; ---------------------------------------------------------------- the clicking ---
    static Biting(sure := false) => this.Spear ? (sure || A_TickCount - this.pokeAt < 1500) && (Gun.Bar() >= 0 || HotbarState() = "hidden") : Gun.On()
    static Fight() => this.Spear ? this.Spam() : Gun.Fight()
    ; Left and right button in turn, n times
    static Poke(n) {
        loop n * 2 {
            i := A_Index & 1 ? 2 : 8
            DllCall("mouse_event", "uint", i, "int", 0, "int", 0, "uint", 0, "ptr", 0), Sleep(9)
            DllCall("mouse_event", "uint", i * 2, "int", 0, "int", 0, "uint", 0, "ptr", 0), Sleep(9)
        }
    }
    ; The spear's bar only fills when both buttons are clicked in turn, as fast as you can.
    ; It goes on for as long as the hotbar is gone, or for as long as you hold the button
    static Spam(held := false) {
        global Busy, NewFish
        SetStatus("Got one, clicking"), SettleCatch(), Busy := true, began := A_TickCount, back := n := 0, hid := false
        loop {
            if !Alive()
                break
            this.Poke(2), n += 4, t := A_TickCount, gone := this.Biting(true), hid := hid || gone, back := gone ? 0 : back + 1
            if (held && !hid ? !GetKeyState("LButton", "P") || t - began > 20000 : back >= 3 || t - began > 60000)
                break
        }
        Busy := false
        if (!hid && A_TickCount - began < 600)
            return
        Gun.hits += hid, NoteCatch(), NewFish.gun := true
        if !hid
            NewFish.quiet := true               ; nobody knows if there was a fish. Only the message tells
        Note2File("log.txt", FormatTime(, "MM-dd HH:mm:ss") "  Clicked " n " times in " Round((A_TickCount - began) / 1000, 1) " s" (hid ? "" : ", hotbar still there") "`r`n")
        Nap(150)
    }

    ; ---------------------------------------------------------------- by itself ---
    ; Which fish to go for: yours, or the one closest to the middle
    static Choose(tags) {
        near := 0
        for t in tags {
            if (this.Fish != "" ? !Sight.IsName(t, this.Fish) : !Sight.FishColor(t.c) || (wide := Sight.Extent(t) / t.k) < 24 || wide > 230 || this.NoFish(t))
                continue
            t.far := Abs(t.x - View.w / 2) + Abs(t.y - View.h * 0.45) * 0.6
            if (!near || t.far < near.far)
                near := t
        }
        if near
            this.names := true
        ; tell which ones are here, so that you know what you can choose
        else if (this.Fish != "" && tags.Length && A_TickCount - this.readAt > 15000) {
            this.readAt := A_TickCount, new := ""
            for t in tags {
                if (!Sight.FishColor(t.c) || (n := Sight.Read(t)) = "" || n = "-")
                    continue
                if !this.seen.Has(n)
                    this.seen[n] := 1, new .= (new = "" ? "" : ", ") n
            }
            if (new != "")
                AddLog("Names I see here: " new)
        }
        return near
    }
    ; places and people have a name over them too. If Windows can read it, it has to be a fish
    static NoFish(t) {
        static bad := []
        for b in bad
            if (Unlike(b.c, t.c) < 25 && A_TickCount - b.at < 20000)
                return true
        if (Sight.Read(t) != "-")
            return false
        bad.Push({c: t.c, at: A_TickCount})
        if (bad.Length > 12)
            bad.RemoveAt(1)
        return true
    }
    ; degrees from the middle of the screen. The game's camera sees 70 degrees from top to bottom
    static Angle(px) => ATan(px / (View.h * 0.714)) * 57.29578
    ; goes to one fish until it's in range, and shoots or pokes it
    static NearGlow(t) => (l := Gun.Spots(this.Rare, t)).Length ? l[1] : 0
    static Chase(t) {
        tag := t.HasProp("top")
        name := this.Fish = "" ? "a fish" : this.Fish
        SetStatus((this.Dives ? "Going to " : "Aiming at ") name), began := seenAt := lastShot := movedAt := freeAt := checkAt := A_TickCount, stuck := same := old := 0, this.pokes := 0, this.pic := [], Compass.Read()
        loop {
            if !Alive()
                break
            if (this.Biting()) {
                Keys.Release(), this.Fight()
                return
            }
            if NewFish
                LookAtCatch(false)
            now := A_TickCount
            if (now - began > 75000 || this.Dives && !this.Air())
                break
            ; where is it now?
            if (f := tag ? Sight.Near(t) : this.NearGlow(t))
                t := f, seenAt := now
            else {
                if (now - seenAt > 400) {
                    Keys.Release()
                    if (f := tag ? this.Choose(Sight.Tags()) : (l := Gun.Spots(this.Rare)).Length ? l[1] : 0)
                        t := f, seenAt := now
                    else if (now - seenAt > (this.Spear ? 1400 : 3000))
                        break
                    else if (now - seenAt > 1000 && this.Dives && !this.pokes) {
                        ; behind you, or behind another name? A step to the side shows it
                        this.side := -this.side, Keys.Press(this.side > 0 ? "d" : "a", 420)
                    }
                }
                ; you can stand in front of it. Don't stop clicking because of that
                if (this.Spear && this.pokes)
                    this.Poke(4), this.pokeAt := A_TickCount
                Sleep 15
                continue
            }
            ; still the right one? Two of them can swim past each other
            if (tag && this.Fish != "" && now - checkAt > 1500) {
                checkAt := now
                if !Sight.IsName(t, this.Fish) {
                    Sleep 60
                    if ((f := Sight.Near(t)) && !Sight.IsName(f, this.Fish))
                        break
                }
            }
            e := this.Angle(t.x - View.w / 2), up := this.Angle(t.y - View.h * (this.swim ? 0.45 : 0.33))
            if this.Spear {
                ; Far away a poke does nothing, and right next to the fish it starts the clicking.
                ; How far it is can't be seen, so it pokes all the way
                if (Abs(t.x - View.w / 2) < View.h * (this.pokes ? 0.42 : 0.28) && t.y > View.h * 0.12) {
                    ; Its name doesn't move on the screen any more? Then it could be on the spear already
                    still := IsObject(old) && Abs(t.x - old.x) + Abs(t.y - old.y) < 5 * HotK(), old := t
                    MoveMouse(t.x, Min(View.h * 0.8, t.y + (tag ? 45 * HotK() : 0))), this.Poke(still ? 8 : 3), this.pokeAt := A_TickCount, this.pokes++
                    if (still && Keys.down.Has("w") && ++same < 4)
                        continue
                    same := 0
                } else
                    this.pokes := 0
            } else if (Abs(e) < 38 && now - lastShot > 220) {
                lastShot := now, this.any := now - began > 14000
                if (y := this.Red(t)) {
                    Keys.Release()
                    if this.Shoot(t, y)
                        return
                    lastShot := A_TickCount
                    continue
                }
            }
            ; turn to it, and go
            if (this.Dives && Abs(e) < 28 && !(this.Spear && t.y > View.h * 0.5))
                Keys.Hold("w")
            else
                Keys.Release()
            if (Abs(e) > 5)
                Camera.Turn(e * 0.85, 260)
            ; too far up or down on the screen? Then the camera has to follow
            if (Abs(up) > (this.swim ? 9 : 14) && now - this.wayAt > 350)
                this.wayAt := now, this.Tilt(up * (this.swim ? 0.8 : 0.5))
            this.Step()
            if (this.Dives && this.Away > Cfg["HuntFar"]) {
                this.Once("far", "That fish swims too far away from where you started. Going back a bit")
                this.Back()
                return
            }
            ; walking, and still everything looks the same? Or it takes very long?
            if (Keys.down.Has("w") && now - movedAt > 700) {
                if (this.Still() && this.pokes < 7 || now - freeAt > 9000)
                    this.Free(++stuck), freeAt := A_TickCount
                movedAt := A_TickCount
            }
            Sleep 12
        }
        Keys.Release()
        ; poked it for a while and now it's gone? Then it could be yours
        if (this.pokes > 20 && !NewFish)
            NoteCatch(), NewFish.gun := NewFish.quiet := true
    }
    ; Is the fish in range? Tries the places below its arrow until the dot is red: the fish
    ; hangs further below it the closer it is. Returns how far below, or 0
    static Red(t) {
        k := HotK(), others := []
        ; Another fish in front of it or right below? Then the dot can be red because of that one.
        ; Going on changes that, but not forever
        if (this.Fish != "" && !this.any)
            for o in Sight.Scan(t.x - 170 * k, t.y - 200 * k, t.x + 170 * k, t.y + 290 * k)
                if (Abs(o.x - t.x) + Abs(o.y - t.y) > 16 * k)
                    others.Push(o)
        for d in [this.best, 10, 26, 46, 72, 104, 145, 200, 270] {
            if (!d || A_Index > 1 && d = this.best || t.y + d * k > View.h * 0.9)
                continue
            for o in others
                if (o.y < t.y + d * k + 8 * k)
                    continue 2
            MoveMouse(t.x, t.y + d * k), Sleep(24)
            if (Gun.Dot(t.x, t.y + d * k) = "red")
                return this.best := d
        }
        return 0
    }
    ; Shoots at it, and stays on it while it swims: the gun needs a moment to load
    static Shoot(t, d) {
        SetStatus("Shooting"), began := A_TickCount, k := HotK(), Gun.shots++, shots := 0, red := A_TickCount, sureAt := 0
        loop {
            if (f := Sight.Near(t))
                t := f
            ; never at another one that swims past
            if (this.Fish != "" && A_TickCount - sureAt > 700) {
                if !Sight.IsName(t, this.Fish)
                    return false
                sureAt := A_TickCount
            }
            MoveMouse(t.x, t.y + d * k), Sleep(16)
            if (Gun.Dot(t.x, t.y + d * k) = "red")
                HoldMouse(true), Sleep(28), HoldMouse(false), shots++, red := A_TickCount
            else if (A_TickCount - red > 350) {
                if !(d := this.Red(t))
                    return false
                red := A_TickCount
                continue
            }
            loop 5 {
                if !Nap(20)
                    return true
                if Gun.On() {
                    Gun.hits++, Gun.Fight()
                    return true
                }
            }
            if (A_TickCount - began > 9000)
                return false
        }
    }
    ; Without the GPS in your hand it has to count its own steps, 16 studs a second
    static Step() {
        static readAt := 0
        now := A_TickCount
        ; did something let go of a key, like you touching it?
        for k in Keys.down
            if !GetKeyState(k)
                Send "{" k " down}"
        if (now - readAt > 500)
            readAt := now, Compass.Read()
        if (Keys.down.Has("w") && Compass.last != "") {
            far := Min(now - this.stepAt, 500) * 0.016, a := Compass.last * 0.0174533
            this.px += Cos(a) * far, this.pz += Sin(a) * far
        }
        this.stepAt := now
    }
    static Away => Sqrt(this.px ** 2 + this.pz ** 2)
    ; does the picture stay the same from one look to the next?
    static Still() {
        static cap := Grabber()
        c := cap, c.Grab(View, Round(View.w * 0.1), Round(View.h * 0.12), Round(View.w * 0.8), Round(View.h * 0.7)), now := [], sum := 0
        loop 12 {
            y := Round((A_Index - 0.5) * c.h / 12)
            loop 20
                if (Abs(A_Index - 10.5) > 3)        ; you stand in the middle, and you always move
                    now.Push(Lum(c.Pixel(Round((A_Index - 0.5) * c.w / 20), y)))
        }
        was := this.pic, this.pic := now
        if (was.Length != now.Length)
            return false
        for i, v in now
            sum += Min(40, Abs(v - was[i]))
        return sum / now.Length < 1.2
    }
    ; against a rock? Up, and then around it
    static Free(n) {
        if (n < 3) {
            Keys.Press("Space", 380)
            return
        }
        this.side := Mod(n, 3) = 2 ? -this.side : this.side
        Keys.Hold("w", this.side > 0 ? "d" : "a"), Keys.Press("Space", 300)
        Nap(500 + 250 * Min(4, n)), Keys.Hold("w")
    }
    ; Nothing here: look around first, then go on a bit
    static Search() {
        name := this.Fish = "" ? "fish" : this.Fish
        SetStatus("Looking for " name)
        ; Five looks go all the way around. After that it swims on a bit: first further down, then further up
        if (this.turns < 5) {
            this.turns++, Camera.Turn(74, 900), Nap(60)
            return
        }
        this.turns := 0, this.level := Mod(this.level, 3) + 1
        this.Tilt([26, -46, 20][this.level])
        if !this.Dives {
            SetStatus(name " isn't in sight. Waiting"), Nap(1500)
            return
        }
        this.Once("none", "No " (this.Fish = "" ? "fish" : this.Rare " fish") " in reach here, so I'm going on. The gun only lights up what's in range")
        if (this.Away > Cfg["HuntFar"] * 0.7) {
            this.Back()
            return
        }
        this.round++
        ; Around the start first, and then in bigger and bigger circles
        if (this.Away > Min(Cfg["HuntFar"] * 0.65, 50 + 12 * this.round))
            h := Compass.Read(), Camera.Turn(Turn(Angle(-this.px, -this.pz) - (h = "" ? Compass.last : h)) + Random(-40, 40), 1500)
        else
            Camera.Turn(Random(-45, 45))
        Compass.Read(), Keys.Hold("w"), this.stepAt := lookAt := A_TickCount, end := lookAt + 4500, this.pic := [], bumps := 0
        while (A_TickCount < end && Alive()) {
            if (this.Choose(Sight.Tags()) || Gun.Spots(this.Rare).Length)
                break
            this.Step()
            if !this.Air()
                return
            if (A_TickCount - lookAt > 700) {
                lookAt := A_TickCount
                if this.Still()
                    this.Free(++bumps)
            }
            Sleep 30
        }
        this.Step(), Keys.Release()
    }
    ; back to where you pressed Start, more or less
    static Back() {
        this.Step(), Keys.Release(), SetStatus("Going back a bit")
        ; the GPS knows it better, if there is one
        gps := this.gps && HoldGps() = "" && Me.Wait(1500), end := A_TickCount + 40000, near := 99999, n := 0
        Here() => (gps && Me.Look() ? (this.px := Me.x - this.home.x, this.pz := Me.z - this.home.z) : this.Step(), this.Away)
        while (A_TickCount < end && Alive() && (far := Here()) > Cfg["HuntFar"] * 0.3) {
            if (far < near - 3)
                near := far, n := 0
            else if (++n > 5)
                this.Free(n - 3), n := n > 12 ? 0 : n
            h := Compass.Read(), e := Turn(Angle(-this.px, -this.pz) - (h = "" ? Compass.last : h))
            if (Abs(e) > 7)
                Camera.Turn(e, 300)
            this.stepAt := gps ? this.stepAt : A_TickCount
            Keys.Hold("w"), Nap(300)
            if !this.Air()
                break
        }
        Keys.Release()
    }
    ; How long the pale blue air bar is that stands left of you, in pixels. 0 if there's none
    static AirBar() {
        static cap := Grabber()
        k := View.h / 1369, x0 := Round(View.w * 0.36), y0 := Round(View.h * 0.28), c := cap
        c.Grab(View, x0, y0, Round(View.w * 0.145), Round(View.h * 0.46)), best := 0, side := Round(9 * k), hop := Max(3, Round(6 * k)), x := side
        Air(v) => (r := v >> 16 & 255, g := v >> 8 & 255, b := v & 255, b > 105 && b - r >= 18 && b - r < 105 && g >= r && b >= g && g > 88)
        while (x < c.w - side) {
            y := 0, run := edge := 0, was := 0
            while (y < c.h) {
                v := c.Pixel(x, y)
                if (Air(v) && (!was || Unlike(v, was) < 22))
                    run += hop, edge += (Unlike(v, c.Pixel(x - side, y)) > 26 && Unlike(v, c.Pixel(x + side, y)) > 26) * hop, best := edge >= run * 0.75 ? Max(best, run) : best, was := v
                else
                    run := edge := 0, was := 0
                y += hop
            }
            x += Max(2, Round(3 * k))
        }
        return best >= 24 * k ? best : 0
    }
    ; Up for air in time, if you can drown. Returns false if interrupted
    static Air() {
        every := Cfg["HuntAir"]
        if (!every || A_TickCount - this.lookAt < 2500)
            return true
        ; The bar next to you shows how much is left. Go up when only half of it is left.
        ; (Something can stand in front of it, so look twice.) No bar at all? Then by the clock
        this.lookAt := A_TickCount, n := this.AirBar()
        if (n > this.airTop * 1.15)
            this.airTop := n
        if this.airTop {
            this.low := n && n < this.airTop * 0.55 ? this.low + 1 : 0
            if (this.low < 2) {
                this.lookAt -= this.low ? 2100 : 0
                return true
            }
        } else if (A_TickCount - this.airAt < every * 1000)
            return true
        this.low := 0
        this.Step(), Keys.Release(), SetStatus("Coming up for air"), Keys.Hold("Space"), began := A_TickCount, top := -99999, same := 0
        ; with the GPS it knows when you're at the top: then it doesn't go up any more
        gps := this.gps && HoldGps() = ""
        while (A_TickCount - began < 14000) {
            if !Nap(300) {
                Keys.Release()
                return false
            }
            if (gps && Me.Look()) {
                same := Me.y < top + 0.7 ? same + 1 : 0, top := Max(top, Me.y)
                if (same >= 3)
                    break
            } else if (A_TickCount - began > 9000)
                break
        }
        ok := Nap(1800), Keys.Release(), this.airAt := A_TickCount
        return ok && Gun.Take()
    }
    ; turns the camera down (or up, if it's negative), by dragging with the right button
    static Tilt(e) {
        px := Round(Max(-200, Min(200, e / Max(0.1, Abs(Camera.pull)))))
        if (Abs(px) < 4 || !Alive())
            return
        MoveMouse(View.w * 0.62, View.h * 0.35)
        DllCall("mouse_event", "uint", 8, "int", 0, "int", 0, "uint", 0, "ptr", 0), Sleep(18)
        loop 8
            DllCall("mouse_event", "uint", 1, "int", 0, "int", Round(px * A_Index / 8) - Round(px * (A_Index - 1) / 8), "uint", 0, "ptr", 0), Sleep(7)
        Sleep 15
        DllCall("mouse_event", "uint", 16, "int", 0, "int", 0, "uint", 0, "ptr", 0)
    }
}

; ---------------------------------------------------- the names over the fish ---
; Each one stands over a small filled arrow that points down, all in one color
class Sight {
    static cap := Grabber()
    static Tags(x0 := 0.015, y0 := 0.05, x1 := 0.985, y1 := 0.82) => this.Scan(Round(View.w * x0), Round(View.h * y0), Round(View.w * x1), Round(View.h * y1))
    ; the same one again, close to where it was
    static Near(t) {
        k := HotK(), best := 0
        for r in [90, 260] {
            for f in this.Scan(t.x - r * k, t.y - r * 0.8 * k - 40 * k, t.x + r * k, t.y + r * 0.8 * k)
                if (Unlike(f.c, t.c) < 60 && (!best || Abs(f.x - t.x) + Abs(f.y - t.y) < Abs(best.x - t.x) + Abs(best.y - t.y)))
                    best := f
            if best
                return best
        }
        return 0
    }
    static Scan(xa, ya, xb, yb) {
        k := HotK(), xa := Max(0, Round(xa)), ya := Max(0, Round(ya)), xb := Min(View.w, Round(xb)), yb := Min(View.h, Round(yb)), c := this.cap, out := []
        if (xb - xa < 60 * k || yb - ya < 50 * k)
            return out
        c.Grab(View, xa, ya, xb - xa, yb - ya)
        hop := Max(2, Round(5 * k)), d := hop * 4, wide := Round(20 * k) * 4, y := Round(26 * k), end := c.w - Round(24 * k)
        in2 := Round(2 * k) * c.stride + hop // 2 * 4, up := Round(8 * k) * c.stride, down := Round(9 * k) * c.stride
        while (y < c.h - 11 * k) {
            p := c.ptr + y * c.stride + Round(22 * k) * 4, x := Round(22 * k)
            while (x < end) {
                v := NumGet(p, "UInt")
                ; as bright as writing, the same a bit further, and different on both sides?
                ; and nothing of it further up and down
                if ((v & 0x808080) && ((v ^ NumGet(p - wide, "UInt")) & 0xC0C0C0) && ((v ^ NumGet(p + wide, "UInt")) & 0xC0C0C0) && ((v ^ NumGet(p - up, "UInt")) & 0xE0E0E0) && ((v ^ NumGet(p + down, "UInt")) & 0xE0E0E0)
                    && Abs((v >> 8 & 255) - (NumGet(p + d + 1, "UChar"))) < 40 && Abs((v >> 8 & 255) - NumGet(p + in2 + 1, "UChar")) < 40 && Abs((v >> 16 & 255) - NumGet(p + in2 + 2, "UChar")) < 40 && Unlike(v, NumGet(p + d, "UInt")) < 46 && (t := this.Arrow(c, x + hop // 2, y, k))) {
                    t.x += xa, t.y += ya, t.top += ya, new := true
                    for o in out
                        new := new && Abs(o.x - t.x) + Abs(o.y - t.y) > 8
                    if new
                        out.Push(t)
                }
                x += hop, p += d
            }
            y += Max(2, Round(2.6 * k))
        }
        return out
    }
    ; Is this pixel in one of these arrows? 15 wide at the top, and two less in each of the 7 rows
    static Arrow(c, x, y, k) {
        v := c.Pixel(x, y)
        Row(y, &a, &b, mid) {
            a := b := Round(mid)
            if (y < 0 || y >= c.h || Unlike(c.Pixel(a, y), v) > 46)
                return 0
            while (a > 0 && mid - a < 12 * k && Unlike(c.Pixel(a - 1, y), v) <= 46)
                a--
            while (b < c.w - 1 && b - mid < 12 * k && Unlike(c.Pixel(b + 1, y), v) <= 46)
                b++
            return b - a + 1
        }
        w := Row(y, &a, &b, x)
        if (w < 4 * k || w > 18 * k)
            return 0
        mid := (a + b) / 2, top := y
        while (top > 0 && y - top < 9 * k && (n := Row(top - 1, &a, &b, mid)) && n < 18 * k)
            top--
        if (y - top > 7 * k)
            return 0
        w := Row(top, &a, &b, mid)
        ; the edge at the top can be half a pixel
        if (w < 13 * k && (n := Row(top + 1, &a, &b, mid)) > w)
            top++, w := n
        if (w < 10.5 * k || w > 17.5 * k)
            return 0
        mid := (a + b) / 2, was := w, good := 0
        loop 5 {
            n := Row(top + Round(A_Index * k), &a, &b, mid)
            if (n > was || n && Abs((a + b) / 2 - mid) > 1.2 * k + 0.5)
                return 0
            was := n, good += Abs(n - (w - A_Index * 2 * k)) <= 1.7 * k + 0.3
        }
        if (good < 5 || Row(top + Round(9 * k), &a, &b, mid) || Row(top - Round(5 * k), &a, &b, mid))
            return 0
        ; and there has to be writing above it, in the same color: many small pieces of it
        n := parts := 0, q := Round(top - 26 * k)
        if (q < 0)
            return 0
        while (q < top - 13 * k) {
            z := Max(0, Round(mid - 34 * k)), on := false
            while (z < Min(c.w, mid + 34 * k)) {
                hit := Unlike(c.Pixel(z, q), v) < 60, n += hit, parts += hit && !on, on := hit, z++
            }
            q += 2
        }
        return n >= 24 * k * k && parts >= 10 * k ? {x: mid, y: top + 7 * k, top: top, c: v, k: k, w: w / k} : 0
    }
    ; from where to where the writing over the arrow goes. Kept in t
    static Extent(t) {
        k := t.k, c := this.cap, far := Round(230 * k), xa := Max(0, Round(t.x) - far), ya := Max(0, Round(t.top - 29 * k)), mid := Round(t.x) - xa
        c.Grab(View, xa, ya, Min(View.w - xa, far * 2), Max(8, Round(t.top - 12 * k) - ya))
        Has(x) {
            n := 0, p := c.ptr + x * 4
            loop c.h
                n += Unlike(NumGet(p, "UInt"), t.c) < 62, p += c.stride
            return n
        }
        ends := []
        for way in [-1, 1] {
            x := last := mid, gap := 0
            while (x >= 0 && x < c.w && gap < 13 * k)
                gap := Has(x) ? 0 : gap + 1, last := gap ? last : x, x += way
            ends.Push(last + xa)
        }
        t.l := ends[1], t.r := ends[2]
        return t.r - t.l
    }
    ; Is this the name over the arrow? A long name is written smaller, so that it fits, and
    ; a mutation can stand in front of it
    static IsName(t, name) {
        wide := this.Extent(t) / t.k, one := Letters.Width(name, "BI", 1), size := (wide + 1.5) / one
        if (size < 9)
            return false
        ch := (t.c >> 16 & 255) > (t.c >> 8 & 255) ? 2 : 1, sizes := []
        ; the sizes go in steps, and 20 is the biggest. What it would be if nothing covers it, and
        ; what it is from here to there
        full := Min(20, Floor(209 / one / 0.97)), sizes.Push(full * 0.97)
        if (size < 20.4) {
            n := Min(20, Round(size / 0.97))
            for q in [n, n - 1, n + 1, full - 1]
                if (q <= 20 && q != full)
                    sizes.Push(q * 0.97)
        } else
            loop 4
                sizes.Push((full - A_Index) * 0.97)
        if ((fit := this.Written(t, name, sizes, ch)) < 0.62)
            return false
        if (size < 20.4 && Abs(size - full * 0.97) < 0.6)
            return true
        ; "White Shark" is also the end of another fish's name. Is it that one?
        for f in Book.List()
            if (StrLen(f.name) > StrLen(name) + 1 && SubStr(f.name, -StrLen(name) - 1) = " " name) {
                n := Min(20, Floor(209 / Letters.Width(f.name, "BI", 0.97)))
                if (this.Written(t, f.name, [n * 0.97, (n - 1) * 0.97], ch) > fit - 0.12)
                    return false
            }
        return true
    }
    ; how well the name fits, ending where the writing ends
    static Written(t, name, sizes, ch) {
        k := t.k, c := this.cap, xa := Max(0, Round(t.r - 330 * k)), ya := Max(0, Round(t.top - 42 * k)), top := 0
        c.Grab(View, xa, ya, Round(Min(View.w, t.r + 16 * k)) - xa, Round(t.top) - ya)
        for size in sizes {
            m := Letters.Make(name, "BI", Round(size * k, 2)), top := Max(top, Letters.Near(c, m, t.r - xa - m.wide + 0.5 * k, t.top - ya - 14.5 * k, ch, 3, 2).s)
            if (top > 0.75)
                break
        }
        return top
    }
    ; What it says, read by Windows. "" if it can't be read, and "-" if that's no fish
    static Read(t) {
        k := t.k, name := ""
        for l in ReadWords((t.x - 150 * k) / View.w, (t.top - 34 * k) / View.h, 300 * k / View.w, 30 * k / View.h, 3)
            if (StrLen(l.text) > 3) {
                best := 0.3, name := "-"
                for f in Book.List() {
                    n := StrLen(f.name)
                    if (n <= StrLen(l.text) + 2 && (g := EditGap(Plain(SubStr(l.text, -n)), Plain(f.name)) / n - n * 0.002) < best)
                        best := g, name := f.name
                }
                return name
            }
        return ""
    }
    ; In the color of a rarity? The names of people are pale yellow
    static FishColor(c) {
        static all := 0
        if !all {
            all := []
            for r in ["Trash", "Common", "Uncommon", "Unusual", "Rare", "Legendary", "Mythic", "Exotic", "Secret", "Divine Secret", "Apex", "Relic", "Limited"]
                all.Push(Book.Tint(r))
        }
        if (Unlike(c, 0xE8EA9B) < 40)
            return false
        for q in all
            if (Unlike(c, q) < 45)
                return true
        return false
    }
}

; ------------------------------------------------------------- the two pages ---
; ================================================================== tabbing out ====
; Roblox only takes clicks while it's the window in front, and there's just one mouse. But
; Windows can open a second desktop of your own account ("child session"), and that one has its
; own mouse and keyboard. Roblox and the macro run in there. This window shows only the part of
; it where Roblox is, so it looks like Roblox itself. Started as: "Fisch Macro.exe" /tabout
class TabOut {
    static title := "Roblox (Tab out)", g := 0, view := 0, cover := 0, rdp := 0, ax := 0, hidden := false, quiet := 0, up := false, bar := 46
        , whole := false, crop := 0, signed := 0, began := 0, asked := 0, tries := 0, seen := 0, last := "", state := "", sized := ""
    static Dir => A_ScriptDir "\problems\tab"
    static Log(text) {
        try DirCreate(A_ScriptDir "\problems")
        try FileAppend(FormatTime(, "MM-dd HH:mm:ss") "  " text "`r`n", A_ScriptDir "\problems\tabout.txt")
    }
    ; is this program itself in the second desktop?
    static Inside => DllCall("GetSystemMetrics", "int", 0x1000)
    static Allowed() {
        on := 0
        try DllCall("wtsapi32\WTSIsChildSessionsEnabled", "int*", &on)
        return on
    }
    ; the number of the second desktop, 0 if there's none
    static Id() {
        id := 0
        try DllCall("wtsapi32\WTSGetChildSessionId", "uint*", &id)
        return id = 0xFFFFFFFF ? 0 : id
    }
    ; the button in the macro's window
    static Start() {
        if this.Inside {
            SetStatus("You're in that window already")
            return
        }
        if Slot.Find() {
            Slot.Send(1)
            return
        }
        if (State != "stopped")
            StopMacro("Stopped")
        ; one account can only play in one place
        if (hwnd := FindRoblox()) {
            SetStatus("Closing Roblox here"), DrawWindow()
            try WinClose("ahk_id " hwnd)
            end := A_TickCount + 7000
            while (FindRoblox() && A_TickCount < end)
                Sleep 200
            if (hwnd := FindRoblox())
                try ProcessClose(WinGetPID("ahk_id " hwnd))
        }
        ; this window stays open, so the new one must not take its place
        DllCall("SetWindowTextW", "ptr", A_ScriptHwnd, "str", "Fisch Macro (hidden)")
        Run '"' A_ScriptFullPath '" /tabout'
        Slot.asked := A_TickCount, Ui.dirty := true
    }
    ; "Fisch Macro.exe" /allow: the one thing that needs the administrator question
    static Allow() {
        ok := false
        try ok := DllCall("wtsapi32\WTSEnableChildSessions", "int", 1)
        if ok
            try IniWrite(A_Now, IniFile, "Settings", "TabAllowed")
        this.Log("Allowing second desktops: " (ok ? "ok" : "failed, error " A_LastError))
        ExitApp !ok
    }
    static Open() {
        ; the next start of this program must not close this window
        DllCall("SetWindowTextW", "ptr", A_ScriptHwnd, "str", this.title " (hidden)")
        if (old := WinExist(this.title " ahk_class AutoHotkeyGUI")) {
            WinActivate("ahk_id " old)
            ExitApp
        }
        edition := "?"
        try edition := RegRead("HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion", "EditionID")
        this.Log("--- opening, version 23. Windows " A_OSVersion " " edition ", screen " A_ScreenWidth "x" A_ScreenHeight ", allowed " this.Allowed() ", 60 frames " Frames.On() ", restart needed " Before())
        if !this.Allowed() {
            if (MsgBox("Windows needs your OK once before Roblox can run in its own window.`n`nThis turns on a Windows feature called child sessions. Windows asks you for permission next.", this.title, "OKCancel") != "OK")
                ExitApp
            try RunWait '*RunAs "' A_ScriptFullPath '" /allow'
            catch
                this.Log("The administrator question was declined")
            if !this.Allowed() {
                this.Log("Still not allowed")
                MsgBox("Windows didn't turn it on" (InStr(edition, "Core") = 1 ? ". You have Windows Home, and that often can't do this" : "") ".", this.title)
                ExitApp
            }
        }
        try DirCreate(this.Dir)
        for f in ["do.txt", "do.tmp", "open.txt"]
            try FileDelete(this.Dir "\" f)
        try FileAppend(A_Now, this.Dir "\open.txt")
        Boot.Pause()
        this.Window()
        if (Key.Get(this.g.Hwnd) = -1) {
            ; the X in that box: then not at all
            this.FastOk(), Boot.Restore()
            ExitApp
        }
        if !this.Connect() {
            Boot.Restore()
            MsgBox("Couldn't open it. What happened is in problems\tabout.txt", this.title)
            ExitApp
        }
        this.began := A_TickCount, SetTimer(() => this.Watch(), 400)
        ; the PC has to stay awake, the screen may turn off
        DllCall("SetThreadExecutionState", "uint", 0x80000001)
    }
    ; ------------------------------------------------------------------ the window
    static Window() {
        w := Min(1280, Round(A_ScreenWidth * 0.8)), h := Round(w * (A_ScreenHeight - 71) / A_ScreenWidth)
        g := this.g := Gui("-DPIScale +Resize +MinSize640x400 +0x02000000", this.title), g.BackColor := "191B1F", g.MarginX := g.MarginY := 0
        g.SetFont("s11 cF1F4F1", "Segoe UI"), this.note := g.Add("Text", "x374 y13 w400 h24 +0x4000", "Opening")
        g.SetFont("s10", "Segoe UI")
        this.go := g.Add("Button", "x12 y7 w140 h32", "Start fishing"), this.go.OnEvent("Click", (*) => this.Go_())
        this.end_ := g.Add("Button", "x160 y7 w70 h32", "Stop"), this.end_.OnEvent("Click", (*) => (this.Tell("stop"), this.Touch()))
        this.menu := g.Add("Button", "x238 y7 w120 h32", "Macro menu"), this.menu.OnEvent("Click", (*) => this.Menu_())
        this.back := g.Add("Button", "x0 y7 w150 h32", "Back to the macro"), this.back.OnEvent("Click", (*) => this.whole ? this.Whole_(false) : this.ToMacro())
        this.go.Enabled := this.end_.Enabled := false
        v := this.view := Gui("-Caption -DPIScale +0x06000000 +Parent" g.Hwnd), v.BackColor := "000000", v.MarginX := v.MarginY := 0
        c := this.cover := Gui("-Caption -DPIScale +0x04000000 +Parent" v.Hwnd), c.BackColor := "191B1F"
        c.SetFont("s20 cF1F4F1", "Segoe UI Semibold"), this.big := c.Add("Text", "x0 y0 w400 h44 Center", "Opening Roblox")
        c.SetFont("s11 cAEB4BF", "Segoe UI"), this.small := c.Add("Text", "x0 y0 w400 h60 Center", "This can take half a minute.")
        g.OnEvent("Close", (*) => (this.Close(), 1)), g.OnEvent("Size", (g, mm, w, h) => mm = -1 ? 0 : this.Layout(w, h))
        A_IconTip := this.title, A_TrayMenu.Delete(), A_IconHidden := false
        A_TrayMenu.Add("Show", (*) => this.Show()), A_TrayMenu.Add("Hide", (*) => this.Hide()), A_TrayMenu.Add("Show the whole desktop", (*) => this.Whole_(!this.whole)), A_TrayMenu.Add("The macro in there", (*) => this.Tell("macro")), A_TrayMenu.Add("Fast picture (from the next time)", (*) => this.Fast_())
        A_TrayMenu.Add("Forget the saved password", (*) => Key.Forget())
        if (IniRead(IniFile, "Settings", "TabFast", "0") != "0")
            A_TrayMenu.Check("Fast picture (from the next time)")
        A_TrayMenu.Add("Close", (*) => this.Close()), A_TrayMenu.Default := "Show"
        g.Show("w" w " h" h + this.bar), v.Show("NA x0 y" this.bar), c.Show("NA x0 y0"), this.Layout(w, h + this.bar)
        ; the card in the macro's window: 1 show, 2 hide, 3 close
        OnMessage(0x5F0, (wp, lp, m, hwnd) => hwnd = g.Hwnd ? (SetTimer(() => wp = 1 ? this.Show() : wp = 2 ? this.Hide() : this.Close(), -10), 1) : "")
        OnMessage(0x112, (wp, lp, m, hwnd) => hwnd = g.Hwnd && (wp & 0xFFF0) = 0xF020 ? (this.Hide(), 0) : "")
        OnMessage(0x5, (wp, lp, m, hwnd) => hwnd = g.Hwnd && wp = 1 ? SetTimer(() => this.Hide(), -10) : "")
        OnMessage(0x6, (wp, lp, m, hwnd) => hwnd = g.Hwnd && (wp & 0xFFFF) && this.hidden && A_TickCount - this.quiet > 700 ? SetTimer(() => this.Show(), -10) : "")
    }
    ; Where in the window is what? Of the second desktop only the part with Roblox is in sight: the
    ; rest is outside of the edges
    static Layout(w := 0, h := 0) {
        if !w
            this.g.GetClientPos(, , &w, &h)
        if (w < 200 || h < 200)
            return
        this.w := w, this.h := h
        this.back.Text := this.whole ? "Back to Roblox" : "Back to the macro", this.note.Move(374, , Max(40, w - 374 - 174)), this.back.Move(w - 162)
        h -= this.bar, sw := A_ScreenWidth, sh := A_ScreenHeight
        r := this.crop && !this.whole ? this.crop : {x: 0, y: this.whole ? 0 : 23, w: sw, h: this.whole ? sh : sh - 71}
        k := Min(w / r.w, h / r.h), vw := Round(r.w * k), vh := Round(r.h * k)
        this.view.Move((w - vw) // 2, this.bar + (h - vh) // 2, vw, vh)
        if this.ax
            this.ax.Move(-Round(r.x * k), -Round(r.y * k), Round(sw * k), Round(sh * k))
        this.cover.Move(0, 0, vw, vh), this.big.Move(0, vh // 2 - 60, vw), this.small.Move(20, vh // 2 - 6, vw - 40)
    }
    static Cover_(on, big := "", small := "") {
        if on {
            if (big != "" && this.big.Text != big)
                this.big.Text := big
            if (small != "" && this.small.Text != small)
                this.small.Text := small
            this.cover.Show("NA"), DllCall("SetWindowPos", "ptr", this.cover.Hwnd, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x13)
        } else
            this.cover.Hide()
        this.covered := on
    }
    static covered := true, asked2 := -99999
    ; all of the second desktop, for when something in there needs you
    static Whole_(on, why := "") {
        if (on != this.whole)
            this.whole := on, this.Tell(on ? "desktop" : "roblox"), A_TrayMenu.%on ? "Check" : "Uncheck"%("Show the whole desktop"), this.Layout()
        if on
            this.Cover_(false)
        if (why != "")
            this.Note_(why)
    }
    static Note_(text) {
        if (text != this.last)
            this.last := text, this.note.Value := text
    }
    ; A minimized window stops the picture in there, and then the macro sees nothing. So it only
    ; moves out of sight
    static Hide(tell := true) {
        this.hidden := true, this.quiet := A_TickCount, hwnd := this.g.Hwnd
        if (WinGetMinMax("ahk_id " hwnd) = -1)
            DllCall("ShowWindow", "ptr", hwnd, "int", 4)
        if (WinGetMinMax("ahk_id " hwnd) = 1)
            this.big_ := true, DllCall("ShowWindow", "ptr", hwnd, "int", 4)
        DllCall("SetWindowPos", "ptr", hwnd, "ptr", 1, "int", SysGet(76) + SysGet(78) + 200, "int", SysGet(77), "int", 0, "int", 0, "uint", 0x11)
        if !tell
            return
        try WinActivate("ahk_class Shell_TrayWnd")
        TrayTip("Still running. Open it again on the Tab out page or next to the clock", "Roblox", "Mute")
    }
    static big_ := false, first := 0
    ; out of sight with this one, and the macro's own window to the front. The game goes on
    static ToMacro() {
        this.Hide(false)
        if (hwnd := DllCall("FindWindowW", "str", "AutoHotkeyGUI", "str", "Fisch Macro", "ptr")) {
            DllCall("ShowWindow", "ptr", hwnd, "int", 9)
            try WinActivate("ahk_id " hwnd)
        } else
            Run '"' A_ScriptFullPath '"'
    }
    static Main() => DllCall("FindWindowW", "str", "AutoHotkeyGUI", "str", "Fisch Macro", "ptr")
    ; The macro's own window on top of this one, with all its pages. What you start there runs in here
    static Menu_() {
        if !(hwnd := this.Main()) {
            Run '"' A_ScriptFullPath '"'
            return
        }
        DllCall("AllowSetForegroundWindow", "uint", -1)
        DllCall("PostMessageW", "ptr", hwnd, "uint", 0x5F1, "ptr", 1, "ptr", 0)
        if DllCall("IsIconic", "ptr", hwnd)
            DllCall("ShowWindow", "ptr", hwnd, "int", 9)
        try WinActivate("ahk_id " hwnd)
    }
    ; Start does what the page in the macro's window is about. That window also knows if something
    ; still has to be chosen first
    static Go_() {
        if (this.state = "run" || this.state = "paused")
            this.Tell(this.state = "run" ? "pause" : "start")
        else if (hwnd := this.Main()) {
            DllCall("AllowSetForegroundWindow", "uint", -1)
            DllCall("PostMessageW", "ptr", hwnd, "uint", 0x5F1, "ptr", 2, "ptr", 0)
            return
        } else
            this.Tell("start fish")
        this.Touch()
    }
    static Next() {
        if this.Main()
            try return JobName(Trim(FileRead(this.Dir "\job.txt"), " `r`n"))
        return "fishing"
    }
    ; after a button the keys go to the game again
    static Touch() {
        try this.ax.Focus()
    }
    static Show() {
        this.hidden := false
        this.g.Show("xCenter yCenter")
        if this.big_
            this.big_ := false, WinMaximize("ahk_id " this.g.Hwnd)
    }
    static Close() {
        if (MsgBox("Close this Roblox? The macro in it stops too.", this.title, "YesNo") != "Yes")
            return
        this.closing := true
        try FileDelete(this.Dir "\open.txt")
        if (id := this.Id())
            this.Log("Signing out desktop " id ": " DllCall("wtsapi32\WTSLogoffSession", "ptr", 0, "uint", id, "int", 0))
        this.up := false, this.FastOk(), Boot.Restore()
        try FileDelete(this.Dir "\here.txt")
        try this.rdp.Disconnect()
        try this.Tasks().DeleteTask(this.task, 0)
        ExitApp
    }
    ; ------------------------------------------------------------------ what's going on in there
    static Tell(what) {
        try {
            DirCreate(this.Dir), f := FileOpen(this.Dir "\do.tmp", "w"), f.Write(what "`n"), f.Close()
            FileMove(this.Dir "\do.tmp", this.Dir "\do.txt", 1)
        } catch as e
            this.Log("Tell " what ": " e.Message)
    }
    ; the macro in there writes down how it's doing: time|state|text|x|y|w|h of Roblox
    static Read() {
        try {
            v := StrSplit(FileRead(this.Dir "\here.txt", "UTF-8"), "|")
            if (v.Length >= 8 && v[8] = this.Id() && DateDiff(A_NowUTC, v[1], "Seconds") < 45)
                return {state: v[2], text: v[3], x: Number(v[4]), y: Number(v[5]), w: Number(v[6]), h: Number(v[7]), more: v.Length > 9 ? v[9] : "", job: v.Length > 10 ? v[10] : ""}
        }
        return 0
    }
    static closing := false, once := false, tried := 0, resume := ""
    ; what the macro in there was doing when it wrote something down for the last time
    static Was() {
        try {
            v := StrSplit(FileRead(this.Dir "\here.txt", "UTF-8"), "|")
            if (v.Length > 10 && v[2] = "run" && DateDiff(A_NowUTC, v[1], "Seconds") < 900)
                return v[10] = "roll" || v[10] = "wish" ? "" : v[10]
        }
        return ""
    }
    ; Windows can drop the connection. What runs in there goes on, it only can't be seen, so connect again
    static Again() {
        if (this.closing || this.up)
            return
        this.tried++, this.Log("Connecting again, try " this.tried)
        try {
            if Key.Saved() && Key.Get(this.g.Hwnd) = 1
                this.rdp.UserName := Key.user, this.rdp.Domain := Key.domain, this.rdp.AdvancedSettings9.ClearTextPassword := Key.pass
            Key.Wipe()
            this.rdp.Connect(), this.up := true, this.began := A_TickCount
        } catch as e {
            this.Log("Again: " e.Message)
            if (this.tried < 40)
                SetTimer(() => this.Again(), -Min(60000, 6000 * this.tried))
        }
    }
    static Watch() {
        if this.closing
            return
        if !this.signed {
            ; no sign-in after all that time? Then Windows may be asking something
            if (this.up && A_TickCount - this.began > 40000 && !this.whole)
                this.Whole_(true, "Does Windows ask for a password? Type it only into that Windows box")
            return
        }
        now := A_TickCount, r := this.Read()
        if !r {
            if (!this.seen && !this.asked && this.resume = "")
                this.resume := this.Was()
            if (this.seen && now - this.seen > 6000 && this.state != "gone")
                this.state := "gone", this.asked := 0, this.tries := 0, this.seen := 0, this.resume := this.Was(), this.Log("The macro in there is gone. Starting it again" (this.resume = "" ? "" : ", and going on with " this.resume))
            if (!this.asked || now - this.asked > 14000 && this.tries < 4)
                this.asked := now, this.tries++, this.Begin()
            else if (this.tries >= 4 && now - this.asked > 14000 && !this.whole)
                this.Log("It didn't start in there"), this.Whole_(true, "Open Fisch Macro from the desktop in here, then it goes on by itself")
            return
        }
        if !this.seen
            this.Log("The macro in there is running"), this.Whole_(false)
        this.seen := now, this.tries := 0, this.asked := now
        if (r.w > 300 && r.h > 200) {
            if (!this.crop || this.crop.x != r.x || this.crop.y != r.y || this.crop.w != r.w || this.crop.h != r.h)
                this.FastOk(), this.crop := r, this.Log("Roblox is at " r.x "," r.y " " r.w "x" r.h), this.Layout()
            if (this.covered && !this.whole)
                this.Cover_(false)
        } else if (!this.whole)
            this.Cover_(true, "Opening Roblox", r.text)
        if (this.state != r.state)
            this.state := r.state
        this.go.Enabled := this.end_.Enabled := r.w > 300
        if (this.go.Text != (q := r.state = "run" ? "Pause" : r.state = "paused" ? "Resume" : "Start " this.Next()))
            this.go.Text := q
        ; it broke down in the middle of its work? Then on with it
        if (this.resume != "" && r.state = "stopped" && r.w > 300) {
            if (now - this.asked2 > 20000)
                this.asked2 := now, this.Tell("again " this.resume)
        } else if (r.state = "run")
            this.resume := ""
        this.Note_(r.state = "stopped" && r.text = "Ready" ? "Go to your spot, then press Start" : r.text (r.more = "" ? "" : ", " r.more))
        ; Windows has opened everything that starts by itself by now
        if (this.first := this.first ? this.first : now) && now - this.first > 900000
            Boot.Restore()
    }
    ; ------------------------------------------------------------------ starting this program in there
    static task := "Fisch Macro Tab out"
    static Tasks() => (t := ComObject("Schedule.Service"), t.Connect(), t.GetFolder("\"))
    static Begin() {
        id := this.Id(), ok := false
        ; the Windows Task Scheduler can start a program on a certain desktop of yours
        if (this.tries != 3 && id)
            try {
                s := ComObject("Schedule.Service"), s.Connect(), d := s.NewTask(0), o := d.Settings
                o.AllowDemandStart := true, o.DisallowStartIfOnBatteries := false, o.StopIfGoingOnBatteries := false, o.ExecutionTimeLimit := "PT0S", o.Priority := 4, o.MultipleInstances := 0
                d.Principal.LogonType := 3, a := d.Actions.Create(0), a.Path := A_ScriptFullPath, a.Arguments := "/inside", a.WorkingDirectory := A_ScriptDir
                t := s.GetFolder("\").RegisterTaskDefinition(this.task, d, 6, , , 3), t.RunEx(ComValue(1, 0), 4, id, this.tries = 2 ? A_ComputerName "\" A_UserName : ComValue(8, 0)), ok := true
                this.Log("Starting the macro on desktop " id)
            } catch as e
                this.Log("Task Scheduler: " StrReplace(e.Message, "`n", " "))
        ; else by typing it there: Windows key + R, the name of this program, Enter
        if (!ok && this.up)
            this.Type()
    }
    static Type() {
        try {
            k := ComObjQuery(this.rdp, "{2F079C4C-87B2-4AFD-97AB-20CDB43038AE}")
            Press(list) {
                n := list.Length, ups := Buffer(2 * n, 0), keys := Buffer(4 * n, 0)
                for i, q in list
                    NumPut("short", q[2] ? -1 : 0, ups, 2 * i - 2), NumPut("uint", 1 | q[1] << 16 | (q[2] ? 0xC0000000 : 0), keys, 4 * i - 4)
                ComCall(14, k, "int", n, "ptr", ups, "ptr", keys), Sleep(25)
            }
            Press([[0x15B, 0], [0x13, 0], [0x13, 1], [0x15B, 1]]), Sleep(1500)
            for ch in StrSplit('"' A_ScriptFullPath '" /inside') {
                v := DllCall("VkKeyScanW", "ushort", Ord(ch), "short"), sc := DllCall("MapVirtualKeyW", "uint", v & 255, "uint", 0), m := v >> 8 & 7, list := []
                for q in [[1, 0x2A], [2, 0x1D], [4, 0x38]]
                    if (m & q[1])
                        list.Push([q[2], 0])
                list.Push([sc, 0], [sc, 1])
                for q in [[4, 0x38], [2, 0x1D], [1, 0x2A]]
                    if (m & q[1])
                        list.Push([q[2], 1])
                Press(list)
            }
            Press([[0x1C, 0], [0x1C, 1]]), this.Log("Typed the start into desktop " this.Id())
        } catch as e
            this.Log("Typing: " e.Message)
    }
    ; ------------------------------------------------------------------ the connection
    ; the Remote Desktop control that every Windows has. The newest one that's there
    static Control() {
        for id in ["{A0C63C30-F08D-4AB4-907C-34905D770C7D}", "{8B918B82-7985-4C24-89DF-C33AD2BBFBCD}", "{A3BC03A0-041D-42E3-AD22-882B7865C9C5}", "MsTscAx.MsTscAx"] {
            try ComObject(id)
            catch
                continue
            try {
                this.ax := this.view.Add("ActiveX", "x0 y0 w1280 h720 +0x04000000", id)
                this.Log("Control " id)
                return this.ax.Value
            } catch as e
                this.Log("Control " id ": " e.Message)
        }
        return 0
    }
    static Connect() {
        if !(this.rdp := r := this.Control()) {
            this.Log("No Remote Desktop control")
            return false
        }
        this.Layout(), this.Cover_(true)
        ComObjConnect(r, TabOutEvents)
        try {
            r.Server := "localhost", r.DesktopWidth := A_ScreenWidth, r.DesktopHeight := A_ScreenHeight, r.ColorDepth := 32
        } catch as e {
            this.Log("Settings: " e.Message)
            return false
        }
        for name in ["AdvancedSettings9", "AdvancedSettings8", "AdvancedSettings7"] {
            try a := r.%name%
            catch
                continue
            break
        }
        if IsSet(a)
            ; no sound from there, and the picture as big as this window
            for k, v in Map("SmartSizing", true, "EnableCredSspSupport", true, "AuthenticationLevel", 0, "AudioRedirectionMode", 2, "GrabFocusOnConnect", false, "allowBackgroundInput", 1)
                try a.%k% := v
                catch as e
                    this.Log("Setting " k ": " e.Message)
        if !this.Child(r)
            return false
        if (Key.user != "" && IsSet(a)) {
            try {
                r.UserName := Key.user, r.Domain := Key.domain, a.ClearTextPassword := Key.pass, this.Log("With the saved sign-in")
            } catch
                this.Log("Couldn't hand over the sign-in")
            Key.Wipe()
        }
        try ComCall(45, ComObjQuery(r, "{F50FA8AA-1C7D-4F59-B15C-A90CACAE1FCB}"), "short", -1)
        catch as e
            this.Log("Remember: " e.Message)
        try r.Connect()
        catch as e {
            this.Log("Connect: " e.Message)
            return false
        }
        this.up := true, this.Log("Connecting")
        return true
    }
    ; "connect to my own second desktop, not to another computer"
    static Child(r) {
        try {
            this.Prop(r, "ConnectToChildSession", true)
        } catch as e {
            this.Log("ConnectToChildSession: " e.Message)
            return false
        }
        ; The picture goes straight from one session to the other through the graphics card. If it
        ; didn't get as far as Roblox with that the last time, then without
        fast := IniRead(IniFile, "Settings", "TabFast", "0")
        if (fast = "try")
            fast := "0", this.Log("The fast picture didn't work last time, so without it"), IniWrite("0", IniFile, "Settings", "TabFast")
        if (this.fast := fast = "1") {
            for name in ["EnableHardwareMode", "EnableFrameBufferRedirection"]
                try this.Prop(r, name, true), this.Log(name " on")
                catch as e
                    this.Log(name ": " e.Message)
            try IniWrite("try", IniFile, "Settings", "TabFast")
        }
        return true
    }
    static fast := false
    ; the entry in the tray menu, for a picture that's black or in the wrong size
    static Fast_() {
        off := IniRead(IniFile, "Settings", "TabFast", "0") != "0", this.fast := false
        IniWrite(off ? "0" : "1", IniFile, "Settings", "TabFast"), A_TrayMenu.%off ? "Uncheck" : "Check"%("Fast picture (from the next time)")
    }
    static Prop(r, key, on) {
        ext := ComObjQuery(r, "{302D8188-0052-4807-806A-362B628F9AC5}"), v := Buffer(24, 0), NumPut("ushort", 11, v), NumPut("short", on ? -1 : 0, v, 8)
        name := DllCall("oleaut32\SysAllocString", "str", key, "ptr")
        try
            ComCall(3, ext, "ptr", name, "ptr", v)
        finally
            DllCall("oleaut32\SysFreeString", "ptr", name)
    }
    ; it got as far as Roblox, or it was closed on purpose: that's no reason to do without
    static FastOk() {
        if this.fast
            try IniWrite("1", IniFile, "Settings", "TabFast")
    }
}
class TabOutEvents {
    static OnConnected(*) => TabOut.Log("Connected")
    static OnLoginComplete(*) {
        TabOut.once := true, TabOut.tried := 0
        TabOut.Log("Signed in"), TabOut.signed := A_TickCount, TabOut.Note_("Starting")
        if TabOut.whole
            TabOut.Whole_(false), TabOut.Cover_(true)
    }
    static OnLogonError(code, *) => TabOut.Log("Sign-in problem " code)
    static OnFatalError(code, *) => TabOut.Log("Fatal error " code)
    static OnWarning(code, *) => TabOut.Log("Warning " code)
    static OnDisconnected(why, *) {
        more := 0, text := ""
        try more := TabOut.rdp.ExtendedDisconnectReason
        try text := TabOut.rdp.GetErrorDescription(why, more)
        TabOut.Log("Disconnected " why "/" more " " text), TabOut.up := false, TabOut.signed := 0
        if TabOut.closing
            return
        if (TabOut.once && TabOut.tried < 40) {
            TabOut.Cover_(true, "Connecting again", "Fisch goes on in the meantime"), SetTimer(() => TabOut.Again(), -Min(60000, 5000 * (TabOut.tried + 1)))
            return
        }
        TabOut.Cover_(true, "It got disconnected", text " (" why "/" more ")"), Boot.Restore()
        if TabOut.hidden
            TabOut.Show()
    }
}
; The macro itself, when it runs in that window. It keeps the desktop around Roblox out of sight,
; opens Fisch, and tells the window outside how it's doing
class TabIn {
    static on := false, opened := false, desktop := false, sized := 0, told := 0, line := "", id := 0, sizedAt := 0, seen := 0, again := 0, fresh := false
    static Begin() {
        if !TabOut.Inside || !DirExist(TabOut.Dir)
            return
        DllCall("ProcessIdToSessionId", "uint", ProcessExist(), "uint*", &id := 0)
        this.id := id, this.on := true, this.opened := FindRoblox() != 0
        TabOut.Log("The macro started on desktop " id)
        try Ui.g.Hide()
        try FileDelete(TabOut.Dir "\do.txt")
        SetTimer(() => SetTimer(() => this.Safe(), 250), -700)
    }
    static Safe() {
        static bad := ""
        try
            this.Tick()
        catch as e {
            if (bad != e.Message)
                bad := e.Message, TabOut.Log("In there: " e.Message " (line " e.Line ")")
        }
    }
    static Tick() {
        ; never in the middle of a cast or a fight
        if (Busy && A_TickCount - this.told < 20000)
            return
        if FileExist(f := TabOut.Dir "\do.txt") {
            what := ""
            try what := Trim(FileRead(f), " `r`n"), FileDelete(f)
            this.Do(what)
        }
        this.Shell(this.desktop)
        hwnd := FindRoblox()
        ; It was there, and now it's gone, without a reason? Then open it again
        if hwnd
            this.seen := A_TickCount
        else if (this.seen && !Lost && State != "run" && A_TickCount - this.seen > 6000 && this.again < 4)
            this.seen := 0, this.again++, this.opened := false, this.sized := 0, AddLog("Roblox closed in there. Opening it again")
        if (!hwnd && !this.opened && !Lost) {
            this.opened := this.fresh := true, AddLog("Opening Fisch in its own window"), SetTimer(() => OpenGame(), -10)
        }
        if (hwnd && hwnd != this.sized && State = "stopped") {
            ; Roblox opens small and gets bigger in the beginning, so look a few times
            if (WinGetMinMax("ahk_id " hwnd) != 1)
                try WinMaximize("ahk_id " hwnd)
            this.sizedAt := this.sizedAt ? this.sizedAt : A_TickCount
            if (A_TickCount - this.sizedAt > 15000)
                this.sized := hwnd, this.sizedAt := 0
        }
        x := y := w := h := 0
        if hwnd
            try WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
        text := StrReplace(StrReplace(hwnd || Lost ? Status : "Fisch is opening. If Roblox asks you to log in, do that in here", "|", "/"), "`n", " ")
        more := State = "stopped" ? "" : Job = "wish" ? (Altar.used ? Altar.Relics_(Altar.used) " used" : "") : Job = "roll" ? (Roll.tries ? Roll.tries (Roll.tries = 1 ? " try" : " tries") ", C$" Commas(Roll.paid) : "") : Stats.caught " caught" (Stats.level ? ", level " Stats.level : "")
        line := State "|" text "|" x "|" y "|" w "|" h "|" this.id "|" more "|" Job "|"
        if (line = this.line && A_TickCount - this.told < 5000)
            return
        this.line := line, this.told := A_TickCount
        try {
            DirCreate(TabOut.Dir), f := FileOpen(TabOut.Dir "\here.tmp", "w", "UTF-8-RAW"), f.Write(A_NowUTC "|" line), f.Close()
            FileMove(TabOut.Dir "\here.tmp", TabOut.Dir "\here.txt", 1)
        }
    }
    static Do(what) {
        global Lost
        ; something else than what it's doing now
        if (SubStr(what, 1, 6) = "switch") {
            if (State != "stopped")
                StopMacro("Stopped")
            what := "start" SubStr(what, 7)
        }
        if (SubStr(what, 1, 5) = "start" && State != "run") {
            this.Tuck()
            ; with the settings from the window outside
            if (State = "stopped")
                LoadSettings()
            StartMacro(Trim(SubStr(what, 6)))
        } else if (SubStr(what, 1, 5) = "again" && State = "stopped") {
            ; it broke down in the middle of its work. Your spot is where it was before, not where you
            ; stand now. And with a new Roblox: wait until it has loaded, then go back there
            this.Tuck(), LoadSettings(), StartMacro(Trim(SubStr(what, 6)))
            if (State = "run") {
                Trip.noted := true, AddLog("Going on after a breakdown")
                if this.fresh
                    Lost := {why: "", code: "", at: A_TickCount, working: false}
            }
        } else if (what = "stop")
            StopMacro("Stopped")
        else if (what = "pause" && State = "run")
            PauseMacro()
        else if (what = "desktop" || what = "roblox")
            this.desktop := what = "desktop"
        else if (what = "macro") {
            if DllCall("IsWindowVisible", "ptr", Ui.g.Hwnd)
                this.Tuck()
            else
                Ui.g.Show(), Ui.dirty := true
        }
    }
    ; A game that hangs, or that only shows a small error window, never comes back by itself. So
    ; after a while it's closed, and then it's opened again like after a crash
    static Dead() {
        static since := 0, why := ""
        if (State != "run" || Lost || !(hwnd := FindRoblox()) || !TabIn.on && !WinActive("ahk_id " hwnd)) {
            since := 0
            return
        }
        try WinGetClientPos(, , &w, &h, "ahk_id " hwnd)
        catch
            return
        now := DllCall("IsHungAppWindow", "ptr", hwnd) ? "hangs" : TabIn.on && WinGetMinMax("ahk_id " hwnd) != -1 && (w < 500 || h < 350) ? "shows an error" : ""
        if (now = "" || now != why)
            since := A_TickCount, why := now
        else if (A_TickCount - since > 45000) {
            since := 0, AddLog("Roblox " now ". Closing it, then opening it again")
            try ProcessClose(WinGetPID("ahk_id " hwnd))
        }
    }
    ; the macro's own window goes away, and Roblox is in front again
    static Tuck() {
        try Ui.g.Hide()
        if (hwnd := FindRoblox())
            try WinActivate("ahk_id " hwnd)
    }
    static back := 0, backOn := false
    static Shell(show) {
        ; behind Roblox is one dark sheet, so there's no desktop to be seen when Roblox closes
        if !this.back {
            b := this.back := Gui("-Caption -DPIScale +ToolWindow +E0x08000000", "Backdrop"), b.BackColor := "191B1F"
            b.SetFont("s26 cF1F4F1", "Segoe UI Semibold"), b.Add("Text", "x0 y" Round(A_ScreenHeight * 0.44) " w" A_ScreenWidth " Center", "Opening Roblox")
        }
        if (this.backOn = show) {
            this.backOn := !show
            if show
                this.back.Hide()
            else
                this.back.Show("NA x0 y0 w" A_ScreenWidth " h" A_ScreenHeight)
        }
        if this.backOn
            DllCall("SetWindowPos", "ptr", this.back.Hwnd, "ptr", 1, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x13)
        for name in ["Shell_TrayWnd", "Shell_SecondaryTrayWnd"]
            if ((h := DllCall("FindWindowW", "str", name, "ptr", 0, "ptr")) && !!DllCall("IsWindowVisible", "ptr", h) != show)
                DllCall("ShowWindowAsync", "ptr", h, "int", show ? 8 : 0)
    }
}
; The macro's own window, while Roblox plays in the other one: F1, F2, F3 and the buttons work for
; that Roblox, and the Tab out page shows a live picture of it
class Slot {
    static had := 0, reopened := 0, hwnd := 0, at := 0, asked := 0, now := 0, thumb := 0, from := 0, last := "", page := "", saidAt := -99999
    ; a button in the other window: 1 the menu, 2 start
    static Asked_(n) {
        if (n = 2) {
            StartMacro()
            return
        }
        if (Ui.page = "Tab out")
            OpenPage("Fishing")
        this.Front()
    }
    ; The macro's window on top of everything, also when Windows doesn't let it take the front
    static Front() {
        hwnd := Ui.g.Hwnd
        if (WinGetMinMax("ahk_id " hwnd) = -1)
            Ui.g.Restore()
        Ui.g.Show()
        for after in [-1, -2]
            DllCall("SetWindowPos", "ptr", hwnd, "ptr", after, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x43)
        try WinActivate("ahk_id " hwnd)
        Ui.dirty := true
    }
    ; it's busy with something, and this page is about something else
    static Other() => (r := this.now) && (r.state = "run" || r.state = "paused") && r.w > 300 && JobPage() && r.job != "" && r.job != JobHere()
    static Switch_() {
        if Chosen(JobHere())
            TabOut.Tell("switch " JobHere())
    }
    static Find() {
        if (A_TickCount - this.at < 300 && (!this.hwnd || DllCall("IsWindow", "ptr", this.hwnd)))
            return this.hwnd
        this.at := A_TickCount
        return this.hwnd := TabIn.on ? 0 : DllCall("FindWindowW", "str", "AutoHotkeyGUI", "str", TabOut.title, "ptr")
    }
    static Send(n) => (h := this.Find()) ? DllCall("PostMessageW", "ptr", h, "uint", 0x5F0, "ptr", n, "ptr", 0) : 0
    static Hidden => (h := this.Find()) && (WinGetPos(&x, , , , h), x >= SysGet(76) + SysGet(78))
    ; true: it was for the other window, so there's nothing to do here
    static Do(what) {
        if (TabIn.on || !this.Find())
            return false
        r := this.now
        if (what = "pause" && r && r.state = "paused")
            what := "start"
        TabOut.Tell(what = "start" && !(r && r.state = "paused") ? "start " JobHere() : what)
        return true
    }
    static Tick() {
        if TabIn.on
            return
        on := this.Find(), this.now := on ? this.Read() : 0, r := this.now
        if on
            this.asked := 0, this.had := A_TickCount
        else if (this.had && A_TickCount - this.had > 15000 && this.reopened < 12) {
            this.had := 0
            if FileExist(TabOut.Dir "\open.txt") {
                this.reopened++, AddLog("The Roblox window broke down. Opening it again")
                DllCall("SetWindowTextW", "ptr", A_ScriptHwnd, "str", "Fisch Macro (hidden)")
                Run '"' A_ScriptFullPath '" /tabout'
                this.asked := A_TickCount, this.had := A_TickCount + 20000
            }
        }
        if (on && this.page != (j := JobHere()))
            try FileOpen(TabOut.Dir "\job.txt", "w").Write(j), this.page := j
        line := on "|" (r ? r.job "|" r.state "|" r.text "|" r.more "|" r.w : "") "|" (on && this.Hidden)
        if (line != this.last)
            this.last := line, Ui.dirty := true
        this.Picture(on)
    }
    static Read() {
        try {
            v := StrSplit(FileRead(TabOut.Dir "\here.txt", "UTF-8"), "|")
            if (v.Length >= 9 && DateDiff(A_NowUTC, v[1], "Seconds") < 45)
                return {state: v[2], text: v[3], w: Number(v[6]), more: v[9], job: v.Length > 10 ? v[10] : ""}
        }
        return 0
    }
    ; Windows itself can show a live picture of one window in another one
    static Picture(on) {
        want := on && Ui.page = "Tab out" && WinGetMinMax(Ui.g.Hwnd) != -1
        if (this.thumb && (!want || this.from != on))
            DllCall("dwmapi\DwmUnregisterThumbnail", "ptr", this.thumb), this.thumb := 0
        if !want
            return
        if !this.thumb {
            if DllCall("dwmapi\DwmRegisterThumbnail", "ptr", Ui.g.Hwnd, "ptr", on, "ptr*", &id := 0)
                return
            this.thumb := id, this.from := on
        }
        rc := Buffer(16, 0), DllCall("GetClientRect", "ptr", on, "ptr", rc), sw := NumGet(rc, 8, "int"), sh := NumGet(rc, 12, "int"), top := TabOut.bar
        if (sw < 50 || sh - top < 50)
            return
        ; (without the buttons above the game)
        k := Ui.k, w := 400, h := Min(214, Round(w * (sh - top) / sw)), x := Ui.side + 28, y := 72 + (214 - h) // 2, p := Buffer(48, 0)
        NumPut("uint", 1 | 2 | 8 | 16, "int", Round(x * k), "int", Round(y * k), "int", Round((x + w) * k), "int", Round((y + h) * k), "int", 0, "int", top, "int", sw, "int", sh, p), NumPut("uchar", 255, p, 36), NumPut("int", 1, "int", 1, p, 40)
        DllCall("dwmapi\DwmUpdateThumbnailProperties", "ptr", this.thumb, "ptr", p)
    }
}
; Did you sign in to Windows before second desktops were allowed? Until the next sign-in, Windows
; asks for the password every time
Before() {
    try {
        on := IniRead(IniFile, "Settings", "TabAllowed", "")
        ; version 14 and 15 only wrote it in their log
        if (on = "" && RegExMatch(FileRead(A_ScriptDir "\problems\tabout.txt"), "(\d\d)-(\d\d) (\d\d):(\d\d):(\d\d)  Allowing second desktops: ok", &m))
            on := (A_Year - (m[1] > A_Mon)) m[1] m[2] m[3] m[4] m[5]
        also := IniRead(IniFile, "Settings", "TabSmooth", "")
        if (also != "" && (on = "" || also > on))
            on := also
        if (on = "" || !DllCall("wtsapi32\WTSQuerySessionInformationW", "ptr", 0, "uint", -1, "int", 24, "ptr*", &p := 0, "uint*", &n := 0))
            return false
        t := n >= 216 ? NumGet(p, 200, "int64") : 0, DllCall("wtsapi32\WTSFreeMemory", "ptr", p)
        if (t <= 0)
            return false
        utc := DateAdd("16010101000000", t // 10000000, "Seconds"), here := DateAdd(utc, DateDiff(A_Now, A_NowUTC, "Seconds"), "Seconds")
        return DateDiff(here, on, "Seconds") < 0
    }
    return false
}
; Windows wants your account's password for the second desktop. So that it's only once: it's typed
; into the box of Windows, and kept by Windows (Credential Manager), encrypted for your Windows
; account on this PC. It's never in the log, the settings or anywhere else
class Key {
    static target := "Fisch Macro/Tab out", user := "", domain := "", pass := ""
    static Wipe() => (this.user := this.domain := this.pass := "")
    static Saved() {
        if !DllCall("advapi32\CredReadW", "str", this.target, "uint", 1, "uint", 0, "ptr*", &p := 0)
            return false
        DllCall("advapi32\CredFree", "ptr", p)
        return true
    }
    static Forget() {
        ok := DllCall("advapi32\CredDeleteW", "str", this.target, "uint", 1, "uint", 0), TabOut.Log("Forgot the saved sign-in: " ok)
        Ui.dirty := true
    }
    static Split(name, pass) {
        i := InStr(name, "\"), this.domain := i ? SubStr(name, 1, i - 1) : InStr(name, "@") ? "MicrosoftAccount" : A_ComputerName
        this.user := i ? SubStr(name, i + 1) : name, this.pass := pass
    }
    ; 1 there's a sign-in, 0 leave it to Windows, -1 cancelled
    static Get(owner) {
        if DllCall("advapi32\CredReadW", "str", this.target, "uint", 1, "uint", 0, "ptr*", &p := 0) {
            size := NumGet(p, 32, "uint")
            this.Split(StrGet(NumGet(p, 72, "ptr"), "UTF-16"), size ? StrGet(NumGet(p, 40, "ptr"), size // 2, "UTF-16") : ""), DllCall("advapi32\CredFree", "ptr", p)
            if (this.Try_() != 0)
                return 1
            TabOut.Log("The saved sign-in doesn't fit any more"), this.Forget()
        }
        wrong := 0
        loop 4 {
            r := this.Ask(owner, wrong)
            if (r != 1) {
                this.Wipe()
                return r
            }
            if ((ok := this.Try_()) != 0) {
                if this.keep
                    this.Save()
                TabOut.Log("Signed in by hand, " (ok = 1 ? "it fits" : "couldn't check it") (this.keep ? ", saved" : ", not saved"))
                return 1
            }
            wrong := 1326
        }
        TabOut.Log("The password didn't fit"), this.Wipe()
        return -1
    }
    ; does Windows take it? 1 yes, 0 no, 2 it can't say
    static Try_() {
        for q in [[this.user, this.domain], [A_UserName, A_ComputerName]] {
            if DllCall("advapi32\LogonUserW", "str", q[1], "str", q[2], "str", this.pass, "uint", 3, "uint", 0, "ptr*", &h := 0) {
                DllCall("CloseHandle", "ptr", h), this.user := q[1], this.domain := q[2]
                return 1
            }
            if (A_LastError != 1326)
                bad := A_LastError
        }
        if IsSet(bad)
            TabOut.Log("Checking the sign-in: error " bad)
        return IsSet(bad) ? 2 : 0
    }
    static keep := true
    static Ask(owner, wrong) {
        name := A_ComputerName "\" A_UserName
        ; the email of the Microsoft account, if there is one
        try loop reg, "HKCU\Software\Microsoft\IdentityCRL\UserExtendedProperties", "K"
            if InStr(A_LoopRegName, "@") {
                name := "MicrosoftAccount\" A_LoopRegName
                break
            }
        text := (wrong ? "That one didn't work. " : "") "Type the password of your Windows account once. For a Microsoft account that's the one from microsoft.com, not your PIN. Leave the box ticked, then you aren't asked again."
        head := "One time only", info := Buffer(40, 0), NumPut("uint", 40, info), NumPut("ptr", owner, "ptr", StrPtr(text), "ptr", StrPtr(head), info, 8)
        n := 0, DllCall("credui\CredPackAuthenticationBufferW", "uint", 4, "str", name, "str", "", "ptr", 0, "uint*", &n)
        in_ := Buffer(Max(n, 8), 0), DllCall("credui\CredPackAuthenticationBufferW", "uint", 4, "str", name, "str", "", "ptr", in_, "uint*", &n)
        r := DllCall("credui\CredUIPromptForWindowsCredentialsW", "ptr", info, "uint", wrong, "uint*", &pack := 0, "ptr", in_, "uint", n, "ptr*", &out := 0, "uint*", &size := 0, "int*", &save := 1, "uint", 3, "uint")
        if r {
            TabOut.Log(r = 1223 ? "The password box was closed" : "The password box: error " r)
            return r = 1223 ? -1 : 0
        }
        u := Buffer(1028, 0), d := Buffer(1028, 0), p := Buffer(1028, 0)
        ok := DllCall("credui\CredUnPackAuthenticationBufferW", "uint", 1, "ptr", out, "uint", size, "ptr", u, "uint*", 513, "ptr", d, "uint*", 513, "ptr", p, "uint*", 513)
        if ok
            dom := StrGet(d), this.Split((dom != "" && !InStr(StrGet(u), "\") ? dom "\" : "") StrGet(u), StrGet(p)), this.keep := save != 0
        DllCall("RtlZeroMemory", "ptr", out, "uptr", size), DllCall("ole32\CoTaskMemFree", "ptr", out), DllCall("RtlZeroMemory", "ptr", p, "uptr", 1028)
        return ok ? 1 : 0
    }
    static Save() {
        c := Buffer(80, 0), name := this.domain "\" this.user, b := Buffer(StrPut(this.pass, "UTF-16"), 0), StrPut(this.pass, b, "UTF-16")
        NumPut("uint", 1, c, 4), NumPut("ptr", StrPtr(this.target), c, 8), NumPut("uint", b.Size - 2, c, 32), NumPut("ptr", b.Ptr, c, 40), NumPut("uint", 2, c, 48), NumPut("ptr", StrPtr(name), c, 72)
        if !DllCall("advapi32\CredWriteW", "ptr", c, "uint", 0)
            TabOut.Log("Couldn't save the sign-in, error " A_LastError)
        DllCall("RtlZeroMemory", "ptr", b, "uptr", b.Size)
    }
}
; Windows draws a second desktop 30 times a second. This value makes that 60, it's the one that
; Microsoft names for it. It counts from the next restart on
class Frames {
    static key := "HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations", name := "DWMFRAMEINTERVAL"
    static On() {
        try {
            SetRegView 64
            return RegRead(this.key, this.name) = 15
        }
        return 0
    }
    ; the button
    static Ask(on) {
        ; (that second start must not close this window)
        DllCall("SetWindowTextW", "ptr", A_ScriptHwnd, "str", "Fisch Macro (hidden)")
        try RunWait '*RunAs "' A_ScriptFullPath '" ' (on ? "/smooth" : "/unsmooth")
        if (this.On() = on)
            SetStatus(on ? "Restart your PC once, then it's smoother" : "Back to 30 a second after a restart")
        else
            SetStatus("Windows didn't allow it")
        Ui.dirty := true
    }
    ; as administrator, just this one value
    static Do(on) {
        DllCall("SetWindowTextW", "ptr", A_ScriptHwnd, "str", "Fisch Macro (hidden)")
        try {
            SetRegView 64
            if on
                RegWrite(15, "REG_DWORD", this.key, this.name)
            else
                RegDelete(this.key, this.name)
            IniWrite(A_Now, IniFile, "Settings", "TabSmooth"), TabOut.Log("60 frames a second: " (on ? "on" : "off") ", after a restart")
        } catch as e
            TabOut.Log("60 frames a second: " e.Message)
        ExitApp
    }
}
; Roblox can be set to start with Windows. In the second desktop that's a second Roblox, and it
; closes the one that's playing. So that entry is taken out while it opens, and put back after
class Boot {
    static key := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
    static File => TabOut.Dir "\autostart.txt"
    static Pause() {
        this.Restore(), text := ""
        try loop reg, this.key {
            v := RegRead()
            if InStr(v, "RobloxPlayer")
                text .= A_LoopRegName "`t" A_LoopRegType "`t" v "`n"
        }
        if (text = "")
            return
        try {
            FileAppend(text, this.File, "UTF-8")
            for l in StrSplit(RTrim(text, "`n"), "`n")
                RegDelete(this.key, StrSplit(l, "`t")[1])
            TabOut.Log("Roblox's own start with Windows is off for now")
        }
    }
    static Restore() {
        if !FileExist(this.File)
            return
        try {
            for l in StrSplit(RTrim(FileRead(this.File, "UTF-8"), "`r`n"), "`n") {
                v := StrSplit(RTrim(l, "`r"), "`t")
                if (v.Length > 2)
                    RegWrite(v[3], v[2], this.key, v[1])
            }
            FileDelete(this.File), TabOut.Log("Roblox's own start with Windows is back on")
        }
    }
}
PageTab(d) {
    if TabOut.Inside {
        d.Para("This is the macro behind your Roblox window. Use the one on your normal desktop instead.", 28, 72, 400, 15, Ink.snow, 1, 22)
        return
    }
    on := Slot.Find(), r := Slot.now, wait := !on && Slot.asked && A_TickCount - Slot.asked < 20000
    d.Box(28, 72, 400, 214, Ink.dock, 6)
    if on
        Zone("tabpic", 28, 72, 400, 214, (*) => Slot.Send(1))
    d.Text(r && r.w ? "" : on || wait ? "Opening Roblox" : "Roblox isn't open here", 28, 168, 400, 15, Ink.fog, 1, 1)
    say := on ? (r && r.w ? (r.state = "run" ? StrTitle(JobName(r.job)) : r.state = "paused" ? "Paused" : "Roblox is open") : "Opening") : wait ? "Opening" : "Not running"
    if (r && r.state = "run" && r.text != "")
        say := r.text
    d.Text(say, 28, 300, 400, 19, Ink.snow, 3)
    d.Text(r && r.more != "" ? r.more : on ? "Click the picture to open it. Go to your spot, then press Start" : "Opens Fisch in its own window. Your mouse stays free.", 28, 326, 400, 14, Ink.fog)
    if on {
        if Slot.Hidden
            Button(d, "tabgo", 28, 360, 128, 44, "Open", (*) => Slot.Send(1), "main")
        else
            Button(d, "tabgo", 28, 360, 128, 44, "Hide", (*) => Slot.Send(2), "main")
        Button(d, "tabend", 168, 360, 128, 44, "Close", (*) => Slot.Send(3), "")
    } else if !wait
        Button(d, "tabgo", 28, 360, 200, 44, "Open Roblox", (*) => TabOut.Start(), "main")
    y := 72, d.Text("How it goes", 468, y, 300, 19, Ink.snow, 3), y += 36
    for t in ["Press Open Roblox. Fisch opens by itself. The Roblox you have open now closes, because your account can only play in one place.", "Go to your fishing spot in it, like always.", "Press Start in that window. For enchanting, appraising, harpooning and the rest, press Macro menu there and pick the page first.", "Press Back to the macro, and use your PC for something else. It goes on playing, and the picture here shows how it's doing."]
        d.Text(A_Index, 468, y, 20, 15, Ink.lantern, 2), y := d.Para(t, 490, y, 380, 15, Ink.snow, 1, 21) + 9
    if Key.Saved() {
        y := d.Para("Your sign-in is saved by Windows, encrypted for your account on this PC. You aren't asked for it again.", 468, y + 8, 400, 14, Ink.fog, 1, 20) + 4
        Button(d, "tabkey", 468, y, 150, 34, "Forget it", (*) => Key.Forget(), ""), y += 40
    } else
        y := d.Para("The first time, Windows wants your account's password. Not your PIN. Leave the box ticked, and that was the only time.", 468, y + 8, 400, 14, Ink.fog, 1, 20)
    if Frames.On() {
        d.Text("Smoother is on, up to 60 frames a second", 28, 430, 290, 14, Ink.fog)
        Button(d, "tabfps", 328, 420, 100, 38, "Undo", (*) => Frames.Ask(false), "")
    } else {
        Button(d, "tabfps", 28, 420, 150, 38, "Make it smoother", (*) => Frames.Ask(true), "")
        d.Para("60 frames a second instead of 30. Needs a restart, and it works without it too.", 190, 420, 238, 14, Ink.fog, 1, 19)
    }
    d.Para("Other settings here also count for that Roblox the next time you press Start.", 468, y + 8, 400, 14, Ink.fog, 1, 20)
}
PageHarpoon(d) => PageHunt(d, "gun")
PageSpear(d) => PageHunt(d, "spear")
PageHunt(d, kind) {
    spear := kind = "spear", pre := spear ? "Spear" : "Gun", what := spear ? "spear" : "harpoon gun", hand := Cfg[pre "Mode"] = "Manual", y := 72
    SegRow(d, 28, &y, "Mode", hand ? "You hit the fish, it does the rest" : "It finds the fish, goes there and gets it", pre "Mode", ["Auto", "Manual"], ["Auto", "Manual"])
    if hand {
        y += 4
        for t in spear ? ["Press Start and take the spear in your hand.", "Dive and click on a fish. The macro takes over when the hotbar goes away.", "If it doesn't, keep the left button down on the fish. It clicks left and right in turn, about 50 times a second, until you let go."]
            : ["Press Start and take the harpoon gun in your hand.", "Dive and shoot a fish.", "The macro clicks every PULL! button the moment it shows up, and then puts your mouse back."]
            d.Text(A_Index, 28, y, 20, 15, Ink.lantern, 2), y := d.Para(t, 50, y, 380, 15, Ink.snow, 1, 21) + 8
        y := d.Para("Until you hit a fish it doesn't touch your mouse or keys.", 28, y + 4, 400, 14, Ink.fog, 1, 20) + 16
    } else {
        FishRow(d, 28, &y, pre "Fish")
        if !spear
            SwitchRow(d, 28, &y, "Dive and go to it", "Off: it shoots from where you stand", Cfg["GunDive"], (*) => PutSetting("GunDive", !Cfg["GunDive"]))
        if (spear || Cfg["GunDive"]) {
            NumRow(d, 28, &y, "How far it may go", "Studs from where you press Start", "HuntFar", 50)
            NumRow(d, 28, &y, "Up for air every", "Seconds, if it can't see your air bar", "HuntAir", 5)
        } else if (Cfg["GunFish"] = "")
            SwitchRow(d, 28, &y, "Turn around", "When there's nothing in range for a while", Cfg["GunTurn"], (*) => PutSetting("GunTurn", !Cfg["GunTurn"]))
        NumRow(d, 28, &y, "Stop after", "This many fish. 0: it keeps going", pre "Most", 1)
        SwitchRow(d, 28, &y, "Open the present in between", "Needs your rod in the hotbar too", Cfg["GunPresent"], (*) => PutSetting("GunPresent", !Cfg["GunPresent"]))
    }
    KeyRow(d, 28, &y, "Slot of the " what, "Empty: it looks for the name", pre "Slot")

    mine := Job = kind, rate := PerHour(Stats.caught), xp := PerHour(Stats.xp), cash := PerHour(Stats.money)
    d.Text(mine ? "Since you started" : "Nothing caught yet", 468, 72, 300, 19, Ink.snow, 3)
    for s in [["Caught", mine ? Commas(Gun.caught) : "–"], spear ? ["Fish hit", mine ? Gun.hits : "–"] : ["Shots that hit", mine && Gun.shots ? Gun.hits " of " Gun.shots : mine && hand ? Gun.hits : "–"], ["Got away", mine ? Gun.lost : "–"], ["Fish per hour", mine && rate != "" ? Round(rate) : "–"], ["XP per hour", mine && Stats.xp && xp != "" ? Short(xp) : "–"], ["Money per hour", mine && Stats.money && cash != "" ? "C$" Short(cash) : "–"]] {
        sx := 468 + Mod(A_Index - 1, 3) * 138, sy := 112 + (A_Index - 1) // 3 * 78
        d.Text(s[2], sx, sy, 132, 30, A_Index > 4 ? Ink.lantern : Ink.snow, 3), d.Text(s[1], sx, sy + 38, 132, 14, Ink.fog)
    }
    d.Text("Your last fish", 468, 280, 300, 19, Ink.snow, 3), sy := 314, n := 0
    for l in LogLines {
        if !InStr(l.text, "C$") || !InStr(l.text, " kg") || !mine
            continue
        if (++n > 4)
            break
        d.Text(l.time, 468, sy, 70, 14, Ink.fog), d.Text(l.text, 536, sy, 336, 14, Ink.snow), sy += 25
    }
    if !n
        d.Text("They show up here, and in the hourly report.", 468, sy, 400, 14, Ink.fog)
    d.Para(hand ? (spear ? "Spears only work in the Lost Jungle and Tidefall, and only right next to a fish." : "Works from a boat, a dock or under water.")
        : "The game lights up every fish in range in the color of its rarity. That's all it can go by, so it takes any fish as rare as yours." (spear ? " Spears only work in the Lost Jungle and Tidefall." : " Only the sharks of a hunt have names."), 468, 436, 400, 14, Ink.fog, 1, 20)
    HuntList(d, pre "Fish")
}
; the field for the fish's name
FishRow(d, x, &y, key) {
    at := y, f := Cfg[key] = "" ? 0 : Book.Get(Cfg[key])
    RowText(d, x, &y, "Fish", "Click to choose one")
    d.Box(x + 208, at + 1, 196, 32, Ui.over = key "v" ? Ink.hot : Ink.field, 5)
    if (Ui.typing != key) {
        if f
            d.Box(x + 218, at + 13, 8, 8, Book.Tint(f.rare), 4)
        if f
            FitText(d, f.name, x + 232, at + 7, 146, Ink.snow)
        else
            d.Text("Any fish", x + 218, at + 7, 176, 14, Ink.fog)
        if f {
            d.Text("×", x + 380, at + 4, 22, 18, Ui.over = key "x" ? Ink.snow : Ink.fog, 1, 1)
            Zone(key "x", x + 378, at + 1, 26, 32, (*) => PutSetting(key, ""))
        }
    }
    Zone(key "v", x + 208, at + 1, 196, 32, ((k, a, b, *) => (Ui.fishes := [], TypeIn(k, a, b, 196))).Bind(key, x + 208, at + 1))
    Ui.fishAt := {x: x + 208, y: at + 36}
}
; a name on one line, smaller if it's a long one
FitText(d, text, x, y, w, c) {
    size := 14
    while (size > 9 && d.Wide(text, size, 2) > w - 2)
        size -= 0.5
    d.Text(text, x, y + (14 - size) * 0.6, w + 8, size, c, 2)
}
; what fits to the letters typed so far. It lies over everything else
HuntList(d, key) {
    if (Ui.typing != key || !Ui.HasProp("fishes") || !Ui.fishes.Length)
        return
    p := Ui.fishAt, n := Min(7, Ui.fishes.Length)
    d.Box(p.x, p.y, 196, n * 27 + 8, Ink.dock, 6), d.Box(p.x, p.y, 196, 2, Ink.hot)
    loop n {
        f := Ui.fishes[A_Index], ry := p.y + 4 + (A_Index - 1) * 27, id := "hf" A_Index
        if (Ui.over = id)
            d.Box(p.x + 3, ry, 190, 27, Ink.hot, 4)
        d.Box(p.x + 11, ry + 10, 8, 8, Book.Tint(f.rare), 4), FitText(d, f.name, p.x + 26, ry + 5, 162, Ink.snow)
        Ui.zones.InsertAt(1, {id: id, x: p.x + 3 + Ui.right, y: ry, w: 190, h: 27, fn: ((k, a, *) => PutSetting(k, a)).Bind(key, f.name)})
    }
}
; every fish with these letters in its name, the ones that start with them first
FishLike(v) {
    v := Trim(v), out := [], rest := []
    if (v = "")
        return out
    for f in Book.List()
        if (at := InStr(f.name, v))
            (at = 1 ? out : rest).Push(f)
    out.Push(rest*)
    return out
}
; the fish that somebody means with these letters
FishNamed(v) => (f := Book.Get(Trim(v))) ? f.name : (l := FishLike(v)).Length ? l[1].name : ""

; ============================================================ learning the way ====
; You go the way once, with the GPS in your hand. The macro only watches: where you
; are, where you jump or press E, and which boat you take. Then it knows the way.
class Teach {
    static on := false, still := 0, turned := 0, tick := 0, spots := [], marks := [], since := 0, blind := 0, last := 0, boat := false, boatAt := 0, wordsAt := 0, areaAt := 0, area := "", ship := "", far := 0, note := "", state := "", menu := 0, menuAt := 0, pick := 0
    static Start() {
        if this.on
            return
        if (State != "stopped") {
            SetStatus("Stop the macro first (F3)")
            return
        }
        hwnd := FindRoblox()
        if !hwnd {
            SetStatus("Open Roblox and join Fisch first")
            return
        }
        this.on := true, this.spots := [], this.marks := [], this.since := A_TickCount, this.blind := A_TickCount, this.last := this.still := this.turned := 0, this.boat := false, this.boatAt := 0
        this.wordsAt := this.areaAt := this.menuAt := 0, this.area := this.ship := "", this.far := this.menu := this.pick := 0, this.note := ""
        ReadView(hwnd)
        HotIfWinActive "ahk_id " hwnd
        Hotkey "~*Space", (*) => this.Mark("jump"), "On"
        Hotkey "~*e", (*) => this.Mark("e"), "On"
        Hotkey "~*LButton", (*) => this.Click(), "On"
        HotIf
        WinActivate "ahk_id " hwnd
        GetGuiOutOfTheWay()
        AddLog("Learning the way. Hold your GPS, go to your spot, then press F6")
        if !this.tick
            this.tick := ObjBindMethod(this, "Look")
        SetTimer this.tick, 70
    }
    static Mark(kind) {
        if this.on
            this.marks.Push({do: kind, t: A_TickCount})
    }
    ; a click while the snow globe or the whistle is open: that's where you're going
    static Click() {
        if (!this.on || !this.menu || A_TickCount - this.menu.t > 3000)
            return
        MouseGetPos &x, &y
        x -= View.x, y -= View.y
        if ((name := this.menu.kind = "globe" ? Travel.RingAt(x, y) : Travel.CardAt(this.menu.lines, x, y)) != "")
            this.pick := {do: this.menu.kind, name: name, t: A_TickCount}
    }
    static Look() {
        static busy := false
        if (busy || !this.on)
            return
        busy := true
        try this.Watch()
        catch as e
            Note2File("log.txt", "Learning: " e.Message " (line " e.Line ")`r`n")
        busy := false
    }
    static Watch() {
        hwnd := FindRoblox()
        if (!hwnd || !WinActive("ahk_id " hwnd)) {
            this.note := "Click into Roblox"
            return
        }
        ReadView(hwnd), t := A_TickCount
        if !Gps.Read() {
            if (t - this.blind > 1500)
                this.note := this.pick && t - this.pick.t < 15000 ? "Going to " this.pick.name ". Then hold your GPS" : "Hold your GPS"
            ; is the snow globe or the whistle open?
            if (t - this.blind > 400 && t - this.menuAt > 450 && !WinText.off) {
                this.menuAt := t
                if (l := Travel.RingOpen())
                    this.menu := {kind: "globe", lines: l, t: A_TickCount}
                else if (l := Travel.CardsOpen())
                    this.menu := {kind: "whistle", lines: l, t: A_TickCount}
            }
            ; does it look different? Then maybe Windows can read it
            if (t - this.blind > (this.spots.Length ? 6000 : 1500) && t - this.wordsAt > 1500 && !Gps.words)
                this.wordsAt := t, Gps.words := Gps.ByWords()
            this.Words(t)
            return
        }
        this.blind := t, p := {t: t, x: Gps.x, y: Gps.y, z: Gps.z, boat: this.boat}, was := this.last
        if was {
            d := Sqrt((p.x - was.x) ** 2 + (p.z - was.z) ** 2), dt := Max(1, t - was.t)
            ; moved faster than anything can: a door (or a wrong number, so look twice)
            jump := this.pick && this.pick.t > was.t && d > 45 ? this.pick : 0
            if (jump || d > 45 && d > dt * 0.35) {
                if (!this.far || Sqrt((p.x - this.far.x) ** 2 + (p.z - this.far.z) ** 2) > 30) {
                    this.far := p
                    return
                }
                this.marks.Push({do: jump ? jump.do : "door", name: jump ? jump.name : "", t: t - 1, x: was.x, z: was.z, tx: p.x, tz: p.z})
                if jump
                    this.area := ""
                if (jump && jump.do = "globe")
                    Travel.Note(jump.name, p)
                this.spots.Push(p), this.last := p, this.far := this.pick := this.menu := 0
                return
            }
            this.far := 0
            if (d < (this.boat ? 6 : 0.7)) {
                this.last := {t: t, x: was.x, y: was.y, z: was.z, boat: this.boat}, this.still := t
                this.Words(t)
                this.note := Me.Coords(p)
                return
            }
        }
        ; it stood there until just now
        if (this.still && was && this.still > this.spots[this.spots.Length].t)
            this.spots.Push({t: this.still, x: was.x, y: was.y, z: was.z, boat: was.boat})
        this.still := 0, this.spots.Push(p), this.last := p, this.note := Me.Coords(p)
        this.Words(t)
    }
    ; the slower looks: are you in a boat, did one appear, what's this area called
    static Words(t) {
        if (t - this.boatAt > 450) {
            ; two looks have to agree. What counts is when it was noticed first
            this.boatAt := t, now := InBoat(true)
            if (now = this.boat)
                this.turned := 0
            else if !this.turned
                this.turned := {do: now ? "in" : "out", t: t, x: this.last ? this.last.x : 0, z: this.last ? this.last.z : 0}
            else
                this.boat := now, this.marks.Push(this.turned), this.turned := 0
        }
        e := 0
        loop this.marks.Length
            if (this.marks[-A_Index].do = "e") {
                e := this.marks[-A_Index].t
                break
            }
        if (this.ship = "" && !this.boat && this.last && e && t - e < 60000 && t - e > 1500 && t - this.wordsAt > 1300) {
            this.wordsAt := t
            for l in ReadWords(0.25, 0.68, 0.5, 0.24, 1.5)
                if RegExMatch(l.text, "i)sp?a?wned +(.{3,30}?)[!l1|]?\s*$", &m)
                    this.ship := Trim(m[1], " !."), this.marks.Push({do: "boat", t: t, x: this.last.x, z: this.last.z})
        }
        if (t - this.areaAt > 2300) {
            this.areaAt := t
            if ((a := AreaName()) != "")
                this.area := a
        }
    }
    static Stop(keep) {
        if !this.on
            return
        this.on := false
        SetTimer this.tick, 0
        try Hotkey "~*Space", "Off"
        try Hotkey "~*e", "Off"
        try Hotkey "~*LButton", "Off"
        HotIfWinActive "ahk_id " View.hwnd
        try Hotkey "~*Space", "Off"
        try Hotkey "~*e", "Off"
        try Hotkey "~*LButton", "Off"
        HotIf
        this.note := ""
        if !keep {
            AddLog("Stopped learning. Nothing was saved")
            return
        }
        h := Compass.Read()
        r := this.Make(h = "" ? 0 : h)
        SetStatus(SubStr(r, 1, 5) = "Learn" ? "Learned the way" : "The way wasn't saved"), AddLog(r)
        ; also in the game, where you're looking right now
        ToolTip r, View.x + Round(View.w * 0.4), View.y + Round(View.h * 0.3)
        SetTimer () => ToolTip(), -8000
    }
    ; everything it saw, in a file. That helps when the way comes out wrong
    static Keep(all) {
        text := "", from := this.since
        for a in all
            text .= Round((a.t - from) / 1000, 2) "  " (a.HasProp("do") ? a.do (a.HasProp("name") && a.name != "" ? " " a.name : "") (a.HasProp("tx") ? " to " Trim1(a.tx) "," Trim1(a.tz) : "") : Trim1(a.y) (a.boat ? " in a boat" : "")) "  " Trim1(a.x) "," Trim1(a.z) "`r`n"
        try FileDelete A_ScriptDir "\problems\way seen.txt"
        Note2File("way seen.txt", text)
    }
    ; turns what it saw into steps. Returns a sentence about it
    static Make(h) {
        jumped := false
        for m in this.marks
            jumped := jumped || m.do = "globe" || m.do = "whistle"
        if (this.spots.Length < (jumped ? 2 : 8))
            return "I saw too little of the way. Hold your GPS in your hand the whole time"
        ; where were you when you pressed a key? Between the places before and after that
        i := 1
        for m in this.marks {
            if m.HasProp("x")
                continue
            while (i < this.spots.Length && this.spots[i + 1].t <= m.t)
                i++
            p := this.spots[i], q := this.spots[Min(i + 1, this.spots.Length)], far := Sqrt((q.x - p.x) ** 2 + (q.z - p.z) ** 2)
            part := far < 3 || far > 200 || m.t < p.t ? 0 : Min(1, (m.t - p.t) / Max(1, q.t - p.t)), m.x := p.x + (q.x - p.x) * part, m.z := p.z + (q.z - p.z) * part
        }
        all := [], i := j := 1
        ; places and marks in the order they happened
        while (i <= this.spots.Length || j <= this.marks.Length)
            if (j > this.marks.Length || i <= this.spots.Length && this.spots[i].t <= this.marks[j].t)
                all.Push(this.spots[i++])
            else
                all.Push(this.marks[j++])
        this.Keep(all)
        ; out of the boat and right back into it isn't worth a step
        i := all.Length
        while (i > 1) {
            if (all[i].HasProp("do") && all[i].do = "in") {
                j := i - 1
                while (j > 0 && !(all[j].HasProp("do") && (all[j].do = "out" || all[j].do = "in" || all[j].do = "boat" || all[j].do = "door")))
                    j--
                if (j > 0 && all[j].do = "out" && all[i].t - all[j].t < 6000)
                    all.RemoveAt(i), all.RemoveAt(j), i--
            }
            i--
        }
        steps := [], cur := {do: "walk", path: []}, trouble := "", eAt := 0, es := [], talk := 0, had := false
        for a in all {
            kind := a.HasProp("do") ? a.do : ""
            if (kind = "")
                cur.path.Push({x: a.x, z: a.z, jump: false, t: a.t})
            else if (kind = "jump" && cur.do = "walk")
                cur.path.Push({x: a.x, z: a.z, jump: true, t: a.t})
            else if (kind = "e")
                eAt := {x: a.x, z: a.z, t: a.t}, es.Push(eAt)
            else if (kind = "boat" && eAt)
                talk := eAt             ; the last E before the boat showed up
            else if (kind = "in" && cur.do = "walk") {
                ; the seat is where E was pressed the last time, or where you sat down.
                ; Before that, somewhere else, E was pressed to talk
                seat := {x: a.x, z: a.z, t: a.t}
                if (eAt && (!talk || eAt.t > talk.t) && ((far := Sqrt((eAt.x - a.x) ** 2 + (eAt.z - a.z) ** 2)) < 16 && a.t - eAt.t < 9000 || far < 250 && a.t - eAt.t < 7000))
                    seat := eAt
                ; and what came after that was already the boat
                later := []
                while (cur.path.Length > 1 && cur.path[cur.path.Length].t > seat.t + 400)
                    later.InsertAt(1, cur.path.Pop())
                loop talk ? 0 : es.Length
                    if ((e := es[-A_Index]).t < seat.t && Sqrt((e.x - seat.x) ** 2 + (e.z - seat.z) ** 2) > 4) {
                        talk := e
                        break
                    }
                if talk {
                    one := [], two := []
                    for p in cur.path
                        (p.t <= talk.t ? one : two).Push(p)
                    steps.Push({do: "walk", path: one}, {do: "boat", path: []}, {do: "walk", path: two})
                } else {
                    steps.Push(cur)
                    if !had
                        trouble := "I didn't see you talk to the boat person. Start the way before you spawn your boat"
                }
                had := true, steps.Push({do: "sit", path: [{x: seat.x, z: seat.z, jump: false}]}), cur := {do: "sail", path: later}, talk := eAt := 0, es := []
            } else if (kind = "out" && cur.do = "sail")
                steps.Push(cur, {do: "out", path: []}), cur := {do: "walk", path: []}
            else if (kind = "door") {
                if (!eAt || a.t - eAt.t > 12000)
                    trouble := "you got moved from X " Round(a.x) " Z " Round(a.z) " to X " Round(a.tx) " Z " Round(a.tz) " without pressing E, and I can't do that"
                steps.Push(cur, {do: "door", path: []}), cur := {do: "walk", path: []}
            } else if (kind = "globe" || kind = "whistle") {
                ; the globe works anywhere, so what was before it isn't needed
                if (kind = "globe")
                    steps := [], trouble := ""
                else
                    steps.Push(cur)
                steps.Push({do: kind, path: [], name: a.name}), cur := {do: "walk", path: []}, eAt := talk := 0, es := [], had := false
            }
        }
        steps.Push(cur)
        if (trouble = "" && steps.Length > 1 && steps[1].do = "walk" && !steps[1].path.Length)
            trouble := "I couldn't see the beginning. Wait until the box shows your coordinates, then go"
        n := 0
        for s in steps
            if (s.do = "walk" || s.do = "sail")
                s.path := Shorten(s.path, s.do = "sail" ? 6 : 1.1), n += s.path.Length
        if (trouble != "")
            return "Not saved: " trouble
        last := this.spots[this.spots.Length], name := this.area != "" ? this.area : PlaceName(last.x, last.y, last.z)
        if (name = "")
            name := NewName(last.x, last.z)
        try {
            IniWrite WayText(steps), IniFile, "Ways", name
            IniWrite Trim1(last.x) "/" Trim1(last.z), IniFile, "Way ends", name
        } catch
            return "Couldn't write to FischMacro.ini"
        PutSetting("SpotName", name), PutSetting("Spot", Trim1(last.x) "/" Trim1(last.y) "/" Trim1(last.z) "/" Round(h))
        if (this.ship != "")
            PutSetting("Boat", this.ship)
        return "Learned the way to " name ": " Span((last.t - this.since) / 1000) ", " n " points" (this.ship != "" ? ", with your " this.ship : "") (jumped ? ". It goes there with the " Route.Say(steps) : "")
    }
}
TeachKey() {
    if Teach.on
        Teach.Stop(true)
    else
        Teach.Start()
}
; "• Carrot Garden •" shows up at the top when you walk into an area
AreaName() {
    for l in ReadWords(0.28, 0.1, 0.44, 0.09, 1)
        if RegExMatch(l.text, "^\W*[•·.*o]?\W*([A-Z][A-Za-z' -]{3,34}?)\W*[•·.*o]?\W*$", &m) && l.words.Length && l.words[1].h > View.h * 0.016 && !RegExMatch(m[1], "i)whistle|globe|destination|teleport|region|travel|click|current")
            return Trim(m[1])
    return ""
}
; Fewer points for the same way: cuts out circles, then points that lie on a line
Shorten(path, off) {
    out := []
    for p in path {
        ; back at a place where it already was? Then the part in between isn't needed
        if !p.jump {
            i := out.Length - 6
            while (i > 0) {
                q := out[i]
                if (Sqrt((p.x - q.x) ** 2 + (p.z - q.z) ** 2) < off * 1.6) {
                    out.RemoveAt(i + 1, out.Length - i)
                    break
                }
                i--
            }
        }
        out.Push(p)
    }
    if (out.Length < 3)
        return out
    keep := Map(1, 1, out.Length, 1), todo := [[1, out.Length]]
    while todo.Length {
        a := todo.Pop(), p := out[a[1]], q := out[a[2]], dx := q.x - p.x, dz := q.z - p.z, len := Sqrt(dx * dx + dz * dz), top := off, at := 0
        i := a[1] + 1
        while (i < a[2]) {
            r := out[i], d := len < 0.1 ? Sqrt((r.x - p.x) ** 2 + (r.z - p.z) ** 2) : Abs(dx * (p.z - r.z) - (p.x - r.x) * dz) / len
            if r.jump
                d += 1000
            if (d > top)
                top := d, at := i
            i++
        }
        if at
            keep[at] := 1, todo.Push([a[1], at], [at, a[2]])
    }
    few := []
    for i, p in out
        if keep.Has(i)
            few.Push(p)
    return few
}
; The way from Moosewood to the Carrot Garden. Measured from a guide video, so the
; way you show it yourself is always better.
CarrotWay() => "walk 360,256|boat|walk 352,265|sit 340,262|sail 318,300 300,390 345,470 480,560 720,680 960,780 1130,770 1290,660 1430,500 1620,240 1800,50 2000,-135 2180,-335 2342,-549 2405,-640|out"
    . "|walk 2452,-660 2520,-644 2600,-652 2655,-648 2673,-645|door|walk"

; ============================================================ getting back in ====
; After a disconnect: presses Reconnect, or opens Fisch again with a Roblox link, gets
; past the title screen, and tries again if it doesn't work.
global Lost := 0                 ; {why, code, at, working} while you're disconnected
global MouseAt := 0              ; where the macro moved the mouse the last time
FischId() => "16732694052"
; what the macro can't or shouldn't undo by itself. "" if joining again is fine
NoReturn(why, code) {
    if (code = "273" || code = "264" || RegExMatch(why, "i)(different|another|other) device"))
        return "your account joined from another device"
    if RegExMatch(why, "i)\bbann?ed|\bban\b|exploit|cheat|moderat|suspen")
        return "the message sounds like a ban"
    return ""
}
; the number in "(Error Code: 277)". Windows sometimes reads it as "2 77" or "27l"
ErrorCode(text) {
    if !RegExMatch(text, "i)code\W{0,4}((?:[\dOoIlSB|] ?){3})(?![\dA-Za-z])", &m)
        return ""
    n := StrReplace(m[1], " ")
    for from, to in Map("O", "0", "I", "1", "L", "1", "|", "1", "S", "5", "B", "8")
        n := StrReplace(n, from, to)
    return n
}
GetBack() {
    global Lost, RodX, HeldOther
    ReadAll(), Seat.felt := false, out := 0
    Lost.working := true, tries := 0, waits := [0, 8, 15, 30, 60, 120, 300]
    AddLog("Getting back into the game")
    loop {
        if (State != "run")
            return false
        if (A_TickCount - Lost.at > 4 * 3600000) {
            Lost := 0
            StopMacro("Couldn't get back into the game for 4 hours")
            return false
        }
        ; no internet? Then wait for it. After 3 minutes try it in any case, because it could
        ; be only this one page that doesn't answer
        if !Online() {
            if !out
                out := A_TickCount, AddLog("Your internet seems to be down. Waiting for it")
            if (A_TickCount - out < 180000) {
                SetStatus("No internet. Waiting for it")
                if !Rest(4000)
                    return false
                continue
            }
            out := A_TickCount
        } else if out
            AddLog("The internet is back after " Span(Round((A_TickCount - out) / 1000))), out := 0
        tries++
        pause := waits[Min(tries, waits.Length)]
        loop pause {
            SetStatus("Trying again in " pause - A_Index + 1 " s")
            if !Rest(1000)
                return false
        }
        SetStatus("Getting back into the game" (tries > 1 ? " (try " tries ")" : ""))
        ; the game's own button is the quickest, but only the first time
        if (tries = 1 && PressReconnect())
            r := WaitForGame(150)
        else {
            OpenGame()
            r := WaitForGame(210)
        }
        if (r = "stopped")
            return false
        if (r = "in")
            break
        AddLog("Try " tries " didn't work: " r)
    }
    gone := Round((A_TickCount - Lost.at) / 1000)
    Lost := 0, RodX := 0, HeldOther := false, Compass.last := "", Gps.from := 0
    AddLog("Back in the game after " Span(gone))
    if (Cfg["TellGone"] && gone > 40)
        Discord.Say("Back in the game", "It took " Span(gone) "." (Cfg["WayBack"] ? " Now going back to your spot." : ""), 0x7CCB62)
    Trip.due := Cfg["WayBack"] = 1
    if Rest(2500)
        Daily.Close(true)
    return true
}
; waits, but not when the macro gets stopped
Rest(ms) {
    end := A_TickCount + ms
    while (A_TickCount < end) {
        if (State != "run")
            return false
        Sleep 100
    }
    return State = "run"
}
Online() {
    try {
        q := ComObject("Msxml2.ServerXMLHTTP.6.0"), q.setTimeouts(5000, 5000, 6000, 6000)
        q.open("GET", RobloxPage(), true), q.send(), end := A_TickCount + 9000
        while (q.readyState != 4) {
            if (A_TickCount > end || State != "run") {
                q.abort()
                return false
            }
            Sleep 60
        }
        return q.status > 0
    } catch
        return false
}
RobloxPage() => "https://www.roblox.com/robots.txt"
; The white Reconnect button in the gray box: the one on the right
PressReconnect() {
    hwnd := FindRoblox()
    if (!hwnd || !Front(hwnd) || !GrayBox())
        return false
    ; the message above it can say "please reconnect" too, so it's the lowest one
    best := 0
    for f in FindWords(ReadWords(0.3, 0.3, 0.4, 0.4, 1.5), "Reconnect", true)
        if (!best || f.my > best.my)
            best := f
    if (best && best.my > View.h * 0.5) {
        ClickLoose(best.mx, best.my)
        return true
    }
    ; no words? Then the white shape
    c := Grabber(), c.Grab(View, View.w / 2 - 300, View.h / 2, 600, 300), best := 0, y := 4
    while (y < 290) {
        x := 0, run := 0
        while (x < 600) {
            v := c.Pixel(x, y)
            if ((v & 255) > 240 && (v >> 8 & 255) > 240 && (v >> 16 & 255) > 240)
                run++
            else {
                if (run >= 32 && run < 110 && (!best || x - run * 2 > best.x))
                    best := {x: x - run * 2, y: y}
                run := 0
            }
            x += 4
        }
        y += 4
    }
    if !best
        return false
    ClickLoose(View.w / 2 - 300 + best.x, View.h / 2 + best.y + 6)
    return true
}
; a click while the macro counts as disconnected
ClickLoose(x, y) {
    global MouseAt := {x: Round(View.x + x), y: Round(View.y + y)}
    MouseMove MouseAt.x, MouseAt.y, 0
    Sleep 80
    Click "Down"
    Sleep 70
    Click "Up"
}
Front(hwnd) {
    try {
        if !WinActive("ahk_id " hwnd) {
            WinActivate "ahk_id " hwnd
            WinWaitActive "ahk_id " hwnd, , 2
        }
        return WinActive("ahk_id " hwnd) && ReadView(hwnd)
    }
    return false
}
OpenGame() {
    if (hwnd := FindRoblox()) {
        try WinClose "ahk_id " hwnd
        end := A_TickCount + 9000
        while (FindRoblox() && A_TickCount < end)
            if !Rest(250)
                return
        if FindRoblox()
            try ProcessClose "RobloxPlayerBeta.exe"
        Rest(1500)
    }
    link := "roblox://placeId=" FischId()
    if RegExMatch(Cfg["Server"], "^\d+$")
        link .= "&linkCode=" Cfg["Server"]
    else if (Cfg["Server"] != "")
        link := "roblox://navigation/share_links?code=" Cfg["Server"] "&type=Server"
    try Run link
    catch
        AddLog("Windows couldn't open the Roblox link")
}
; Waits until you can play. "in", "stopped", or what went wrong
WaitForGame(sec) {
    began := A_TickCount, good := 0, pressed := 0, boxes := 0, sized := 0, looked := 0, kept := 0, seen := "", away := false
    loop {
        if (State != "run")
            return "stopped"
        if (A_TickCount - began > sec * 1000)
            return seen = "" ? "Roblox didn't open" : "the game didn't load"
        if !(hwnd := FindRoblox()) {
            SetStatus("Waiting for Roblox to open")
            if !Rest(400)
                return "stopped"
            continue
        }
        if (seen != hwnd)
            seen := hwnd, sized := 0
        if (!sized && A_TickCount - began > 1500)
            sized := 1, SameSize(hwnd)
        if !Front(hwnd) {
            Rest(400)
            continue
        }
        ; still disconnected, or again?
        if GrayBox() {
            text := ScreenText(0.3, 0.3, 0.4, 0.4)
            if (A_TickCount - began > 6000 && (++boxes >= 5 || RegExMatch(text, "i)disconnect|reconnect|error code|failed|kicked") && ++boxes >= 3))
                return "disconnected again" ((code := ErrorCode(text)) != "" ? " (error " code ")" : "")
            good := 0, Rest(700)
            continue
        }
        boxes := 0
        ; right after the click the old picture can stay for a moment, so it has to go
        ; away once before it counts
        there := Reader.Level() != "" && HotbarState() != "hidden"
        if !there
            away := true
        if (there && !away && A_TickCount - began < 15000) {
            Rest(300)
            continue
        }
        if there {
            if (++good >= 3) {
                Rest(1500)
                return State = "run" ? "in" : "stopped"
            }
            Rest(500)
            continue
        }
        good := 0, wait := A_TickCount - began
        SetStatus("The game is loading")
        ; the title screen says "press any key"
        if (wait > 9000 && A_TickCount - pressed > 3500)
            pressed := A_TickCount, KeyLoose("Space")
        ; or there's something to click on first
        if (wait > 30000 && A_TickCount - looked > 9000) {
            looked := A_TickCount, lines := ReadWords(0.1, 0.1, 0.8, 0.85, 1)
            if (++kept < 5)
                KeepScreen("join", lines)
            for w in ["Press any key", "Click anywhere", "Skip", "Play", "Continue"]
                if (f := FindWords(lines, w)) {
                    ClickLoose(f.mx, f.my)
                    break
                }
        }
        Rest(600)
    }
}
KeyLoose(k) {
    Send "{" k " down}"
    Sleep 60
    Send "{" k " up}"
}
; Gives the new window the size and place that the old one had
SameSize(hwnd) {
    global Shape
    if !IsObject(Shape)
        return
    try {
        if (Shape.max && WinGetMinMax("ahk_id " hwnd) != 1)
            WinMaximize "ahk_id " hwnd
        else if (!Shape.max) {
            WinGetPos &x, &y, &w, &h, "ahk_id " hwnd
            if (Abs(w - Shape.w) + Abs(h - Shape.h) + Abs(x - Shape.x) + Abs(y - Shape.y) > 8)
                WinMove Shape.x, Shape.y, Shape.w, Shape.h, "ahk_id " hwnd
        }
    }
}
global Shape := 0
NoteShape(hwnd) {
    global Shape
    try {
        WinGetPos &x, &y, &w, &h, "ahk_id " hwnd
        Shape := {max: WinGetMinMax("ahk_id " hwnd) = 1, x: x, y: y, w: w, h: h}
    }
}
; Roblox's window is gone. Closed by you, or did it crash? If nobody touches mouse or
; keyboard for a while after that, nobody's there, and it's opened again.
NobodyThere() {
    ; in its own window it can only have broken down
    if TabIn.on
        return true
    ; the mouse isn't where the macro left it, so you closed the window
    MouseGetPos &x, &y
    if (IsObject(MouseAt) && (Abs(x - MouseAt.x) > 12 || Abs(y - MouseAt.y) > 12))
        return false
    SetStatus("Roblox closed. Opening it again soon (F3 to stop)")
    began := A_TickCount
    while (A_TickCount - began < 25000) {
        if (State != "run" || FindRoblox())
            return false
        if (A_TickCount - began > 2500 && A_TimeIdle < A_TickCount - began - 2000)
            return false
        Sleep 200
    }
    return true
}
; the link of a private server, or only its code. "" if it isn't one
ServerCode(v) {
    if RegExMatch(v, "i)privateServerLinkCode=(\d+)|linkCode=(\d+)", &m)
        return m[1] != "" ? m[1] : m[2]
    if RegExMatch(v, "i)share\?code=([0-9a-f]{16,64})", &m)
        return m[1]
    return RegExMatch(Trim(v), "^(\d{10,40}|[0-9a-f]{16,64})$") ? Trim(v) : ""
}

; ============================================================ level and bait ====
; Now and then, while waiting for a bite, looks at your level and your bait.
LookAround() {
    if (A_TickCount > Stats.levelAt) {
        Stats.levelAt := A_TickCount + 15000
        if ((v := Reader.Level()) != "")
            NewLevel(v)
    } else if (A_TickCount > Stats.baitAt) {
        Stats.baitAt := A_TickCount + 30000
        NewBait(BaitLeft())
    }
}
; a level only counts when it was read twice in a row
NewLevel(v) {
    if (v != Stats.levelSeen) {
        Stats.levelSeen := v, Stats.levelAt := A_TickCount + 400
        return
    }
    if (Stats.level = "")
        Stats.level0 := Stats.level := v
    else if (v > Stats.level && v - Stats.level <= 10) {
        Stats.level := v
        AddLog("Level up! You're level " v " now")
    }
}
LevelText() => Stats.level = "" ? "" : Stats.level = Stats.level0 ? Stats.level : Stats.level0 " to " Stats.level
NewBait(v) {
    if (v = "") {
        ; the bait list takes care of this
        if (Cfg["BaitAuto"] && Cfg["BaitList"] != "")
            return
        ; the text goes away when the last one is used
        if (Stats.bait != "" && Stats.bait <= Min(15, Cfg["BaitLow"]) && ++Stats.baitGone = 3) {
            AddLog("You're out of bait")
            if Cfg["TellBait"]
                Discord.Say("You're out of bait", "The macro keeps fishing without it.", 0xF08A7E)
            Stats.bait := ""
        } else if (Stats.bait != "" && Stats.baitGone)
            Stats.baitAt := A_TickCount + 4000
        return
    }
    was := Stats.baitSeen, Stats.baitSeen := v, Stats.baitGone := 0
    ; one odd reading doesn't count
    if (was = "" || Abs(v - was) > 6) {
        Stats.baitAt := A_TickCount + 3000
        return
    }
    Stats.bait := v
    if (v >= Cfg["BaitLow"]) {
        Stats.baitTold := false
        return
    }
    if Stats.baitTold
        return
    Stats.baitTold := true
    if (Cfg["BaitAuto"] && MoreBait())
        return
    name := BaitLine.Name(), name := name = "" || name = "?" ? "" : " " name
    AddLog("Low bait: " Commas(v) name " left")
    if Cfg["TellBait"]
        Discord.Say("Low bait", Commas(v) (name = "" ? "" : name) " left.", 0xFFB84D)
}

; ============================================================== disconnects ====
; When Roblox loses the connection it shows a plain gray box in the middle, with
; "Disconnected" and a Reconnect button. Clicking on makes no sense then.
CheckGone() {
    static next := 0, since := 0, mark := "", hits := 0
    ; never while the power bar is up, that needs every millisecond
    if (A_TickCount < next || Busy && !Reeling)
        return
    next := A_TickCount + (since ? 2000 : 4000)
    if !GrayBox() {
        since := 0, hits := 0
        return
    }
    now := Stats.casts + Stats.shakes + Stats.caught
    if (!since || now != mark)
        since := A_TickCount, mark := now
    text := ScreenText(0.3, 0.3, 0.4, 0.4)
    if RegExMatch(text, "i)disconnect|reconnect|error code|lost connection|kicked|rejoin") {
        if (++hits >= 2) {
            code := ErrorCode(text)
            Gone("You got disconnected" (code = "" ? "" : " (error " code ")"), code, text)
        }
    } else if (!Trip.busy && GrayBox(true) && A_TickCount - since > (text = "" ? 40000 : 90000))
        Gone("It looks like you got disconnected")
}
; exact: only Roblox's own gray, not any dark menu
GrayBox(exact := false) {
    static c := Grabber()
    c.Grab(View, View.w / 2 - 110, View.h / 2 - 50, 220, 100)
    seen := Map(), most := 0, color := 0
    loop 220 {
        v := c.Pixel(Mod(A_Index - 1, 22) * 10 + 3, (A_Index - 1) // 22 * 10 + 4)
        n := seen.Has(v) ? seen[v] + 1 : 1, seen[v] := n
        if (n > most)
            most := n, color := v
    }
    a := color >> 16 & 255, g := color >> 8 & 255, b := color & 255
    if (exact && Abs(a - 57) + Abs(g - 59) + Abs(b - 61) > 18)
        return false
    return most > 121 && Abs(a - g) < 9 && Abs(g - b) < 9 && g < 90
}
Gone(why, code := "", text := "") {
    global Lost
    if (State != "run" || Lost)
        return
    AddLog(why)
    no := code = "closed" ? "" : NoReturn(why " " text, code)
    if (!Cfg["Rejoin"] || code = "closed" || no != "" || Hunt.ByHand) {
        if Cfg["TellGone"]
            Discord.Say(why, (no = "" ? "" : "Not joining again: " no ".`n") SessionText(), 0xF08A7E, "", true)
        StopMacro(no = "" ? "Stopped" : "Not joining again: " no, false)
        return
    }
    if Cfg["TellGone"]
        Discord.Say(why, "Joining again by itself.`n" SessionText(), 0xF08A7E, "", true)
    ; the main loop sees this and takes it from here
    Lost := {why: why, code: code, at: A_TickCount, working: false}
}
SessionText() {
    run := Round(RunSeconds()), done := Stats.caught + Stats.unsure
    return "Fished for " (run >= 3600 ? run // 3600 " h " : "") Mod(run // 60, 60) " min and caught " done
        . (Stats.level = "" ? "" : "`nLevel " LevelText())
        . (Stats.xp ? "`n" Commas(Stats.xp) " XP" : "") (Stats.money ? "`nAbout C$" Commas(Stats.money) : "")
}
; ============================================================== the hourly report ====
; How many of each fish. Big or shiny ones count as the same fish.
NewCounts() => (m := Map(), m.CaseSense := "Off", m)
CountFish(name) => Stats.fish[name] := (Stats.fish.Has(name) ? Stats.fish[name] : 0) + 1
; Once an hour: what the last hour brought. last: the macro stops, so this is the rest
HourReport(last := false) {
    old := IsObject(Stats.hour) ? Stats.hour : {xp: 0, money: 0, caught: 0, casts: 0, green: 0, presents: 0, level: Stats.level0, fish: NewCounts(), at: 0}
    done := Stats.caught + Stats.unsure, casts := Stats.casts - Stats.unseen - old.casts, green := Stats.green - old.green, took := Round((RunSeconds() - old.at) / 60)
    Stats.hour := {xp: Stats.xp, money: Stats.money, caught: done, casts: Stats.casts - Stats.unseen, green: Stats.green, presents: Stats.presents, level: Stats.level, fish: Stats.fish.Clone(), at: RunSeconds()}
    if !last
        Stats.hourAt += 3600
    else if (done = old.caught)
        return
    from := old.level = "" ? Stats.level0 : old.level, up := Stats.level = "" ? 0 : Stats.level - from
    ; one catch can bring two fish
    list := FishList(Stats.fish, old.fish), sum := 0
    for f in list
        sum += f.n
    boxes := [["XP", "+" Commas(Stats.xp - old.xp)], ["Levels", Stats.level = "" ? "couldn't read it" : up ? "+" up "  (" from " to " Stats.level ")" : "+0  (still " Stats.level ")"], ["Coins", "about C$" Commas(Stats.money - old.money)]
        , ["Fish caught", Commas(Max(sum, done - old.caught))], ["Perfect casts", casts > 0 ? green " of " casts : "–"], ["Bait left", Stats.bait = "" ? "–" : Commas(Stats.bait)]]
    ; every fish, the most first. A box takes 1024 letters, so a long list gets two or three
    cols := Max(1, Min(3, Ceil(list.Length / 15))), tall := Ceil(list.Length / cols), left := 0
    loop list.Length ? cols : 0 {
        text := "", col := A_Index
        loop Min(tall, list.Length - (col - 1) * tall) {
            f := list[(col - 1) * tall + A_Index], line := f.n "x " f.name "`n"
            if (StrLen(text) + StrLen(line) > 1000)
                left += f.n
            else
                text .= line
        }
        boxes.Push([col = 1 ? "What you caught" : Chr(0x200B), text, cols > 1])
    }
    if left
        boxes.Push([Chr(0x200B), "and " left " more", false])
    text := Stats.presents > old.presents ? "Opened " Stats.presents - old.presents " Bottomless Present" (Stats.presents - old.presents = 1 ? "" : "s") : ""
    Discord.Say(last ? "Last " (took >= 60 ? took // 60 " h " (Mod(took, 60) ? Mod(took, 60) " min" : "") : took " minutes") : "Last hour", text, 0x7CCB62, "", last, boxes)
}
; what was caught between two counts: [{name, n}], the most first
FishList(now, old) {
    text := "", out := []
    for name, n in now
        if ((d := n - (old.Has(name) ? old[name] : 0)) > 0)
            text .= Format("{:07}", 9999999 - d) "`t" name "`t" d "`n"
    if (text = "")
        return out
    for line in StrSplit(Sort(RTrim(text, "`n")), "`n")
        v := StrSplit(line, "`t"), out.Push({name: v[2], n: Integer(v[3])})
    return out
}

; ================================================================== Discord ====
; Sends messages to a channel of yours with a webhook. The link is kept only in
; FischMacro.ini on this PC, and the macro only ever sends to discord.com. Sending
; happens in the background, between casts and reels.
class Discord {
    static host := "https://discord.com", queue := [], busy := 0, since := 0, nextAt := 0, said := ""
    ; keeps the part of the link that matters, "" if it isn't a webhook link
    static Trim(v) => RegExMatch(v, "i)^\s*(?:https://(?:\w+\.)?discord(?:app)?\.com/api/(?:v\d+/)?webhooks/)?(\d{15,22}/[\w-]{40,100})/?(?:\?\S*)?\s*$", &m) ? m[1] : ""
    ; boxes: small numbers with a title, [title, text, side by side?]
    static Say(title, text, color, picture := "", keep := false, boxes := 0) {
        if (Cfg["Webhook"] = "")
            return
        if (this.queue.Length > 20)
            this.queue.RemoveAt(this.busy ? 2 : 1)
        this.queue.Push({title: title, text: text, color: color, picture: picture, keep: keep, boxes: boxes, tries: 0, at: FormatTime(, "HH:mm")})
        this.Tell("Sending")
    }
    static Tell(text) {
        if (this.said != text)
            this.said := text, Ui.dirty := true
    }
    ; called four times a second
    static Pump() {
        if this.busy {
            this.Check()
            return
        }
        if (!this.queue.Length || A_TickCount < this.nextAt)
            return
        if (Cfg["Webhook"] = "") {
            this.queue := []
            return
        }
        m := this.queue[1], edge := ""
        try {
            q := ComObject("Msxml2.ServerXMLHTTP.6.0")
                        q.setTimeouts(8000, 8000, 10000, 15000)
            q.open("POST", this.host "/api/webhooks/" Cfg["Webhook"], true)
            if (m.picture != "" && FileExist(m.picture))
                edge := "----FischMacro" A_TickCount
            q.setRequestHeader("Content-Type", edge = "" ? "application/json" : "multipart/form-data; boundary=" edge)
            q.send(this.Body(m, edge))
            this.busy := q, this.since := A_TickCount
        } catch
            this.Again()
    }
    static Check() {
        try done := this.busy.readyState = 4
        catch {
            this.busy := 0, this.Again()
            return
        }
        if !done {
            if (A_TickCount - this.since > 30000) {
                try this.busy.abort()
                this.busy := 0, this.Again()
            }
            return
        }
        code := 0
        try code := this.busy.status
        this.busy := 0
        if (code >= 200 && code < 300) {
            this.queue.RemoveAt(1), this.nextAt := A_TickCount + 1500
            this.Tell("Last message sent at " FormatTime(, "HH:mm"))
        } else if (code = 401 || code = 403 || code = 404) {
            this.queue := [], this.Tell("Discord says this link doesn't work anymore")
            AddLog("Discord says the webhook link doesn't work anymore. Paste a new one on the Alerts page")
        } else
            this.Again(code = 429 ? 10000 : 0)
    }
    ; no luck: try again later. A disconnect may take the internet with it, so
    ; those messages are kept for longer.
    static Again(ms := 0) {
        m := this.queue[1], m.tries++
        this.nextAt := A_TickCount + (ms ? ms : m.keep ? 20000 : 6000)
        if (m.tries < (m.keep ? 90 : 4)) {
            this.Tell("Couldn't reach Discord. Trying again")
            return
        }
        this.queue.RemoveAt(1), this.Tell("Couldn't reach Discord")
        AddLog("Couldn't send a message to Discord")
    }
    static Body(m, edge) {
        more := ""
        if m.boxes
            for b in m.boxes
                more .= (more = "" ? "" : ",") '{"name":' this.Quote(b[1]) ',"value":' this.Quote(b[2]) ',"inline":' (b.Length < 3 || b[3] ? "true" : "false") "}"
        json := '{"username":"Fisch Macro","allowed_mentions":{"parse":[]},"embeds":[{"title":' this.Quote(m.title) ',"description":' this.Quote(m.text)
            . (more = "" ? "" : ',"fields":[' more "]") ',"color":' m.color ',"footer":{"text":' this.Quote(m.at) '}' (edge = "" ? "" : ',"image":{"url":"attachment://catch.jpg"}') '}]}'
        if (edge = "")
            return this.Bytes([json])
        return this.Bytes(["--" edge "`r`nContent-Disposition: form-data; name=`"payload_json`"`r`nContent-Type: application/json`r`n`r`n" json "`r`n--" edge
            . "`r`nContent-Disposition: form-data; name=`"files[0]`"; filename=`"catch.jpg`"`r`nContent-Type: image/jpeg`r`n`r`n", FileRead(m.picture, "RAW"), "`r`n--" edge "--`r`n"])
    }
    static Quote(s) {
        s := StrReplace(StrReplace(StrReplace(s, "\", "\\"), '"', '\"'), "`n", "\n")
        return '"' RegExReplace(s, "[\x00-\x1F]") '"'
    }
    ; joins texts and files into the kind of array a web request wants
    static Bytes(list) {
        size := 0, all := []
        for v in list {
            if !IsObject(v)
                b := Buffer(StrPut(v, "UTF-8") - 1), StrPut(v, b, "UTF-8")
            else
                b := v
            all.Push(b), size += b.Size
        }
        a := ComObjArray(0x11, size), DllCall("oleaut32\SafeArrayAccessData", "ptr", ComObjValue(a), "ptr*", &p := 0)
        for b in all
            DllCall("RtlMoveMemory", "ptr", p, "ptr", b, "uptr", b.Size), p += b.Size
        DllCall("oleaut32\SafeArrayUnaccessData", "ptr", ComObjValue(a))
        return a
    }
}
PasteWebhook() {
    v := Discord.Trim(A_Clipboard)
    if (v = "")
        Discord.Tell("That's not a webhook link. Copy it in Discord first")
    else
        PutSetting("Webhook", v), Discord.Tell("Link saved. Now press Send a test")
    Refresh()
}
TestWebhook() {
    if (Cfg["Webhook"] = "")
        Discord.Tell("Paste your webhook link first")
    else
        Discord.Say("It works", "Fisch Macro can send you messages here now.", 0x7CCB62)
    Refresh()
}
ForgetWebhook() {
    PutSetting("Webhook", ""), Discord.queue := [], Discord.Tell("Link removed")
    Refresh()
}

; ============================================================ what you catch ====
; Reads the two things the game shows after a catch: "+204.75xp" at the top, and
; "You just caught a Big Hexed Great White Shark at 1,340kg!" near the bottom.
; The game always uses the same font at the same size, so the reader knows what
; every letter looks like and checks which ones fit.
;
; Prices (C$ per kg) and mutation multipliers come from fischcalculator.com
; and fischipedia.org, December 2026.
; Every fish: what it likes and where it lives, from the Fisch Wiki (fischipedia.org), from
; public lists made from it, and from guides for the newest events. December 2026.
; name;rarity place bait weather time season;fish radar spot;C$ per kg;usual kg;usual C$
BookText() => (
      "8-Bit Mr. Tentacles;001000-0;;7553.57;1.4|Abadhah Chromis;20k012N2;;625;0.15|Abaia;70a1n0N0;;0.267;95000|Abyss Dart;000073N1;;2.22;122.5|Abyss Flicker"
    . ";0000o3N1;;24.3;78|Abyss Snapper;20s012-3;;27.5;2.75|Abyssacuda;11c030-5;;33.5;8.25|Abyssal Bearded Seadevil;20H060-1;;2.6;29|Abyssal Devourer;60Z0a0N"
    . "0;;1.48;1800|Abyssal Goliath;6150a0N0;;2.94;950|Abyssal Grenadier;60f014N1;;13.5;160|Abyssal King;50Z0a0N0;;3.43;450|Abyssal Maw;01l000-0;;1.71;1150|A"
    . "byssal Skate;60l0y1N2;;260;10|Abyssal Slickhead;30f033N2;;7.29;4.5|Abyssborn Monstrosity;80G0d3N1;;1.29;4080|Acanthodii;4080x0-1;;13.4;14.5|Admin Bait"
    . " Crate;001020-0;;1250;8|Admin Crate;001020-0;;1250;8|Admin Fish Barrel;001020-0;;666.67;15|Admin Relic;001000-0;;166.67;21|Adumbral Shark;51b011N1;;11"
    . ".9;150|Aegisbreaker Ray;11o045N0;;6.11;60|Aetherfin;c0c000-0;;6;5000.5|African Butterflyfish;10a063D3;;650;0.5|Akkorokamui;a02120-0;;0.006;2500000|Alc"
    . "hemist Alligator;0060l2-3;;11.7|Algae Lurker;000071D4;;2.83;126|Alien Buddy;0010U0-0;;22500;0.25|Alien Hat;0010U0-0;;90000;0.1|Alligator;50y019N4;2670"
    . ",130,-710;6.33;225|Alligator Gar;10c000-2;;7.67;32.5|Altarfin Grouper;11b079-3;;6.74;50|Amberjack;202037D4;1520,130,-2470;2.88;30|Amberleaf Carp;20j0Z"
    . "6-3;;70.9;4.75|Amblypterus;61r010D0;;16.8;125|Amethyst;e08000-0;;93.8;1.2|Ancestral Abaia;80a1n0N0;;0.288;175000|Ancestral Pliosaur;80O0b2N1;;0.264;17"
    . "5000|Anchor;60F020-0;;0.41;10000|Anchovy;30r001D4;130,135,630;167;0.2|Ancient Algae;003000-0;;10;3.75|Ancient Coelacanth;50d011-2;;30;80|Ancient Depth"
    . " Serpent;70u0a0N0;;31.6;750|Ancient Eel;50u0j0N5;;9.78;150|Ancient Fragment;d08000-0;;5000;0.1|Ancient Goldwraith;80D0h0N0;;0.115;550000|Ancient Hamme"
    . "rhead Shark;a1F0b4D4;;1.06;36500|Ancient Kraken;80Z0b0N0;;0.176;175000|Ancient Lobster;003002N9;4806,131,125;200;42.5|Ancient Megalodon;7080b0-0;;0.53"
    . "6;60000|Ancient Orca;8020b0-0;;5.7;2250|Ancient Serpent Skull;018000-0;;120;7.5|Ancient Serpent Spine;018000-0;;100;5.5|Ancient Wood;50t000-0;;7500;0."
    . "15|Andaman Shortnose Chimaera;30g011D2;;26.67;2|Angelfish;40c051-0;-1500,135,615;110;1.25|Anglerfish;102072N7;;175;1.25|Anglers Lantern;70H000-0;;2463"
    . ";1.9|Anomalocaris;208030N0;5504,143,-321;2.73;25|Antarctic Icefish;10Q0c0-1;;82.5;2.5|Antarctic Whitefish;207052D9;;60;1.25|Apex Leviathan;0000d2-0;;0"
    . ".02;650000|Aphrodite Anthias;60a0y1D4;;2800;1|Aqua Scribe;30B081D0;;47.27;0.75|Aquatic Tackle Box;40k020-0;;23.53;17|Arapaima;10c039-0;-1765,140,600;1"
    . ".76;150|Arbiter Snailfish;50g0t3N2;;2875;0.5|Arcflash Koi;40K084D8;;18.7;10|Arctic Char;20o060-8;2350,130,2230;18.7;4|Argosgeorgiae Snailfish;10l0B1N4"
    . ";;1440;0.35|Armorhead;40D001D2;;0.13;1250|Ash-Cloud Angelfish;20S081D3;;267;0.55|Ashclaw;a0I0j0-0;;0.088;350000|Ashcloud Archerfish;01f0j2-0;;15;1300|"
    . "Ashen Gem;e0i000-0;;14133.33;1.5|Ashscale Minnow;000042D3;;1.67;15|Ashy Pearl;30i000-0;;250;0.25|Atlantean Alchemist;10C011N0;;8.9;30|Atlantean Anchov"
    . "y;30C000-0;;63.75;0.5|Atlantean Guardian;40C010-0;;28.1;6|Atlantean Sardine;30B000D0;;51;0.65|Atlantic Dragonfish;40g013N4;;933;0.2|Atlantic Goliath G"
    . "rouper;50T0b7D2;;0.0411;32500|Atlantic Halosaur;20O041D2;;0.11;950|Atolla Jellyfish;6120a2N3;;70.5;35|Auric Angelfish;10J0m1D2;;74.3;4.5|Aurora Gar;60"
    . "7031N1;;667;3.75|Aurora Pearl;60c000-0;;6250;0.25|Aurora Trout;6160a1N1;;8.24;300|Awakened Omnithal;80V0d2N1;;0.149;350000|Axolotl;50c060N8;;1089;1|Az"
    . "ure Prowler;0000g1N3;;7.29;168|Azure Studfish;00w0f0-0;;24;1.7|Azureback Haddock School;000002D9;832,78,2558;5.73;46.5|Baby Bloop Fish;7020d3N3;;35.9;"
    . "125|Baby Chick;01D001-4;;750;0.15|Baby Lovestorm Eel;0011r0-0;;7895;1.7|Baby Lovestorm Turtle;0011r0-0;;6000;2.3|Baby Nessie;00b130N3;;288;25|Baby Oak"
    . "ling;70j1c1D0;;250;0.15|Baby Pond Emperor;70o071-1;;1678;1.25|Baby's First Balloon;01q000-0;;41666.67;0.2|Bait Crate;203020-0;;9.38;8|Banana;8081h3-2;"
    . ";5688;0.7|Banana Eel;00a0u2N2;;187;1|Banded Dragonfish;40k073N3;;900;0.2|Banded Snailfish;60g0y2N1;;7600;0.3|Banditfish;10z060-4;-1500,-235,-2855;17.6"
    . ";17.5|Barbed Shark;50z010-0;;2.18;825|Barracuda;202050D0;885,135,600;10.1;8.25|Barracuda's Spine;018000-0;;10;3.75|Barreleye Fish;60u0e0N2;;447;10|Bas"
    . "alt;90I020-0;-1962,145,275;0.71;18|Basalt Behemoth;50S023N0;;0.922;2200|Basalt Loach;30i000-1;;34.1;3.8|Basalt Pike;000033N1;;0.799;156|Basic Present;"
    . "00A020-0;;13.3;9|Basketback Tortoise;01D1Q1D4;;3.48;12750|Batfish;30T041D2;;8.75;5|Battlescarred Serpent;00s010-0;;22.1;5|Bauble Bass;009001-1;;136.4;"
    . "1.9|BBQ Bass;00502bN2;;68.24;6.25|Beach Ball Pufferfish;00x001N2;;143;1.75|Beach Bucket;005000-2;;36;1.75|Beach Crate;00x020-0;;62.5;8|Beach Radio;005"
    . "020-2;;102;5|Beach Towel;005000-2;;40;1.75|Beach Umbrella;001000-0;;357.14;6|Beached Relic;005000-0;;750;20|Beamtail Koi;20J081D5;;12.9;8|Bearded Toad"
    . "fish;0001t0-0;;217;11|Bee;51n1B1D2;;750;0.15|Bellfin;009001-1;;125.56;2.1|Beluga;a02071N5;;5.99;1900|Bent Harpoon;90g020-0;;3.33;2.25|Bigeye Houndshar"
    . "k;40O011N8;;0.1;1650|Bigeye Trevally;40T034N6;;110;1.65|Bigfin Squid;10g0o2N3;;11.7;162.5|Bigspine Spookfish;10g072D4;;350;1.25|Birgeria;41r050D0;;1.8"
    . "5;85|Birthday Cake;01q000-0;;5740.74;2.25|Birthday Colossal Squid;01C180-0;;7.5|Birthday Dumbo Octopus;01q000-0;;1310;2.95|Birthday Gift;01q000-0;;110"
    . ";26|Birthday Goldfish;01q000-0;;1100;3.5|Birthday Isonade;01C180-0;;6.92|Birthday Leviathan;01C180-0;;0.148|Birthday Megalodon;01q000-0;;0.298;58510|B"
    . "irthday Profane Leviathan;01C180-0;;0.179|Birthday Squid;01q000-0;;2037.04;1.7|Black Dragon Fish;10u0e0N0;;8.53;27.5|Black Ghost Knifefish;10p062N3;;2"
    . "2.7;10|Black Grouper;0000b2N1;;2.78;11500|Black Iron Bucket;0011W0-1;;2836.25;2.5|Black Scabbardfish;60O074N7;;21.4;125|Black Snoek;50D034N3;;52.8;25|"
    . "Black Swallower;000033N1;;3.44;22.5|Black Veil Ray;01m000-0;;22;3|Black-mouth Beardfish;20g0n1D3;;217;0.6|Blackcap Basslet;10a0s1N2;;407;1|Blackfin Ba"
    . "rracuda;50O031N2;;59.8;25|Blackfin Icefish;20O041-1;;0.583;190|Blackfish;20o050N0;;55;1.25|Blackmouth Catshark;60D001N6;;8.33;375|Blackspot Tuskfish;4"
    . "0D001D2;;0.08;1900|Bladeback Perch;20M044D0;;25;4|Blarney McBreeze;01w0O3-4;;34.38;112.5|Blazebelly;0000j1D4;;0.35;870|Blight Idol;80q0j0-3;;56000;0.4"
    . "|Blight Pufferfish;20q0w0-0;;183;1|Blind Swamp Eel;40f053N2;;37;3.9|Blinking Egg;0011X0-1;;2390.5;2.5|Blisterback Blenny;60R011D2;;1.25;1900|Blistered"
    . " Eel;01f054-0;;15.8;15.25|Blisterfish;30G053N3;;32;1.4|Blobfish;702040-0;;1250;4.4|Blobfish School;000002N9;125,78,-732;205;54|Bloodfang Barracuda;50M"
    . "015N0;;22.2;60|Bloodscript Eel;01l000-0;;151;31.5|Bloom Sprout;30h051D4;-2421,-326,-3076;50;1.85|Bloomback Turtle;10h1j0D2;;21.3;33|Bloomfin Trout;20j"
    . "0Z1-4;;119;2.2|Bloomtail;0000g3N4;;13.2;210|Bloop Cosmetic Crate;803020-0;;495.05;10.05|Bloop Fish;a020d3N3;;0.127;350000|Bloxy Cola;001000-0;;1057.5;"
    . "5.7|Blue Energy Crystal;603000-0;20125,211,5449;500;3.75|Blue Foamtail;000094D2;;10.83;4|Blue Galapagos Octopus;70z083-2;;21775;0.15|Blue Langanose;40"
    . "v081-1;;1.22;120|Blue Ribbon Eel;112092N3;;66;3.25|Blue Sea Slug;8120w2N1;;10531;0.45|Blue Tang;20c090D2;-1465,125,525;72.7;0.9|Blue Whale;702040-2;;0"
    . ".0483;215000|Bluefin Tuna;102030-2;-1300,125,1515;1.6;160|Bluefin Tuna School;000001-6;655,73,1560;3.13;26.25|Bluefish;41p091D2;;259;0.65|Bluegem Ange"
    . "lfish;30m040-0;;5;6.5|Bluegill;30o061-5;3070,130,2600;85;0.35|Bluehead Wrasse;0000A1D2;;350;0.5|Bluelip Batfish;312053D1;;8.33;4|Bluesteel Egg;0011Y0-"
    . "1;;3170.75;2.5|Bluntnose Sixgill Shark;30l011N1;;0.17;325|Boarfish;0000r3N1;;3.33;38|Bog Lantern Goby;50v0o2-1;;427;2.75|Bog Skulker;30q1x3-3;;56;2.15"
    . "|Bogscale;000052D3;;5;5|Bombastic Egg;0011Z0-1;;3084.75;2.5|Bone;903020-0;;12;1.75|Bone Lanternfish;01m000-0;;22;3|Bone Turkey;01W0X0-3;;675;19|Bone-P"
    . "late Dace;20d061-2;;25.6;3|Boot;903020-0;;12.5;1.2|Boots;702020-0;;3482;1.25|Boreal Man o' War;607033N1;;1150;2.5|Borealis Snapper;517011N1;;12;120|Bo"
    . "ulder;c1p000-0;;0.01;1000|Bouncing Egg;001200-1;;2672;2.5|Bountiful Bait Crate;00E020-3;;62.5;8|Bowfin;20y053N5;2445,125,-795;18.3;4.5|Box of Chocolat"
    . "e;00n000-0;;333.33;1.5|Brackscale;000083-4;;1.75;42|Brainfreeze Egg;001210-1;;2836.25;2.5|Brainy Smurf;019003-0;;242.86;15|Breaker Moth;0000q2N4;;13.8"
    . ";55|Bream;30r052D9;;19.26;1.9|Brickhorse;00w0f0-0;;63.64;3.75|Brighteyes Egg;001220-1;;2531.25;2.5|Brimstone Angler;0000r2N3;;5.18;334.5|Brine Phantom"
    . ";511012N3;;2.98;565|Brine Shrimp;211000D0;;363;0.2|Brine Sovereign;711013N0;;7.99;1555|Brined Turkey;01X0X0-3;;675;19|Brinicle;907028N1;;1.5;5.5|Broke"
    . "n Arrow;90J000-0;;12.5;0.25|Broken Flashlight;90k020-0;;10;0.35|Broken Floppy;0010i0-0;;1500;9|Broken Gear;90K000-0;;12.5;0.25|Broken Scylla;001000-0;"
    . ";;35000000;6300|Bronze Corydoras;20p193D8;;23.11;3|Broomstick Bass;006154-3;;23.3|Bubblegum Blobfish;0060p4-3;;11.4|Buccaneer Barracuda;20P0e0N1;;4.48"
    . ";17|Bulb Bass;01B001N1|Bull Shark;502019-4;;13.8;110|Bumpy Snailfish;20F041-1;;0.9;125|Buoy Bass;0050u0-2;;55.71;5.5|Burbot;20o032-3;;32;2.25|Burnt Be"
    . "tta;01f074-0;;3.75;500|Butterfly;10h1k1D2;;2166.67;0.2|Butterfly (emoji);80h1k1D2;;14813.33;0.2|Butterflyfish;20c098D0;;73.3;0.85|Cabana Carp;00a0C1N2"
    . ";;1286;2.25|Cactus-Feeder Barb;20d0M1-2;;27.5;2.5|Calcified Trilobite;30d001-2;;25;1.25|Canary Seed;f0h000-0;;1666.67;0.2|Candle Carp;00b0P4N3;;57.1;4"
    . ".5|Candy Cane;009001-1;;166.67;1.3|Candy Cane Carp;00A0Q0D1;;15;3|Candy Cane Cocoa;0040J3N1;;175;1.8|Candy Cane Cod;009001-1;;103.33;1.5|Candy Corn Co"
    . "d;00b0R0D3;;40;6|Candy Corn Pack;0060p1D3|Candy Fish;01s091-1;;200;0.75|Canopy Dartfish;30j0Y6D2;;85.7;1.1|Canopy Tetra;000091D1;;6.25;11|Captain's Go"
    . "ldfish;60P0a0D2;;2124;1.75|Capybass;00e081-3;;20;50|Caramel Chub;00b0D1N3;;83.3;2|Carbon Crate;103020-0;;21.1;16|Cardinal Studfish;00w0f0-0;;74.07;3.6"
    . "5|Cardinal Tetra;30p0Z1D2;;17;2|Carol Carp;009001-1;;96.09;1.75|Carp;20r0c0-0;560,145,600;21.6;3|Carrot Eel;21h004-4;;18.6;4.3|Carrot Goldfish;31h001-"
    . "4;;16.67;2|Carrot Minnow;21h002-4;;19.8;3.7|Carrot Nose;004001D1;;171;1.4|Carrot Pufferfish;31h003-4;;13.89;2.6|Carrot Salmon;11h001-4;;40;5.9|Carrot "
    . "Shark;71h004-4;;115;31|Carrot Snapper;61h002-4;;255;9|Carrot Turkey;01Y160-3;;675;19|Carrot Turtle;51h001-4;;78.4;16|Cataclysm Carp;c0r000-0;;6;5000.5"
    . "|Catfish;10y052N6;;23.5;10|Cathulid;70f072N3;;625;6.75|Cathulith;70f072N4;;16.8;250|Cauldron Catfish;0060l3-3;;10|Caustic Starwyrm;8111M3N0;;1.98;2150"
    . "0|Cave Angel Fish;70f061D2;;743;7.5|Cave Loach;30f052D3;;17;1.9|Celestial Crab;30702eD0;;91.67;0.4|Celestial Koi;60C0a3N1;;3.06;750|Celestial Pearl Da"
    . "nio;30a051D5;;150;0.2|Chargeback Bass;20K03cD6;;7.89;13|Charred Coelacanth;10R071N6;;7.65;60|Charybdis;a02120N0;;0.00638;2500000|Chasm Leech;60G0g2-1;"
    . ";1291;2|Cheezburger;001000-0;;1057.5;5.7|Chestnut Chub;004002-1;;31.58;1.9|Chillback Whitefish;417050-1;;39.5;4|Chillfin Chimaera;61G010N1;;1.31;1750|"
    . "Chillfin Herring;116080D1;;48.7;5|Chillin' Crab;0050ubD2;;128.57;2.5|Chillshadow Chub;21G061D0;;67.5;1.1|Chinfish;20t003-7;-625,130,-950;26.3;3|Chinoo"
    . "k Salmon;40X030-3;-305,125,1625;5.63;25|Chipped Crown;90L000-0;;12.5;0.25|Chlorophage;60q084-3;;168;22.5|Christmas Ancient Kraken;001000-0;;0.176;1750"
    . "00|Christmas Ancient Megalodon;001000-0;;0.536;60000|Christmas Bloop Fish;001000-0;;0.127;350000|Christmas Kraken;001000-0;;0.208;115000|Christmas Lev"
    . "iathan;001000-0;;0.148;290000|Christmas Lights;004002N1;;170;2|Christmas Megalodon;001000-0;;0.466;58500|Christmas Mossjaw;001000-0;;0.0686;500000|Chr"
    . "istmas Phantom Megalodon;001000-0;;0.672;58500|Christmas Scylla;001000-0;;0.0885;350000|Christmas Tree Trout;004001D1;;42.31;2.6|Christmas-Starfish;00"
    . "40J1N1;;163.64;2.2|Chronos Deep Swimmer;40B0a0-0;;23.1;7.75|Chub;30c080D2;;17.33;2|Cinder Carp;01f031-0;;75;6.5|Cinder Crystal;e0i000-0;;24500;1|Cinde"
    . "r Dart;000062-4;;4.65;190.5|Cinder-Crust Gar;10S033D2;;12.6;52.5|Cindercoil Eel;50i0F1-2;;129;21|Cinnamon Cod;0040K3N1;;35.42;2.4|Cinnamon Gumdrop;01R"
    . "000-1|Cladoselache;308050D0;;2.25;21|Clam;40c082-0;-2028,130,541;215;0.95|Claw Gill;018000-0;;20;2.25|Claypan Guppy;50d0c1-2;;463;5|Cloud;001000-0;;52"
    . "5;18|Clout Carp;01L0c1-2;;629;3.25|Clover Carp;0100k1-4;;1533;2.75|Clown Brickfish;00w0f0-0;;100;0.55|Clowned Triggerfish;30U0q1D2;;9.09;3.45|Clownfis"
    . "h;20c092-2;-1520,125,520;180;0.35|Cluckfin;00e091-2;;6.41;24.25|Clumsy Smurf;019003-0;;185.71;15|Coal Cod;004005-1;;52.78;1.8|Coalfin Darter;20i003-1;"
    . ";120;1.75|Coastal Crate;005000-2;;62.5;8|Cobalt Angelfish;20U053N1;;12.2;6|Cobia;108063-6;5983,125,1007;4.77;55|Cobweb Cod;0061u0-3;;21.1|Cockatoo Squ"
    . "id;40z030Na;-1645,-205,-2790;117;1.2|Coconut;00x1d8-2;;1320;1|Coconut Crabstle;00a0C1N2;;108;4|Cod;202032-9;-615,135,600;10.8;6|Coelacanth;102001N8;;3"
    . "4.5;8.5|Coffin;006000-3|Coffin Crab;00b0D3D3;;33.3;10|Coin Piranha;10m020-0;;10.3;20|Coin Squid;40m020-0;;6.83;20|Coin Triggerfish;30m0c0-0;;5.56;5.9|"
    . "Colossal Ancient Dragon;71d0b1-5;;0.0875;250000|Colossal Blue Dragon;7120b1-5;;0.0833;175000|Colossal Carp;215080D0;;21.2;3.5|Colossal Ethereal Dragon"
    . ";8120a0-0;;0.1;250000|Colossal Flower;40h031D2;;9.17;105|Colossal Nico;001000-0;;1;90|Colossal Saccopharynx;20H094-0;;0.54;140|Colossal Squid;6020x2N1"
    . ";;7.13;950|Colossal Whale Shark;a1F0x1D6;;0.0327|Colossus Reef Titan;80T0e0-0;;0.486;117500|Column Crawler;30B050-0;;43.33;0.85|Comb Cluster;11n1z1D2;"
    . ";111.43;6.25|Comb Jelly;607041N5;;14000;0.2|Combscale Bass;21n030-2;;70;4.25|Comically Ginormous Nico;001000-0;;0.4;90000|Common Crate;203020-0;-1140,"
    . "125,-1076;12.5;8|Common Fangtooth;20g0n2N1;;500;0.2|Communication Circuit;90t020-0;;221.43;1.3|Compact Disc;003020-0;;200;1.3|Coney Grouper;000064D4;;"
    . "3.27;34.5|Confetti Carp;01t001-1;;675;2.5|Confetti Shark;01x0e0-0;;10;100|Conger Eel;10F019N7;;7.6;30|Cookie;00A0G0-0;;33.33;0.35|Cookiecutter Shark;1"
    . "020c8N5;;235;1|Cooler Catfish;005022N2;;65.33;5.5|Copper Rockfish;30O041D5;;19;3|Coral Chromis;31i090-0;;26;1.25|Coral Emperor;51i010-0;;67.9;22.5|Cor"
    . "al Geode;40z020-0;;5.56;18|Coral Guard;21i040-0;;12;6.5|Coral Turkey;00E060-3;;675;19|Coralwing Guppy School;000001D6;977,78,1563;43.1;38|Cornetfish;3"
    . "0V041D2;;2.83;19|Corpse Cod;0060l0N3;;16.7|Corrupted Floppy;001000-0;;160.71;50|Corrupted Kraken;001000-0;;0.161;50000|Corrupted Megalodon;001000-0;;0"
    . ".162;50000|Corrupted Mosslurker;001000-0;;0.0161;500000|Corrupted Scylla;001000-0;;0.0429;500000|Corsair Grouper;30P080D4;;2.5;12.5|Cosmic Relic;b0300"
    . "0-0;;400;50|Countdown Perch;01x0w0-0;;4;400|Cousin Tentacles;001000-0;;7553.57;1.4|Crab;202000-8;;72.9;1|Crab Floatie;005000-2;;760;1.75|Crab Stud;00w"
    . "0f0-0;;56.25;5.15|Crabby Coconut;0050u4N2;;120;2.9|Cracked Egg;001230-1;;2643.75;2.5|Crackfin Minnow;31b090-0;;170;0.25|Crag Turkey;01Z0X0-3;;675;19|C"
    . "rag-Crab;80i0j1D2;;313;80|Cragscale;000032N3;;0.807;394.5|Crawling Angler;10G0h2N3;;32;8.75|Crescent Fish;207031N7;;104;0.75|Crescent Madtom;10v0A3-1;"
    . ";37.6;6|Crested Relic;b0a000-0;;240;50|Crested Turkey;0200X0-3;;675;19|Crestscale;000084-2;;3.5;21|Crevice Sturgeon;11b083-1;;8.42;37|Crocokoi;00e032-"
    . "3;;0.5;950|Crown Bass;502072N2;;313;4|Crowned Anglerfish;70H0a2N3;;0.107;95000|Crowned Royal Gramma;30m050-0;;1.67;19.5|Crushed Diving Helmet;90l020-0"
    . ";;1.5;7|Crustal Colossus;c0t000-0;;6;5000.5|Cryo Coelacanth;113041-3;;16.8;14|Cryoshock Serpent;009001-1;;0.0794;6500;51593.8|Cryoskin;313000-0;;6.63;"
    . "5.5|Crypt Crab;0061v0N3;;22.5|Crystal Carp;01y1i0-0;;208;1.4|Crystal Chorus;20C041N1;;22;3.75|Crystal Corydoras;50Y0a1N3;;4.55;275|Crystal Frilled Sha"
    . "rk;51k043N2;;0.25;3700|Crystal Geode;51u000-0;;125;10|Crystal Lobster;51k003N2;;30.6;37|Crystal Turkey;021170-3;;675;19|Crystal Wrasse;41i060-0;;24.1;"
    . "6.5|Crystallized Seadragon;70Y0b4-4;;0.0881;110000|Cupid Crab;00n001-1;20675,134,-18044;128.57;0.95|Cupid Relic;00n000-0;20750,199,-17988;500;15|Curre"
    . "nttail Bass;20L03cD8;;8.06;12.5|Cursed Eel;10P0j3N1;;16.1;16.5|Cursed Thread;0000h1D2;;3.81;10.5|Cusk Eel;10V072N1;;0.18;1250|Cutlass Fish;40P050D4;-2"
    . "645,130,1410;9.2;16.5|Cuttlefish;607072N2;;1075;2.5|Cyan Seed;f0h000-0;;1666.67;0.2|Cyclone Mako;10s014-4;;4.36;60|Cyclone Scorpionfish;10W083-0;;3.14"
    . ";83|Dance Floor;001140-0;;100;25.5|Danionella Cerebrum;20a063N8;;1300;0.1|Dark Snailfish;30g0L2D3;;162.5;0.25|Dasyatis;01g000-0;;26.7;175|Dave;001240-"
    . "0;;1.23;80.5|Dawnflare Eel;50J076D5;;57;34|Decayed Dace;006150-3;;50|Deep Behemoth;5150a0N0;;3.43;450|Deep Crownfish;50C001D0;;18;75|Deep Emperor;5150"
    . "10N0;;4.04;375|Deep Freeze Devilfish;413073-3;;11.4;14|Deep One;10Z0a0N0;;7.58;32.5|Deep Pearl;50c000-0;;3750;0.25|Deep Sea Fragment;d08000-0;5841,81,"
    . "388;;0.1|Deep Tackle Box;10k020-0;;25;18|Deep-sea Anglerfish;30l0L1N4;;26.67;2|Deep-sea Dragonfish;30u0e0N0;;13;2.4|Deep-sea Hatchetfish;30u080N0;957,"
    . "-750,1440;14.57;2|Deep-sea Lizardfish;50k0t3N1;;467;3|Deeplight Footballfish;10H081-4;;8.15;28.75|Deepwater Stingray;40V071N7;;29;9|Default Subspace T"
    . "ripmine;g01000-0;;52.43|Delangle's Eelpout;10l0B3N1;;967;0.4|Depth Drifter;0000k4-2;;4.17;1260|Depth Lurker;000062-3;;2.5;42.5|Depth Octopus;40u0m0D0;"
    . ";28.1;5.5|Designer Shades;005000-2;;1000;0.2|Destroyed Fossil;903000D0;;7.78;2.75|Device Display;902020-0;;833.33;0.25|Devil Scorpionfish;20g0n1N3;;52"
    . ";1.65|Dewdrop Dab;30h0Y1-4;;75;0.8|Diamond Daisy;60h0r1D2;;15625;0.3|Diamond Discus;20Y091D1;;0.594;127.5|Dino Turkey;022170-3;;675;19|Dinoflagellates"
    . ";4120w0N4;;1125;0.15|Diplomystus;01g000-0;;50;30|Diplurus;51r040D0;;11;120|Disco Ball;001140-0;;100;25.5|Disguised Floppy;0010i0-0;;1500;9|Disposable "
    . "Camera;005000-2;;500;0.3|Dissolved Bone;911020-0;;50;0.35|Divine Aberrant;41o03cD0;;7.71;23.5|DJ Spinopus;61k1E1N5;;0.21;7500|Dobhar;0060paN3;;15.6|Do"
    . "ctorfish Tang;000041D2;;22.2;6|Dogefin;0010g1N1;;141;30.25|Dolphin;502031D5;;9.38;175|Doomed Relic;0060laN3|Doomed Skull;0060laN3|Dove;00n0E3N1;;1250;"
    . "1.2|Dr. Ishmael;001000-0;;7553.57;1.4|Dreadfin;a020b2N0;;0.33;90000|Dreaming Aberration;70G0g2N4;;108;30.5|Drift Claw;000043N3;;0.33;83|Driftfin;00006"
    . "3N3;;7.35;45|Drifting Gildfin;000042N3;;7.78;3|Driftwood;903020-0;;16.7;0.6|Dripstone;90F1w0-0;;;100000;366.7|Dryskin Minnow;30d061-2;;30;0.9|Duckfin "
    . "Tuna;00e091-4;;1.67;237.5|Ducky Turkey;023170-3;;675;19|Dumbo Octopus;50c053-4;;456;2.75|Dumbo Octopus Floatie;005000-2;;760;1.75|Dune Relic;b0d000-0;"
    . ";238;21|Dune-Stalker Eel;50d041N2;;40.5;57.5|Duneseat Crustacean;10d0M1-2;;13.6;15.5|Dunkleosteus;508030D0;;0.634;2100|Duskbriar Gar;10j034-3;;10.3;80"
    . "|Duskscale Carp;30N051N3;;28.57;1.9|Duskwave Herring School;000004N9;-725,78,-3;153;42.5|Dusky Blobfish;00s0a0N0;;8.4;35|Dustscale Dace;31b050-0;;105."
    . "71;0.45|Dustveil Ray;10d001-2;;5.75;36|Dwarf Pea Puffer;40a0s3D2;;800;0.2|Dweller Catfish;1110w0D1;-1795,-140,-3345;23.5;13|Earth Fragment;d08000-0;59"
    . "72,274,845;;0.1|Easter Bunny;01D001-4;;576.92;2.3|Echo Fisher;20B042N0;;16.9;4.75|Echo Koi;0000A1D4;;13.3;62.5|Ectoplasm Eel;00b0R4-3;;22.2;30|Edestus"
    . ";01g000-0;;8;300|Eel;40r000N0;;48.2;2.65|Eelpout;40Q050N1;;11;12|Eerie Relic;00b000-0;;47.62;21|Elder Mossjaw;80p1a0N0;;0.0357;1000000|Eldritch Horror"
    . ";10Z0a0N0;;4.31;60|Eldritch Relic;0060laN3|Eldritch Skull;0060laN3|Eldritch Spineback;01l000-0;;13.9;125|Electric Blue Seahorse;6120d2N4;;440;5|Electr"
    . "ic Eel;50p1m3N6;;94.1;14|Elf Eel;009001-1;;134.23;2|Ember Catfish;01f0c1-0;;13.8;16.5|Ember Perch;40I001-0;;153;0.95|Ember Snapper;40I0j0-2;;19.2;9|Em"
    . "bertail Eel;20R090N4;;25.5;2.9|Emberwing;0000r2N3;;2.81;342|Emerald Angelfish;30m060-0;;3.95;8.6|Emerald Elephantnose;20Y0c1D2;;0.64;110|Emperor Angel"
    . "fish;20T0m1D2;;133;1|Emperor Jellyfish;60z023-0;;4.37;650|Empyrean Relic;b0a000-0;;278;90|Empyrean Sunwhale;60J0b1D2;;16.4;500|Enchant Relic;b03000-0;"
    . ";167;21|Endler's Livebearer;30a062D5;;250;0.15|Eonshell;01t0a1N1;;0.675;25000|Escolar;40V014N3;;0.0663;2600|Eternal Frostwhale;01x0b0-0;;8;1250|Evergr"
    . "een Eel;0040v3N1;;128.57;2.8|Evil Gurt;001000-0;;500;25|Exalted Relic;b03000-0;;571;21|Experimental Salmon;01M0c3-7;;732;4.5|Extra Colossal Nico;00100"
    . "0-0;;10;90|Faceless Cusk;60l0y2N4;;1500;2|Fading Guppy;20N061N7;;207;0.45|Fairy Light Flounder;01B000N1|Fairy Penguin;607032N4;;2050;1.5|Fangborn Gar;"
    . "41c012-0;;6.18;27.5|Fangtooth;0000A3N4;;5.33;63|Fern;001250-0;;22.26;375|Festive Bait Crate;00A020-0;;62.5;8|Festive Relic;009001-1;;1190.48;21|Figgy "
    . "Flounder;004003N1;;75.86;2.9|Fin Whale;7020N2D1;;0.125;140000|Firecracker Crab;01a001-2;;200;10|Firecrest;0000r3N2;;0.13;252|Fireplace Pacu;0040K3D1;;"
    . "104.41;3.4|Fischipedia Accurate Pickle;001000-0;;9000;0.7|Fischversation Hearts Box;00n000-0;;10;0.5|Fish (emoji);803000-0;;0.5;5000.05|Fish Barrel;20"
    . "3020-0;;6.67;15|Flamangler;00e0z4-4;;5.36;176|Flamekissed Hawkfish;30U0c4N4;;8.5;3.85|Flameslasher;0050SbD2;;0.0113;29500;66612.9|Flashlight;001020-0;"
    . ";6316;1|Flipflopper;005000-2;;175;0.5|Floatie Fugu;0050T2D2;;132.14;2|Floppy;5080i0-3;;182;9|Floraseer Sturgeon;60j101N4;;29.7;152.5|Flounder;40r074N0"
    . ";285,133,215;38.2;3.5|Flower Flounder;20h0Z1-4;;92.9;2.4|Flower Guardian;70h1G1-4;;1.6;27500|Flying Fish;502030N0;;380;3.25|Flying Fruitcake Fish;0040"
    . "K4D1;;109.38;3.2|Flying Gurnard;50V041D2;;675;3|Flying Pufferfish;11v080-2;;188;1.25|Flying Turkey;0240X0-3;;675;19|Foamcrest Koi;40L083D8;;20;9.5|Foa"
    . "mrunner;000092-2;;0.59;92.5|Fogstripe;000062-4;;2.43;50|Forbidden Plesiosaur;c0F000-0;;0.228;200000|Formosa Seabass;40k0s1D2;;100;2|Forsaken Algae;003"
    . "000-0;;10;3.75|Fortune Flounder;0100k2-4;;2167;2.75|Fossil Fan;018000-0;;12;3.75|Four Eyes Fish;0000z4-4;;3.85;15.5|Fourhorn Sculpin;20Q040-1;;18.5;3."
    . "5|Fractured Minnow;31o034D0;;116.67;0.4|Frank;001260-0;;22500;0.25|Franken-Flounder;0060l3D3;;13.3|Frankenshrimp;00b1e2D3;;750;0.15|Freezing Shroom;91"
    . "A002N1;;92.86;0.45|French Grunt;0000q1D2;;10.53;6.35|Freshwater Pacu;40p0Y3D3;;10.9;12.5|Fridge;001000-0;;11.35;650|Friend Fish;8031N0-0;;23.03;165|Fr"
    . "ightful Casket;006020-3|Frightful Crate;00b020-0;;100;8|Frightful Relic;00b000-0;;47.62;21|Frigid Antlers;51e000-1;;18.6;75|Frigid Crab;41e010-1;;62.9"
    . ";2.5|Frigid Mammoth Tusk;61j000-1;;6.59;375|Frigid Shrimp;21j090N1;;135;0.55|Frigid Taco;11j000-1;;13.64;17.5|Frilled Shark;40u010N0;750,-750,1250;23."
    . "9;6.5|Frost Minnow;216050D1;;67.5;1.2|Frost Ray;20v054-1;;0.463;160|Frostbite Flounder;117070-1;;11.4;22.5|Frostjaw Cod;516010N1;;18.6;75|Frostling Go"
    . "by;217060D1;;38.6;2|Frostpetal Minnow;30j067D1;;121.43;0.5|Frostscale Fangtooth;3130c0D1;;7.29;5|Frostwyrm;70Q1H3N1;;0.275;150000|Frosty Gumdrop;01Q00"
    . "0-1|Frosty Turkey;00E060-3;;675;19|Frozen Char;307031D1;;12.5;2.5|Frozen Fangfish;01y040-0;;81.3;6.5|Frozen Glass;707020N0;;966.67;6.5|Frozen Leviatha"
    . "n;7130a1N1;;0.106;95000|Frozen Pike;116010-1;;13.8;17.5|Frozen Walnut;61e000-1;;32.94;75|Fruitcake Flounder;009001-1;;117;2.35|Fruity Abaia;00a1R0D0;;"
    . "0.267;95000|Fulmina Serpent;50K015N1;;44.4;60|Fungal Cluster;90y020-0;;10;0.9|Furnace Leaper;000091D2;;0.283;414|Gale Snapper;000054D4;;5.45;3.75|Gall"
    . "eon Goliath;20P070D1;;5.5;12.5|Garden Crab;50h0m1D2;;1600;1.8|Garden Snail;30h0m0-4;-2347,-326,-2930;112.5;0.6|Gargantuan Taco;001270-0;;30;200|Gargoy"
    . "le Goby;30W052N3;;950;0.1|Gargoyle Grouper;0062p2N3;;6.82|Garland Glowfish;01V0v1N1|Garland Grouper;0040v4N1;;86.9;4.2|Garra Andruzzii;10f082D4;;86.3;"
    . "2.5|Garra Typhlops;50f082D3;;429;2.85|Gazerfish;311050D7;;3.71;11|Gem Anchovy;30m050-0;;25;1.4|Gem Blobfish;80m110-0;;500;5.5|Gem Dolphin;50m0o0-0;;70"
    . ".2;18|Gem Eel;20m080-0;;22;3.4|Gem Marlin;60m0h0-0;;0.195;11500|Gem Salmon;30m090-0;;4.55;7|Gemscale Mandarinfish;20m0g0-0;;9.45;7.5|Gemstone Whale Sh"
    . "ark;60m0h0-0;;8.65;260|Geode Grouper;10Y0s1D5;;6.55;67.5|Ghost;001002-0;;11132;0.55|Ghost Minnow;00b000-0;;250;0.35|Ghost Turkey;00E060-3;;675;19|Ghou"
    . "l;001002-0;;5625;1.1|Ghoul Nessie;0060laN3;;12.5|Ghoulfish;01s071-0;;83.3;8.25|Giant Grouper;10F077N6;;0.0105;27500|Giant Lamprey;01g000-0;;35;60|Gian"
    . "t Manta;415040D0;;18.1;9|Giant Moray;0001t0-0;;125;25.5|Giant Seadevil;60H011-3;;0.72;3500|Gilded Pearl;40c000-0;;500;0.25|Gillicus;01g000-0;;7.5;125|"
    . "Ginger Snapper;0040K1D1;;50;2.3|Gingerbread Fish;00A0Q1-1;;38.6;2.75|Gingerbread Man;009001-1;;157.89;1.35|Ginsu Shark;508010N2;;1.88;890|Glacial Bark"
    . " Gar;10j013-1;;114;9.5|Glacial Crab;2070N2D1;;169;0.5|Glacial Fragment;d1A000-1;;3000;1|Glacial Gulper;113042N1;;166;2.25|Glacial Gumdrop;01I000-1|Gla"
    . "cial Squid;60Q010N1;;4.28;1250|Glacial Sturgeon;6160a0N1;;6.59;375|Glaciaseer Sturgeon;60j113N1;;25.3;165|Glacier Glowfish;01y040-0;;120;11.5|Glacier "
    . "Pike;40o063-8;;63.4;2.35|Glacier Swordfish;117010-1;;7.67;32.5|Glacierfish;60o0a9N1;2860,135,2620;52.7;50|Glade Lurker;0000A2N3;;8.13;112.5|Gladiator "
    . "Eel;50M075N0;;30;40|Glass Diamond;61e000-0;;500;3.75|Glass of Eggnog;009001-1;;170.5;1.45|Glass of Milk;00A0Q0-0;;33.33;0.35|Glass Sand Castle;0011f0-"
    . "0;;620.71;6|Glassblue Herring;41b091D2;;141;1.1|Glassfish;30t091-0;-905,130,-1000;127.5;0.25|Gleamfin Minnow;30J031D5;;116.67;0.4|Glimmer Guppy;000092"
    . "D1;;2.03;66|Glitch Cap;0011s0-0;;110250;0.1|Glitched Shades;0011s0-0;;110250;0.1|Gloamfin Gar;30v0q3-1;;0.43;80|Globe Jellyfish;411002-0;;9.92;19|Gloo"
    . "mbiter;30G042N1;;29.55;1.55|Glow Brick;00w0f0-0;;26.67;19.5|Glowfin Skipper;000083N4;;0.11;270|Gnomefish;30D041D5;;8.13;5|Goblin Shark;10u010N5;844,-7"
    . "50,1250;7.51;32.5|Goggled Goby;0050C0-2;;169.57;2.05|Gold Piece;11u020-0;;845;0.9|Goldband Butterflyfish;20m0q0-0;;4.73;14.5|Goldbrick;00w0f0-0;;25;2."
    . "75|Golden Coin;001022-0;;6750;0.9|Golden Dorado;40m0A0-0;;21.5;6.5|Golden Egg;001280-1;;2836.25;2.5|Golden Nessie;0010k2-0;;0.326;30000|Golden Rainbow"
    . " Leviathan;0101S3D4;;4.74;9250|Golden Scylla;0010k0-0;;0.00225;3500000|Golden Sea Pearl;70c000-0;;25000;0.25|Golden Seahorse;60P0w0D2;-3100,127,1450;3"
    . "828;0.55|Golden Smallmouth Bass;50X092D3;65,135,2140;371;3|Golden Trout;607061D4;;1800;1.5|Goldfin Octopus;70m110-0;;84.9;65|Goldfish;20r091D2;525,145"
    . ",310;146;0.45|Goldwraith;70D0h0N0;;0.08;450000|Goliath Siphonophore;707071N1;;155;125|Goliath Tigerfish;60p1m2N3;;0.672;3000|Gollum Snakehead;20f052D3"
    . ";;21.8;3.25|Gorgon Grouper;40W031-0;;1.41;112.5|Grand Reef Guardian;61i0a0-0;;43.3;60|Grandpa Horseshoe Crab;80z117-4;;3.16;7|Grave Serpent;50N015N1;;"
    . "22.2;60|Gravestone Stingray;00b0P2-3;;16;350|Graveyard Gudgeon;0060W0-3;;41.7|Gravy Boat;01K000-3|Grayling;30o062D5;;27;1.25|Great Barracuda;0000a2N1;"
    . ";14;325|Great Goldcursed Shark;80U012N3;;0.3;17500|Great Hammerhead Shark;602014D4;;26.5;365|Great White Shark;602011-3;;11.1;950|Greater Silver Hatch"
    . "etfish;10k013N4;;2900;0.15|Greater Weever;20D041D2;;1.58;75|Greater White Shark;a1F0b1-3;;0.44;95000|Green Energy Crystal;603000-0;19873,448,5556;500;"
    . "3.75|Green Sea Urchin;30Q000-0;;18;1.75|Greenland Halibut;10Q050-1;;4.03;50|Greenland Shark;30l012D1;;0.1;650;61.8|Grey Carp;20y080-3;2665,125,-815;15"
    . ".71;4.5|Grim Relic;0060paN3|Grim Skull;0060p1N3|Grouchy Smurf;019003-0;;285.71;15|Gudgeon;30X060D5;;166.67;0.2|Gulf Toadfish;000000-0;;3.33;19.5|Gulpe"
    . "r Eel;40F071N1;;0.28;600|Gummy Guppy;00b0R4D3;;133;1|Gust Tail;0001o4-2;;1.83;875|Gygax Egg;001290-1;;2836.25;2.5|Haddock;302050D7;-490,135,-420;13;2."
    . "75|Hagfish;107012N7;;600;0.5|Halibut;102073-5;;1.73;150|Hallucigenia;108090D3;6015,190,339;31.9;6.5|Hammock Halibut;00a0T1D2;;110;5.5|Handfish;60y062-"
    . "4;;524;4|Harbinger Koi;01m000-0;;22;3|Hardened Glass;707020-0;;708.33;8.5|Harmonic Dove;61v051-2;;4500;0.7|Harvest Sunfish;20j091D3;;49.3;13.3|Haunted"
    . " Eyeball;006000-3|Haunted Haddock;006154N3;;13.8|Hawaiian Bobtail Squid;212041N2;;51;1.25|Hawaiian Shirt Shark;00a0T1N2;;46.67;20|Hawaiian Ventralis A"
    . "nthias;50a0t1D1;;1833;0.8|Headless Halibut;0060paN3;;11|Heart Balloon;00n000-0;;5000;0.2|Heart Cookie;00n000-0;20760,134,-17818;400;0.4|Heart Sand Dol"
    . "lar;00n000-0;;230;0.8|Heartbreak Herring;00n003N1;;833.33;0.8|Hefty;019003-0;;271.43;15|Heleobia;107053N4;;1900;0.15|Helicoprion;608071-0;;8.24;335|He"
    . "lios Ray;40C011D2;;37;4.5|Helios Sunray;70J0k1D2;;45.7;650|Hellfire Haddock;30R053N2;;8.5;4.25|Hellmaw Eel;000091D1;;2.06;36|Herring;30o046D5;2595,140"
    . ",2500;47.3;0.8|Hexeye Snapper;01m000-0;;22;3|Hidden Filefish;40m0z0-0;;11.4;12.5|Hidden Pipefish;50U082N3;;504;2.5|Hiker Turkey;025160-3;;675;19|Him;c"
    . "03000-0;;0.5;5000.05|Hoarfrost Halibut;513011D1;;11.7;110|Hoarfrost Pike;20j03c-1;;28.9;15|Hogchoker;30y0h1D2;;4;7|Holiday Bait Crate;004021-1|Holiday"
    . " Present;004021-1|Holiday Relic;004001-1;17309,141,-14263|Hollow Flake Catfish;01y070-0;;90;3.5|Hollow Gazer;01l000-0;;28.2;54|Hollow Pike;40N037N1;;1"
    . "2;15.5|Hollow Snapper;000072N3;;0.8;140|Hollowfin;10G071N1;;45.7;6.5|Holly Haddock;009001-1;;29.44;2.7|Hollyfrost Serpent;01I0V2-1;;7.22;9002.77|Holly"
    . "scale Trout;01y060-0;;150;0.75|Holy Floppy;0010i0-0;;1500;9|Honey Clump;91n020-0;;5.14;3|Honey Drifter;31n091D2;;81.3;1.3|Horizon Tetra;000091D4;;4.74"
    . ";27|Horseshoe Crab;30z007-4;;6;6.5|Hot Cocoa;009001-1;;176.47;1.2|Hourglass Bass;01x1T0-0;;2.5;1000|Humpback Anglerfish;30l0L3N3;;50;1|Humpback Whale;"
    . "7021I1D2;;1.38;33500|Hydra Haddock;30W064-0;;1.09;34|Hyneria;408002-4;;0.118;1400|Ice;90o020-0;;2.5;5|Ice Anchovy;21e051D1;;176.67;0.4|Ice Cream Carp;"
    . "0050T1D2;;84.44;3.25|Ice Eel;21j050N1;;53;1.4|Ice Jellyfish;41j000-1;;48.9;3.25|Ice Octopus;41j010D1;;27.8;5.5|Iceball;004004D1;;206.25;1.6|Icebeard S"
    . "hark;6170a0N1;;5.65;450|Iceberg Isopod;113034N1;;14.1;16.75|Icebloom Koi;40j093D1;;166;3|Icebreaker Haddock;116010D1;;8.73;30|Iced Perch;416060-1;;48."
    . "9;3.25|Icefang Barracuda;117010-1;;7.67;32.5|Icelus Hypselopterus;50g0t2N3;;6500;0.25|Icicle;00A0G0-0;;108;0.8|Icy Carp;41e0c0-1;;31;5|Icy Daggerfish;"
    . "50v0a2-1;;72.6;15.75|Icy Goldfish;11e091D1;;8.63;30|Icy Salmon;21e050D1;;10.8;7|Icy Tuna;11e010-1;;13.6;17.5|Icy Walleye;417030N1;;24.4;6.5|Idolfish;0"
    . "000k4-1;;2.53;1205|Igneous Pearl;70i000-0;;2250;3.9|Imprinted Relic;b03000-0;;166.67;21|Incredibly Large Disco Ball;001140-0;;3;2550|Infant Giant Sead"
    . "evil;50H0a1-3;;1.2;1150|Infernal Fragment;d0i000-0;;857.14;7|Infernal Halibut School;000003-9;1847,78,881;209;46|Infernal Iguanafish;20R064N0;;52.5;1."
    . "4|Infernal Isonade;50i0F1-2;;1.59;2000|Inferno Chaser;000034N1;;0.843;382.5|Inferno Hide;30R000-0;;6.63;5.5|Inferno Wood;60I000-0;;12500;0.15|Invincib"
    . "le Relic;b08000-0;;238.1;21|Ion Pike;40K03dN3;;12;15.5|Iron Chunk;31u020-0;;113;2.5|Ironjaw Guppy;20M031D0;;140;0.65|Islandhopper Butterflyfish;000091"
    . "D4;;34.5;5.8|Isonade;61c0a0-0;;2.62;950|Jack-o-Angler;0061vaN3;;18.3|Jack-o-Lantern;00b0D1-3;;45.7;28|Jackfish in a Box;00400dN1;;;;335|Jaco Eelpout;1"
    . "0g0B1N1;;1033;0.4|Jagged Bone;006000-3|Japanese Dragon Eel;51d072N1;;8.06;165|Japanese Linebelly Swallower;60k0y2N3;;5125;0.5|Jawbreaker Jellyfish;006"
    . "0l1N3;;31.3|JellyBop;0010U0-0;;133220;0.1|Jellystud;00w0f0-0;;100;2.75|Jingle-Bass;004004D1;;134;2.5|John Dory;20V031D8;;19.4;5|Jolly Bait Crate;00902"
    . "1-1;;62.5;8|Jungle Phantom;0000A3N2;;15;110|Jurassic Helicoprion;01g000-0;;6.25;500|Jurassic Mosasaurus;01g000-0;;1;9500|Keepers Guardian;11p053-1;;8."
    . "9;30|Kelpie;00b0D3-3;;83.3;100|Ken;019003-0;;347.62;15|Kerauno Wyrm;70K1c5N4;;0.363;77500|Ketchup;001000-0;;12563;2.5|Key of Oaths;70f000D0;;800;0.75|"
    . "Key of Whispers;70f000D0;;800;0.75|Kind Egg;0012a0-1;;2531.25;2.5|King Crab;50Q000-1;;35.8;65|King Crabstle;0051U1D2;;0.38;52500|King Jellyfish;60B0a1"
    . "N1;;6.1;400|King Oyster;10X000-6;;304;0.7|King's Crest Eel;50L015N1;;33.9;60|Kissing Gourami;00n001N1;20700,134,-17800;133.33;1.05|Kitefin Shark;51207"
    . "2N1;;6.72;200|Kittyfish;00e011-2;;14.1;12.9|Knifefish;0000z2N4;;8.12;120|Krabbit;00e041-4;;0.41;1475|Kraken Koi;20W051-0;;0.396;190|Kraken's Herald;50"
    . "Z0a0N0;;4.04;375|Krampus Kraken;01P0V5N1;;1.63;31901.84|Lagoon Dart;000043N2;;1.53;51|Lagoon Lobster;000001D6;1541,78,1826;86;3.1|Lake Whitefish;40Q06"
    . "2-7;;15;9|Langoustine;003003N9;-334,131,345;9000;0.65|Lantern Loach;01B000N1|Lantern Parasite;20q1a0N3;;190;0.75|Lantern Snapper;0000o1N2;;15.4;61.5|L"
    . "anternfish;30F041N0;;21.67;1.75|Lapis Lazuli;e08000-0;;500;0.9|Lapisjack;11p037D4;;9;30|Lapisjaw Jack;41b037D4;;7.89;27|Largemouth Bass;30r053-5;;11.6"
    . ";2.75|Lava Bream;000064-2;;0.91;69|Lava Bucket;001000-0;;525;18|Lava Clam;10i0j0-4;;68.42;9.25|Lava Lamprey;01f063-0;;4.67;60|Leafscale Lemon Shark;50"
    . "h1C1D2;-2462,-326,-2884;2;1800|Leedsichthys;508072D0;6052,394,648;1.69;1000|Legionnaire Lamprey;70M1o0-0;;0.545;52500|Lemonade;005000-2;;133.33;0.85|L"
    . "eopard Shark;507013N3;;72.9;22.5|Lepidion;40g0s1D2;;80;2.5|Lepidotes;61r0e0N0;;15;145|Leviathan;70f0d2N1;;0.148;290000|Leviathan Bass;415010N0;;13.8;1"
    . "2|Leviathan Humpback Anglerfish;30H053-2;;0.64;57.5|Liberty Lobster;01a001-2;;175;14|Licorice Lamprey;006151-3;;71.1|Licorice Leech;00b133-3;;313;0.48"
    . "|Lifeguard Lobster;00502bD2;;94.55;4|Lifeguard Whistle;00x0HcN2;;3566.67;0.2|Lifeguppy;0050C0-2;;195;1.75|Lightning Bolt;001000-0;;42.86;155|Lightning"
    . " Minnow;314093D0;;36;1|Lightning Pike;114033-0;;7.76;32.5|Lingcod;40o014D6;2820,125,2805;16.3;9|Lithodes Megacantha;71d0w2N4;;498;10|Little Gurt;00100"
    . "0-0;;25000;0.25|Living Seed;f0h000-0;;9000;0.45|Livyatan;7080b0D0;;1.09;42000|Lizardfish;30T031N5;;0.63;75|Lobster;302001D6;;17.9;1.85|Lobster King;00"
    . "0002N9;;0.1;245000|Log;903020-0;;16.5;6|Lollipop Lamprey;00b1e1-3;;75;2.5|Long Pike;802063-8;;1589;2.35|Long-Barbel Snailfish;40l0s1N3;;725;0.25|Longn"
    . "ose Chimaera;40O072N1;;0.135;1250|Longnose Lancetfish;10k0B2N1;;50;5.25|Longnose Spiny Eel;40l0s3N4;;344;0.55|Longtail Bass;20t042-5;-860,135,-1205;27"
    . ";3|Lost Turkey;00E060-3;;675;19|Love Letter Long Pike;00n0E3-0;;422.22;3.25|Lovestorm Eel;01H1q1-1;;2.14;5250|Lovestorm Eel Supercharged;01H1q1-1;;2.3"
    . "8;8250|Lovestorm Turtle;00n0E1-1;;1.88;7750|Lovestorm Turtle Supercharged;00n0E1-1;;2.08;11500|Lumberjack Turkey;026160-3;;675;19|Lumen Bass;40J036D8;"
    . ";14.7;12.5|Lumilotl;c0z000-0;;6;5000.5|Lumin-Lure Lanternfish;10H041N8;;2950;0.15|Luminescent Minnow;40u080N4;;263;0.5|Luminous Hake;60g0y1N4;;1257;2."
    . "25|Lumpclinger;0000q4D2;;3.5;35|Lunar Monkfish;60v0b4-1;;11.9;165|Lurkerfish;01s072-7;;750;1.25|Lurking Crescent Pike;20v0z4-1;;6.11;12.5|Lusca;a02120"
    . "D0;;0.00625;2500000|Mackerel;302042D8;;13;2.5|Maelstorm Shark;50s0a2-3;;4.04;375|Mage Marlin;50B011N0;;9;150|Magician Narwhal;a020k1-2;;0.14;175000|Ma"
    . "gma Leviathan;70R0a2D2;;0.106;95000|Magma Pike;000084-3;;0.9;72|Magma Tang;20I0j0D5;;38.33;1.8|Magma Turkey;00E060-3;;675;19|Magma-Glass Marlin;50S071"
    . "D2;;7.87;290|Magmatic Hermit Crab;10i001-4;;115;4.4|Mahi Mahi;10t006-4;-730,130,-1350;23.5;11|Mained Lionfish;00e011-2;;14.4;300|Mama Poot;019003-0;;3"
    . "75;5.5|Manatee;80X081D9;;3.13;1250|Mandarinfish;20U062D4;;21.6;3.25|Mango;0011g0-1;;2250;2.5|Mango Smoothie;0011g0-1;;2368.42;2.3|Mango Whale;0011g0-1"
    . ";;276;25|Manta Ray;60c040N5;;3.13;887.5|Mantis Shrimp;30k0L3D5;;90;0.3|Marble Maiden;20C050-5;;30.9;2.5|Marrow Pike;40d011-2;;15.3;10|Marsh Gar;10y012"
    . "-1;2520,125,-815;9.26;27.5|Marshmallow Gumdrop;004000-1|Marshmallow Mackerel;00b0D3N3;;20;12.5|Marshmallow Mahi;004003D1;;37.5;2.8|Massive Marlin;1150"
    . "10D0;;7.58;32.5|Mauve Pearl;10c000-0;;750;0.25|Meg's Fang;608000-0;;1250;1.5|Meg's Spine;608000-0;;500;3.75|Megalodon;7081p0-0;;0.466;58500|Megamouth "
    . "Shark;6020N0N2;;10;1000|Mero Goby;20k0n1D1;;350;0.25|Merry Manta Ray;009001-1;;473.25;3.25|Merry Minnow;01B000N1|Merrylight Whale;01U0V1N1|Message in "
    . "a Bottle;00x0H3-2;;2500;0.65|Metal Strongbox;10F020-0;;25;30|Mexican Tetra;30f062D4;;33.33;1|Microphone;001140-0;;100;25.5|Midnight Axolotl;50z060N8;;"
    . "655;2|Mine Turkey;027170-3;;675;19|Minnow;30c0c1-3;;85;0.35|Minnowse;00e092-4;;147;1.1|Minty Gumdrop;01T000-1|Mirage Fin;20d062N2;;21.5;3.5|Mirage Toa"
    . "dfish;60U072N3;;7.05;325|Mire Krakenling;40q073N4;-2755,-323,-2152;77.5;7|Mistletoe Minnow;009001-1;;102.86;1.6|Mistletoe Mullet;0040v1D1;;96.36;2.2|M"
    . "oby;802070-2;;0.0374;150000|Moenkhausia Pitanga;20a052D7;;320;0.35|Molasses Cookie;0040K1N1;;179.41;1.7|Molten Banshee;70I0a1-2;;22.6;425|Molten Minno"
    . "w;01f091-0;;571;0.55|Molten Moray;10R033-4;;15.2;15.5|Molten Ripple;80I0d4D2;;2.03;2475|Molten Serpent;60i0F1N2;;0.3;15500|Moltenstripe;000071D1;;2.4;"
    . "33|Monstrous Cusk;70l0t9N7;;3.46;11500|Moon;0012b0-0;;;2000000;7563.3|Moon Arctic Char;30v061-1;;1.77;21|Moon Idol;80v000-0;;121;50|Moon Jellyfish;507"
    . "041N6;;2938;0.5|Moon Wood;50o000-0;;7500;0.15|Moonfish;502031N1;;3.92;375|Moonridge Catfish;40v0g1-1;;37;4|Moonstone;e08000-0;;357.14;1.65|Moonveil Ki"
    . "llifish;30v0r2-1;;4.42;8|Moonveil Salmon School;000003D7;715,78,-470;11.1;42.5|Moray Eel;40F011N2;;0.096;1650|Mosaic Swimmer;20B0m0-4;;27;3|Mosasaurus"
    . ";6080a2N0;;0.247;12000|Mossjaw;70p1a0N0;;0.0686;500000|Mossjaw Jaw;01z000-0;536,146,322;45;75|Mossjaw Scapula;01z000-0;2698,127,-714;84;37.5|Mossjaw S"
    . "kull;01z000-0;-2691,161,1752;36.4;105|Mossjaw Spine;01z000-0;-697,127,-1332;12;375|Mossjaw Tail;01z000-0;-1717,145,385;22.9;180|Mosslurker;a020b3N0;;0"
    . ".0875;250000|Mossy Turkey;00E060-3;;675;19|Motoro Stingray;60p1b3D5;;131;16.5|Mourning Manta Ray;00b0P4-3;;12;887.5|Moxie;019003-0;;333.33;15|Mr. Tent"
    . "acles;001000-0;;7553.57;1.4|Mrs. Tentacles;001000-0;;7553.57;1.4|Mullet;3020c8-5;;27;1.25|Mummy Mackerel;0062q1D3;;20.5|Murkback Bass;20N033N7;;7.89;1"
    . "3|Murkdrifter;000043N4;;0.35;90|Murkfin;000052D3;;1;31.5|Murkslither;20G073N1;;33;2.85|Murky Turkey;00E060-3;;675;19|Mushgrove Algae;003000-0;;10;3.75"
    . "|Mushgrove Crab;10y000-2;;220;1|Musical Crab;61k003N2;;510;3.7|Mussel;302000-1;;250;0.15|Mustard;802083-2;;4750;2.5;3555|Mustard Hat;0012c0-0;;7562.14"
    . ";1.4|Mutated Crystal Shrimp;11k003N2;;6.13;37|Mutated Shark;60u010N1;;10.8;300|Mycotide Serpent;50q1D4-3;;26.7;135|Myloplus Sauron;40a013D2;;77.5;2.75"
    . "|Mythic Fish;6021F0D0;;2336;1|Mythical Fish;001000-0;;2336|Napoleonfish;10t004D2;;9.86;30|Narwhal;a02041D2;;8.85;1270|Nautilus;50u0i0N5;;22.5;60|Nebul"
    . "ous Comb Jelly;107042N3;;1250;0.25|Nectar Koi;40h091D2;-2241,-326,-3012;173;2.6|Neon Tetra;30p1h1D5;;20;1.75|Neptune's Nibbler;30B081D5;;34;1|Nessie;0"
    . "1s0a2N0;;1.63;3000|Nessie's Spine;018000-0;;31.3;6|Net Wolffish;10m070-0;;2.25;95|Nicely Sized Tripmine;g01000-0;;11.93|Nico;001000-0;;10;0.9|Night Sh"
    . "rimp;31c001Da;;250;0.15|Nkosi Pygmy Pipehorse;40k0s2N4;;1200;0.15|No Name;019003-0;;257.14;15|Noodle Newt;0050u0-2;;260;1.3|Northern Krill;307082N9;;4"
    . "50;0.1|Northern Pike;107013D7;;46.7;5.5|Northern Snakehead;10p1l1D2;;11;19.5|Northstar Present;004021-1;;1300|Northstar Relic;004001-1;;1190.48|Norths"
    . "tar Serpent;00A0G2-0;;1;17000|Northstar Shark;0040V1D1;;2.32;15517.24|Northstar Whale;009001-1;;0.0175;17500;30625|Nurse Shark;402030N6;-1645,125,505;"
    . "1.55;125|Nutcracker Catfish;009001-1;;118.97;2.25|O'Mango Goldgrin;01w0O3-4;;18.75;160|Oak Stripetail;000072D1;;23;7|Oakling;80j1c1D0;;83.3;1.1|Oaklin"
    . "g Turkey;028160-3;;675;19|Oarfish;602072-1;;12.9;200|Oarfishnament;0040v4N1;;70;6|Obsidian;001000-0;;482;18|Obsidian Fragment;d0i000-0;;1750;4|Obsidia"
    . "n Gaveltooth;40S011N6;;10.8;33|Obsidian Koi;000024-2;;5.4;321|Obsidian Pearl;60i000-0;;2200;4.5|Obsidian Ray;60i0F1-2;;22.8;165|Obsidian Salmon;50I0j0"
    . "N1;;103;11|Obsidian Swordfish;60I036-2;;12.5;175|Obsidian-Plated Piranha;20R053D2;;48.9;3|Ocean Triggerfish;0000r3N1;;60;16.5|Octophant;00e0k1-2;;0.18"
    . ";16500|Oil Sardine;30D091D5;;2.25;12.5|Oilfish;40V073N1;;0.0729;2250|Olm;50X098N0;95,125,1980;3988;0.25|Olmdeer;00A0G8N0;;1000;0.25|Olympian Devil;81o"
    . "0F5N0;;0.05;1550000|Omnithal;70V0d2N1;;0.105;275000|One-jaw Eel;30l073N2;;42.5;1.25|Onychodus;208000N0;;0.786;120|Opah;10O071D3;;48;6.5|Opal;e08000-0;"
    . ";156.25;2.05|Opalescent Catfish;11k061-9;;56.3;3.9|Oracle Minnow;30C091D0;;72.86;0.45|Oracle's Eye;40B0x2N1;;25.6;6.75|Orca;7020b0-0;;8.27;1250|Orcand"
    . "a;00e0h2-1;;0.2;6500|Orchid Anglerfish;10h100N4;;152;5.25|Oreochima;01g000-0;;13.3;90|Ornament Fish;00A0G0-3;;200;0.5|Ornament Pufferfish;009001-1;;15"
    . "4.09;1.6|Ornamentfin Sculpin;01E000N1|Oscar Cichlid;40p0Y7D6;;17.9;7.5|Overjoyed Floppy;0010i0-0;;1500;9|Oversized Leaf;90h000-0;-2494,-326,-2788;6.25"
    . ";3.5|Oyster;202000-6;;202;0.35|Oyster Toadfish;000000-0;;17.4;7.6|Ozark Cavefish;50f052N3;;583;2.15|Pacific Blackdragon;10k0B1N3;;1300;0.25|Pacific Fl"
    . "atnose;20l0n1D4;;53.3;2|Pacific Footballfish;20g073N4;;42.5;2.5|Pacific Hatchetfish;60k0y3N4;;18000;0.15|Pacific Longnose Chimaera;10g0B2D3;;68.8;5|Pa"
    . "cific Sleeper Shark;20l072N2;;0.271;450|Palaeoniscum;41r011N8;;3.07;36.25|Pale Crevice Tang;21b0c0-5;;71.1;1.15|Pale Ghost Lumpfish;20v092-1;;137.5;0."
    . "5|Pale Tang;21p0c0-5;;77.3;0.9|Palm Tree;001000-0;;2;400|Papa Smurf;019003-0;;476.19;15|Papillated Redbait;20k0n3D3;;367;0.2|Paradise Relic;005000-0;;"
    . "750;20|Paradox Piranha;c0p000-0;;6;5000.5|Parasite;0010U0-0;;2546;2.5|Paresca Whipnose Anglerfish;20g0n3N2;;231;0.5|Parktail Spinesnapper;0000q1D2;;19"
    . "0;10.5|Parotocinclus Halys;20a081D3;;242;0.4|Parrotfish;00e0o4-2;;23.3;8.25|Party Cooler;01a001-2;;66.67;20|Party Popperfish;01t001-1;;675.33;2.5|Part"
    . "y Pufferfish;01t001-1;;675.33;2.5|Patriot Great White Shark;01a011-2;;7.5;600|Patriot Hammerhead Shark;01a011D2;;17.14;250|Patriot Whale Shark;01a041D"
    . "2;;4;1150|Patriotic Flag;01a001-2;;312.5;5.5|Payara;10p036N2;;0.288;700|Peacock Squid;307043N4;;87.5;0.5|Pearl;30c000-0;;125;0.25|Pearl-Plated Pleco;3"
    . "0Y081D4;;32.81;2|Pelagic Cod;30F036D8;;0.08;750;56.3|Pelagic Stingray;20l0n2N1;;8.4;17.5|Pelican Eel;0000g3D4;;0.442;4250|Penguin;61A0N2N1;;1015;2.25|"
    . "Pengwhal;00e071-1;;10.2;29.5|Peppermint Mocha;0040J3N1;;171.05;1.9|Peppermint Perch;0040J1D1;;22.73;2.2|Peppermint Pike;009001-1;;23.64;1.65|Peppermin"
    . "t Swirl;0040J4D1;;152.38;2.1|Perch;30c051-0;-1805,140,595;45;0.7|Perchsent;004001N1;;138;2.5|Petal Ray;60h0r1D4;;35.9;155|Petaldrift Koi;40j091D4;;175"
    . ";2.4|Petrified Ammonite;30d001-2;;15.71;2.25|Phanerorhynchus;11r0e0N0;;2.46;100|Phantom Brine;0000g2D1;;8.59;150|Phantom Jellyfish;00b0R4N3;;26.7;20|P"
    . "hantom Koi;0000d2D3;;14.4;660|Phantom Megalodon;0080b0-0;;0.672;58500|Phantom Ray;20z0w0N6;-1685,-235,-3090;19;5|Philosopher's Fish;40C0m1D0;;32.6;5.2"
    . "5|Photic Terrosunder;80d0M1D2;;0.833;69000|Phytoplankton;307081D5;;400;0.1|Picnic Pufferfish;0050ubD2;;134.38;2.35|Piglet Pike;00e043-3;;6.83;26.25|Pi"
    . "ke;40r063-8;540,145,330;63.4;2.35|Pilgrim Hat;00E060-3;;100;1|Pine Tree;0012d0-0;;0.16;46250;7627.5|Pine Zephyrfish;0000q4N4;;112;8.5|Pineapple Puffer"
    . "fish;00a0u1D2;;200;0.65|Pinecone;004004D1;;;;190|Pink Betta;00n001D1;;1216.67;0.6|Pink-Spotted Shrimpgoby;40a041N4;;270;0.65|Pioneer Turkey;00E060-3;;"
    . "675;19|Piraiba;50p1b3N3;;0.129;9000|Piranha;308070-9;;10.8;3.5|Piranhamunk;00e032-4;;10.4;162.5|Pirarucu;50p1b7D2;;0.0979;12500|Pirate Captain's Goldf"
    . "ish;80P0a0D2;;6520;2.25|Pirate Turkey;00E060-3;;675;19|Pistol Shrimp;30k042N6;;250;0.15|Planterech;40q0z0D4;-2753,-318,-2372;165.71;3|Plastic Shovel;0"
    . "05000-2;;120;0.35|Plesiosaur;70F0b2N1;;0.25;140000|Pliosaur;70O0b2N1;;0.18;175000|Plumrick O'Luck;01w0O3-4;;16.67;210|Plush Nessie;0060l0-3|Pocket Siz"
    . "ed Tripmine;g01000-0;;69|Polar Alligator;51j010N1;;12.7;115|Polar Cod;20Q060-9;;44.8;1.5|Polar Prowler;5130a1N1;;0.83;1600|Pollen Guppy;30j051D4;;105."
    . "56;0.65|Pollock;30o009-2;2550,135,2385;11;3|Poltergeist;001002-0;;377.37;16.5|Poltergeist Perch;0060W4N3;;25.7|Pond Emperor;50o071-1;;7.76;175|Pool No"
    . "odle Eel;0050u3-2;;47.14;5|Pop-Rock Pufferfish;0060l3D3;;55.6|Popsicle;00x00g-2;;5900;0.25|Popsicle Pike;0050T4D2;;169.23;1|Populi Blind Catfish;10a0n"
    . "2N1;;400;0.8|Porcufish;00e073-1;;12.9;95|Porcupinefish;20V001D2;;0.29;300|Porgy;302048D5;;18;1.75|Portable Fan;005000-2;;150;0.7|Poseidon Turkey;00E06"
    . "0-3;;675;19|Poseidon's Perch;30C061D4;;21.2;1.75|Potion Perch;00b130D3;;23.3;20|Prawn;202003N2;;200;0.3|Present;009021-1;;31.71;7|Prickly Gurnard;50d0"
    . "41-2;;33.2;67.5|Primordial Devourer;61o0b5N0;;6.25;550|Primordial Levi;0000d4N3;;10;825|Prismatic Parrotfish;10Y031-4;;14.4;16|Prismfin Trout;40J061D5"
    . ";;16.5;11.5|Profane Leviathan;80f0d2N1;;0.149;320000|Profane Ray;01l000-0;;16.1;200|Psychedelic Frogfish;0000d2D3;;0.66;14000|Pufferfish;1021A0-2;-143"
    . "5,125,460;163;1.25|Pufferfish (emoji);803000-0;;0.5;5000.05|Pufferfish Floatie;005000-2;;760;1.75|Pufferflute;11k091D3;;56.3;3.9|Pufferling School;000"
    . "001N6;-1715,78,1623;43.9;38|Pumice Puffer;30S041D2;;28.57;2.15|Pumpkin Pufferfish;00b0R0N3;;100;1.25|Pumpkinseed;20c031-2;;210;0.3|Pupfish;0000g4D2;;3"
    . ".75;8.5|Puzzle Egg;0012e0-1;;2836.25;2.5|Pyre Fang;000052D3;;1.54;18|Pyrite Pufferfish;10R040N3;;17.4;13.25|Pyro Pike;01f043-0;;111;3.5|Pyrogrub;10I0j"
    . "0-1;;6.2;45|Quality Bait Crate;103020-0;;12.5;12|Quartz Glass;707020-0;;1533.33;4|Quartzfin Queenfish;30Y061D2;;1.25;29|Queen Angelfish;10m030-0;;42.6"
    . ";5.2|Queen Bee Serpent;71n0a1D2;;13.5;850|Rabbitfish;502080-0;1060,135,-1150;304;4.25|Racuda;00e0c3-3;;26;15.75|Radiant Crystal;e1u000-0;;2750;2|Radia"
    . "nt Guppy;20J031D5;;207;0.45|Radiant Triplewart Seadevil;40H041-3;;10.6;15.5|Rainbow Grouper;0000o2N3;;100;26.5|Rainbow Leviathan;0100I3D4;;7;4750|Rain"
    . "bow Ribbonfish;0100k3-4;;1500;2.75|Raindrop;001000-0;;2033.65;3.3|Razorfin;c0U000-0;;6;5000.5|Red Crabsquid;21d001D2;;10.5;6.5|Red Drum;30o060-8;2310,"
    . "135,2545;22.4;1.75|Red Energy Crystal;603000-0;19922,1139,5351;1;3.75|Red Fangtooth;11d093N3;;65.2;3.25|Red Snapper;30r000-6;;7.57;4|Red Spotted Blenn"
    . "y;31d051D4;;20.4;1.5|Red Tang;20t090-5;-1195,123,-1220;72.67;0.9|Redeye Bass;40X094D8;-35,125,2285;150;0.9|Redeye Piranha;10p1l1N2;;96.6;2.25|Redlip B"
    . "atfish;01N053D1;;1234;4|Redwood Duskray;000031N3;;15.6;5.5|Reed Striker;000034N2;;3.3;108|Reef Goby;21i050-0;;35;2|Reef Minnow;31i080-0;;85;0.35|Reef "
    . "Parrotfish;11i0m0-0;;17.5;13.5|Reef Titan;70T0e0-0;;0.35;75000|Reef Triggerfish;60c081-4;;81.2;18.5|Reefdart;000041N4;;2.89;13.5|Reefrunner Snapper;10"
    . "P060D0;;15.2;16.5|Regal Angelfish;20T0e1D5;;158;0.8|Reindeer Ray;009001-1;;51.03;5.15|Reindory;0040v2N1;;117.14;3.5|Relic Dart;000033N1;;2.37;130|Rena"
    . "te's Eelpout;10l0B2D2;;1067;0.4|Reservoir Squalus;60d011N2;;733;7.5|Resin;80y000-0;;658;5.5|Revenant Eel;10N075N7;;8.67;40|Rhizodus;01g000-0;;10;650|R"
    . "ibbon Eel;40c030-2;;15.7;7.75|Ribboned Relic;004001-1|Riftia;507051N1;;1200;1.25|Ringle;60o0c8N1;;7385;0.25|Ripple Spine;000081N4;;0.737;132.5|Ripplef"
    . "in Carp;30L054D5;;28.57;1.9|Rock;903020-0;;0.714;18|Rock Gunnel;000043N4;;3.57;9.5|Rock Hind;000011D2;;0.488;5000|Rock Lobster;000004N6;2229,78,-34;92"
    . ".6;4.4|Rocket Fuel;70y000-0;;3482|Rocket Ship;0012f0-0;;0.04;200000;7500|RocketFuel;70y020-0;;3482;1.25|Rockstar Hermit Crab;40z002-2;;167;0.8|Rose Bo"
    . "uquet;00n000-0;20620,134,-17550;375;0.5|Rose Pearl;40c000-0;;500;0.25|Rose Rockfish;00n001-1;;611.11;1.3|Rose-Veiled Fairy Wrasse;60a0t1N2;;2091;1.5|R"
    . "oseveil Koi;00n0E2-1;;725;2|Roslit Ray Lobster;003004-6;-1417,131,1132;158;2.65|Rotbloom;70q1J0-3;;0.714;60000|Rotcoil Eel;10q013N3;;59.4;14|Rotfin Ee"
    . "l;01m000-0;;22;3|Rotjaw;20G032D3;;36.4;2.55|Rotted Seed;f0q000-0;;50;0.15|Rotwood Perch;30j0m0-3;;52.5;1.6|Roughhead Grenadier;30O071N7;;0.13;500|Roun"
    . "dnose Grenadier;30D071N1;;0.09;750|Rowdy McCharm;01w0O3-4;;66.67;105|Royal Egg;0012g0-1;;2827.25;2.5|Royal Tigerfish;00e0r1-2;;11.4;57|Rubber Ducky;51"
    . "c003-0;;2537;0.4|Ruby;e08000-0;;100;1.35|Ruby Lionfish;50m0o0-0;;115;11.25|Ruby Neon Eviota;20a041D2;;550;0.15|Ruby Rasbora;10Y071N1;;3.22;69.75|Rudol"
    . "ph Redfish;0040v2N1;;162.5;3.2|Rustscale Minnow;30M031D0;;116.67;0.4|Rusty Bolt;91u020-0;;130;0.3|Rusty Hook;90M000-0;;10;0.3|Sacabambaspis;30k051D4;;"
    . "110;0.35|Sacred Lovestorm Turtle;00n0E1-1;;2.81;15500|Sad Floppy;0010i0-0;;1500;9|Saffron Cod;20Q040-7;;22.4;3.25|Sailfish;102036-4;;5.75;50|Salmon;20"
    . "2057-9;1300,135,-1150;10.8;7|Salmoose;00e0a1-1;;11.7;197.5|Sand Castle;00x003-2;;640;1.25|Sand Dollar;302000-2;;250;0.15|Sand Fort;005000-2;;12;11.5|S"
    . "and Tiger Shark;60T011N2;;0.375;8500|Sand Worm;001002D2;;0.025;1700000|Sand-Sculpted Shark;0050S4-2;;0.54;850|Sandbar Loach;30d051-2;;19.2;1.5|Sandies"
    . "t Dollar;0012h0-0;;750;15|Sandslasher;00x1V2D2;;1.5;17000|Santa Pufferfish;00A0Q2N1;;800;1.65|Santa Salmon;00A0G7-9;;6;14|Santa Walrus;0040v4N1;;330.7"
    . "7;6.5|Santa Whale Shark;009001-1;;699;4|Santa's Present;009021-1;;1241.4;10|Santa's Relic;009001-1;-8075,191,-17823;1190.48;21|Santalmon;009001-1;;35."
    . "71;4.5|Sapflow Eel;20j051-2;;113;3.5|Sapphire Stargazer;40Y081-4;;1.49;95|Sarcastic Fringehead;0000q3D3;;9.64;97.5|Sardine;302001D5;-395,135,600;170;0"
    . ".2|Sardines School;000001-6;0,78,1319;3.57;20|Sawfish;502012N3;-1450,135,1750;3.06;500|Scalding Swordfish;50R0a1D2;;0.822;1750|Scallop;202000-7;20,135"
    . ",750;220;0.35|Scalloped Hammerhead;70U011D3;;0.516;10250|Scalloped Spiny Lobster;003001D6;132,131,1197;192;8.25|Scaly Dragonfish;60f034N1;;127;19|Scar"
    . "ecrow;00b0P2D3;;10;40|Scarecrow Snapper;0060W1-3;;13.3|Scooty Salmon;01f084-0;;57.69;10|Scorching Umbrella;0011f0-0;;763.57;6|Scorchray;000043N4;;4.77"
    . ";183|Scoria Scorpionfish;30S041D3;;22.1;3.35|Scoria Swordfish;40i000-1;;9.67;145|Scorpionfish;20T041D6;;8;12.5|Scrap Metal;903000D0;;8;3|Scrawled File"
    . "fish;000034N3;;18;32.5|Screaming Fluke;50G0g4N3;;112;13.6|Scurvy Sailfish;40P040N1;-2430,130,1450;3.36;42.5|Scylla;80W0b0-0;;0.0885;350000|Sea Angel;1"
    . "07041N8;;2250;0.15|Sea Bass;302071-5;;8.67;4|Sea Bunny;207082D4;;550;0.15|Sea Leviathan;0000d2-4;;3.5;4100|Sea Mine;60z021-0;;32.3;262.5|Sea Pickle;60"
    . "2088N6;;2812;0.7|Sea Raven;21d053D1;;14.86;4.5|Sea Snake;60u010N1;;61.3;55|Sea Sponge;00x1d8-2;;850;0.6|Sea Turtle;60X0i0D0;;20.9;110|Sea Urchin;10200"
    . "2-0;;333;0.55|Seacow;00e0b4-2;;4;2125|Searfin;0000j1D2;;0.267;441|Seasonal Glass;707020-0;;1100;6|Seaspawn Shrimp School;000002D9;120,78,2522;333;92.5"
    . "|Seaweed;903020-0;;30;0.2|Sei Whale;7020N4N2;;0.583;36000|Seraphfin;c03000-0;;6;5000.5|Seraphic Whale;00s0a0-0;;2.31;550|Sergeant Major;000051D2;;11.2"
    . ";8|Serpent Surgeonfish;20W0c2-0;;0.514;147.5|Shadow Egg;0012i0-1;;2390.5;2.5|Shadow Ray;10N041N1;;6;60|Shadowfang Snapper;20Z010N0;;21.2;3.5|Shady Cra"
    . "te;001020-0;;100;5|Shamrock Bloop Fish;0100I1D4;;0.13;350075|Shamrock Kraken;0100I1D4;;0.217;115075|Shamrock Leviathan;0100I1-4;;0.151;290075|Shamrock"
    . " Megalodon;0100I1D4;;0.477;58575|Shamrock Salmon;0100k4-4;;1517;2.75|Shamrock Scylla;0100I1D4;;0.09;350075|Shard-Tooth Salmon;40d041-2;;19.2;7.75|Shar"
    . "k (emoji);803000-0;;0.5;5000.05|Shark Fang;018000-0;;27;4|Shatter-Tooth Shark;50S012N2;;7.66;185|Shatterjaw Shark;60S013Na;;1;4350|Shellphone;00x0H6N2"
    . ";;2650;0.5|Shieldbearer Koi;10M0m1D0;;33.3;10|Shimmering Silverside;60Y0a1N4;;44.7;47.5|Shipwreck Barracuda;50P0m3N0;-3597,140,1604;61.3;20|Shiver Swa"
    . "rmfish School;000002N9;858,78,650;11.3;40|Shiverfin Haddock;117010D1;;28.2;8.5|Shortfin Mako Shark;30P0e3N0;;0.52;62.5|Shortnose Chimaera;20O071N7;;0."
    . "154;750|Shortspine Thornyhead;20l0n3D3;;72.5;1.4|Shrimp;302003N8;;250;0.15|Shrimpanzee;00e102-4;;0.01;16500|Silly Floppy;0010i0-0;;1500;9|Silt-Crusted"
    . " Carp;20d051-2;;20;4|Silver Arowana;10p1j1D2;;0.278;750|Silver Roughy;20D041D3;;0.388;250|Silver Scuttler;30v0c4-1;;0.22;165|Singularity;001000-0;;;99"
    . "99999.9;11368|Singularity Control Unit;807021N0;;280;20|Sinocyclocheilus;20f062D4;;27;2.5|Siren Sculpin;10W074-0;;1.57;170|Siren Sheep;00e084-1;;1.5;5"
    . "50|Siren Singer;40B0e1N2;;24.5;7.25|Siren's Guppy;01m000-0;;22;3|Sixgill Shark;50F0b2N1;;0.105;14000|Skelefish;01s011-1;;200;0.75|Skeletal Leviathan;7"
    . "0i0F4N1;;0.303;155000|Skeletal Nessie;00b0D3-3;;10;1000|Skeletal Serpent;a03000-0;;1.25;25000|Skeleton Sturgeon;0060p2-3;;7.5|Skipjack Tuna;40o000-0;;"
    . "14.3;11.5|Skolopendra;70S1K9-7;;0.467;95000|Skull;90N000-0;;12.5;0.25|Sky Bass;31v071-5;;10.33;4|Skybreaker Leviathan;60K0b5N1;;12.4;500|Slag;90i020-0"
    . ";;3.64;5.25|Slain Maw;01m000-0;;22;3|Slate Tuna;30z0i7-4;;0.97;45|Slate Turkey;00E060-3;;675;19|Sleek Snailfish;30g053N4;;233.33;0.2|Sleepy Floppy;001"
    . "0i0-0;;1500;9|Sleigh Bell;004002N1;;;;330|Slender Snipe Eel;50l0t3N3;;7333;0.2|Slipper Lobster;000001-6;1077,78,42;286;18.5|Sloane's Viperfish;10f034N"
    . "1;;38.4;6|Slurpfloth;00e013-1;;3.24;232.5|Slushy;005000-2;;100;1.3|Small Spine Chimera;50u080D5;;12.5;115|Small-Spotted Catshark;60V001N8;;5.14;500|Sm"
    . "allmouth Bass;30X054-5;;30.59;1.1|Smeltjaw Snapper;20i0j4-1;;71.4;2.65|Smogfish;000062-4;;0.787;156|Smolderfang;000083N1;;0.796;162|Smoldering Stingra"
    . "y;40R080N4;;12.5;12.5|Smooth Toadfish;000000-0;;36.4;7.15|Smoothie Stingray;00a0C3D2;;100;3|Snakehead;000034N2;;8.75;112.5|Snipefish;40k092D3;;4.02;32"
    . "|Snook;40r048-4;;29.7;5|Snorkel Snook;0050C0-2;;86.67;3.75|Snow Crab;20Q000-1;;5.5;12.5|Snowback Char;416060D1;;29.6;5.5|Snowball;009001-1;;216.88;1.1"
    . "|Snowball Pufferfish;004004D1;;;;345|Snowcap Algae;003000-0;;10;3.75|Snowcap Lobster;003002-9;2300,131,1739;243;2|Snowfish;11j010-1;;7.67;32.5|Snowfla"
    . "ke;001000-1;;101250;0.1|Snowflake Flounder;00A0Q3N0;;26.4;3.5|Snowflake Smelt;216093D1;;54.5;1.5|Snowgill Dace;217050D1;;42.4;1.75|Snowglobe Sculpin;0"
    . "04002N1;;107.5;2|Snowmackerel;004004D1;;110.42;2.4|Snowman;001000-1;;1113.2;6|Snowy Present;009021-1;;44.13;8|Soaked Sparkler;01a001-2;;750;1.25|Socke"
    . "ye Salmon;30r0c3-7;;7.29;4.5|Solar Fragment;d08000-0;6073,443,684;500;0.1|Solarseer Sturgeon;60j0i1N2;;24.3;182.5|Solstice Ray;50J041D2;;25.4;80|Song "
    . "of the Deep;b03000-0;;714.29;21|Sour Patch Salmon;0060W4D3|Sovereign Oarfish;61b0afN0;;55.3;70|Sovereign Relic;b03000-0;;400;75|Spadefish;0000z2D4;;57"
    . ".1;16|Sparkfin Minnow;30K034D5;;116.67;0.4|Sparkfin Salmon;01a001-2;;314;4.75|Sparkfin Tetra;314063D0;;4.42;8.5|Sparkler Sardine;01t001-1;;675.33;2.5|"
    . "Sparkling Corkfin;01t001-1;;675.33;2.5|Speartail Pike;40M033N0;;13;14|Spectral Serpent;6110a1N0;;0.276;12000|Spectral Whale;60N0b1N1;;6.71;500|Speed C"
    . "ore;70t000-0;;4251;1.25|Spider Crab;10u0e0D2;;13.2;16.5|Spider Salmon;00b130-3;;22.5;55|Spiderfish;31c000-1;-155,-740,1205;51;0.65|Spine Blade;018000-"
    . "0;;16.7;4.5|Spine Bone;018000-0;;13.33;4.5|Spined Fin;018000-0;;60;3.5|Spiny Hatchetfish;10f062D4;;46.5;5|Spiny Snailfish;40l052D1;;1033;0.2|Spiny Sun"
    . "stone Lobster;003001-6;-1222,131,-423;25.29;10.75|Splendid Toadfish;000000-0;;75;7.75|Splinterfin Carp;30M054D0;;26.67;2|Split Eye Snapper;40G094D4;;4"
    . "4.7;4.25|Splitfin Koi;21o086D0;;12.5;8|Spooky Relic;00b0D1D3;;47.62;21|Spore Lurker;30q1i3-4;;66.7;1.5|Spotted Drum;20D041N2;;85;1.5|Spotted Moray Eel"
    . ";0000g2N1;;46.4;85|Sprayfin;000031D1;;6.43;9.5|Spruce Gumdrop;01S000-1|Squid;40c042N1;;91.2;1.5|Squid (emoji);803000-0;;0.5;5000.05|Squirrelfish;0000c"
    . "1N2;;16;3.4|Squirrelray;00e0c4-1;;15.5;19|Squished Floppy;0010i0-0;;1500;9|St. Nautilus;004001N1;;;;355|Stabilizer Core;807021N0;;166.67;25|Stalactite"
    . ";903020-0;;2.69;9.5|Star;0012j0-0;;352.5;20|Starbellied Wolf Fish;10v033-1;;14.1;15.5|Starfall Glass;707022N0;;1285.71;5|Starfish;208000-2;;14.43;4.5|"
    . "Starlit Seahorse;507081N1;;13250;0.15|Starlit Weaver;10B0e1N0;;8.9;30|Starry Snapper;01a001N2;;333;4|Static Guppy;30K064D8;;114.29;0.45|Static Ray;214"
    . "043-0;;3.67;22.5|Stationary Egg;0012k0-1;;2250;2.5|Stellar Wiring;807022N0;;1100;3.5|Stinger Skipper;41n194-2;;145;1.7|Stingray;102001D5;2130,130,900;"
    . "11.3;22.5|Stockingfish;009001-1;;171;1.5|Stockingray;0040J1N1;;;;340|Stoplight Loosejaw;60f034N1;;39.3;55|Stoplight Parrotfish;000071D2;;88.9;6|Storm "
    . "Eel;414013N0;;2.88;60|Storm Skipper;0000k4N4;;66.7;100|Stormbound Leviathan;00s005D0;;0.477;58575|Stormcloud Angelfish;114043-0;;2.93;90|Stormgazer;51"
    . "1053D1;;72.1;31|Stormscale Eel;10K075N7;;8.67;40|Stout Blacksmelt;40g0s2D1;;1300;0.15|Strata-Bound Bass;10d051-2;;8.11;27.5|String;90z000-0;;2.5;0.45;"
    . "1.1|Stringed Grouper;51k043D2;;25;37|Stud Koi;00w0f0-0;;2.89;122.5|Stud Shark;00w0f0-0;;46.43;9|Stud Turtle;00w0f0-0;;40;6.5|Studling Crab;00w0f0-0;;1"
    . "20;3.25|Studolodon;00w0f0-0;;10;92.5|Studphin;00w0f0-0;;77.78;5.75|Studster;000002N9;2274,78,1838;200;42.5|Stuffed Bear;00n000-0;20734,134,-17590;233."
    . "33;1.1|Sturgeon;10o080-0;;4.36;50|Styx Angler;70N105N1;;2.17;22000|Subzero Stargazer;213090D1;;23.3;3.25|Suckermouth Catfish;10c080D3;-1800,140,620;19"
    . ".4;13.25|Sugar Cookie;0040K1D1;;;;290|Sulfur Fragment;d0i000-0;;1500;3|Sulfur Pearl;40i000-0;;1600;0.35|Sulfur Snapper;000072N3;;0.275;420|Summer Bloo"
    . "p Fish;001000-0;;0.127;350000|Summer Leviathan;001000-0;;0.14;290000|Summer Megalodon;001000-0;;0.496;58500|Summer Reef Titan;001000-0;;0.383;75000|Su"
    . "mmer Scylla;001000-0;;0.127;350000|Sun;0011f0-0;;;6000000;8867.1|Sun-Blistered Perch;60d041D2;;168;32.5|Sunbed Stingray;00a0S1D2;;257;4.75|Sunder-Whel"
    . "p Jaw;60d0M1D2;;9.75;500|Sunfish;50t001D2;-975,125,-1430;1.85;700|Sunflare Tetra;0000h3N2;;0.877;145.5|Sunglasses;00x0H0-2;;6400;0.1|Sunhat;001000-0;;"
    . "250;1.5|Sunken Silverscale;30C041D2;;37.14;0.9|Sunleaf Sunfish;20j031D2;;84;4.25|Sunny O'Coin;01w0O3-4;;30.95;150|Sunny Turkey;00E060-3;;675;19|Sunray"
    . " Sunscale;000001D2;;423;14|Sunscale Tetra;30J051D2;;88.89;0.6|Sunscale Tortoise;00s080D0;;15.3;10.5|Sunscreen Bottle;00x009-2;;3000;0.35|Sunscreen Spr"
    . "ay;005000-2;;150;0.55|Sunslasher;0050SbD2;;1.19;19500|Sunsquid;00x002-2;;40;3|Supersized Bloop Fish;001000-0;;;50000000;8086.4|Supersized Driftwood;00"
    . "1000-0;;75.54;140|Supersized Floppy;001000-0;;0.15;50000|Supersized Mosslurker;001000-0;;;35000000;7924.7|Supersized Scylla;001000-0;;;35000000;7941.5"
    . "|Supersized Sea Pickle;001000-0;;1.29;5000|Supreme Present;00A020-0;;72.22;9|Surfboard Ray;00x0H0-2;;21;6|Surftail Guppy;20L064D2;;167;0.6|Surge Picke"
    . "rel;40L03dN3;;12;15.5|Surge Pike;000024D2;;0.95;275|Swamp Bass;30y054-5;;8.67;4|Swamp Scallop;40y000-1;;146;1|Swampfish;50f053N2;;380;3.25|Swampjaw;00"
    . "0063N3;;1.67;84|Sweetfish;30t051-3;-940,130,-1105;104;0.35|Sweetheart Seahorse;00n0E2-1;;4000;1.75|Swordfish;102076-2;;1.4;175|Taco;0012l0-0;;33750;0."
    . "2|Taffy Trout;0060W0-3;;15|Tanning Oil;005000-2;;91.67;0.85|Tanning Trout;00500bD2;;45.83;3.5|Tarnished Moongill;60v0h4-1;;830;2.25|Tartaruga;70t0g2-1"
    . ";;2.9;2475|Tectonic Toadfish;10S052N7;;158;2.85|Telescopefish;000071N1;;4.6;70|Tempest Colossus;00s005D0;;0.477;58575|Tempest Ray;20s084-1;;54.5;1.25|"
    . "Temple Drifter;20B0e1D0;;19.8;4|Temple Perch;000021D2;;1;290|Tentabrick;00w0f0-0;;9;65|Tentacle Eel;40Z010N0;;10.9;15|Tentacled Horror;20Z040N0;;9;8.5"
    . "|Tentacles Junior;001000-0;;7553.57;1.4|Terrapin Lobster;003003N6;905,131,-885;397;3.8|Terrosunder;70d0M1D2;;0.818;52500|Terrosunder Skull;60d011-2;;6"
    . ".13;950|Thankful Bait Crate;01K000-3|The Content Turkey;01J000-3|The Depths Key;71c020D0;;48.9;75|The Great Turkey;01J000-3|The Kraken;70Z1p0N0;;0.208"
    . ";115000|The Whispering One;01l000-0;;10.7;950|Thicket Leviabass;10j011D2;;661;2.4|Thorn Ribbon Eel;20h1y4-4;;32;13|Thornfish;0000d2N3;;417;20|Three-ey"
    . "ed Fish;40u080N0;;35.8;4|Thunder Bass;414013N0;;3.8;45|Thunder Serpent;514003N0;;9;150|Thunderclap Crab;10K045N7;;20.8;17|Thundering Seahorse;00s030-0"
    . ";;10.3;25|Tidal Pike;01x0x0-0;;6;200|Tidallow;000051D2;;2.73;10.5|Tide Fang;0002o4D3;;8;105|Tidecaller Squid;00s070-0;;11.6;17.5|Tidecrasher Archon;70"
    . "L0h5N1;;0.598;81000|Tidepool Minnow;30L031D5;;116.67;0.4|Tidepopper;00x0H0-2;;114;10|Tiki Mask;00x1d0-2;;1985.71;1.4|Tiki Trout;0050u2D2;;125;1.5|Tile"
    . "fish;0000h1D2;;1.15;8250|Tinsel Trout;009001-1;;42.8;1.95|Tire;903020-0;;1.82;11|Titan Tuna;215010D0;;15.4;5|Titanfang Grouper;115010N0;;5.82;45|Titan"
    . "ic Black Seadevil;30H0c3-0;;4.86;8|Titanic Sturgeon;115080N0;;6.9;37.5|Titanspawn Serpent;51o015N0;;9.55;150|Toilet Fish;0010g1D2;;140.6;30.25|Tombsto"
    . "ne Tuna;0061u1D3;;5.56|Tompot Blenny;10D041D5;;9;25|Torrential Catfish;10d051-2;;9.57;21.5|Toxic Guardian;80h1O3N3;;1.57;32500|Toxic Jellymass;90q020-"
    . "0;-2727,-319,-2335;3;4.5|Toxified Crab;60q003N3;;2615;2.3|Translator Core;90c020-0;;200;1.3|Treble Bass;70r020-0;;1181;2.75|Trevally;40U031D1;;28.1;5|"
    . "Tridentfish;10L03dN7;;16.3;22|Tripod Fish;10k0h1D1;;11.8;155|Triton's Herald;10C0e0N0;;17.5;15|Tropical Bait Crate;103020-0;;11.43;7|Tropical Relic;00"
    . "5000-0;;750;20|Tropicspike;0000k4-1;;0.885;3615|Trout;30r061-0;390,132,345;10.4;2.95|Trumpetfish;40t040D6;-790,125,-1340;110;1.45|Tsunami Whale;60L0b5"
    . "N1;;16.7;500|Tumor Pike;40G062N3;;41.1;4.7|Turkey;01O060-3;;133;19|Turkey Leg;001000-0;;1057.5;5.7|Tuskmaw;c02000-0;;6;5000.5|Twilight Eel;21c060-1;-6"
    . "5,-735,1205;5.75;15|Twilight Glowfish;10C0x1N0;;11.7;22.5|Twilight Tentaclefish;60W0a1-0;;4.87;515|Twinkle Tetra;01E000N1|Twinkling Shark;01E0V1N1|Twi"
    . "sted Relic;b03000-0;;619.05;21|Typhleotris;20f063N2;;24;2.85|Typhoon Devourer;00s005D0;;0.477;58575|Typhoon Tailfin;50W0a3-0;;0.633;2300|Typhoon Tuna;"
    . "10s013-1;;7.58;32.5|UFO;0010U0-0;;2.84;2500|Umbral Matrix;807022N3;;650;7.5|Umbral Shark;51p011N1;;12.1;130|Umbraleaf Sturgeon;60j0x7N3;;26.5;165|Umbr"
    . "ella Urchin;005000-2;;140;1.4|Unique Present;00A020-0;;20;9|Unstable Crystal;807023-1;;3000;1.5|Valentine's Relic;00n000-0;;500;35|Vampire Perch;00b1e"
    . "1D3;;20;40|Vampire Squid;61d0a2N3;;88.1;27.5|Vanity;019003-0;;300;15|Vast Tripmine;g01000-0;;0.052|Veilborn Parasite;01l000-0;;304;15.75|Veiled Charyb"
    . "dis;a0S120N0;;0.00938;2500000|Veilfin Koi;40N081N3;;18.7;10|Veinfin Tetra School;000001-6;-353,78,541;6.52;44|Veinspawn;50G0g3N1;;150;10|Velvet Belly "
    . "Lanternshark;0000o2N1;;8.8;105|Venoblossom;0012m0-0;;0.133;67500|Venom Maw;50q0b3N3;;3.8;900|Verdant Mirage;0000d2D3;;20.8;840|Verdant Spiritfish;10j1"
    . "96D4;;142;5.5|Vibranium Fairy Wrasse;50a0y2N4;;1389;1.2|Vile Relic;0060p2D3|Vile Skull;0060p2-3|Vinefish;000084-2;;2.65;23|Violet Seed;f0h000-0;;1666."
    . "67;0.2|Viperfish;11d033N1;;80.5;2.5|Void Angler;60s0a1-2;;2.94;950|Void Emperor;60Z0a0N0;;2.91;950|Void Wood;51p000-0;;7500;0.15|Void-Drifter Jelly;50"
    . "H082N7;;1822;1|Voidfin Mahi;11c0a6-4;;23.7;11.5|Voidglow Ghostfish;50H072-4;;0.902;1550|Voidscale Guppy;10B0x1N1;;11.7;22.5|Volcanic Geode;10I020-0;;1"
    . "5;20|Volcanic Prowler;000021D4;;0.359;847.5|Voltfin Carp;314053-0;;2.16;17.5|Voltfish;60t0i3N0;;2083;1.2|Voltstripe Carp;20K05cD5;;48.3;2|Voodoo Venda"
    . "ce;0062r2N3;;26|Vortex Barracuda;40s031-2;;14.1;12|Vortex Ray;0000d3D3;;6.82;750|Walleye;20X030-8;-225,125,2150;27;2.9|Walrus;70o041-1;;2.14;1450|Wanw"
    . "ood Egg;0012n0-1;;2531.25;2.5|Warlord Sturgeon;60M0b5N0;;15;350|Warstripe Bass;40M034N0;;11;17|Warty Angler;0000o2N3;;3.75;16.5|Warty Frogfish;10U092N"
    . "4;;88;2.65|Warty Oreo;20D071D7;;22.5;5|Watching Glowfin;000051D4;;7.5;2.5|Water Balloon;0050C0-2;;70;2.75|Watermelon Walrus;00a0S2D2;;53.3;40|Wave Pie"
    . "rcer;0000a1N1;;15;95|Waveborne Lobster;000004D6;913,78,1237;62.5;30.5|Werewolf Walleye;00b0P2N3;;18.3;80|West Australian Lanternshark;30g0L1N1;;40;1|W"
    . "estern Rock Lobster;000001D6;-33,78,-78;24;3.45|Whale (emoji);803000-0;;0.5;5000.05|Whale Shark;602041D6;;0.818;12500|Whalefish;50k0t2N2;;817;2|Whipta"
    . "il Catfish;50r080N8;;575;2|Whirlpool Marlin;40s073-4;;24.7;6.5|Whirlpool Snapper;50L075N7;;59.2;43.5|Whisker Bill;60r0a0-0;;31;67.5|Whisper Eel;0000k4"
    . "-4;;3.31;1050|White Bass;20X032D5;-50,130,2025;43.2;1.4|White Perch;30y050-8;2475,125,-675;45;0.7|White Sturgeon;71A0a2N1;;12.1;450|Widow Bloom;10q061"
    . "D2;-2674,-320,-2213;189;4|Wiifish;50t000-3;;45.1;30|Winged Carp;21v0c0-0;;25.6;3|Wispfin Minnow;30N031N7;;116.67;0.4|Witherbloom;80q1P3N3;;0.707;65000"
    . "|Wobbegong Shark;60T071N8;;1.15;2750|Wooden Stake;006000-3|Workshop Present;004021-1|Wraith-Whisper Ray;50W072N8;;41.8;35|Wraithfin;01m000-0;;22;3|Wre"
    . "ath Wahoo;0040v4D1;;92.11;3.8|Wreath Wrasse;009001-1;;11.82;3.3|Wretched Guppy;01l000-0;;72.2;13|Wyvern;71v1L3-0;;30.5;900|X-ray Tetra;50g0h4D2;;6.33;"
    . "525|Xiphactinus;408010N7;5833,125,401;1.1;170|Xtra Sour Gummy Pack;00b000-0;;125;0.8|Yellow Boxfish;40c083D0;;115;1.25|Yellow Energy Crystal;603000-0;"
    . "19498,335,5553;500;3.75|Yellow Studfish;00w0f0-0;;38.46;2.6|Yellowfin Tuna;20r000-2;705,136,340;0.809;90.5|Yeti Crab;50l0t2N1;;5000;0.35|Zebrafishlet;"
    . "00e062-3;;8.57;21.75|Zeus' Herald;614003N0;;10.1;225|Zombie Nessie;0060paN3;;11.3|Zombiefish;01s091-1;;66.7;2.25")
BookLists() => (
      "Limited|Rare|Uncommon|Common|Unusual|Legendary|Mythic|Exotic|Secret|Trash|Apex|Relic|Divine Secret|Fragment|Gemstone|Seed|Special"
    . "/Second Sea|Admin events|Ocean|Anywhere|Fischmas 3 areas|Fischfest 2|FischFright 3|Astral Observatory|Ancient Isle|Fischmas 2|Skycrest|FischFright 2|Roslit Bay|Drylands|Animals|Cultist Lair|Lower Deep|Living Garden|Scoria Reach|Everturn Forest|Outer Deep|Gloomy Crevice|Treasure Island|Valentides 2|Snowcap Island|Lost Jungle|Toxic Grove|Moosewood|Atlantean Storm|Sunstone Island|The Depths|Blue Moon|LEGO Event|Fischfest 1|Mushgrove Swamp|Desolate Deep|Fischmas 1|Ethereal Abyss|Sunken Depths|Crowned Ruins|Fischgiving 2|Tidefall|Cursed Isle|Abyssal Zenith|Roslit Volcano|Apollo's Song of Light|Zeus's Thunder of Chaos|Poseidon's Storm of Floods|Bellona's Frenzy of War|Hades' Underworld of Indefinite|Collapsed Ruins|Forsaken Shores|Boreal Pines|Volcanic Vents|Obsidian Trench|Coral Bastion|Castaway Cliffs|Sunken Reliquary|Veil of the Forsaken|Terrapin Island|Calm Zone|Kraken Lair|Shamrock Seas|Brine Pool|Luminescent Cavern|Challenger's Deep|Zeus's Sanctuary|Poseidon Temple|Cryogenic Canal|Glacial Grotto|Archeological Site|Smurf Event|Patriotic Seas|Enchanted Crevice|Vertigo|Crimson Cavern|Overgrowth Caves|Ashfall|Jurassic Island|Carrot Garden|Grand Reef|Frigid Cavern|Crystal Cove|Cults Curse|Crypt|Nectar Den|Olympian Fissure|Keepers Altar|Anniversary|Ancient Archives|FischFright 1|New Years Countdown|Mineshaft|Above The Clouds|Lucky Event|Golden Tide|Winter's Edge|Jungle's Echo|Snowburrow|Merrylight Meadow (canal)|2nd Anniversary|Easter 2|Merrylight Meadow|Ocean (Apex Shark Hunt)|Mariana's Veil|Valentides 1|Northstar Castle|Ocean (Fischgiving 3)|Fischgiving 3|Streamer Hideout|The Takeover|MiguRod|Fischgiving 1|Gift Chute (Fischmas 3)|North Pole (Fischmas 3)|Gingerbread Town (Fischmas 3)|Tinsel Timberlands (Fischmas 3)|Winter Village (Fischmas 3)|Merrylight Meadow (Ornament Pond)|Merrylight Meadow (small pond)|Drylands (Fischgiving 3)|Brine Pool (Fischgiving 3)|Carrot Garden (Fischgiving 3)|Scoria Reach (Fischgiving 3)|Skycrest (Fischgiving 3)|Crystal Cove (Fischgiving 3)|Ancient Isle (Fischgiving 3)|Vertigo (Fischgiving 3)|Above The Clouds (Fischgiving 3)|Northern Summit (Fischgiving 3)|Boreal Pines (Fischgiving 3)|Desolate Deep (Fischgiving 3)|Everturn Forest (Fischgiving 3)"
    . "/|Fish Head|Magnet|Minnow|Shrimp|Worm|Insect|Squid|Seaweed|Flakes|Truffle Worm|Shark Head|Bagel|Luminous Larva|Deep Coral|Stud Bait|Mist Worms|Sapphire Krill|Super Flakes|Coal|Golden Worm|Sour Jelly Candy|Coral|Trench Grubs|Crystal Bananas|Black Licorice|Gale Grub|Ember Berries|Crustacean Mix|Bio-Infused Coral|Tropical Fruit Mix|Mistletoe Cluster|Weird Algae|Night Shrimp|Luminous Flakes|Lagoon Leech|Lushrooms|Phosphor Jelly|Icy Fisch'n Dots|Gummy Fish|Fischversation Hearts, Chocolate Fish|Obsidian-Bone|Holly Berry|Umbrella|Lucky, Clover Cluster|Candy Cane Cluster|Gingerbread Grub|Chitin Pellets|Cacti Pulp|Krill|Lucky|Sour Gummy Worm|Peppermint Worm|Hallow-Pop|Coral Pearl|Cotton Candy Pieces|👽|Northstar Bait|Taffy Pieces|Pumpkin Pie Bits|Cricket|Earthworm|Phantom Leech|Golden Shrimp Bait|Meteor, Stag Beetle|Gobstopper|Good Tunes|Licorice|Mini Pinecones|Stuffing Pieces|Cupcakes|Beetle Grub|Glowworm|Dragonfly|Starlight Worm|Beach Ball|Candy Corn|☀️|Mango|Ant|Maggot|Snail|Nectar|Centipede|Stag Beetle|Gombak Bent-Winged Firefly|Nightmare Larva|Shark Head, Tryhard Worm|Chocolate Fish|Chocolate|🔧|Whale Bait|Black Licorice, Candy Corn Cluster|Black Licorice, Hallow-Pop|Magnet, Boulder|Garbage|Glass Beetle|Rapid Catcher|Seaweed, Carrot Sticks|Super Flakes, Nectar|Fish Head, Thorn Cluster|Night Shrimp, Thorn Cluster|Snare|Super Flakes, Flakes|Kraken Tentacle, Thorn Cluster|Sapphire Krill, Frostnova Bait|Squid, Krill|Luminous Larva, Thorn Cluster|Kraken Tentacle|Starlight Worm, Truffle Worm|Acidic Larva, Truffle Worm|Pizza|Toxic Jelly Core, Thorn Cluster|Truffle Worm, Thorn Cluster|Marshmallow Chicks|Loopy Five Firefly|Lucky, Clover Cluster, Golden Coin|Aurora Bait|Icy Fisch'n Dots, Tropical Fruit Mix, Cotton Candy Pieces|Beached Pearl|5 Dollars|Wink Wink|Steel That Blue|Fire|Trampoline|Tarnished|Green?|Scrambled Egg|Boulder|sunlight|Ketchup|🔥🔥🔥|Au|Dice|Joy|🌙|Mustard|sap|hi|🚀|King|Sand|Refracting light|⭐|Water?|🔥|BULBBSSSS|Wood|Neuro Slug|Taffy Pieces, Gobstopper|Licorice, Candy Corn Cluster|Sour Jelly Candy, Taffy Pieces"
    . "/|Clear|Foggy|Rain|Windy|Stormy|Clear, Windy|Clear, Rain|Clear, Foggy|Rain, Foggy|Jack-o-Moon|Tropical Sun|Rain, Windy|Rain, Stormy|Clear, Rain, Foggy|Sovereign weather|Clear, Windy, Foggy"
    . "/|Winter|Summer|Autumn|Spring|Spring, Summer|Summer, Autumn|Autumn, Winter|Spring, Autumn|Spring, Winter|Summer, Winter")
MutationText() => (
      "15:Aether|12.25:Miraculous|12:Ascended,Northstarry|11.8:Darkheart|11.7:Fury|11.5:Seamphonic|11.2:Oppressed,Purgatorial|11.1:Hades' Curse|11:Golden Par"
    . "t,Hadal,Ocean's Apex,Rhythmic|10.85:Energy|10.618:Singularity|10.6:Omniscient|10.5:Abaia's Spite,Departed|10.2:Ocean's Ruin|10:Flora,Infernal,Myriapod"
    . "ic,Northstar,Olympian,Photical,Plagued,Snowy,Super-Tanned,Tryhard|9.81:Gravitas|9.8:Requies|9.77:Wired|9.6:Astraeus,Fabulous|9.55:Poseidon's Blessing|"
    . "9.5:Jack-o',Permafrost,Sanctified,Verdant,Withered|9.4:Darkness,Royal|9.35:Reality-Torn|9.3:Zeus's Storm|9.2:Nebula|9.1:Embraced|9.088:Contraband|9:Du"
    . "tchman's Curse,Empyrean,Frostbitten,Luminous,Monstrous,Nocturnal,Scalded,Split,Thalassic,Titanium,Umbra|8.9:Despotism|8.8:Nightmare,Stitched,Synth|8.7"
    . ":Mossy,Puritas|8.65:Igneous|8.6:Breezed,Ignited,Stormy,Terra|8.55:Cosmos|8.5:Blessed,Distraught,Evil,Jack's Curse,Noctic,Oblivion,Santa,Serene,Soultor"
    . "n,Sovereign,Tidal Surge|8.4:Floral|8.3:Obsidian|8.18:Melody|8.16:Popsicle|8.01:Bouka,Idol,Supersonic|8:Alien,Atomic,Birthday,Chlorowoken,Counterfeit,C"
    . "rimsonwrath,Doomsekkar,Fragmented,Frostnova,Galaxy,Glacial,Gleebous,Glowy,Heartburst,Jingle Bell,Lovely,Madness,Mastered,Mayhem,Otherworldly,Paradise,"
    . "Petrified,Prism,Radiant,Sour,Spectral,Spicy,Surreal,Vitalic,Wonderstruck|7.8:Candied,Tentacle Surge|7.77:Jackpot|7.7:Wicked|7.5:Forest Spirit,Gusty,Mo"
    . "urned,Soultouched|7.42:Liberty|7.4:Feeding Frenzy,Necrotic,Patriotic|7.3:Acidic|7.2:Light,Magical|7.1:Crystalline|7:Bathyal,Bellona's Fury,Bliss,Cragg"
    . "ed,Diurnal,Eldritch,Fluttering,Holiday,Lustrous,Mango,Refracted,Sacratus,Shrouded,Starshell,Suppression,Sweet,Tidal,Tropical,Unstable,Veilfallen|6.8:S"
    . "unlit|6.7:Fruit-Crowned|6.66:Siren's Spite,Tormented|6.5:Aurora,Banana,Blueberry,Cursed Touch,Flowed,Lavender,Lemon,Lime,Luminescent,Prismatic,Prismiz"
    . "e,Refined,Relic,Strawberry,Tainted,Venomous|6.4:Oscar,Subspace|6.3:Sunken|6.2:Chaotic,Summer|6.14:Lucky Gold|6:Beached,Bioluminescent,Bloom,Boglin,Chi"
    . "lled,Doomed,Dune,Eerie,Fallen,Fortune,Frightful,Frostbite,Gravy,Grim,Guiltbound,Haunted,Heavenly,Holly,Nova,Nuclear,Rainbow,Sand Castled,Snowman,Spook"
    . "y,Squalled,Toxic,Vile|5.55:Anomalous|5.5:Abyssal,King's Blessing,Mythical,Ribboned,Wisp|5.3:Solar|5.25:Clockwork|5.2:Glyphed,Nice,Spirit|5:Ashen Fortu"
    . "ne,Barnacle,Baubled,Carrot,Colossal Ink,Cookie,Corvid,Creamsicle,Electric Shock,Emberflame,Frosty the,Galactic,Gemstone,Gingerbread,Greedy,Icicled,Ido"
    . "l's Spirit,Levitas,Lobster,Merry,Nullified,Nutty,Olympian Infliction,Paranormal,Peppermint,Rainbow Cluster,Sandstormy,Sanguine,Skeletal,Terro,Thankful"
    . "|4.9:Electrified|4.6:Blossomed|4.5:Blackwater,Blarney,Bunny,Clover,Lost,Phantom,Rose,Wrath|4.2:Harmonized|4:Amped,Atlantean,Blue Moon,Boreal,Bubblegum"
    . ",Celestial,Cracked,Crimson,Cursed,Doomsday,Easter,Entrenched,Firework,Fungal,Hades' Infliction,Lovestruck,Lumpy,Marrow,Moon-Kissed,Pumpkin,Revitalized"
    . ",Rewind,Rockstar,Stardust,Tiki|3.8:Zeus's Infliction|3.5:Aureolin,Beach Ball,Brined,Crystalized,Dreaming,Lucid,Poseidon's Infliction,Solarblaze,Vined|"
    . "3.3:Fossilized|3.2:Apollo's Infliction,Mesmerized,Minty|3:Astral,Aurulent,Awesome,Bellona's Infliction,Blighted,Brother,Brown Wood,Ember,Floatie,Ghast"
    . "ly,Green Leaf,Hexed,Mother Nature,Pirouette,Quiet,Scavenged,Scorched|2.9:Sinister|2.8:Kaito's Blessing|2.6:Honey,New Years|2.5:Aureate,Batty,Botanic,C"
    . "hocolate,Gifted,Lunar,Marshmallow,Midas,Naughty,Purified,Skrunkly,Sludged,Splashed,Webbed|2.4:Festive,Sleet|2.3:Oak|2.2:Jolly|2.1:Electric|2:Aurelian,"
    . "Beachy,Candy,Forgotten,Golden,Honked,Lightning,Mace,Shady,Smurf|1.8:Coral,Silver,Studded|1.6:Glossy|1.5:Albino,Aurous,Cement,Darkened,Frozen,Mosaic,Ta"
    . "nned|1.3:Negative,Translucent|1.25:Fixer,Mission Specialist,Paleontologist|1.2:Amber,Sandy|1.1:Stone|1:Blue,Fabricated,Female,Green,Neon,Pink,Red,Upsi"
    . "de-Down,Yellow|0.9:Poisoned|0.88:Rotting|0.7:Rusty|0.66:Rooted,Soulless|0.5:Charred,Unlucky|0.45:Decayed|0.3:Dirty,Noxious|0.1:Exploded")
; letter, width, solid points and points just outside, for each letter
LetterText() => (
      "RY160182/@/?0?143546566;7;8;9:::;9=8?8A9B9D/-=-2.A.</;07112B2A3;4?5?638=95;<<;>6A7C9E<F Ro1821875:566>6?7?8?9?:@;A<4>4?4@@@?A=B9C=C52>2<3?4B52718C8B9B"
    . ":B;1=1>1?1@B@AACB4D7E5F?F Ru183184445464758595:?;?<?=?>5@@@>A7B6C:C@D22>263B3257687<8=9B:2<3=7>8?3@2A3B3D5E>E8FBF Rj083184.4/544657495:4<5=4?5@4B5C4E5"
    . "F4H0J3J1+1,2-2/3132432527696;7=7?1B2D2F7G7H6J-L6L5M Rs14118846595;5;657595;7;9<;=<?<A4B<B5C8C;C32<29344>5978829>92;3<5=6>5?1@:@8A2C<D6E3F=F Rt11418506"
    . "1634484;455855667695;5=6>6@5B7C;C2-2.3/318223=3=53708;83:3<3>2@=@=A3C=D9E6F>F Rc153187595;5=5=667584:4;4<4>5?5@6A>B8C:C=C52=2:34435@6<79819?96;2=1???;"
    . "@3A1B5C?D:E6F?F Ra16918659556=6>8=:;;>;=<6=5>4?4@4A4B>B8C>D42=29344@5774829;98:1<8=8>6?2@A@1B1D3E=E7FAF Rg1691894?4:556=759>:6<:=;>4B:C:D5E@G6I7J9K42A"
    . "2=3157798;9@:3<2>@?1ABABC9E;F;G<HAJ3L@L?M Rh183184-5/4254;556474849?:@;4=5>??@@4B5C@D2+5,8.31=2;3?436B729B93;8<A=3?8@AA2C8D7E4FBF Rn184184495=5864748?"
    . "84:4;5<5=5>5??@?A?B?C@D22;253>3@436A7=8;9<:=;A<B=3?7@8A<BACBD=E5FBF Rk166184-4/514455=64859::4<4=;=7><?4A5B>C@D2+6,2/81A2?3A4B5B638=93;2=@>7@7A8B:C<D;"
    . "E4FCF R!097185/505152535455565758595:5;5<5=5>5B6C2-7-6.8/3182348537883:8;3=8>7?5@3A9B3D5E3F9F BA197188.=/<19365>688@98;6<A<>=;>??B@4B@CCD5,?,?-?/@1A3:"
    . "537:8B9D:D<E>:@8A7B7C8D5ECE6FFF BB208184.;/=0?163B4?6?7496:7;C<8>4@9A9B9C<D2,<,5-?-2/E033<4D537292;><?=E>F?3B2D6E@E7FBF BC20018=.@/?0;162634547397:7<7"
    . ">7@8A@A;B9C=D7,B,@-B.E/22=3;42516982;:=2>D>D?4A4C8D:E7FBF BD218184.:/=0=1B284C587C85:@;4=8>B?7A6B7C:D2,=,9-3.D/E1=325:6=7?82::;<<E=3?F@EBAD:E4F@F BE18"
    . "9184.@.?/=0<15385;7;8<9<:8<6?8A7B5C4DAD2,<,5-@-C/B2@3?4>5>6A82;><>=?>>?C@3C6EAE9FDF BF180184.>.;/8041?1737587>8<99:7;5<5>6@7B8D2,;,2-;-2.30B2?3<435B5A"
    . "6B82;=<;=3>:@;B2E;E;F BG21918=.9081629366?8>9>:>;A<D=6?8@:A7BBB=D7,C,B-F.F02324E4C5@6E799F:;<<=>>@?2B4D8EEECF BH232184.A/41B254B567E7B8@9=:B;6=C>6@DA7"
    . "CED2,?,5-C-G.;0G1;3G436G7G:?<G=;?G@;BGC5ECE9FGF BI104184.5/704253744657784:6;7<4>6?7@4B6C8D2,8,4-:-2/;032;33527:82::;3=;>3@;A:C2E8E4F;F BJ17518;.=/?0="
    . "2?3=5?6<8?9<;?<<>>?>@9A6B=B<C9,A,?-9/919395:7:9:;2=:=4>A>@?@A1C2D2E:E5F>F BK211184.7/A062=34586=7597:8;9<A=7?A@5B8CED2,?,5-B-F.20:1E2B4A629B;<=F>;@>AG"
    . "B2D5ECE8FHF BL178184.7/61534586685:4<8=7?6A>A9B4C=C8DAD2,9,7-;.;0:2:4:6:83:3<3>A><?2@2B2D5E=E3F;FCF BM262184.C/4182C3G456<7F85:;;A<E=H>7@?A5CHD2,C,6-G"
    . "-K.<0J1<3J4J629K:K<J>:@JA2CKCKDDE7FKF BN229184.9/E072;3D466<7C85:<;B<4>8?A@EA8CED2,@,6-C-F.30>133G4F6?89:2<G=F?:A>B2D5EBE8FGF BO235189/:0916283C446B7E"
    . "84:7;D<5>8?B@?A>B@C7,5-A-E.5022?3@4H5:7A81:?;G<H=3?F@5B4D7ECEBF BP205184.8/7051A14384B54778996:5;4<6=8?5B8D2,;,4-=-A.20F1=3=4E5F6F7D9C;E<D=@>2@:B;D;E;"
    . "F BQ235189/=0?153C4B668E9B;6=5?B@7B9C>D?G@IDK7,8-6.F/12G3:5@6?82:G;?=H>;@4BCDGEHF:I>KFLIM BR211184.9/;0:1?244A567A8@9?:@;6=?>7@AA7CDD2,=,7-C-C/F1>325;"
    . "6>7F9E;B=:?D@GA2C;D7EDE9FGF BS191187/60?0=1?2744768799:<;@<5??@9A6B?B:D5,@,>-A.B013242526A749D:6<7=6>3?2@DB3D6E4F@F BT191182.;.4/=/60?081A1;3:5:7999;8"
    . "=8?<@<B<D0,8,@,4-<-D-000243C364D467696;7=7?7A>C8E6F?F BU229184.6/A0C14364A5C64869A:D;A=5?9@=A=B@C2,?,5-C-G.;0G1;3G4;6G7;9G:;<?=G>E@DB5D8EDEBF BV191181"
    . ".2/40?1A23455>6@769>:6<8=>>8@;A8C<D/,>,1-@-<.D/F0/2038495<6C729A:4<3>5@?B?D>E?F BW280182.>/I052>3A446<7B85:7;B<5>;?D@HA:CGD/,@,1-B-:.B/D0E1L294M597993"
    . ";3=>?=AKBAD@E8FJF BX195183.5/>0?163<4>597=8;:6<<=>>@?6A6B?CBD0,>,5-B-E.20:1D2A4A6A8@:B<A>1@;ACB/D2E?E5FEF BY181181.1/2021424364;5<66879::8<;=:?8A7C;D."
    . ",;,.-8-D-D.D/C0C1B2C3059628?9=;6==?5B=D=E>F BZ186183.=.9/50@0;1=3>5;87;8=5@;A5B@B;C6DAD1,;,3->-2/127354@577@8<:2<==A>>?0ACC6EAE8FCF Ba181185435<5:6=7>"
    . "96;?;><>=>>>?=@8A3B=B9C@D41<152>253@406B7:8794:B;9=A>B?0BBC1E9EBE9FBF Bb197183,5.3163?4?5>6@759?:B;4=7>A?4A3B3C6D1*1+1,:.2112B2A4B6;8C9D:2<9=:>C?DAAC2"
    . "E<E5F@F Bc16118:3;485>5965758694;5<3>5?7@9A5B;B8C:D51=182A2@315@6A7>8<9::9<9>0???0A@B2D3E;E6F?F Bd19718=,?.A0@355A5@63869?:3<6=@>4@7A6B6CAD;*;+<,D.614"
    . "223C4C6:8;9D:1<:=<>D?1B2D5E?E9FDF Be1781864=4<5966768>99:4;<;6<><6>7@:A8B6C:D51=1923324@5B69899B:0===9>B>??0A3BBCAD:E6F?F Bf117188,:-<.505283745546478"
    . "86:5<8=7?5A4C8D8)7*?*;+>,4.?/01>1030507:8;93;3=3?:A:C4E2F;F Bg1841893847546A6<86:6<9=4A5B6C5D4EAF>H=I9K41?182D2C417B8C9A;@=8?2@DA0D<ECF0HDI4K6L3M?M Bh"
    . "196183,5.31633536@64879?:3<5==>@?3A6B>CAD1*2+9,2/;1:28315C799;:1<:=C>2@;ADB9D6EAE8FDF Bi095184-6.4354657677394:5;6<7=7>3@4A5B6C7D1*8*6+9,8.20512292241"
    . "618:99;2=1?:@9B2D5E2F:F Bj096184-4/346547784:7;5=3?6@4B6C4E7F3H4I2K2*2+2,2.3081722496192;9=:?2B2D9E-G-I9J0L-M7M Bk189183,4.603364=53768:9<:4<5=6><??@5"
    . "B>CBD1*2+9,2/;122C224B527B8@:1=1?A@1B9C;D7EBE8FEF Bl098183,5-7.406133547547683:5;7<4>6?5A7B7D1*7*4+1,:-9/11:2942618992;1=:>2@:A2C4D6E4F;F Bm2951833F4@"
    . "5:6J6J7495:6;7<==>>@?A@GAHBICKD11?122@283L418;9<:D;F<1>9?;@DAFBNC2EAE1F?FNF Bn1971833<4;5764748596:6;7<7==>>?>@?A?B@CAD11:132=29315B7191:9;;<<=D>2@:A;"
    . "BCC1E:EDE:FDF Bo19118:355=5:65758595:6;6<>=>>>?>@9A6B>B:D51>1:2331425C618191:8;;<<=<><?0AABBC@D9E5F?F Bp1971833=4=5<6?7397:@;3=5>??3A@A>B3D6F4I7K11;14"
    . "2>2C3D518:9<:=;C<1>9?1A1CAD?E>F1I9K9L:M Bq19718?3A4@5>6@749=:@;4=>>A?5AAA@B>DAF>IAK41>172A2D3C5D7198:<;D<1>8?1A3CDD<E;FDH<KCLDM Br137183334<49546;6776"
    . "8693;4<5=6>7?3A4B5C7D1171>142;21324?5@6:819>9;:9<2>:?9A1C:D6E3F:F Bs1521893;49546;677597:9;:<==;?<@6A=A7B5C<C41<182@2@32517;8:9<:?;@<A=9>7?A@@B1D2E:E5"
    . "F>F Bt132185/8082;37435:56647785:8;5=8>8@<A=B:D3,2-:-3/11?1>2>4>63819?92<2>2?3@2B4C3E;E7F@F Bu19518333435464758595:6;6<7==>>??@;A9B7CAD11:1D1:2D21495;"
    . "6C7D82::;<<C=1?D@1C<D8EBE:FDF Bv1801823A3@4?5>6=7=8=9<:<;=<===>6@8A8B9C<D/181C162A2<3;48516878899::A;B<?>4@3B?C7E5F?F Bw26718235465565768<97:7;;<@=@>@"
    . "?@@BABBCCED01=1J1;2H2B3;4B5D6J7J89:1<>=>?2A?B5D7EDE;FHF Bx1771833@345465768898::;<<6>=>=?4A>A?B@C@D01:102:2038495A628@95;@<?>2@AAABBCCD8EBE7FCF By1791"
    . "8233455=6>7495:7;<<>=8?;@<A;C:E4H6I8J/1<112>293:4;5B6C729::4<3>4@4B6D>E2G;I:K9L:M Bz1581833;37435<576;7:99;7=5?4A=A7B2C;C6D?D1191129213152768495:5;><>"
    . "=@>>?A@0C0E9EAE8FAF B0182187/908172>33556=7@8A95;=<?=4?5@9A9B<C5,3->-?.1002:3B40697;80:8;;<0>2?B@3B3D4E?E>F B1182188/:0:1;2;3:5:7998;8=<>;@;A6B?B;C6D@"
    . "D7,4-=-8.>/=1>3>456586:6<3>A>>?B@1C1E:EBE9FBF B2182185/5031<1>2>4;7;9:;9=8?6A?A9B3C<C6D@D3,=,;-?.1012A3A4@57769@:5<==?>=?B@AC4E?E7FBF B3182186/40=0:1="
    . "2<4<6<7<89:>;?=??@@;A6B?B=C4,>,;->.1032:3:4:5@7@96;C<B=:>9?0A2C>D8E4F?F B4182189/=082<3?4;6>759=:2<><8=2>>>8?<@=B?D7,?,<-8.6042@3451798A99:D;0>0@9@2AA"
    . "A9C9E8FAF B5182184.>.;/8061@154:6;7:899?:==>?4A>A<B=C2,=,7-B-A03324B436284:9;8<6=7>7?C@CB2D6E3F?F B6182187/80615244;6=7=8995:6;?<3>6?<@;A;B:D5,?,=-?.C"
    . "/B11304@4@517198;;<C=2?C@AB3D5E@E?F B7182183/:/A/90@091@182?2<5<7<9;;;=:?9A8C;D1,9,B,8-@-2/B133A37495?668>96;><>>5A5C6E5F>F B8182186/706142=355=688;94"
    . ";<<?=4?6@8A5B>B9D4,>,<-@.2022247596A739?:B;1=6>8?1A1C=D7E3F>F B9182189.60614263>4?54758?8;9::@;>>>@<A:B<C4,>,<->.1002;3C486C71:C;B<B=;>:?C@AB2D5E3F>F "
    . "B'103184,6,4-6-4.7.4/7/507061527273746566772*6*:*4+8+2,2-3.3/303122;2:32526:68748884999 B-114182:3:5:7:9:3;4;6;8;2<4<6<7<9<3=5=7=9=07376797083878:8190"
    . ":;:;;:<1=0>3>7>:>1?4?7?;? B.103184?5?6?7?4@5@6@7@4A6A7A4B5B6B7B4C5C7C2<5<8<2=5=8=2>9>2?1@:@:A9B2C1D8D2E5E8E2F5F9F B,103185@6@8@5A7A4B6B8B6C7C7D7E7F7G6"
    . "H4I6I5J2=7=3>8>2?1@1A2B3C3D4E2F;F:G9H8I2J2K1L6L2M7M SS182189/80@0=1?274767899;:>;>==?>@:A5B=B<C7,6-B-3/31D2D3C436@7A95;8<7=5>6?:@@B1D4E@E>F Sh188187,9"
    . ".716455@5?6@7496:?;4=6>>??@5B=C?D4*6+3-</>1>2C33638C92;8<9=B>7@8A9BBC2E>E6FBF Si091187,7-8.5364757658696:4<5=5>6?3A3B4C5D5)5*3+4,3.3021:17224;537192;9"
    . "<1>1@9A7C1E/F8F Sn1901853=4;566@6@7@8@9@:5<6=6>6?6@>A>B>C?D21<162@2D3D5D799::<;;<;=B>1@1A0B7C9D6E@E7FBF Sy17218434455465778=9>:6<7=6?:@;A8C8E7G3I5J11>"
    . "142B2E3E4163798B99;2=?>?@3C2E4F:G9I7K6L7M Sp1901853?4>5=6?7496:>;A<5>>??@=A;B:C2F1I4K21=172C2C417;8C91;2<8=:>B?/ABB?D<E:F0H.K4L6M Sa19018@3=4;576A6A74"
    . "94:5;6<>=>>??>@<A7B6C?D61?172A2>335E628298:8;7<7=8>9?9@AB2D5E?E8FBF Sr132185354=47556;67768696:4<5=5>6?3A3B4C5D2191@172>2:3@436<738@81:8;9<1>0@1A7B0D3"
    . "E0F8F Sk181187,9.71?3@4@577=84:6;6<6=6>;?>@4B<C?D4*6+<,4/=142D234B5D638>:2<1>8@@AAB/D2E>E5FBF Sl095187,9-6/706273846648596:5<6=3?5@6A7B5D4*;*9+<,4.30<"
    . "123;496:7291;2<9=8?0A:B2D4E1F9F Sg18818@3A4@5?64869?:4<==@>5@5A5B?C3G:H9I:J61B1<2631527C80:7;:<C=8?BABC@D:E@F?H>J1L=L<M X+142188081828485864757678797:"
    . "7<7=7888:8;8=5.:.9/;062;354>425;506?748=829:9@96;;<6>5?;? X0142187.;.</=0=143443536=7<8393:;;;<:=:>9?5+4,>,=.@/@0@10304156697;8:9>:>;><0>2?1A;A;B X114"
    . "218:.8/:/:0:1939596978:8;8<7>2@4@6@8@;@6,=,:-<.5081<264<567;86:;;1=<=4>0?=@5A=A5B=B X2142186.:.5/=0=2<4;6;7897:7;6<3>1@3@6@8@;@4+3,=,?->/>0:192@3:557<"
    . "8>92;3<8=6>/?0A:A3B>B X3142189-7.;.5/=0=2=3;5769687;8<:;<2>;>4?9?4+>+<,2.?/?0;1:2@345<65889>:>;8<6=7>0@2A=A;B X414218<.;/<0:1<2<365<5;7;82:4:7:9:<::;:"
    . ">9@9,8-8.?/5152:3:4=5=6977819?9@;6<0=8=<>6@:A<B X5142186.8.:.<.6/61546585:5;7<8<;2=2>3?5?9?4+>+:,@-;/:0712324?55758>9>::;7<6=7>>?2A<A;B X6142188.<.7/5"
    . "1443676;6;738<83:3;3<;=;>6?:?6+5,@,5.;/?0<182738465079899>:?;?<0><?>@<A<B X7142185.6.8.:.<.>.?.>/;3958779897;7<6>6?6@2,9,A,9-A-A/9041?1?2646566;7495::"
    . ";8=2?8@8A8B X8142187.9.<.6051=2=37557:7393:3;<<<=;>5?:?5+4,?,4.@/3132434455=6>7091:1;5<5=7>??2A=A<B X9142186.:.5/<0=1=24445=5<65777=7<9;;2>3?8?4+3,>,4"
    . ".?/@012136475?648898:8;5<1=0>;?<@:A:B X.071093=2>3>4>2?3?4?2@3@0;2;4;6;1<4<6<0=5=0>5>/?5?0@5@/A1A4A6A1B3B6B X,071143>2?3?4?2@3@4@3A4A3B2C3C1D2D0<3</=2"
    . "=6=0>7>7?1@0A5A/B5B/C6C3D.E3E/F2F/G3G Xx1271842=2<3;4:566676888698:8;8<3=2>2?:?:@10;041=18273342536;7<81:3;6<7=7>5?4@0A9A2B=B Xp158185293=3>44647>84:3"
    . ";=;=<<=;>8?2@2B1E2F20<08172A385767778:99:9;7<9=>>0@5A4B0C4E1G4H"
    . " Rw2411824G436F6E7F84:E:D;E<5>D>C?D@6BCBBCCD02?233E3?4?5966768697:9;<<==G>3@>A3C5D9E5FEF Ri083184.4/4445464758595:5;5<5=4?4@4A4B4C5D1+7+5,8-2/11716243"
    . "742618692;7<6>1@7A2C1E7E7F R01671860:0;1=244=5=63839=:>;4=4>=?=@5B6C;C4-4.2/=012236475@6A719<:A;0=7>:?:@:A3C>D<E=F R116718:/:081:2:4:6:8:::<:>:@:B7C;C"
    . "?C7D;D?D6-=-:.7/4143448587898;8=8?7@2A=AABAD9EAE9FAF R2167188/804132=3=5<8;::<8>5A3C8C<C2D6D:D?D3-=-;.>/>1@2?3:4;5?7?96;=<3>:?<@:AAB2E=E6FAF R3167188/"
    . "70;0<1<3<5;77869:9=;===?3A3B=B7C;C3-1.=.?/0213@36586484:9;;<4>3?1@/A1B0D2E>E=F R416718;/<0=1<375<658<94;2=7=<=2>7><><?=A=D8-7.7/?0>254>5?618291:?:8;1<"
    . "A>7?0@9@>A?C=E?F R5167184/8/=/60;04153558758:8=9><=?<A5B6C;C2-=-9.20827374:5?6@83:3;:<2>3?1@0A0B0D3E>E=F R61671880<071634648<8=95:4;4<5=>>>??@7B8C=C6-"
    . "4.@.40428324151617@8::<;B<2>8?9@;A4CAD?E?F R7167182/5/9/</205090=0>1;4:6:88;7=7?8@8B8D0-8-@-7.?.@022?253@37586>7695;:<4>5@4B4D8E:F R8167186090615253=4"
    . "56<79:;;=<>=>?>@>A=B8C<C4-3.?.3072:3?4163798?91;8<9=:>;?;@0B@C3E?E>F R916718509051<2=3=5>6>739>98:>:=;>=<@4B5C:C3-3.1/=0628394@5A608892;:<:=@>??9@9A=C"
    . "1E=E<F Rm2791844;5F5=66748I8I94;4<5=5>>?>@?A?BHCID22@253C3@426F7F8C9=:=;F<K=2?7@<AABFCKDAE7FLF R:084184454355565365666474A5A3B5B6B3C5C6C5D125223637475"
    . "86875819692?7?3@8@8A1C1D2E6E3F8F R(102189-8/6263555667595:5<6=5?6@6A6C7D7G9I6*7+;,6.;/41234436383:3<7>3@3B9C9E4G:H5J:K<L R)102183-4/5153656677697:7;6="
    . "7>6@6A5C6D5F3I0*1+6,2.7/21234446985:4<3>4@3B9C7E0G2H0J4K6L RW264182/=0>1?244?5@6G759;:;;5=:>B?7A8B9CED0-G->.;/A0F1K21465:6C7I83:>;I<<>@??A5CGDGEGF B:1"
    . "03184464456556765748684?6?5@7@5A4B6B4C7C21815223241697292:8:6;4<2=8=9>1@9A2C8D5E2F9F B/117189,8.9/91737567787:5<5>4@5A5C3E3G2I3J6*6+6,5.</;1:335;6:89:"
    . "3<1>9?7A2C1E/G6H5J5K6L Iw238184445G5F6>7E8E9D:D;C<>=9>>??@?AAB@C@D12@253E3@4;5@69778798:<;@<F=2?:@<ADB8D7E3FCF Ia18018@4:5@567?8593;?;?<>=>>>?>@<A5B>B"
    . "7C=D62@2:33445273829C9=:<;A<A=@><?;@@A2C@D:E5F@F Ii080186.7.6/8/65665758594;4<4=5=4?4@4A4B3D4+4,;,3.;/31:19283258678992;1=6>7?1A0C5D5E6F It10918707144"
    . "74:44575:567685:5<4>4?4A5B7C7D5-6.9/519233=3=517<7:8997;1=8>6@2A2B1D5E3F;F I01611880;08172?3555648494:>;===>=?4A5B6C:C6-6.5/@0;2;3;4<5171829;:<;@<1>5?"
    . "7@7A1C<D;E<F I116118</<091;2;4:699::9=8?8A4C7C:C2D5D8D<D8-5.=.>/414344<567=8=:;<5>2@=@6A1B1D5E>E6F?F I21611870:0=0>2>4>6<9:<6?4A4B5C8C<C2D6D9D=D5-3.>."
    . "A/3223@3B4B6?87:?;4=:>0@?@=A.C0E;E3F?F I31611870:0=0>1>3?4>678:899<:=<=>=@=A<B6C:C5-3.>.304243549596?7=96;9<0>2?3@0A0B/D2E=E<F I416118>/?0;2:4=5=769<:"
    . "3<5=9===3>8><>;?;A;D;-;.;/B09274?5@628393:1;A;><0>6?0@=@?A>C<E>F I5161187/:/>/90=0627366:788<8>:=<=>=@;B7C7D5,@,>-5/:1928385:628A9@:@;1>2?0@@@@A?C0E<E"
    . "<F I61611890<081725547:8694:>:3<4=>>=?4A5B7C;C7-7.5/A052933425362719;:<;@<0>6?7@9A2C>D<E=F I7161185/8/;/>/A/70:0=0@0?2<5;79:9<8>7@6B6D3-<-2.;.D.C032<2"
    . "8394:5@688=96;<<6>4@:A:C6E9F I81611880;0>0?1?2?4667879;:=;>=3?>@=A=B7C;C6-5.A.60:2<3B44697;8@92;8<8=:><?<@@A>C2E>E=F I91611870;0=1>254>5?648595:9:7;=<"
    . "<?;A:B6C6D5-5.3/?082:3:4<5A6B729A:7<8=@>??9@=A1C=D;E;F Ih176187-8.7173;5>5>677?85:>;><>=4?=@=A=B=D4+7,:.:0=2<3A4B688898:8;B<1>1?2@;A@B0D3E1F@F Im26818"
    . "64=5F5>657@7?8?9H:4<4=4>=?=@=A=B=CFD32B293H3K4:7<8<9;:;;;<;=@>A?@@AACBDCID?E6FIF Is135186585:55647485:7;8<:=;>;@;A3B:B4C6C9C42=2:3<4?58778291:2;4<6=5>"
    . "2?/@9@8A0C2D4E1F;F I:081185464455565465666573A4A2B3B4B2C3C4C3D22623383849527286839893?0@5@1A0B0C1D/E4E1F6F IW254185/60?1>2@3H456<759F:5<9=@>D?5A@B@CBD"
    . "2-H-?.=/B0F1L22485:6C7D8J98;C<7>F?;A8CEDDEEF Sw25718434445465748495:5;5<5=6>6?9@@A@B@CCD11>1K1<2I2B3B4B5B6C7J82:C;J<B>=@3BEC4EAE9FFF St126187/8082:364"
    . "<4856687694;6<4>6?4A4B:B:C5,5-4.;/3122?2>416<7:899;::<9><?=@1C4D7E4F=F S0175189/908172>3@44657>8@95;><3>5?<@;A:B;C7,6-A-4/B0B22495:6<7098::;;<B=0?8@0B"
    . ">C2E=E=F S117518;/:09182;3:597<8;:;<:>:@4B;B5C<C6D=D9,8-4.4/50426465>6?8=:=<=><?3@A@/CAD7E@E6F@F S2175187/>/=0;1?2>4>6>8<:7=9>7@4B;B5C<C6D>D5,@,>-A.A0"
    . ":2;3;4B5A789A:5<@=1?0@.A@C3E>E5FAF S3175187/>/<0;1?2?4=6>7899:>;?==?=@:A5B=B;C5,@,>-B.C0:2;3C466A7?97;9<7=6>6?@@?B0D3E?E=F S417518</>0@1;3?486=7>84:5;"
    . "8<@<8=2>:>=?;B<D:,C,A-:/61C274C547;8@9A::;/=0?6@/A9A?B?D>E?F S5175187/>/;081@16476;7:879=:><?>4@5A4B<B;C4,?,:-5.D0=2=3<4>5@72:6;6<4=4>0?7@/B?C2E>E=F S"
    . "617518:/:0816274576839<9=:>;?<@=5?=@;A:B<C8,6-A-D.60=2=3941516A7C99;<<A=B>1@2B?C3E>E>F S71751850:0@081>162;2A2?4>6<8;:8<7>6@8A6C8D3-<-E-;.D.D0E2:354C4"
    . "76@7597:5<==5?4A2C2E;E;F S8175188/8061@173?476?7:9<:?;5=?>4@5A?A<B<C6,@,>-B.4042C3D436A7192:B;1=8>9?B@0C3D6E3F>F S9175187/7051?14364@55758@8=9::=<=>;@"
    . ";A9B:C5,4-?-2/A0:2<31586B71:C;A<:=9>6?7@0B/D1E<E<F Sm2841853@4=556B6?7>8?9G:I;3=3>5?=@>A?BFCHD21A152D2B3M538<9B:C;E<L=M>1@7A9B@CAD8EHE:FKF Ss1461864;4"
    . "85=58657496:7;:<;=:?;@8A2B7B4C:C41<1923334@5:7;899::=;><>=6>5?7@0B>C=D6E3F<F S:10018546484557546668667774@6@4A6A3B5B3C5C319162231435;6;7:8794:1=7=5>1?"
    . "1@9A7C8D4E1F8F SW273185.?/I062@3I476B759;:@;F<5>@?E@6B9CDD2,B,5-G-D.E/G0N133;4M5:7993;8=2?;AIB=D=E6FGF LL22818526486698;5>7@5C7E8G6J8L6O?O8PBP;QEQ3051"
    . "339538::4=:?4B3E9G3J9LDL=MGMHO5R?R3S=SHS Le23318:;;<9=A>6@5B5D?D7EAE7FAF5H6K7NAO>P@Q98;9::4<2>:?;@?A@B>CGE;H2IEIBKAL@MEN4QBR?SBT Lv219182;3<5=B>C?4A5B"
    . "7CAD6F8G7I8J?K9M>N:P=Q/9C95:/;6<7=>>@?F@EAEB9D9E;FCG4IBJ<LANAP=R@S L023424<2847586C769C:4<B=D>6@CAEB5DCE4GBHDIBK6M9N:O<P>Q70<051:1@152B263545536>637=7"
    . "F7;8F899F99:G:?;8<G<@=7>F>9?G?A@7A1BAB8C1D@D7EAE9F1GFG9H2I?I3J@J2K>K2L=L2M=M2NDNCO5P4QBQ8RBR:S?S:T@T L123424=3?4?5=6<7<9?:?<?>>@>B>D=F=H=J<L<N9O@O7P?P"
    . "5Q=QEQ91<1@192<2@263934484454647A778;84989@9;:;;;<:=:>:?A?A@AA@B@C@D;E;F;G:H:I:JAJAK6L9LALEL3M7M;MBMFMFN4O4P4Q3R7R;R>RBRFR4S8S<S?SCSGS L22342483?3<465"
    . "56A7C9D;A>A@AB=E=G;I:K5N8O?O4P;PBP6Q=QEQ60;0@071<1A152C25314D4D586>627;7E768>839892:7:F:F;F<>>>?=@;AEACBCC;D8EBE9FCFAG8H6IAI>J5K?K<LALFL4M>MCM2N1O2PFQ"
    . "4R9R?RDR2S7S<SASGS L32342483?3;455B557A9B;C=A??@9B@BBDDFBIBK4M4N5O@O:PAP?Q60;0A091>132A233D3C4D5:6E687>72898F879E97:>;><:=E=:>E>:?7@7ADADBDC9DED:EEE?F"
    . "?GAH5IFI5JFJ5K?K2L<LGL9M?M9NENDO3P1QBQ5RAR6S;SAS:T@T L423424?3=5@6;8?9:;@<B=??A@?BBC5E7FAF5G>G2H;HEHBJ?M@OBQ<1@1D1?2C2=3;4:586D6C798996:C:7;D;<<4===3>"
    . "<>D>;?C?:@>@4A=A1B:BCB3C=C1D9D>DFD1E;ECEHEHF0H0I1J5J9J>JFJ2K6K;KCKHKDLDM=O=P>Q>RCR?SDS L52342453<3D3<4D4<5D5685;7=9?5@=@?AACCEEGCJDL5N7O7P?P>Q3181=1C1"
    . "4292?2D2F33546:7?7D7:8?8E8:93;9<><4===B=B>4?3@4A4B=B3C8C>C4D9DGDGE?G?H?I2J>J1K6K?K2L9L?L7M<M0N<N0O0PDP4QEQ6RBR6S;SAS:T@T L623424:394A4C5785;4>6@4A>A9B"
    . "6C6DBE4G6HBIDJ6LBMBN@O>P?Q80=0C0<1A162D273444556@647?728<8D8:9D99:8;9<:=?=2>=>B>9?1@E@DAFB<CGC;DFD:EGE9F1GAG8HGH?I2J?J3K@K:L?L4M?M3NENDO6P4QDQ9RDR:S@S"
    . ";TAT L7234243383>3D364<4B455:5@5C6B8?;?==@=B<D<F;H;J:L:N:P<Q114181<1@1D1G14282<2@2D2G2G3G4G5G64777;7?7185888<8D8<9D9<:C:<;D;B<;=C=A>:?B?@@:A9B@B:C8D8E"
    . "7F>F8G@G?H?I?J>K>L=M8N7O7P>P>Q:R>R:S>S L823424<2?3>4A557C8B:7<7>B?;A=BACAEDF6HDI5KDLEM6OCO@P@Q70=051;1A17233D3C445:6E6;7E7;829A99:F:?;3<?<4=?=4>D>=?3@"
    . "E@BA5B2CFC9DFD9E?E8F?F2GAG8HHH@I2JBJ9KHK<LGL;MGM<N1OGODP5Q4R@R5S;SAS:TAT L923424;2?3>4A577B84:6;C<4>6?B@CA@B:CDCCDBGAJBLAN?O<P=Q60;0A0:1@17233C3B44536"
    . "=637>788?829?92:@:8;1<?<7=G=?>2?>?2@=@2A=A2B4C4D3E@E6F<FGF:G@GFHEIEJ6K?K5L:LEL7M=M3NCNCOAP3QCQ6RAR8S>S8T>T")

; The names and the XP only stand on the screen for two or three seconds, and then they fade
; away. Reading them takes longer than the macro can wait, so it takes pictures of them right
; after the catch and reads those later, a bit at a time, while it waits for the next bite.
NoteCatch() {
    global NewFish
    SettleCatch()
    NewFish := {at: A_TickCount, xp: 0, xps: [], xpSeen: "", xpNext: 0, snaps: [170, 400, 750, 1200, 2100, 3100], pics: [], job: 0, lines: Map(), rows: 0, sure: false, shot: ""}
}
; The last catch: what isn't read yet waits in a line
SettleCatch() {
    global NewFish
    if NewFish
        LateFish.Push(NewFish), NewFish := 0
    while (LateFish.Length && (LateFish.Length > 3 || !LateFish[1].job && !LateFish[1].pics.Length))
        FinishCatch(LateFish.RemoveAt(1))
}
; Takes the pictures when it's time, and reads the XP. That only takes a few milliseconds.
; now: a cast begins, and that's no time for pictures, so take the next one right away
SnapCatch(now := false) {
    if !(c := NewFish)
        return
    age := A_TickCount - c.at
    if (age < 4500 && A_TickCount > c.xpNext) {
        c.xpNext := A_TickCount + 110, v := Reader.Xp()
        ; the same number twice. An extra fish can bring another one
        if (v != "" && v = c.xpSeen && !(c.xps.Length && c.xps[c.xps.Length] = v) && c.xps.Length < 3)
            c.xps.Push(v), c.xp += Number(v)
        c.xpSeen := v
    }
    if (c.snaps.Length && age >= c.snaps[1] - (now ? 250 : 0)) {
        while (c.snaps.Length && age >= c.snaps[1] - (now ? 250 : 0))
            c.snaps.RemoveAt(1)
        if (c.pics.Length > 3)
            Reader.free.Push(c.pics.RemoveAt(1))
        c.pics.Push(Reader.Shoot())
    }
}
; Reads the pictures for about this long
ReadSome(ms := 80) {
    end := A_TickCount + ms
    while (ReadCatch() && A_TickCount < end)
        continue
}
; One step more: finds the lines, or reads one of them. False when there's nothing to read
ReadCatch() {
    if !(c := LateFish.Length ? LateFish[1] : NewFish)
        return false
    if !c.job {
        if !c.pics.Length {
            if LateFish.Length
                FinishCatch(LateFish.RemoveAt(1))
            return false
        }
        ; the second one first: there the reel is gone, and the text isn't fading yet
        c.job := {pic: c.pics.RemoveAt(Min(2, c.pics.Length)), rows: 0, n: 0, got: []}
    }
    j := c.job, Reader.Use(j.pic)
    if !j.rows {
        ; all lines are known already? Then only a picture with more of them is worth it
        j.rows := Reader.Rows(), j.n := j.rows.Length
        if (c.sure && j.n <= c.rows)
            j.rows := []
        return true
    }
    if j.rows.Length {
        if (l := Reader.Line(j.rows.RemoveAt(1)))
            j.got.Push(l)
        return true
    }
    if j.got.Length
        AddCatch(c, j)
    Reader.free.Push(j.pic), c.job := 0
    return true
}
; The lines of one picture, from the bottom up. Most of them are the ones that are known from
; the picture before, but one of the two may have been read better
AddCatch(c, j) {
    free := j.got.Length - c.lines.Count, used := Map(), c.sure := true
    for l in j.got {
        if (l.kind = "")
            c.sure := false
        hit := 0
        for i, o in c.lines
            if (!hit && !used.Has(i) && o.kg = l.kg && (o.kind = l.kind || o.kind = "" || l.kind = ""))
                hit := i
        if hit {
            o := c.lines[hit], used[hit] := 1
            if (l.kind != "" && (o.kind = "" || StrLen(l.name) > StrLen(o.name)))
                c.lines[hit] := l
        } else if (free-- > 0)
            hit := c.lines.Count + 1, c.lines[hit] := l, used[hit] := 1
        else
            continue
        if (IsRare(l) && c.shot = "")
            c.shot := SaveCatch(j.pic)
    }
    c.rows := Max(c.rows, j.n)
}
; A quick look, whenever there's time. free: also read something, that can take a tenth of a second
LookAtCatch(free) {
    global NewFish
    SnapCatch()
    if free
        ReadSome()
    if (c := NewFish) {
        age := A_TickCount - c.at
        if (!c.job && !c.pics.Length && (age > 4600 || !c.snaps.Length && (c.xps.Length && age > 2500 || age > 3500)))
            NewFish := 0, FinishCatch(c)
    }
}
; reads everything that's left, for example before the macro stops
ReadAll(ms := 2500) {
    end := A_TickCount + ms
    if NewFish
        SnapCatch()
    SettleCatch()
    while (LateFish.Length && A_TickCount < end)
        ReadCatch()
    while LateFish.Length
        FinishCatch(LateFish.RemoveAt(1))
}
IsRare(l) => Cfg["TellRare"] && (l.odds >= Cfg["RareOne"] || l.known && l.worth >= Cfg["RareWorth"])
; a picture of the fish and its message, without the chat or anything else
SaveCatch(pic) {
    static n := 0
    if (++n > 100)
        return ""
    k := View.h / 1369, dir := A_ScriptDir "\problems\rare catches", file := dir "\" FormatTime(, "MMdd-HHmmss") "-" n ".jpg"
    try {
        DirCreate dir
        w := Round(Min(pic.w, 1240 * k)), shot := Grabber(), shot.Make(w, Min(pic.h, Round(345 * k)))
        DllCall("BitBlt", "ptr", shot.dc, "int", 0, "int", 0, "int", shot.w, "int", shot.h, "ptr", pic.dc, "int", (pic.w - w) // 2, "int", 0, "uint", 0xCC0020)
        SavePng(shot.Picture(), file)
        return file
    }
    return ""
}
FinishCatch(c) {
    static old := {t: 0, text: ""}
    ; with the harpoon only the message tells if it was caught
    if c.HasProp("gun") {
        text := ""
        for i, l in c.lines
            text .= l.name " " l.kg "|"
        ; did it get away right after another catch? Then this is still the message of that one
        if (text != "" && text = old.text && c.at - old.t < 5000)
            c.lines.Clear(), c.xp := 0
        else if (text != "")
            old := {t: c.at, text: text}
        if (!c.lines.Count && !c.xp && c.HasProp("quiet"))
            return
        ; was it the one you want? If nobody can tell, it counts
        hit := !c.lines.Count && c.xp
        for i, l in c.lines
            hit := hit || l.kind = "" || l.kind = Hunt.Fish
        Hunt.right += hit ? 1 : 0
        Gun.Result(c.lines.Count || c.xp || c.HasProp("near") && c.near, !c.HasProp("hooked") || c.hooked)
        if (!c.lines.Count && !c.xp)
            return
    }
    ; a fight that couldn't be followed, but the message says it was caught
    Stats.xp += c.xp
    if c.HasProp("maybe") {
        if !c.lines.Count
            return
        Stats.unsure--, Stats.caught++, Rod.caught++, Cfg["Lifetime"]++
    }
    if !c.lines.Count {
        AddLog(c.xp ? "+" Commas(c.xp) " XP (couldn't read which fish)" : "Couldn't read what you caught")
        Stats.unread++, CountFish("Unknown fish")
        return
    }
    n := 0
    for key, l in c.lines {
        n++
        ; fish with these names only live in one place
        if (InStr(l.name, "Carrot ") && Cfg["SpotName"] != "Carrot Garden" && !((w := WayHere()) && w.own) && ++Trip.carrots = 2) {
            PutSetting("SpotName", "Carrot Garden")
            AddLog("These are Carrot Garden fish, so that's where you are")
        }
        Stats.money += l.worth
        CountFish(l.kind = "" ? "Unknown fish" : l.kind)
        if (l.worth > Stats.bestWorth)
            Stats.bestWorth := l.worth, Stats.best := l.name
        AddLog(l.name ", " l.kg " kg: about C$" Commas(l.worth) (l.known ? "" : " (price not known, so this is a guess)") (n = 1 && c.xp ? ", +" Commas(c.xp) " XP" : "") (IsRare(l) && l.odds ? ". Rare: 1 in " Commas(l.odds) : ""))
        if IsRare(l)
            Discord.Say("Rare catch: " l.name, l.kg " kg" (l.odds ? ", 1 in " Commas(l.odds) : "") "`nAbout C$" Commas(l.worth) (l.known ? "" : " (price not known, so this is a guess)")
                (n = 1 && c.xp ? "`n+" Commas(c.xp) " XP" : ""), 0xFFB84D, Cfg["TellPicture"] ? c.shot : "")
    }
}
Commas(v) {
    v := String(Round(v))
    return RegExReplace(v, "\G\d+?(?=(\d{3})+(?:\D|$))", "$0,")
}
; 1234567 -> 1.23M, 45678 -> 45.7k
Short(v) => v >= 999500 ? RegExReplace(Format("{:.2f}", v / 1000000), "\.?0+$") "M" : v >= 10000 ? RegExReplace(Format("{:.1f}", v / 1000), "\.0$") "k" : Commas(v)
PerHour(v) {
    run := RunSeconds()
    return run > 45 ? v / run * 3600 : ""
}

BaitShapes() => (
    "0FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF<55556DFFFFFFF75Tkkf;5FFFFFF<5ckUNkk5AFFFFD5SkF55JkC=FFFF=9k_5@?9kQ<"
    . "FFFF6QkC9FD5kU<FFFF5hk5AFA9kQ<FFFD5k^5FF;DkH=FFFC9kS9FF5Wk:@FFFC=kN<FA5kj5DFFFC:kR7E5DkN5FFFFD5kc558kk5>FFFFF5UkXMkk>5FFFFFF<5Xkkc=5CFFFFFFF;55557CFFFFFFFFFFFFFFFFFF"
    . "F"
    . "`n1CFC@@BB@HEC=DGC?DF@>?CBCD@=CHHBGHC@@>>CC<=DFHFFBCFC>@DD@BCBDFEA?CA=CEEABHCCFDB?>??BHEBEHGEHC?>=@B@<76@HHHJME>=@:EYnR=GFHJGFFB@QrssHCFFG?K:HGD;;Ts>CADGNmEBHIH@]l6=<@"
    . "@oO<FCDE9h~9BC@@S@HECBC9qUBHD>>@FFEAB@AtKEFB?E_;DABE>PrBGHHGJl]9BBE>[n;HEFKJ@gF?II<gc=KCCHJ@<:CBB:qV=HG?9BD@E8GITtYIF;>VoC@B@ptrsrq~;=VoC@D97779877?@;hC@CHGDHGHHB@9X"
    . "d"
    . "`n2BGBAIKFMH>>>INOGB<?JICLLH@<=DKJGCCFFAFEFGB=?CJLFB<<B@=AGDEG=BIFB@EGD@CDFD@==FHDDEGEFGDFB==GKNKC;6339=BA<EMKIE9:Zjm_A@AAAJHEA?m]HKhn;B<E@AIH7E5EBCrL>>Y<CKMD=BFK7qP@B"
    . "i;BIKKHAFGDoGBKj<=CIHGEA9^i9CMn;=AHCEG7KmED@JkBFJJCC9FnN8G?JOIJKKI7LoP7F=@WALKIF4SqM<MF=?SN6E>5ZnG:IH?=:JMQ;6drVJMLJ8:D\]U4[qqqrpqo@B;F\H5326344565CI@44=CEAGKBBKFAJL"
    . "A"
    . "`n3@BDCEFGHHFDFEEECCDECEIJIDCEFEBDABAAEIHIGGFCBBCBBA@FHHDDEEBABDFDCAGHFBBAAAAAFHGCEGJGEDBBDB@7<??AFD<537;EE;dTNKA=<WlpiP7DBOZJBC7cgNI~tM<D;WU:IB:6?D:nc9GFPQ<IJAHJK:i_9"
    . "IIBS:CDEJH?AqQ=GFHP9CC;7=Qma7EGR_M9?E9ntsL5DGDJ]O:FE6BI~qF;GF?_GBGDCDA8bk7JIM\>?8BEEI?Vp9FC[J8;[:>B><jg6KC\?@:hlRHTlpE<JFFEB=7Vksm[;9EB:JB>=@;5555:@CC5IA@;<?CEB@;=76"
    . "="
    . "`n4BCHIHIEBEE@CEECFEGFDGIGGGBBCCADDDBAFJJGEFE@?@DEECAEKE?>BB?AAFGHEAFID==>@DABGGGEACFE?ABCKGCEGCCAAFAC@:9<JABC@ACB@@B?cpEC<AA>@FD?@9]qo:C:?@BDFAA:Sm_h:BC;>@DDE;FoJg\;B"
    . "ECA=;:;@kQ>oQ?@D;@=:;>hZ<ErG@AABD?=:ed<@Pq;DFEDIH7ZkA>=_f<:EJBHEAnqpprrqnEDLFJD:DDBCJrYF9FKC=D@@A??CqGEBBJqT>==>CAMq:JDCGrY<?;AC>Wg9HEIVjL>???C?:9=HEB@e=E?>=BA@BAFLJ"
    . "G"
    . "`n5<>@IKHIIFEEB?=;FA>=AHMICCGFA=;HF>9:CJA?DA@=;=?E??@>=?::<>A>>=?C>;;<;8:AAA=D@AGA8:C@;>EIEEH=>CA9?;:88:;<GLaH@==?^lllllEACekB>><jWGJHI;D>FnP>AFlBDHGA@DA>nR?ASh?OMF<=G"
    . "ELmGC=_^@?=;>BGFd^<D:khll~E9AGAWBCA9YRIOhg:=@F\>CB>8<DDKnK<HVSR:FIA:AKDmQEM]YV9;@F:DKKmI@GW]M8TF<>@@bg<>TUY?<SkVLPdlHC?LdTBG<Ndlg\?<HD<H<@EKA9998=?:@KBEDDMF=B=CF?;?E"
    . "C"
    . "`n6979HOPQKJQOIC>=H=78CNQLFKPMC?7EF?8:@LIBGFCC;7>FCCG9?@;7;DFA7ABFB<7>>77>JH>CFCE?7:DE97CMICI==>=8DLF977?JIE\DC?>M@E]hgT:H@cj@??CPkXIOiPA7FlL@BKkK>H??=FF<jPE;e^ANID8?A"
    . "SFiKHIjI??<:=@EV[d@FXgLbg_H7>FSgGJ?biaJC[i==GLL;G9i^9>A?hS9IF;F8<jO8CLCeW=KOQF7;gU;COCjQ8BGK?;7[d99>RkA7;;K<@:@kZCNiU;:JNiADE7Bai~J9FB;H=9BKH8779><9DD7LH?KK<=FNM@7?F"
    . ">"
    . "`n7C@=;;BHHFCCDA@CED?<:DEC@>@@<?BA??<?CE@@C@>@CC<?@BA@D@@GFDFHH?BB?EHBB?>AFIGDFHFFLNMF@@BEHF<5=DLB999767869L]Y=D9jttvxwwp=@VeBB7FHIMR]uQ<DJT9CHA=D?ApX;HHPG9GMDFH:ie?NF"
    . "ELDCJJHI@Tn<KJDEY;CEBIJ?qQCMFD@~:BDKK<\j;JJD@<\I6JOL=pR>C><?=f^DIPARr=FFE?A;]L8AM:ib=GEHE?>ZC?DGAsRGE@CHNHG?DD?OtFNC8=EPb@DDE<^m?J:;@=8d9=BMA89FF=;E<8\B=BCFKTRK=;97@"
    . "_"
    . "`n8OID@<BGELFHLE:<LJF@7?><=CBB;@HEE=:7=>78FB;9FO=BGA7:=99DIIIMN>GG>BE<?;>GLNLGBNKDHQNF97?KLE779=GMRM<777@NEIjjDGGCCXffX9AM@GH:G><hZBMe\:FFD<DH<Wf7:BPm<7<D9@H@[\989Gi;7"
    . "7=<?IFVh>>7W]=77D7;MGAgbCQcAC<;c78G=Ue^kjCGI??kG>?X\;7Hg]@CC>kO?Jh>CFDKiA@?;kF<Rd9@HN@hJDACf;9Ng>AJEKjBKFLGA=:a_KHThT9IBS>IE9;[ejbK9G@;~?:EG87??@?EO@<f?8@H>ERPPI?<9F"
    . "h"
    . "`n9JIEDDFGIKEHJEDDJHEE@DFCEEDCECHFEEBACEA@FFAAFJBGEDAABCBEFIFIJCHFDFHCECBEHIHIFHGEHIIHB@DIHGB5>JHFJ?5249CIGHaD:FF6Kemd@7EJ=^k>C7OnOC[o@>F9>_E><lN6@7d]8D<8\I9Ol3BA:Wg4A"
    . "B=]@:Wd7FB<Mj6BAUV6>Qi7HF9[k5EEl>;AAnS5=Zn~7EEV?AH5OkniOgU<HDCKDGH:4:6?mB?ECQICECGDF9Ze6D9APB@37<@9KmE<?R>K97NiKHYnO4B<Wb\B@3Ukl~A7DH>4U45DC6248BDDHA>HE@CEDFKJJED@<B"
    . "O"
    . "`n,C;DICBIEDKKELI=>:BJJGD>@KKFMMG9;DGHIGBAGIEHGH>BBABIKE@>BD>;A?BJBAEJF@BHG@=@?EIGC@GGBDGGBCD1<GHIHIKG@=7547U:HGKJGEC9;YhjiI@GGIHDCC?i[ESt:@@DG@AII9C4HPL0::=;;CKNE;DSM"
    . "E5@A===@DEEFPJDT?JB<=<;?DEQK??nFG@>B><>BLPK@TsIGJEIFIENNA;Et]FCEKJJKKWUFXt\NK?BIJNKEF8NfNLVFF<3@6D?;TcE;VPE7:\xW;7blUJQ_Lh7:[x\3Sdkmnsub2>?5sK643654446@>4_n5?@B?FH@A"
    . "H"
    . "`n[MJA<CBFHGBAFD>?MLHIJFFHC>=DIE@LLMNLACIEC?CGC>LFGJIDAHIDHEHBAOHD@DGIGECHCDDDNLE?@>5535<EFGIOIDCC8ispW;EFJLLD?DI8vB8:DEEIIDBEGFDv7INB@@BEC@BCCPk;J:D8BKKKC?DB]\=G7~k;K"
    . "BIA>C>jP?BA8fh=JG;<@9u@?CBF<kjvB<<ADv6DCCH@Lxn??B@Pi9HE?>CuZoBEC<^\?IE>>qZ;?EDE8lOBIG6c[6JDFCG7xACGH>:4?BHD=CCx9IE?DDAABF@A?Sl9ECEFJBAAD;@<^[;B@FIHCD@C@B8jN74;CFBCB@"
    . "D"
    . "`nxGHGBBGE?@EGC?@DGID>=EJF@>EG@>>DJED?DHD>BILFB@BIJDIFIBAGHDEJDJHFDICEDDIGBAEA5535=FGGJIFB??@kvsY<FGKMLE?==BxB9:EEFJJHIF?=Bx8JOBAACEGBIIDAn;J:E8CLL:H9KJG^>H7am<LCMwHDK"
    . "KQ@CA8ik=KvQ<IEF@?DBG<mlxS?LHED6ECDIAMxp9IIFBC:IF@?Dx\rd;FAAF?JF>>s\;@r_6BBEBJH7e]6KE=rI>JJDHH?:4@BI@:9ECCJF@EEBACGG?G7IJFCFGKCBADF@B?xxBAGJIDEADE@E8654;CGCDCADF@CIJ"
    . "F"
    . "`n]HIC@@IKIDKFADEHDD>@DIKCCJGCIJME@@EGGC=AFGDHLLHHGKJGGC@@EDGBBCGJHGEKGB@FHIA=AGGD11234CGIHIA6@E=Ltwx3DBDCBD^GRF86Qo8C@@B@Cv]@EI=]a:??CECEsh9DD7lQ9><BGHHga>EC3xCB@=AFF"
    . "Gd\ADA>x8QGA>CBDeFGE>Ml9PLE>>?CDNID:~^<GIF?A@AR>DE9oQBDFA@FE?m<FF7x@INLC?BFFm@LDAx1IQPC>BECa=NDPj3IOOC@EFCB<K>][>OLGCEE>C7EA4nNCMHCDIF=B@I@4x@D?AFFFCFI;31Bx1A<<GBAAG"
    . "O")

class Reader {
    static edge := 50, table := "", letters := 0, fish := 0, muts := 0, seen := Map(), locks := Map(), cap := 0, live := 0, free := [], size := 1.0
    ; font: R plain, B bold, S bold italic, X the XP popup.  Spaces between words:
    static space := Map("R", 6.72, "B", 6.88, "S", 6.88, "X", 5.9, "I", 6.72, "L", 9.4)

    static Load() {
        this.letters := Map(), this.letters.CaseSense := "On", id := 0
        for part in StrSplit(LetterText(), " ") {
            n := Integer(SubStr(part, 6, 2)), g := {id: ++id, wide: Integer(SubStr(part, 3, 3)) / 10, on: [], ring: [], made: Map()}
            i := 8
            while (i < StrLen(part)) {
                q := [Ord(SubStr(part, i, 1)) - 49, Ord(SubStr(part, i + 1, 1)) - 35]
                (i < 8 + n * 2 ? g.on : g.ring).Push(q), i += 2
            }
            this.letters[SubStr(part, 1, 2)] := g
        }
        ; sort the names by first letter, to look only at those that can fit
        this.fish := Map(), this.fish.CaseSense := "On", this.muts := Map(), this.muts.CaseSense := "On"
        for f in Book.List() {
            if !this.fish.Has(a := SubStr(f.name, 1, 1))
                this.fish[a] := []
            this.fish[a].Push(f)
        }
        for part in StrSplit(MutationText(), "|") {
            kv := StrSplit(part, ":", , 2)
            for n in StrSplit(kv[2], ",") {
                a := SubStr(n, 1, 1)
                if !this.muts.Has(a)
                    this.muts[a] := []
                this.muts[a].Push({name: n, times: Number(kv[1])})
            }
        }
    }
    static Grab(x, y, w, h) {
        if !this.live
            this.live := Grabber()
        this.live.Grab(View, x, y, Round(w), Round(h))
        return this.Use(this.live)
    }
    ; a picture of the place where the messages show up, to be read later
    static Shoot() {
        k := View.h / 1369, pic := this.free.Length ? this.free.Pop() : Grabber()
        pic.Grab(View, View.w / 2 - 960 * k, View.h - 560 * k, 1920 * k, 380 * k)
        return pic
    }
    ; from now on everything is read in this picture
    static Use(pic) {
        if !this.letters
            this.Load()
        ; points are stored for a 1369 tall window; work out where they are in this picture
        k := View.h / 1369, this.cap := pic, this.seen := Map(), this.locks := Map()
        this.size := k, id := k "/" this.cap.stride
        if (id != this.table) {
            this.table := id
            for key, g in this.letters {
                if !g.made.Has(id) {
                    a := [], b := []
                    for q in g.on
                        a.Push(Round(q[2] * k) * this.cap.stride + Round(q[1] * k) * 4)
                    for q in g.ring
                        b.Push(Round(q[2] * k) * this.cap.stride + Round(q[1] * k) * 4)
                    g.made[id] := [a, b]
                }
                g.a := g.made[id][1], g.b := g.made[id][2]
            }
        }
        return k
    }
    ; How well does this letter fit here? All its points should have one color, and
    ; the points around it another. 150 is a clear match, under 50 is not a match.
    static Fit(g, x, y) {
        key := (g.id * 4096 + x) * 1024 + y
        if this.seen.Has(key)
            return this.seen[key]
        c := this.cap
        if (x < 18 || y < 0 || x > c.w - this.edge || y > c.h - 51 * this.size)
            return -99
        p := c.ptr + y * c.stride + x * 4, n := g.a.Length, sr := sg := sb := 0, got := []
        for at in g.a
            v := NumGet(p + at, "UInt"), got.Push(v), sr += v >> 16 & 255, sg += v >> 8 & 255, sb += v & 255
        sr /= n, sg /= n, sb /= n, off := 0
        for v in got
            off += Abs((v >> 16 & 255) - sr) + Abs((v >> 8 & 255) - sg) + Abs((v & 255) - sb)
        off /= n
        if (off > 115)
            return this.seen[key] := -99
        far := 0
        for at in g.b
            v := NumGet(p + at, "UInt"), far += Min(200, Abs((v >> 16 & 255) - sr) + Abs((v >> 8 & 255) - sg) + Abs((v & 255) - sb))
        return this.seen[key] := far / g.b.Length - 1.3 * off
    }
    ; best fit within two pixels.  at: where it sits exactly
    static Lock(g, x, y, &at) {
        x := Round(x), key := (g.id * 4096 + x) * 1024 + y
        if this.locks.Has(key) {
            v := this.locks[key], at := v.at
            return v.s
        }
        best := -99, at := x
        for dx in [0, 1, -1, 2, -2] {
            for dy in [0, 1, -1] {
                s := this.Fit(g, x + dx, y + dy) - Abs(dx) * 2
                if (s > best)
                    best := s, at := x + dx
            }
            if (best > 135)
                break
        }
        this.locks[key] := {s: best, at: at}
        return best
    }
    ; Does this word stand here? Returns how well it fits (0 = no) and where it ends.
    static Word(font, text, x, y, &after, least := 48) {
        sum := 0, n := 0
        loop parse text {
            if (A_LoopField = " ") {
                x += this.space[font] * this.size
                continue
            }
            if !this.letters.Has(font A_LoopField)
                return 0
            g := this.letters[font A_LoopField], s := this.Lock(g, x, y, &at)
            if (s < least)
                return 0
            sum += s, n++, x := at + g.wide * this.size
        }
        after := x
        return sum / n
    }
    ; "+204.75xp"
    static Xp() {
        k := View.h / 1369, x0 := Round(View.w / 2 + 183 * k) - 40, y0 := Round(222 * k) - 6
        this.Grab(x0, y0, 330 * k, 64 * k)
        best := 0
        for y in [5, 6, 7]
            for x in [38, 39, 40, 41, 42] {
                s := this.Fit(this.letters["X+"], x, y)
                if (s > best)
                    best := s, bx := x, by := y
            }
        if (best < 60)
            return ""
        x := bx + this.letters["X+"].wide * k, out := ""
        loop 14 {
            top := 0
            for c in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ".", ",", "x"] {
                g := this.letters["X" c], s := this.Lock(g, x, by, &at) - (InStr(".,", c) ? 30 : 0)
                if (s > top)
                    top := s, ch := c, ax := at + g.wide * k
            }
            if (top < 45)
                return ""
            if (ch = "x")
                return IsNumber(out) ? out : ""
            if (ch != ",")
                out .= ch
            x := ax
        }
        return ""
    }
    ; Seconds in a "wait 12 minutes and 5 seconds" message, "" if there is none.
    ; Looks at the lines where the game writes its messages, in all its text styles.
    static WaitTime() {
        k := View.h / 1369
        this.Grab(Round(View.w / 2 - 960 * k), Round(View.h - 460 * k), 1920 * k, 256 * k), c := this.cap
        for up in [264, 300.5, 337, 373.5, 410, 447] {
            y := Round((460 - up) * k)
            for font in ["R", "B", "I", "S"]
                for w in ["wait", "Wait"] {
                    g := this.letters[font SubStr(w, 1, 1)], n := g.a.Length, a1 := g.a[2], a2 := g.a[n // 2], a3 := g.a[n - 1], b1 := g.b[4], b2 := g.b[g.b.Length - 4]
                    for dy in [0, 1, -1] {
                        x := Round(300 * k), p := c.ptr + (y + dy) * c.stride + x * 4, x1 := c.w - Round(300 * k)
                        while (x < x1) {
                            v := NumGet(p + a1, "UInt")
                            if (((v & 255) > 135 || (v >> 8 & 255) > 135 || (v >> 16 & 255) > 135) && this.Near(v, NumGet(p + a2, "UInt")) && this.Near(v, NumGet(p + a3, "UInt")) && !this.Near(v, NumGet(p + b1, "UInt"), 40) && !this.Near(v, NumGet(p + b2, "UInt"), 40))
                                if (this.Fit(g, x, y + dy) > 60 && this.Word(font, w, x, y + dy, &e, 78) > 98 && !this.Word("B", "Whit", x, y + dy, &z, 70)) {
                                    ; the row where the word fits best
                                    top := 0, row := y + dy
                                    for more in [0, 1, -1]
                                        if ((s := this.RowFit(font, w, x, y + dy + more)) > top)
                                            top := s, row := y + dy + more
                                    pair := InStr("RB", font) ? ["R", "B"] : ["I", "S"]
                                    s := this.TimeIn(pair, Round(e), row, Min(x1, Round(e + 700 * k)))
                                    if (s = "")
                                        s := this.TimeIn(pair, Round(Max(260 * k, x - 700 * k)), row, x)
                                    if (s != "")
                                        return s
                                }
                            x++, p += 4
                        }
                    }
                }
        }
        return ""
    }
    ; like Word, but only on this exact row
    static RowFit(font, text, x, y) {
        sum := 0
        loop parse text {
            g := this.letters[font A_LoopField], best := 0
            for dx in [0, 1, -1, 2, -2]
                if ((s := this.Fit(g, Round(x) + dx, y)) > best)
                    best := s, at := Round(x) + dx
            if !best
                return 0
            sum += best, x := at + g.wide * this.size
        }
        return sum / StrLen(text)
    }
    static Near(a, b, most := 90) => Abs((a & 255) - (b & 255)) + Abs((a >> 8 & 255) - (b >> 8 & 255)) + Abs((a >> 16 & 255) - (b >> 16 & 255)) < most
    ; numbers with h, m or s after them, or 12:05
    static TimeIn(fonts, x, y, x1) {
        sum := 0, found := false, parts := []
        while (x < x1) {
            hit := 0
            for f in fonts
                loop parse "0123456789"
                    if (this.Fit(this.letters[f A_LoopField], x, y) > 90)
                        hit := 1
            if !hit {
                x++
                continue
            }
            ; the best digit that starts here or a little later
            num := "", from := x, top := 105, ax := 0
            loop 7 {
                px := x + A_Index - 1
                for f in fonts
                    loop parse "0123456789"
                        if ((s := this.Fit(g := this.letters[f A_LoopField], px, y)) > top)
                            top := s, num := A_LoopField, ax := px + g.wide * this.size
            }
            x := Round(ax)
            loop num = "" ? 0 : 4 {
                top := 0
                for f in fonts
                    loop parse "0123456789" {
                        g := this.letters[f A_LoopField], s := this.Lock(g, x, y, &at)
                        if (s > top)
                            top := s, ch := A_LoopField, ax := at + g.wide * this.size
                    }
                colon := 0
                for f in fonts
                    colon := Max(colon, this.Lock(this.letters[f ":"], x, y, &at))
                if (top < 95 || colon > top)
                    break
                num .= ch, x := Round(ax)
            }
            if (num = "") {
                x := from + 1
                continue
            }
            unit := "", top := 80
            for f in fonts
                for gap in [0, this.space[f] * this.size]
                    for u in ["h", "m", "s", ":"]
                        if ((s := this.Lock(this.letters[f u], x + gap, y, &at)) > top && (u != ":" || s > 130 && !gap))
                            top := s, unit := u, ax := at + this.letters[f u].wide * this.size
            if (unit = ":" || parts.Length) {
                parts.Push(num)
                if (unit = ":") {
                    x := Round(ax)
                    continue
                }
                s := 0
                for v in parts
                    s := s * 60 + v
                if (parts.Length > 1)
                    return s
                parts := []
            }
            if (unit = "" || unit = ":")
                continue
            sum += num * (unit = "h" ? 3600 : unit = "m" ? 60 : 1), found := true, x := Round(ax)
            if (unit = "s")
                break
        }
        return found ? sum : ""
    }
    ; "Level 148" at the bottom right
    static Level() {
        static lastY := 0
        k := View.h / 1369, w := 23.36 * k
        this.Grab(Round(View.w - 350 * k), Round(View.h - 215 * k), 350 * k, 215 * k), this.edge := 30
        g := this.letters["LL"], ys := []
        if lastY
            ys.Push(lastY, lastY - 1, lastY + 1)
        loop Round(150 * k)
            ys.Push(A_Index)
        for y in ys
            for n in [3, 4, 2, 1]
                for dx in [0, -1, 1] {
                    x := Round((350 - 200) * k + (3 - n) * w) + dx
                    if (this.Fit(g, x, y) < 55 || this.Word("L", "Lev", x, y, &e) < 55)
                        continue
                    ; the numbers are the last thing on the line
                    x += 112.8 * k, out := ""
                    loop n {
                        top := 0
                        loop parse "0123456789"
                            if ((s := this.Lock(this.letters["L" A_LoopField], x, y, &at)) > top)
                                top := s, ch := A_LoopField
                        if (top < 34)
                            break
                        out .= ch, x += w
                    }
                    if (StrLen(out) = n) {
                        lastY := y, this.edge := 50
                        return Integer(out)
                    }
                }
        this.edge := 50
        return ""
    }
    ; The number in "Current Bait: Shrimp [x1,258]". This text is small, so it's
    ; compared with pictures of the numbers. "" if it isn't on screen.
    static Bait() {
        static shapes := 0, cap := 0
        if !shapes {
            shapes := Map(), cap := Grabber()
            for part in StrSplit(BaitShapes(), "`n") {
                v := []
                loop parse SubStr(part, 2)
                    a := Ord(A_LoopField), v.Push(((a = 126 ? 96 : a) - 35) / 14 - 2.6)
                shapes[SubStr(part, 1, 1)] := v
            }
        }
        k := View.h / 1369
        cap.Grab(View, View.w / 2 - 60 * k, View.h - 129 * k, Round(330 * k), Round(22 * k) + 1)
        ; the darkest of the three colors, sampled so that it's always the same size
        dots := [], w := 326
        loop 22 {
            y := Round((A_Index - 1) * k), row := []
            loop w
                v := cap.Pixel((A_Index - 1) * k, y), row.Push(Min(v & 255, v >> 8 & 255, v >> 16 & 255))
            dots.Push(row)
        }
        Look(ch, x) {
            s := sq := sum := 0, t := shapes[ch], i := 0
            loop 22 {
                row := dots[A_Index]
                loop 15
                    v := row[x - 3 + A_Index], s += v, sq += v * v, sum += v * t[++i]
            }
            dev := Sqrt(Max(1, sq / 330 - (s / 330) ** 2))
            return sum / 330 / dev
        }
        found := []
        x := 4
        while (x < w - 60) {
            ; a bracket: a thin light line, dark beside it
            if (dots[9][x + 4] - dots[9][x + 5] > 9 && dots[12][x + 3] - dots[12][x + 2] > 9)
                if ((s := Look("[", x)) > 0.42)
                    found.Push([s, x])
            x++
        }
        ; the best three brackets: only the right one has "x", numbers and "]" after it
        loop Min(3, found.Length) {
            top := 0
            for i, v in found
                if (v[1] > top)
                    top := v[1], pick := i
            x := found[pick][2] + 5.6, found[pick][1] := 0, out := ""
            loop 9 {
                top := 0
                for ch in ["x", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ",", "]"]
                    for dx in [0, -1, 1] {
                        if (Round(x) + dx > w - 14)
                            continue
                        if ((s := Look(ch, Round(x) + dx)) > top)
                            top := s, got := ch, ax := Round(x) + dx
                    }
                if (top < 0.38 || (A_Index = 1) != (got = "x"))
                    break
                if (got = "]") {
                    if (out != "")
                        return Integer(out)
                    break
                }
                if (got != "x" && got != ",")
                    out .= got
                x := ax + (got = "," ? 4.4 : 9.6)
            }
        }
        return ""
    }
    ; every "You just caught a ..." line on screen
    static Messages() {
        this.Use(pic := this.Shoot()), out := []
        for y in this.Rows()
            if (l := this.Line(y))
                out.Push(l)
        this.free.Push(pic)
        return out
    }
    ; The rows where something is written, from the bottom up. There are many sharp edges
    ; next to each other, and snow, water or a fish don't have that. The lines move up when a
    ; new one comes, and they aren't equally high, so the rows can be anywhere.
    static Rows() {
        c := this.cap, k := this.size, xs := [], sums := [0], at := [], marks := 46, gap := Max(1, Round(2 * k)) * 4, y := y0 := Round(66 * k), y1 := Min(c.h - 1, Round(352 * k)), high := Max(4, Round(17 * k))
        loop marks
            xs.Push(Round(c.w / 2 + (A_Index - marks / 2) * 10 * k) * 4)
        while (y < y1) {
            p := c.ptr + y * c.stride + 1, n := 0
            for x in xs
                n += Abs(NumGet(p + x, "UChar") - NumGet(p + x + gap, "UChar")) > 28
            sums.Push(sums[sums.Length] + n), y++
        }
        loop 7 {
            best := marks * high * 0.15, row := -1
            loop sums.Length - high {
                i := A_Index, n := sums[i + high] - sums[i]
                if (n <= best)
                    continue
                for r in at
                    if (Abs(r - i) < 24 * k)
                        continue 2
                best := n, row := i
            }
            if (row < 0)
                break
            at.Push(row)
        }
        ; from the small letters to the top of the big ones
        out := []
        for r in at {
            y := y0 + r - 1 + high / 2 - 25 * k, i := out.Length + 1
            while (i > 1 && out[i - 1] < y)
                i--
            out.InsertAt(i, Round(y))
        }
        return out
    }
    static Line(y) {
        c := this.cap, gy := this.letters["RY"], best := 0, k := this.size, stop := c.w * 0.72, n := gy.b.Length
        a1 := gy.a[4], a2 := gy.a[9], a3 := gy.a[14], b1 := gy.b[2], b2 := gy.b[n // 4 + 1], b3 := gy.b[n // 2 + 1], b4 := gy.b[n * 3 // 4 + 1], b5 := gy.b[n - 1]
        for dy in [0, 1, -1, 2, -2, 3, -3] {
            if (y + dy < 0 || best > 125)
                break
            x := 18, p := c.ptr + (y + dy) * c.stride + x * 4
            while (x < stop) {
                ; Plain letters are light and gray, with something darker around them. So most
                ; places can be skipped quickly, also on bright snow
                if ((NumGet(p + a2, "UInt") & 0x808080) = 0x808080 && (NumGet(p + a1, "UInt") & 0x808080) = 0x808080 && (NumGet(p + a3, "UInt") & 0x808080) = 0x808080
                    && (NumGet(p + a2, "UInt") >> 8 & 255) - Min(NumGet(p + b1, "UInt") >> 8 & 255, NumGet(p + b2, "UInt") >> 8 & 255, NumGet(p + b3, "UInt") >> 8 & 255, NumGet(p + b4, "UInt") >> 8 & 255, NumGet(p + b5, "UInt") >> 8 & 255) > 18
                    && this.Fit(gy, x, y + dy) > 60)
                    if ((s := this.Word("R", "You just caught a", x, y + dy, &e)) > best)
                        best := s, ex := e, ey := y + dy
                x++, p += 4
            }
        }
        if (best < 60)
            return 0
        x := ex, y := ey
        if (this.Word("R", "n", x, y, &e) > 90)
            x := e
        x += this.space["R"] * k
        first := x, words := "", times := 1, shine := 1, fish := 0
        loop 6 {
            if (fish := this.FindFish(x, y, &e))
                break
            if !(w := this.FindExtra(x, y, &e))
                break
            words .= w.name " ", x := e + this.space["B"] * k
            if (w.name = "Shiny" || w.name = "Sparkling")
                shine *= 1.85
            else
                times *= w.times
        }
        kg := ""
        if fish
            kg := this.Weight(e + this.space["R"] * k, y, &end)
        else {
            ; Can't read on from here: a dark mutation name, or a fish that isn't on the
            ; list. Skip ahead to " at " with a weight after it, and read back from there.
            ga := this.letters["Ra"]
            for w in ["Shiny", "Sparkling", "Big", "Giant", "Small", "Tiny"]
                if (this.Word("B", w, x, y, &e) > 60 || this.Word("S", w, x, y, &e) > 60) {
                    words .= w " ", x := e + this.space["B"] * k, shine *= A_Index < 3 ? 1.85 : 1
                    break
                }
            from := x
            while (kg = "" && ++x < c.w - 60) {
                p := c.ptr + y * c.stride + Round(x) * 4, lit := 0
                for i in [2, 5, 8, 11]
                    lit += this.Light(p + ga.a[Min(i, ga.a.Length)])
                if (lit >= 3 && this.Stands(p, ga) && this.Word("R", "at", x, y, &e) > 90)
                    kg := this.Weight(e + this.space["R"] * k, y, &end), at := x
            }
            if (kg != "" && (fish := this.FishBefore(at - this.space["R"] * k, y, &start))) {
                ; what's left in between is a mutation
                wide := start - this.space["B"] * k - from
                if (wide > 12 && (m := this.MutationOfWidth(from, y, wide)))
                    words .= m.name " ", times *= m.times
            } else
                fish := {name: "", price: 0}
        }
        if (kg = "")
            return 0
        ; some prices are only known for the fish at its usual size
        usual := fish.HasProp("sum") ? fish.sum : 0, known := fish.price > 0 || usual > 0
        if (fish.name = "")
            this.KeepPicture(y)
        worth := (fish.price > 0 ? fish.price * kg : usual ? usual : 100) * times * shine
        name := words (fish.name = "" ? "unknown fish" : fish.name)
        return {name: name, kind: fish.name, kg: kg >= 1000 ? Commas(kg) : kg, worth: worth, known: known, key: name "/" kg, odds: this.Odds(end, y)}
    }
    ; the fish name that ends here
    static FishBefore(x, y, &start) {
        best := 0, top := 0
        for a, list in this.fish
            for f in list {
                s := this.WordBack("B", f.name, x, y, &e)
                if (s >= 60 && s + StrLen(f.name) * 3 > top)
                    top := s + StrLen(f.name) * 3, best := f, start := e
            }
        return best
    }
    static WordBack(font, text, x, y, &start) {
        sum := 0, n := 0, i := StrLen(text)
        while (i > 0) {
            ch := SubStr(text, i--, 1)
            if (ch = " ") {
                x -= this.space[font] * this.size
                continue
            }
            if !this.letters.Has(font ch)
                return 0
            g := this.letters[font ch], s := this.Lock(g, x - g.wide * this.size, y, &at)
            if (s < 48)
                return 0
            sum += s, n++, x := at
        }
        start := x
        return sum / n
    }
    ; A mutation too dark to read letter by letter: go by its width and what little shows
    static MutationOfWidth(x, y, wide) {
        best := 0, top := 8, k := this.size
        for a, list in this.muts
            for m in list {
                w := 0, ok := true
                loop parse m.name
                    if (A_LoopField = " ")
                        w += this.space["B"] * k
                    else if this.letters.Has("B" A_LoopField)
                        w += this.letters["B" A_LoopField].wide * k
                    else
                        ok := false
                if (!ok || Abs(w - wide) > 4)
                    continue
                sum := 0, n := 0, px := x
                loop parse m.name {
                    if (A_LoopField = " ") {
                        px += this.space["B"] * k
                        continue
                    }
                    g := this.letters["B" A_LoopField]
                    sum += Max(-20, this.Lock(g, px, y, &at)), n++, px += g.wide * k
                }
                ; your rod's own mutation is by far the most likely one
                s := sum / n + (IsSet(Rod) && Rod && InStr(Rod.enchant, m.name) ? 25 : 0)
                if (s > top)
                    top := s, best := m
            }
        return best
    }
    ; is there something darker around this letter?
    static Stands(p, g) {
        n := g.b.Length, v := NumGet(p + g.a[g.a.Length // 2 + 1], "UInt") >> 8 & 255
        loop 5
            if (v - (NumGet(p + g.b[(A_Index * 2 - 1) * n // 10 + 1], "UInt") >> 8 & 255) > 18)
                return true
        return false
    }
    static Light(p) {
        v := NumGet(p, "UInt")
        return (v & 255) > 130 && (v >> 8 & 255) > 130 && (v >> 16 & 255) > 130
    }
    ; a fish name that is followed by " at"
    static FindFish(x, y, &after) {
        best := 0, top := 0
        for a, list in this.fish {
            if (this.Lock(this.letters["B" a], x, y, &at) < 48)
                continue
            for f in list {
                s := this.Word("B", f.name, x, y, &e)
                if (s < 60 || s + StrLen(f.name) <= top)
                    continue
                if (this.Word("R", "at", e + this.space["R"] * this.size, y, &e2) > 90)
                    top := s + StrLen(f.name), best := f, after := e2
            }
        }
        return best
    }
    ; Shiny, Big and the like, or a mutation
    static FindExtra(x, y, &after) {
        best := 0, top := 0
        for w in ["Shiny", "Sparkling", "Big", "Giant", "Small", "Tiny"]
            for font in ["S", "B"]
                if ((s := this.Word(font, w, x, y, &e)) > 60 && s + StrLen(w) * 1.5 > top && this.Ends(e, y))
                    top := s + StrLen(w) * 1.5, best := {name: w, times: 1}, after := e
        for a, list in this.muts {
            if (this.Lock(this.letters["B" a], x, y, &at) < 48)
                continue
            for m in list {
                s := this.Word("B", m.name, x, y, &e)
                ; when its letters only look a bit alike, every one of them has to fit
                if (s > 60 && s < 88)
                    s := this.Word("B", m.name, x, y, &e, 56)
                if (s > 60 && s + StrLen(m.name) * 1.5 > top && this.Ends(e, y))
                    top := s + StrLen(m.name) * 1.5, best := m, after := e
            }
        }
        return best
    }
    ; Is this really the end of the word? Then the next letter comes after a space.
    static Ends(x, y) {
        near := 0, next := 0, gap := this.space["B"] * this.size
        loop parse "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz" {
            g := this.letters["B" A_LoopField]
            near := Max(near, this.Lock(g, x, y, &at)), next := Max(next, this.Lock(g, x + gap, y, &at))
        }
        return next > near
    }
    ; "1/989" after "kg! ("
    static Odds(x, y) {
        if (this.Word("R", "! (", x, y, &e) < 60 || this.Word("B", "1/", e, y, &x) < 60)
            return 0
        out := ""
        loop 12 {
            top := 0
            loop parse "0123456789," {
                g := this.letters["B" A_LoopField], s := this.Lock(g, x, y, &at) - (A_LoopField = "," ? 25 : 0)
                if (s > top)
                    top := s, ch := A_LoopField, ax := at + g.wide * this.size
            }
            if (top < 55 || this.Lock(this.letters["R)"], x, y, &at) > top)
                break
            if (ch != ",")
                out .= ch
            x := ax
        }
        return out = "" ? 0 : Integer(out)
    }
    static Weight(x, y, &after := 0) {
        out := ""
        loop 10 {
            if (out != "" && this.Word("R", "kg", x, y, &e) > 90) {
                after := e
                return IsNumber(out) ? out : ""
            }
            top := 0
            loop parse "0123456789.," {
                g := this.letters["B" A_LoopField], s := this.Lock(g, x, y, &at) - (InStr(".,", A_LoopField) ? 25 : 0)
                if (s > top)
                    top := s, ch := A_LoopField, ax := at + g.wide * this.size
            }
            if (top < 40)
                return ""
            if (ch != ",")
                out .= ch
            x := ax
        }
        return ""
    }
    ; keeps a picture of a name it doesn't know, so it can be added later
    static KeepPicture(y) {
        static n := 0
        if (++n > 15)
            return
        c := this.cap, h := Round(44 * this.size), top := Max(0, y - 2), g := Grabber()
        g.Make(c.w, Min(h, c.h - top))
        DllCall("BitBlt", "ptr", g.dc, "int", 0, "int", 0, "int", g.w, "int", g.h, "ptr", c.dc, "int", 0, "int", top, "uint", 0xCC0020)
        try {
            DirCreate A_ScriptDir "\problems\unknown fish"
            SavePng(g.Picture(), A_ScriptDir "\problems\unknown fish\" FormatTime(, "MMdd-HHmmss") ".png")
        }
    }
}

; ================================================================= vision ====
; Copies part of the screen into memory so one frame can be read many times.
class Grabber {
    w := 0, h := 0, ox := 0, oy := 0, dc := 0, bmp := 0, old := 0, ptr := 0, stride := 0

    Grab(v, fx, fy, w, h) {
        fx := Round(fx), fy := Round(fy), w := Max(1, Round(w)), h := Max(1, Round(h))
        ; Windows ends the program when it reads outside of the picture. So there are some
        ; more rows above and below it, for looks that go a bit too far
        if (w != this.w || h != this.h)
            this.Make(w, h, 240)
        this.ox := fx, this.oy := fy
        sdc := DllCall("GetDC", "ptr", 0, "ptr")
        DllCall("BitBlt", "ptr", this.dc, "int", 0, "int", 0, "int", w, "int", h
            , "ptr", sdc, "int", v.x + fx, "int", v.y + fy, "uint", 0x00CC0020)
        DllCall("ReleaseDC", "ptr", 0, "ptr", sdc)
        DllCall("GdiFlush")
    }
    Make(w, h, more := 0) {
        this.Free()
        bi := Buffer(40, 0)
        NumPut("uint", 40, "int", w, "int", -h - more * 2, "ushort", 1, "ushort", 32, bi)
        this.dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        this.bmp := DllCall("CreateDIBSection", "ptr", 0, "ptr", bi, "uint", 0, "ptr*", &p := 0, "ptr", 0, "uint", 0, "ptr")
        if !this.bmp
            throw Error("Could not read the screen")
        this.old := DllCall("SelectObject", "ptr", this.dc, "ptr", this.bmp, "ptr")
        if more
            DllCall("SetViewportOrgEx", "ptr", this.dc, "int", 0, "int", more, "ptr", 0)
        this.ptr := p + more * w * 4, this.w := w, this.h := h, this.stride := w * 4
    }
    ; never outside of the picture: Windows ends the program for that
    Pixel(x, y) => NumGet(this.ptr, Max(0, Min(this.h - 1, Round(y))) * this.stride + Max(0, Min(this.w - 1, Round(x))) * 4, "UInt") & 0xFFFFFF
    ; a plain screen bitmap of the picture, for showing it in a window
    Picture() {
        sdc := DllCall("GetDC", "ptr", 0, "ptr")
        bmp := DllCall("CreateCompatibleBitmap", "ptr", sdc, "int", this.w, "int", this.h, "ptr")
        dc := DllCall("CreateCompatibleDC", "ptr", sdc, "ptr")
        old := DllCall("SelectObject", "ptr", dc, "ptr", bmp, "ptr")
        DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", this.w, "int", this.h, "ptr", this.dc, "int", 0, "int", 0, "uint", 0x00CC0020)
        DllCall("SelectObject", "ptr", dc, "ptr", old)
        DllCall("DeleteDC", "ptr", dc)
        DllCall("ReleaseDC", "ptr", 0, "ptr", sdc)
        return bmp
    }
    Free() {
        if this.dc {
            DllCall("SelectObject", "ptr", this.dc, "ptr", this.old)
            DllCall("DeleteObject", "ptr", this.bmp)
            DllCall("DeleteDC", "ptr", this.dc)
            this.dc := 0
        }
    }
    __Delete() => this.Free()
}

; Two looks in a row have to agree. loose: accept colors that are a bit off.
LookForReel(tries, notStrict := false) {
    global Loose := notStrict
    static hits := 0, lastLook := 0
    if (A_TickCount - FalseReel < 1500)
        return 0
    if (A_TickCount - lastLook > 900)
        hits := 0
    loop tries {
        Cap.Grab(View, View.w * 0.29, View.h * 0.78, Round(View.w * 0.42), Round(View.h * 0.19))
        lastLook := A_TickCount
        r := FindReel(Cap, View.w, View.h)
        hits := r ? hits + 1 : 0
        if (hits >= 2) {
            hits := 0
            return {cy: r.cy + Cap.oy, thick: r.thick && IsPlain(Cap, r, View.h), fish: (r.fish + Cap.ox - View.w * 0.298) / (View.w * 0.404)}
        }
        if (!r || A_Index = tries)
            return 0
        Sleep 10
    }
    return 0
}

; Is it the normal bar, the same light color all over? A rod's own bar can have light
; spots, and that one has to be learned first
IsPlain(c, r, vh) {
    b := Rgb(Cfg["BarColor"]), tol := Cfg["BarTol"] + 4, k := View.w / 2560, n := 0, good := 0
    wide := (r.barR - r.barL) / (View.w * 0.404)
    if (Rod.known && Min(Abs(wide - 0.3 - Rod.control), Abs(wide - Rod.width)) > 0.04)
        return false
    for dy in [-17, -12, 12, 17] {
        p := c.ptr + Round(r.cy + dy * k) * c.stride, x := r.barL + 10 * k
        while (x < r.barR - 10 * k) {
            if (Abs(x - r.fish) > 14 * k)
                v := NumGet(p + Round(x) * 4, "UInt"), n++, good += Abs((v >> 16 & 255) - b.r) <= tol && Abs((v >> 8 & 255) - b.g) <= tol && Abs((v & 255) - b.b) <= tol
            x += 12 * k
        }
    }
    return good >= n * 0.85
}

; Looks for the fish line (thin, tall, one color) with a bar or arrow beside it.
FindReel(c, vw, vh) {
    f := Rgb(Cfg["FishColor"]), fr := f.r, fg := f.g, fb := f.b, tol := Cfg["FishTol"] * (Loose ? 2.2 : 1)
    vh2 := vw * 1369 / 2560, ys := Max(2, Round(vh / 270)), xs := vw >= 1000 ? 2 : 1
    need := Max(4, Floor(vh2 * 0.040 / ys)), most := Ceil(vh2 * 0.080 / ys)
    maxW := vw * 0.016, rowStep := c.stride * ys
    groups := [], g := 0, x := 0
    while (x < c.w) {
        run := 0, top := 0, best := 0, bestTop := 0, at := c.ptr + x * 4, y := 0
        while (y < c.h) {
            p := NumGet(at, "UInt")
            if (Abs((p >> 16 & 255) - fr) <= tol && Abs((p >> 8 & 255) - fg) <= tol && Abs((p & 255) - fb) <= tol) {
                if !run
                    top := y
                if (++run > best)
                    best := run, bestTop := top
            } else
                run := 0
            at += rowStep, y += ys
        }
        if (best >= need && best <= most) {
            mid := bestTop + (best - 1) * ys / 2
            if (g && x - g.x1 <= xs * 2)
                g.x1 := x, g.sum += mid, g.tall += best * ys, g.n++
            else
                groups.Push(g := {x0: x, x1: x, sum: mid, tall: best * ys, n: 1})
        }
        x += xs
    }
    ; several things can look like the fish line, so keep the most likely one
    found := 0, bestScore := -99, off := Round(vh2 * 0.009)
    from := Round(vw * 0.298) - c.ox, to := Round(vw * 0.702) - c.ox - 1
    for g in groups {
        cy := Round(g.sum / g.n)
        if (g.x1 - g.x0 > maxW || cy < off || cy + off >= c.h)
            continue
        r := ReadBar(c, cy, from, to, vw)
        ; the bar is much thicker than the progress line under it
        thick := r.barL >= 0 && ReadBar(c, cy - off, from, to, vw).barL >= 0 && ReadBar(c, cy + off, from, to, vw).barL >= 0
        if (!thick && (r.barL >= 0 || r.arrL < 0))
            continue
        score := (thick ? 1 : 0) - Abs(g.tall / g.n / vh2 - 0.057) * 40
        if (score > bestScore)
            bestScore := score, r.cy := cy, r.fish := (g.x0 + g.x1) / 2, r.thick := thick, found := r
    }
    return found || !Loose ? found : FindWhite(c, vw, from, to)
}

; The fish line where it crosses one row: {x, row: its middle}, or 0. Things
; behind the bar can have the same color, but none of them is this thin and this
; tall. If there's more than one, the one closest to where it should be counts.
FishLine(c, row, from, to, near, vw, vh, more := 1) {
    f := Rgb(Cfg["FishColor"]), fr := f.r, fg := f.g, fb := f.b, tol := Cfg["FishTol"] * (Loose && more = 1 ? 2.2 : more)
    if (row < 0 || row >= c.h)
        return 0
    xs := vw >= 1800 ? 2 : 1, x := Max(0, Round(from)), to := Min(c.w - 1, Round(to)), most := vw * (more > 1 ? 0.009 : 0.012)
    p := c.ptr + row * c.stride + x * 4, start := -1, best := 0, bestGap := 1e9
    loop {
        hit := false
        if (x <= to)
            v := NumGet(p, "UInt"), hit := Abs((v >> 16 & 255) - fr) <= tol && Abs((v >> 8 & 255) - fg) <= tol && Abs((v & 255) - fb) <= tol
        if hit {
            if (start < 0)
                start := x
        } else if (start >= 0) {
            w := x - xs - start, mid := start + w / 2, gap := Abs(mid - near)
            if (w >= (more > 1 ? xs : xs * 2) && w <= most && gap < bestGap && (m := LineMiddle(c, mid, row, vh, more)) >= 0)
                bestGap := gap, best := {x: mid, row: m}
            start := -1
        }
        if (x > to)
            return best
        p += xs * 4, x += xs
    }
}
; The middle of the upright line through this spot, or -1 if it's not as long as
; the fish line.
LineMiddle(c, x, row, vh, more := 1) {
    vh := View.w * 1369 / 2560
    f := Rgb(Cfg["FishColor"]), fr := f.r, fg := f.g, fb := f.b, tol := Cfg["FishTol"] * (Loose && more = 1 ? 2.2 : more) + 2
    at := c.ptr + Round(x) * 4, far := vh * 0.067, ends := [row, row]
    for i, step in [-1, 1] {
        y := row, gap := 0
        while (gap < 2 && (y += step) >= 0 && y < c.h && Abs(y - row) < far) {
            p := NumGet(at + y * c.stride, "UInt")
            if (Abs((p >> 16 & 255) - fr) <= tol && Abs((p >> 8 & 255) - fg) <= tol && Abs((p & 255) - fb) <= tol)
                ends[i] := y, gap := 0
            else
                gap++
        }
    }
    tall := (ends[2] - ends[1]) / vh
    if (more > 1 && tall > 0.045) {
        ; with colors that are a bit off, what's behind it can pass for a part of it. But it's thin
        k := View.w / 2560, v := c.Pixel(x, row), thin := 0
        for dy in [-14, 0, 14]
            for dx in [-15, 15]
                thin += Unlike(c.Pixel(x, row + dy * k), c.Pixel(x + dx * k, row + dy * k)) > 28
        return thin < 4 ? -1 : tall > 0.062 ? row : Round((ends[1] + ends[2]) / 2)
    }
    return tall > 0.050 && tall < 0.063 ? Round((ends[1] + ends[2]) / 2) : -1
}

; Reads one row of the reel bar, only as far as its track goes. Every value is a
; pixel position, or -1.
ReadBar(c, row, from, to, vw, more := 1) {
    b := Rgb(Cfg["BarColor"]), br := b.r, bg := b.g, bb := b.b, bt := Cfg["BarTol"]
    a := Rgb(Cfg["ArrowColor"]), ar := a.r, ag := a.g, ab := a.b, at := Cfg["ArrowTol"] * more
    lightBar := Min(br, bg, bb) > 220
    xs := vw >= 1000 ? 2 : 1, minRun := Max(3, Floor(vw * 0.006 / xs))
    barL := -1, barR := -1, run := 0, arrL := -1, arrR := -1, a0 := -1, a1 := -1
    x := Max(0, Round(from)), end := Min(c.w, Round(to) + 1), p := c.ptr + row * c.stride + x * 4
    while (x < end) {
        v := NumGet(p, "UInt"), r := v >> 16 & 255, g := v >> 8 & 255, l := v & 255
        if ((lightBar && r > 228 && g > 228 && l > 228)
            || (Abs(r - br) <= bt && Abs(g - bg) <= bt && Abs(l - bb) <= bt)) {
            run++
            if (barL >= 0) {
                if (run >= 2)
                    barR := x
            } else if (run >= minRun)
                barL := x - (run - 1) * xs, barR := x
        } else {
            run := 0
            if (Abs(r - ar) <= at && Abs(g - ag) <= at && Abs(l - ab) <= at) {
                if (a1 >= 0 && x - a1 <= xs * 3)
                    a1 := x
                else
                    a0 := a1 := x
                if (a1 - a0 >= (more > 1 ? vw * 0.006 : xs * 2))
                    arrR := (a0 + a1) / 2, arrL := arrL < 0 || arrL > a0 ? arrR : arrL
            }
        }
        p += xs * 4, x += xs
    }
    return {fish: -1, barL: barL, barR: barR, arrL: arrL, arrR: arrR}
}

; Reads the thin progress line under the bar: 0 to 1. a and b are the two ends of
; its frame. Only the rows inside the frame count: what's behind it can be white.
ReadProgress(c, row, a, b, vh) {
    vw := View.w
    a := Round(a) + 2, b := Round(b) - 2, y := row + Round(vw * 0.02968), yEnd := Min(c.h - 1, row + Round(vw * 0.03209)), found := []
    if (a < 0 || b >= c.w)
        return 0
    while (y <= yEnd) {
        p := c.ptr + y * c.stride + a * 4, x := a, gap := 0, last := a - 2
        while (x <= b && gap < 3) {
            v := NumGet(p, "UInt")
            if ((v >> 16 & 255) > 215 && (v >> 8 & 255) > 215 && (v & 255) > 215)
                gap := 0, last := x
            else
                gap++
            p += 8, x += 2
        }
        found.Push((last - a + 2) / (b - a))
        y += vh < 900 ? 1 : 2
    }
    ; insertion sort, then the middle value
    loop found.Length - 1 {
        i := A_Index + 1, v := found[i]
        while (i > 1 && found[i - 1] > v)
            found[i] := found[i - 1], i--
        found[i] := v
    }
    return found.Length ? Max(0, Min(1, found[(found.Length + 1) // 2])) : 0
}
; How many pixels the frame of the progress line is off to the side, or "" if it
; can't be seen. Its right end is a thin bright line with the dark inside next to
; it, whatever is behind.
FrameShift(c, row, b, wide, vh) {
    static was := 0
    b := Round(b), rows := []
    for k in [0.0555, 0.0577, 0.0599]
        if ((y := row + Round(View.w * 0.534766 * k)) >= 0 && y < c.h)
            rows.Push(c.ptr + y * c.stride)
    if (rows.Length < 3 || b - wide < 6 || b + wide >= c.w)
        return ""
    if FrameEnd(rows, b + was)
        return was
    d := 0
    while (d <= wide) {
        if FrameEnd(rows, b + d)
            return was := d
        if FrameEnd(rows, b - d)
            return was := -d
        d++
    }
    return ""
}
FrameEnd(rows, x) {
    for r in rows {
        p := NumGet(r + x * 4, "UInt"), l := Min(p & 255, p >> 8 & 255, p >> 16 & 255)
        if (l < 165)
            return false
        for d in [2, 4, 7] {
            p := NumGet(r + (x - d) * 4, "UInt")
            if (Max(p & 255, p >> 8 & 255, p >> 16 & 255) > l - 45)
                return false
        }
    }
    return true
}

; The SHAKE button: a bright blue ring around a dark disc with white letters.
; First only the bright blue of a clear ring. If there's none, also a faint one.
FindRing(c, vw, vh, faint := true) {
    static size := 0, turn := 0, forW := 0
    if (forW != vw)
        size := 0, forW := vw
    ring := size ? size : vh * 0.0565
    if (hit := RingIn(c, vw, vh, IsRingBlue, ring)) || faint && (hit := RingIn(c, vw, vh, IsRingFaint, ring))
        return hit
    ; where everything in Windows is bigger, the button may be as well
    others := []
    for r in [77.35 * HotK(), vw * 0.0302, vh * 0.0565]
        if (Abs(r / ring - 1) > 0.05)
            others.Push(r)
    if (!others.Length || size && Mod(++turn, 4))
        return 0
    r := others[Mod(turn++, others.Length) + 1]
    if (hit := RingIn(c, vw, vh, IsRingBlue, r))
        size := r
    return hit
}
RingIn(c, vw, vh, blue, ring) {
    ys := Round(ring * 0.42), xs := Max(1, Round(vw / 850))
    thin := Max(2, vw * 0.0014), wide := vw * 0.024, y := ys, all := []
    while (y < c.h) {
        p := c.ptr + y * c.stride, x := 0, runs := []
        while (x < c.w) {
            if ((v := NumGet(p, "UInt")) & 0x70 && (v & 255) > 112 && blue(v)) {
                from := x
                while (x < c.w && blue(NumGet(p, "UInt")))
                    x += xs, p += xs * 4
                if (x - from >= thin && x - from <= wide && runs.Length < 80)
                    runs.Push((from + x - xs) / 2)
                continue
            }
            x += xs, p += xs * 4
        }
        ; two pieces of ring on one row give two places where the middle can be
        for i, a in runs {
            k := i
            while (++k <= runs.Length) {
                gap := (runs[k] - a) / 2
                if (gap > ring * 0.97)
                    break
                if (gap < ring * 0.55)
                    continue
                h := Sqrt(ring * ring - gap * gap)
                for sgn in [1, -1]
                    if (hit := TestRing(c, (runs[k] + a) / 2, y + sgn * h, ring))
                        return hit
            }
        }
        for a in runs
            all.Push([a, y])
        y += ys
    }
    ; part of the ring can be hidden behind your fish: also try two pieces from rows
    ; close together
    tries := 0, steps := 0
    for i, a in all {
        k := i
        while (++k <= all.Length && all[k][2] - a[2] <= ys * 4) {
            if (++steps > 5000)
                return 0
            b := all[k], dx := b[1] - a[1], dy := b[2] - a[2]
            if (!dy || Abs(dx) > ring * 1.9 || (d := Sqrt(dx * dx + dy * dy)) > ring * 1.9 || d < ring * 0.35)
                continue
            h := Sqrt(ring * ring - d * d / 4)
            for sgn in [1, -1]
                if (hit := TestRing(c, (a[1] + b[1]) / 2 - sgn * dy / d * h, (a[2] + b[2]) / 2 + sgn * dx / d * h, ring))
                    return hit
            if (++tries > 150)
                return 0
        }
    }
    return 0
}
TestRing(c, cx, cy, ring) {
    static way := []
    if !way.Length
        loop 24
            way.Push([Cos(A_Index * 0.2617994), Sin(A_Index * 0.2617994)])
    if (cx < ring * 1.08 || cy < ring * 1.08 || cx > c.w - ring * 1.08 || cy > c.h - ring * 1.08)
        return 0
    on := 0, dark := 0, dim := 0, i := 0
    for d in way {
        i++, hit := false, best := 0
        for r in [1, 0.97, 1.03, 0.94, 1.06] {
            p := c.Pixel(cx + d[1] * ring * r, cy + d[2] * ring * r)
            if IsRingBlue(p) {
                hit := true, best := Lum(p)
                break
            }
        }
        if hit
            on++, dark += best - Lum(c.Pixel(cx + d[1] * ring * 0.80, cy + d[2] * ring * 0.80)) > 22
        else if IsRingDim(c, cx, cy, d, ring)
            dim++
        if (i - on - dim > 6)
            return 0
    }
    if (on + dim < 18 || dark < on * 0.7)
        return 0
    ; The letters fade in and out too, so compare them with the dark disc around them
    disc := 0
    for d in way
        disc += Lum(c.Pixel(cx + d[1] * ring * 0.5, cy + d[2] * ring * 0.5)) / 24
    least := Max(96, Min(150, disc + 55)), clear := 0
    ; the letters
    white := 0, y := -Round(ring * 0.14)
    while (y <= ring * 0.14) {
        x := -Round(ring * 0.62)
        while (x <= ring * 0.62) {
            p := c.Pixel(cx + x, cy + y)
            p := Min(p >> 16 & 255, p >> 8 & 255, p & 255), white += p > least, clear += p > 150
            x += 1
        }
        y += Max(1, Round(ring * 0.045))
    }
    return white >= ring * 0.5 || on >= 17 && clear >= ring * 0.18 ? {x: cx, y: cy, ring: true} : 0
}
; The ring glows brighter and dimmer. Where it's dim, it still is bluer than what's
; right inside and right outside of it.
IsRingDim(c, cx, cy, d, ring) {
    for r in [1, 0.97, 1.03, 0.94, 1.06] {
        p := c.Pixel(cx + d[1] * ring * r, cy + d[2] * ring * r)
        a := p >> 16 & 255, g := p >> 8 & 255, b := p & 255
        if (b < 72 || b - a < 26 || g < a - 4 || b < g - 10)
            continue
        q := c.Pixel(cx + d[1] * ring * 0.84, cy + d[2] * ring * 0.84)
        if (b - a < (q & 255) - (q >> 16 & 255) + 14 || b < (q & 255) + 14)
            continue
        q := c.Pixel(cx + d[1] * ring * 1.16, cy + d[2] * ring * 1.16)
        if (b - a >= (q & 255) - (q >> 16 & 255) + 14)
            return true
    }
    return false
}
IsRingFaint(p) {
    a := p >> 16 & 255, g := p >> 8 & 255, b := p & 255
    return b > 112 && b - a > 42 && g >= a - 4 && b >= g - 8
}
IsRingBlue(p) {
    a := p >> 16 & 255, g := p >> 8 & 255, b := p & 255
    return b > 150 && b - a > 58 && g >= a && b >= g - 6
}

; Finds the SHAKE button: thin white text on a dark disc with a ring around it.
FindShake(c, vw, vh, allowWeak) {
    ys := Max(3, Round(vh * 6 / 1080)), pad := Round(vh * 0.022)
    xs := Max(2, Round(vw / 900)), thick := Round(vw * 0.012), weak := 0, tests := 0, y := pad + 1
    while (y < c.h - pad - 1) {
        p := c.ptr + y * c.stride, x := 0
        while (x < c.w) {
            if ((NumGet(p, "UInt") & 0xFCFCFC) != 0xFCFCFC) {
                x += xs, p += xs * 4
                continue
            }
            ; letters are thin; a long white run is sky, snow or a menu
            from := x
            while (x < c.w && (NumGet(p, "UInt") & 0xF0F0F0) = 0xF0F0F0)
                x += xs, p += xs * 4
            if (x - from > thick)
                continue
            if (++tests > 60)
                return allowWeak ? weak : 0
            if (hit := TestShake(c, from, y, pad, vw, vh)) {
                if hit.ring
                    return hit
                if !weak
                    weak := hit
                x := hit.right + 2, p := c.ptr + y * c.stride + x * 4
            }
        }
        y += ys
    }
    return allowWeak ? weak : 0
}

TestShake(c, x, y, pad, vw, vh) {
    ; grow sideways from the first letter until there is a gap wider than a letter space
    gapMax := Max(5, Round(vw * 0.005)), widest := vw * 0.08
    x0 := x1 := x, y0 := y1 := y
    for dir in [-1, 1] {
        xx := x, gap := 0
        while (gap <= gapMax && xx > 0 && xx < c.w - 1 && x1 - x0 <= widest) {
            p := c.ptr + (y - pad) * c.stride + xx * 4, hit := false
            loop pad * 2 {
                if ((NumGet(p, "UInt") & 0xE0E0E0) = 0xE0E0E0) {
                    hit := true, yy := y - pad + A_Index - 1
                    y0 := Min(y0, yy), y1 := Max(y1, yy)
                }
                p += c.stride
            }
            if hit
                gap := 0, x0 := Min(x0, xx), x1 := Max(x1, xx)
            else
                gap++
            xx += dir
        }
    }
    w := x1 - x0, h := y1 - y0
    if (w < vw * 0.018 || w > widest || h < 5 || w < h * 1.5)
        return 0
    ; inside the word it should be mostly dark, with some white
    white := 0, dark := 0, n := 0, yy := y0
    while (yy <= y1) {
        p := c.ptr + yy * c.stride + x0 * 4, xx := x0
        while (xx <= x1) {
            v := Lum(NumGet(p, "UInt"))
            white += v > 200, dark += v < 80, n++
            xx += 2, p += 8
        }
        yy += 2
    }
    if (white / n > 0.5 || dark / n < 0.4)
        return 0
    cx := (x0 + x1) / 2, cy := (y0 + y1) / 2
    ; walk outward in six directions; a ring is about the same distance each way
    dist := []
    for d in [[0, -1], [0, 1], [0.707, 0.707], [-0.707, 0.707], [0.707, -0.707], [-0.707, -0.707]] {
        rad := Round(vh * 0.024), stop := Round(vh * 0.085)
        px := cx + d[1] * rad, py := cy + d[2] * rad
        if (px < 1 || py < 1 || px >= c.w - 2 || py >= c.h - 2)
            continue
        base := Lum(c.Pixel(px, py))
        while (rad < stop) {
            px := cx + d[1] * rad, py := cy + d[2] * rad
            if (px < 1 || py < 1 || px >= c.w - 2 || py >= c.h - 2)
                break
            ; the ring can be one pixel thin, so look next to each step too
            if (Max(Lum(c.Pixel(px, py)), Lum(c.Pixel(px + 1, py)), Lum(c.Pixel(px, py + 1))) > base + 45) {
                dist.Push(rad)
                break
            }
            rad++
        }
    }
    ring := false
    for a in dist {
        same := 0
        for b in dist
            same += Abs(a - b) <= vh * 0.011
        if (same >= 5)
            ring := true
    }
    return {x: cx, y: cy, ring: ring, right: x1}
}

; The rows to look at: above and below the item's name first, then all over
HotRows(c, vh, topY) {
    rows := [Max(0, Round(HotY(0.9515)) - topY), Min(c.h - 1, Round(HotY(0.9945)) - topY)]
    loop 20
        rows.Push(Max(0, Min(c.h - 1, Round(HotY(0.9515 + A_Index * 0.002)) - topY)))
    return rows
}
; Is there a thin white line at this x, all the way down? Returns how bright it is (0: none).
; The name of an item can touch it ("Blessed Song Overclocked Lemonade Serenade" does), so a
; few places may be darker. Snow behind the bar is white on both sides, a line is not
HotLine(c, x, rows) {
    miss := 0, wide := 0, sum := 0, n := 0, most := Round((rows.Length - 2) * (1 - HotLimit)), p := c.ptr + x * 4
    for y in rows {
        v := NumGet(p + y * c.stride, "UInt")
        if ((v & 0xC0C0C0) != 0xC0C0C0) {
            if (A_Index < 3 || ++miss > most)
                return 0
            continue
        }
        if (Lum(c.Pixel(x - 3, y)) >= 190 && Lum(c.Pixel(x + 3, y)) >= 190 && (A_Index < 3 || ++wide > rows.Length * 0.4))
            return 0
        sum += Min(v & 255, v >> 8 & 255, v >> 16 & 255), n++
    }
    return sum / n
}
; How much does the best slot look like the one in your hand? 0 to 1
HotScore() {
    vh := View.h, HotbarState(), c := CapBar, rows := HotRows(c, vh, vh - c.h), part := [], best := 0
    loop c.w - 6 {
        x := A_Index + 2, n := 0, p := c.ptr + x * 4
        for y in rows
            n += (NumGet(p + y * c.stride, "UInt") & 0xC0C0C0) = 0xC0C0C0 && (Lum(c.Pixel(x - 3, y)) < 190 || Lum(c.Pixel(x + 3, y)) < 190)
        part.Push(n / rows.Length)
    }
    wide := Round(66.9 * HotK())
    for i, a in part
        for d in [-1, 0, 1]
            if (i + wide + d <= part.Length)
                best := Max(best, Min(a, part[i + wide + d]))
    return best
}
ReadHotbar(c, vh, topY) {
    ; the selected slot: two one-pixel white lines, one slot width apart
    global HotLines
    rows := HotRows(c, vh, topY), lines := [], HotLines := [], k := HotK(), hh := 1369 * k
    loop c.w - 6
        if (g := HotLine(c, x := A_Index + 2, rows)) {
            ; the same line can be two or three pixels wide
            if (lines.Length && x - lines[-1].x < 4) {
                if (g > lines[-1].g)
                    lines[-1] := {x: x, g: g}
            } else
                lines.Push({x: x, g: g})
        }
    best := 0, gaps := 0
    for a in lines
        for b in lines {
            d := b.x - a.x
            if (d > hh * 0.040 && d < hh * 0.060) {
                s := Min(a.g, b.g) - 3 * Abs(d - hh * 0.0489) / k, gaps++
                if (!best || s > best.s)
                    best := {s: s, a: a, b: b, g: Min(a.g, b.g)}
            }
        }
    if (best && best.g >= 220) {
        HotLines.Push(c.ox + best.a.x, c.ox + best.b.x), like := 0
        ; Bright snow shows through the gaps between all the slots. The outline is brighter,
        ; if there is one
        for a in lines
            like += a != best.a && a != best.b && a.g > best.g - 6
        return like ? "unsure" : "out"
    }
    ; only the gaps, all of them one slot apart? Then the hotbar is there, with nothing in hand
    if (gaps > 2)
        return "away"
    ; is the hotbar there? look for the "Press (G) To Open" text above it
    ; its strokes are thin, bright ground is not
    x0 := Round(c.w * 0.36), x1 := Round(c.w * 0.64), white := 0, n := 0, strokes := 0, high := 0
    y := Max(0, Round(HotY(0.9385)) - topY), yEnd := Round(HotY(0.9485)) - topY
    while (y <= yEnd) {
        x := x0, run := 0
        while (x < x1) {
            if (Lum(NumGet(c.ptr, y * c.stride + x * 4, "UInt")) > 205)
                run++, white++
            else if run
                strokes += run * 2 < hh * 0.011, run := 0
            n++, x += 2
        }
        y++, high++
    }
    return white / n > 0.035 && white / n < 0.40 && strokes >= high * 5 ? "away" : "hidden"
}


IsWhite(p) {
    r := p >> 16 & 255, g := p >> 8 & 255, b := p & 255
    return r > 188 && g > 188 && b > 178 && Max(r, g, b) - Min(r, g, b) < 50
}
Lum(c) => ((c >> 16 & 255) + (c >> 8 & 255) + (c & 255)) / 3

Rgb(hex) {
    static seen := Map()
    if !seen.Has(hex) {
        v := Integer("0x" hex)
        seen[hex] := {r: v >> 16 & 255, g: v >> 8 & 255, b: v & 255}
    }
    return seen[hex]
}

Now() {
    static freq := 0
    if !freq
        DllCall("QueryPerformanceFrequency", "int64*", &freq)
    DllCall("QueryPerformanceCounter", "int64*", &t := 0)
    return t * 1000 / freq
}

; ================================================================== input ====
Tap(key) {
    if (key != "" && Alive())
        Send "{" key "}"
}

HoldMouse(down) {
    global Holding
    if (down = Holding)
        return
    if (down && !Alive())
        return
    Holding := down
    Click down ? "Down" : "Up"
}

ReleaseMouse() {
    global Holding
    if Holding {
        Holding := false
        Click "Up"
    }
}

; Moves to a spot inside Roblox, plus a tiny wiggle so Roblox notices it.
MoveMouse(x, y) {
    if !Alive()
        return
    global MouseAt := {x: Round(View.x + x), y: Round(View.y + y)}
    MouseMove MouseAt.x, MouseAt.y, 0
    DllCall("mouse_event", "uint", 1, "int", 1, "int", 1, "uint", 0, "ptr", 0)
    DllCall("mouse_event", "uint", 1, "int", -1, "int", -1, "uint", 0, "ptr", 0)
}

; =============================================================== controls ====
StartMacro(what := "") {
    global State, Stats, ShotCount, ItemDue, Guesses, Baits, Lost, Job
    if (State = "run")
        return
    if (State = "stopped" && !Chosen(what != "" ? what : JobHere()))
        return
    if Slot.Do("start") {
        SetStatus("Ready")
        return
    }
    Teach.Stop(false)
    EndTyping(true)
    hwnd := FindRoblox()
    if !hwnd {
        SetStatus("Open Roblox and join Fisch first")
        return
    }
    ReadView(hwnd)
    if (State = "stopped") {
        Job := what != "" ? what : JobHere()
        if (Job = "roll")
            Roll.Reset()
        Altar.Reset(), Swap.Reset()
        Gun.Reset(), Hunt.Reset(), Awake.Reset(), Trip.kit := Job = "roll" || Job = "wish", Seat.felt := Seat.seen := false
        Stats := NewStats(), ShotCount := 0
        ItemDue := Map(1, 0, 2, 0), Guesses := []
        Baits := NewBaits()
        Lost := 0, Trip.due := Trip.noted := Trip.busy := false, Trip.tries := Trip.rests := Trip.carrots := 0
        WinText.off := false, WinText.bad := 0
        AddLog("Started " JobName() " (version 23, window " View.w "x" View.h (Hunt.On ? ", " Cfg[Hunt.Key("Mode")] (Hunt.ByHand ? "" : ", " (Hunt.Fish = "" ? "any fish" : Hunt.Fish " = " Hunt.Rare)) : "") ")")
    } else
        AddLog("Resumed")
    ClosePicker()
    State := "run"
    Stats.since := A_TickCount
    WinActivate "ahk_id " hwnd
    WinWaitActive "ahk_id " hwnd, , 2
    if ReadView(hwnd)
        GetGuiOutOfTheWay()
    NoteShape(hwnd)
    SetTimer MainLoop, -10
}

; what the Start button does on this page
JobHere() => Ui.page = "Appraise" ? "roll" : Ui.page = "Enchant" ? "wish" : Ui.page = "Harpoon" ? "gun" : Ui.page = "Spear" ? "spear" : "fish"
JobPage() => Ui.page = "Fishing" || JobHere() != "fish"
JobName(j := "") => Map("fish", "fishing", "roll", "appraising", "gun", "harpooning", "spear", "spearing", "wish", "enchanting")[j = "" ? Job : j]

PauseMacro() {
    global State
    if (State != "run" && Slot.Do("pause"))
        return
    if (State = "run") {
        BankTime()
        State := "paused"
        ReleaseMouse()
        Keys.Release()
        SetStatus("Paused")
        AddLog("Paused")
    } else if (State = "paused")
        StartMacro()
}

StopMacro(why, tell := true) {
    global State, Lost
    if (State = "stopped") {
        if (why = "Stopped")
            Slot.Do("stop")
        return
    }
    ReadAll()
    if (tell && why != "Stopped" && Cfg["TellGone"])
        Discord.Say("The macro stopped", why "`n" SessionText(), 0xF08A7E, "", true)
    ; what came in since the last report
    if (Cfg["TellHour"] && RunSeconds() - (Stats.hourAt - 3600) > 300)
        HourReport(true)
    BankTime()
    State := "stopped", Lost := 0, Trip.due := Trip.busy := false
    ReleaseMouse()
    Keys.Release()
    ToolTip
    SetStatus(why)
    AddLog(why)
}

ToggleSight() {
    global ShowSight := !ShowSight
    if !ShowSight
        ToolTip
    Refresh()
}

NewStats() => {balls: 0, parries: 0, level0: "", level: "", levelSeen: "", levelAt: 0, bait: "", baitSeen: "", baitAt: 0, baitGone: 0, baitTold: false, presents: 0, hourAt: 3600, hour: 0, xp: 0, money: 0, fish: NewCounts(), best: "", bestWorth: 0, unread: 0, unseen: 0, casts: 0, green: 0, shakes: 0, caught: 0, lost: 0, unsure: 0, nobite: 0, ran: 0, since: 0}
BankTime() {
    if (State = "run")
        Stats.ran += (A_TickCount - Stats.since) / 1000
}
RunSeconds() => Stats.ran + (State = "run" ? (A_TickCount - Stats.since) / 1000 : 0)

SetStatus(text) {
    global Status := text
}

AddLog(text) {
    LogLines.InsertAt(1, {time: FormatTime(, "HH:mm:ss"), text: text})
    Note2File("log.txt", FormatTime(, "MM-dd HH:mm:ss") "  " text "`r`n")
    if (LogLines.Length > 300)
        LogLines.Pop()
    Ui.dirty := true
}

Clock(sec) {
    sec := Floor(sec)
    return Format("{:02}:{:02}:{:02}", sec // 3600, Mod(sec // 60, 60), Mod(sec, 60))
}

; Refreshes the window and the small on-screen box. Never during a cast or reel,
; because drawing takes time that the macro needs for watching the bar.
Tick() {
    static last := "", awakeAt := 0
    line := Status "|" Stats.caught "|" Round(Stats.xp) "|" Round(Stats.money) "|" CastLog.Length "|" (CastLog.Length ? CastLog[CastLog.Length] : "") "|" State "|" Stats.level "|" PresentText() "|" Roll.tries "|" Roll.now "|" Gun.shots "/" Gun.hits "/" Gun.lost (Teach.on || Trip.busy ? "|" Teach.note "|" Teach.spots.Length "|" Teach.ship "|" Me.Text() : "")
    show := (Cfg["ShowHud"] && State != "stopped" || Teach.on) && View.hwnd && WinActive("ahk_id " View.hwnd)
    if (show && !Hud.on) {
        k := HudSize()
        if (Abs(k - Hud.k) > 0.01)
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", Hud.pic.gr), Hud.k := k, Hud.pic := Canvas(Round(250 * k), Round(97 * k), k)
        Hud.win.Show("NA x" (View.x + 8) " y" (View.y + View.h - Round(229 * k)) " w" Hud.pic.w " h" Hud.pic.h)
        WinSetTransparent 228, Hud.win
        Hud.on := true, Hud.line := ""
    } else if (!show && Hud.on) {
        Hud.win.Hide()
        Hud.on := false
    }
    if !Busy {
        FitWindow()
        if (State = "run" && Cfg["TellHour"] && RunSeconds() >= Stats.hourAt)
            HourReport()
        Discord.Pump()
        ; keep the PC and its screen awake while it runs
        if (A_TickCount - awakeAt > 30000)
            awakeAt := A_TickCount, DllCall("SetThreadExecutionState", "uint", State = "run" ? 0x80000003 : 0x80000000)
    }
    if (Hud.on && Hud.line != line && (!Busy || Hud.line = ""))
        Hud.line := line, DrawHud()
    if Busy
        return
    line .= "|" (State = "run" ? Floor(RunSeconds()) : 0)
    if ((Ui.dirty || line != last) && Ui.typing = "" && WinGetMinMax(Ui.g.Hwnd) != -1)
        last := line, DrawWindow()
}

; =========================================================== settings file ===
LoadSettings() {
    global Cfg
    for key, def in Defaults {
        v := def
        try v := IniRead(IniFile, "Settings", key, def)
        Cfg[key] := Clean(key, v)
    }
}
SaveSetting(key) {
    try IniWrite Cfg[key], IniFile, "Settings", key
}
; An error that nothing else took care of. It's written down, without a message in the middle
; of fishing. And if it's so bad that Windows ends the program, it starts again and goes on.
Trouble(e, mode) {
    static count := 0, came := A_TickCount
    if (++count <= 30)
        try Note2File("log.txt", FormatTime(, "MM-dd HH:mm:ss") "  Error: " e.Message " (" e.What ", line " e.Line ")`r`n")
    if (mode = "ExitApp" && State = "run" && !Lost) {
        times := A_Args.Length > 1 && A_TickCount - came < 600000 ? Integer(A_Args[2]) + 1 : 1
        ; (not again and again)
        if (times < 6)
            try Run '"' A_ScriptFullPath '" /again ' times ' ' Job
    }
    return 1
}
; Is another version of the macro still open? Both would click at the same time
CloseOthers() {
    for hwnd in WinGetList("Fisch Macro ahk_class AutoHotkeyGUI")
        try if (WinGetPID("ahk_id " hwnd) != ProcessExist())
            WinClose("ahk_id " hwnd)
}
GoOn() {
    ; (relics are only used while you know about it)
    if (A_Args.Length > 2 && (A_Args[3] = "wish" || A_Args[3] = "roll"))
        return AddLog("The program had to start again after an error. Press Start to go on")
    AddLog("The program had to start again after an error. Going on")
    StartMacro(A_Args.Length > 2 && RegExMatch(A_Args[3], "^(fish|roll|gun)$") ? A_Args[3] : "fish")
}
; Turns whatever was typed into a usable value.
Clean(key, v) {
    if Limits.Has(key) {
        if !IsNumber(v)
            return Defaults[key]
        return Max(Limits[key][1], Min(Limits[key][2], Round(v)))
    }
    v := Trim(v)
    if InStr(key, "Color") {
        v := StrUpper(RegExReplace(v, "i)^(#|0x)"))
        return RegExMatch(v, "^[0-9A-F]{6}$") ? v : Defaults[key]
    }
    if (key = "CastMode")
        return v = "Timed" ? v : "Perfect"
    if (key = "ShakeMode")
        return v = "Navigation" ? v : "Click"
    if (InStr(key, "Slot") || key = "NavKey")
        return StrLen(v) = 1 ? v : Defaults[key]
    if (key = "Webhook")
        return Discord.Trim(v)
    if (key = "PresentAt")
        return RegExMatch(v, "^\d{14}$") ? v : ""
    if (key = "Server")
        return ServerCode(v)
    if (key = "Spot")
        return RegExMatch(v, "^(-?[\d.]+/){3}\d+$") ? v : ""
    if (key = "GpsLook")
        return RegExMatch(v, "^\d{3,4}/\d+$") ? v : ""
    if (key = "SpotName" || key = "Boat")
        return SubStr(RegExReplace(v, "[=|\r\n]"), 1, 40)
    if (key = "BaitList" || key = "RollWant")
        return SubStr(RegExReplace(v, "[=\r\n]"), 1, 3000)
    if (key = "GunMode" || key = "SpearMode")
        return v = "Manual" ? v : "Auto"
    if (key = "GunFish" || key = "SpearFish")
        return SubStr(RegExReplace(v, "[=|\r\n]"), 1, 60)
    if (key = "WishWant")
        return SubStr(RegExReplace(v, "[=\r\n]"), 1, 3000)
    if (key = "WishRelic")
        return v = "Exalted" || v = "Cosmic" || v = "Twisted" ? v : "Enchant"
    if (key = "SwapDay" || key = "SwapNight" || key = "SwapWet")
        return SubStr(RegExReplace(v, "[=|\r\n]"), 1, 50)
    if (key = "SwapWhen")
        return v = "Storm" || v = "Fog" || v = "Wind" ? v : "Rain"
    if (key = "PhoneKey")
        return RegExMatch(v, "^[a-z0-9]{16,40}$") ? v : ""
    if (key = "BotCode" || key = "BotOwner")
        return RegExMatch(v, "^\d{6,22}$") ? v : ""
    if (key = "RollSize")
        return v = "Big" || v = "Giant" ? v : "Any"
    if (key = "GunSlot")
        return RegExMatch(v, "^[1-9]$") ? v : ""
    return SubStr(v, 1, 1)
}
PutSetting(key, v) {
    v := Clean(key, v)
    if (v != Cfg[key]) {
        Cfg[key] := v
        SaveSetting(key)
        Ui.dirty := true
    }
}
; ================================================================= window ====
; The whole window is drawn here: deep night-water blue, lantern yellow for the
; main button, and the game's own power bar with its green cap as the centerpiece.
; Everything is laid out on a grid of 1040 x 600 and scaled to the screen: the list of
; pages on the left takes 140, and the pages themselves count from there.
; how big things should be on the monitor this window is on (0: the main one)
MonitorFit(hwnd) {
    mon := hwnd ? DllCall("MonitorFromWindow", "ptr", hwnd, "uint", 2, "ptr") : DllCall("MonitorFromPoint", "int64", 0, "uint", 1, "ptr")
    info := Buffer(40, 0), NumPut("uint", 40, info), dpi := 0
    if !DllCall("GetMonitorInfoW", "ptr", mon, "ptr", info)
        return {k: A_ScreenDPI / 96, dpi: A_ScreenDPI, x: 0, y: 0, w: A_ScreenWidth, h: A_ScreenHeight}
    try DllCall("Shcore\GetDpiForMonitor", "ptr", mon, "int", 0, "uint*", &dpi, "uint*", &also := 0)
    dpi := dpi ? dpi : A_ScreenDPI, x := NumGet(info, 20, "int"), y := NumGet(info, 24, "int"), w := NumGet(info, 28, "int") - x, h := NumGet(info, 32, "int") - y
    ; never bigger than the monitor has room for
    return {k: Max(0.5, Round(Min(dpi / 96, w * 0.96 / 1040, h * 0.94 / 600), 3)), dpi: dpi, x: x, y: y, w: w, h: h}
}
; Moved to another monitor? Then it gets the size that fits there, and stays inside of it
FitWindow(*) {
    if (!IsObject(Ui) || Ui.edit || GetKeyState("LButton", "P") || WinGetMinMax("ahk_id " Ui.g.Hwnd) = -1 || !DllCall("IsWindowVisible", "ptr", Ui.g.Hwnd))
        return
    m := MonitorFit(Ui.g.Hwnd)
    if (Abs(m.k - Ui.k) < 0.01)
        return
    was := Critical(1000), old := Ui.pic, Ui.g.GetPos(&x, &y, &w0, &h0), w := Round(1040 * m.k), h := Round(600 * m.k)
    Ui.k := m.k, Ui.pic := Canvas(w, h, m.k), DllCall("gdiplus\GdipDeleteGraphics", "ptr", old.gr), old := 0
    x := Max(m.x, Min(m.x + m.w - w, x + (w0 - w) // 2)), y := Max(m.y, Min(m.y + m.h - h, y))
    DllCall("SetWindowPos", "ptr", Ui.g.Hwnd, "ptr", 0, "int", x, "int", y, "int", w, "int", h, "uint", 0x14)
    Critical was
    DrawWindow()
}
BuildGui() {
    global Ui
    Gdip.Start()
    LoadFonts()
    k := MonitorFit(0).k
    ; colors for the plain windows (color picker, typing boxes)
    c := {bg: "14203A", panel: "1D2D4D", field: "2A4068", text: "F1F4F1", dim: "9DB0CF", accent: "FFB84D", dark: "1A1408"}
    g := Gui("-Caption -DPIScale +MinimizeBox +0x02000000", "Fisch Macro")
    g.BackColor := c.bg
    Ui := {g: g, c: c, k: k, w: 1040, h: 600, side: 140, right: 0, page: "Fishing", zones: [], over: "", edit: 0, typing: "", scroll: 0, dirty: true
        , pic: Canvas(Round(1040 * k), Round(600 * k), k)
        , rolls: {top: 0, first: Map()}, fish: {find: "", here: false, sort: "name", top: 0, list: [], pick: 0, id: "-", copied: ""}
        , rods: {names: [], pick: 0, top: 0, x: 484, w: 226}, enchants: {names: [], pick: 1, top: 0, x: 724, w: 148}
        , baits: {names: BaitLine.All(), pick: 0, top: 0, x: 484, w: 388, act: AddBait}}
    for r in RodList()
        Ui.rods.names.Push(r.name)
    Ui.enchants.names.Push("No enchant")
    for e in EnchantList()
        Ui.enchants.names.Push(e.name)
    OnMessage(0x0F, OnPaint), OnMessage(0x14, (w, l, m, h) => h = Ui.g.Hwnd ? 1 : "")
    ; let go after moving it, another monitor, or other display settings
    for m_ in [0x232, 0x2E0, 0x7E]
        OnMessage(m_, (w, l, m, h) => (h = Ui.g.Hwnd ? SetTimer(FitWindow, -60) : 0, m = 0x2E0 && h = Ui.g.Hwnd ? 0 : ""))
    OnMessage(0x201, OnMouseDown), OnMessage(0x200, OnMouseMove), OnMessage(0x2A3, OnMouseLeave), OnMessage(0x20A, OnWheel)
    g.OnEvent("Close", (*) => ExitApp())
    g.OnEvent("Escape", (*) => EndTyping(false))
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "int", 33, "int*", 2, "int", 4)    ; round corners
    try DllCall("SetClassLongPtr", "ptr", g.Hwnd, "int", -26, "ptr", DllCall("GetClassLongPtr", "ptr", g.Hwnd, "int", -26, "ptr") | 0x20000)
    DrawWindow()
    g.Show("w" Round(Ui.w * k) " h" Round(Ui.h * k))
}

; Drawing surface with GDI+
class Canvas {
    __New(w, h, k) {
        g := Grabber(), g.Make(w, h), this.g := g, this.k := k, this.w := w, this.h := h
        DllCall("gdiplus\GdipCreateFromHDC", "ptr", g.dc, "ptr*", &gr := 0), this.gr := gr
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", gr, "int", 4)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", gr, "int", 4)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", gr, "int", 7)
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", gr, "float", k, "float", k, "int", 0)
    }
    Clear(c) => DllCall("gdiplus\GdipGraphicsClear", "ptr", this.gr, "uint", c)
    ; from now on, everything is drawn this much further right and down
    Shift(x, y) => DllCall("gdiplus\GdipTranslateWorldTransform", "ptr", this.gr, "float", x, "float", y, "int", 0)
    Brush(c) {
        static made := Map()
        if !made.Has(c)
            DllCall("gdiplus\GdipCreateSolidFill", "uint", c, "ptr*", &b := 0), made[c] := b
        return made[c]
    }
    ; a filled box, with round corners if r > 0
    Box(x, y, w, h, c, r := 0) {
        if (r <= 0)
            return DllCall("gdiplus\GdipFillRectangle", "ptr", this.gr, "ptr", this.Brush(c), "float", x, "float", y, "float", w, "float", h)
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &p := 0), d := r * 2
        for a in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
            DllCall("gdiplus\GdipAddPathArc", "ptr", p, "float", a[1], "float", a[2], "float", d, "float", d, "float", a[3], "float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "ptr", p)
        DllCall("gdiplus\GdipFillPath", "ptr", this.gr, "ptr", this.Brush(c), "ptr", p), DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    ; a box that fades from color a to color b, across (dir 0) or down (dir 1)
    Fade(x, y, w, h, a, b, dir := 0) {
        q := Buffer(16), NumPut("float", x - 0.5, "float", y - 0.5, "float", w + 1, "float", h + 1, q)
        DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", q, "uint", a, "uint", b, "int", dir, "int", 3, "ptr*", &br := 0)
        DllCall("gdiplus\GdipFillRectangle", "ptr", this.gr, "ptr", br, "float", x, "float", y, "float", w, "float", h)
        DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
    }
    ; font: 1 = plain, 2 = bold, 3 = narrow bold.  side: 0 left, 1 middle, 2 right
    Text(s, x, y, w, size, c, font := 1, side := 0) {
        static fonts := Map(), ways := Map()
        id := font "/" size
        if !fonts.Has(id)
            DllCall("gdiplus\GdipCreateFont", "ptr", Families[font], "float", size, "int", 0, "int", 2, "ptr*", &f := 0), fonts[id] := f
        if !ways.Has(side) {
            DllCall("gdiplus\GdipCreateStringFormat", "int", 0x1000, "int", 0, "ptr*", &o := 0)
            DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", o, "int", side), DllCall("gdiplus\GdipSetStringFormatTrimming", "ptr", o, "int", 3), ways[side] := o
        }
        q := Buffer(16), NumPut("float", x - (side = 0 ? size * 0.16 : 0), "float", y, "float", w + size * 0.3, "float", size * 1.5, q)
        DllCall("gdiplus\GdipDrawString", "ptr", this.gr, "wstr", String(s), "int", -1, "ptr", fonts[id], "ptr", q, "ptr", ways[side], "ptr", this.Brush(c))
    }
    Wide(s, size, font := 1) {
        DllCall("gdiplus\GdipCreateFont", "ptr", Families[font], "float", size, "int", 0, "int", 2, "ptr*", &f := 0)
        q := Buffer(16, 0), out := Buffer(16, 0), NumPut("float", 2000, "float", 200, q, 8)
        DllCall("gdiplus\GdipMeasureString", "ptr", this.gr, "wstr", String(s), "int", -1, "ptr", f, "ptr", q, "ptr", 0, "ptr", out, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipDeleteFont", "ptr", f)
        return NumGet(out, 8, "float") - size * 0.3
    }
    ; a longer text, on as many lines as it needs. Returns where the next thing can stand
    Para(s, x, y, w, size, c, font := 1, gap := 0) {
        line := "", gap := gap ? gap : size * 1.4
        for word in StrSplit(s, " ") {
            more := line = "" ? word : line " " word
            if (line != "" && this.Wide(more, size, font) > w)
                this.Text(line, x, y, w + 20, size, c, font), y += gap, line := word
            else
                line := more
        }
        this.Text(line, x, y, w + 20, size, c, font)
        return y + gap
    }
    ; a check mark in a box of this size
    Check(x, y, size, c) {
        p := Buffer(48), i := 0
        for v in [0.16, 0.50, 0.28, 0.38, 0.43, 0.54, 0.74, 0.20, 0.86, 0.32, 0.43, 0.78]
            NumPut("float", (i & 1 ? y : x) + v * size, p, i * 4), i++
        DllCall("gdiplus\GdipFillPolygon", "ptr", this.gr, "ptr", this.Brush(c), "ptr", p, "int", 6, "int", 0)
    }
    Picture(g, x, y, w, h) {
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", g.w, "int", g.h, "int", g.stride, "int", 0x22009, "ptr", g.ptr, "ptr*", &img := 0)
        DllCall("gdiplus\GdipDrawImageRect", "ptr", this.gr, "ptr", img, "float", x, "float", y, "float", w, "float", h)
        DllCall("gdiplus\GdipDisposeImage", "ptr", img)
    }
    ; a small triangle that points up (size below 0) or down
    Arrow(x, y, size, c) {
        p := Buffer(24), NumPut("float", x - Abs(size), "float", y - size / 2, "float", x + Abs(size), "float", y - size / 2, "float", x, "float", y + size / 2, p)
        DllCall("gdiplus\GdipFillPolygon", "ptr", this.gr, "ptr", this.Brush(c), "ptr", p, "int", 3, "int", 0)
    }
    ; The game's power bar: black sides, white fill, green cap.  f from 0 to 1, or -1 for empty
    PowerBar(x, y, w, h, f, side := 2) {
        if (f < 0 && w < 30) {
            this.Box(x, y, w, h, Ink.dock)
            return this.Box(x, y, w, Max(3, h * 0.066), 0x605DA148)
        }
        this.Box(x, y, w, h, 0xFF000000)
        ix := x + side, wide := w - side * 2, cap := Max(4, h * 0.066)
        this.Box(ix, y, wide, h, 0xFF0D1526)
        if (f > 0) {
            fill := Max(2, h * Min(1, f))
            this.Fade(ix, y + h - fill, wide, fill, 0xFFB0B0A8, 0xFFFFFEF3)
        }
        this.Fade(x, y, w, cap, 0xFF5DA148, f >= 0.94 ? 0x907CCB62 : 0x305DA148, 1)
    }
    Show(dc, x := 0, y := 0) {
        DllCall("gdiplus\GdipFlush", "ptr", this.gr, "int", 1)
        DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", this.w, "int", this.h, "ptr", this.g.dc, "int", 0, "int", 0, "uint", 0xCC0020)
    }
}

; The font (Barlow, SIL Open Font License, renamed) is packed into the exe. Without
; it, Windows fonts are used.
LoadFonts() {
    global Families := []
    DllCall("gdiplus\GdipNewPrivateFontCollection", "ptr*", &pack := 0)
    for id in [101, 102, 103] {
        try {
            if !(res := DllCall("FindResource", "ptr", 0, "ptr", id, "ptr", 10, "ptr"))
                break
            size := DllCall("SizeofResource", "ptr", 0, "ptr", res, "uint")
            data := DllCall("LockResource", "ptr", DllCall("LoadResource", "ptr", 0, "ptr", res, "ptr"), "ptr")
            DllCall("gdiplus\GdipPrivateAddMemoryFont", "ptr", pack, "ptr", data, "int", size)
        }
    }
    for names in [["Fischfont", "Segoe UI"], ["Fischfont Bold", "Segoe UI Semibold", "Segoe UI"], ["Fischfont Narrow", "Bahnschrift SemiBold Condensed", "Segoe UI Semibold", "Segoe UI"]] {
        fam := 0
        for i, n in names
            if (!DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", n, "ptr", i = 1 ? pack : 0, "ptr*", &fam) && fam)
                break
        if !fam
            DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "ptr*", &fam)
        Families.Push(fam)
    }
}

; ---------------------------------------------------------------- the pages ---
DrawWindow() {
    was := Critical(1000)                   ; a click must not start a second drawing halfway
    d := Ui.pic, Ui.zones := [], Ui.dirty := false
    d.Clear(Ink.water), Ui.right := 0
    ; the pages
    d.Box(0, 0, Ui.side, Ui.h, Ink.dock)
    d.Text("Fisch Macro", 22, 17, 116, 21, Ink.snow, 3)
    y := 58
    for name in ["Fishing", "Harpoon", "Spear", "Appraise", "Enchant", "", "Fish", "Rod", "Bait", "Items", "Swap rods", "", "Way back", "Alerts", "Phone", "Settings", "Log"] {
        if (name = "") {
            y += 9
            continue
        }
        on := Ui.page = name, id := "tab" name
        if (on || Ui.over = id)
            d.Box(0, y, Ui.side, 28, on ? Ink.water : Ink.field)
        if on
            d.Box(0, y, 4, 28, Ink.cap)
        d.Text(name, 22, y + 4, 116, 15, on || Ui.over = id ? Ink.snow : Ink.fog, 2)
        Zone(id, 0, y, Ui.side, 28, ((n, *) => OpenPage(n)).Bind(name))
        y += 29
    }
    Button(d, "tabout", 12, 534, Ui.side - 24, 50, "Tab out", (*) => OpenPage("Tab out"), "")
    d.Shift(Ui.side, 0), Ui.right := Ui.side
    d.Text(Ui.page, 28, 14, 400, 24, Ink.snow, 3)
    for b in [["min", 818, "–", (*) => TabIn.on ? TabIn.Tuck() : Ui.g.Minimize()], ["close", 856, "×", (*) => TabIn.on ? TabIn.Tuck() : ExitApp()]] {
        if (Ui.over = b[1])
            d.Box(b[2], 12, 32, 32, b[1] = "close" ? 0xFFB5473C : Ink.field, 5)
        d.Text(b[3], b[2], 16, 32, 18, Ink.snow, 1, 1)
        Zone(b[1], b[2], 12, 32, 32, b[4])
    }
    d.Box(0, 56, 900, 1, Ink.rope)
    Page%Ui.page = "Way back" ? "Way" : Ui.page = "Tab out" ? "Tab" : Ui.page = "Swap rods" ? "Swap" : Ui.page%(d)
    DrawFooter(d)
    d.Shift(-Ui.side, 0)
    ; show it
    if (dc := DllCall("GetDC", "ptr", Ui.g.Hwnd, "ptr")) {
        d.Show(dc)
        DllCall("ReleaseDC", "ptr", Ui.g.Hwnd, "ptr", dc)
    }
    Critical was
}
Zone(id, x, y, w, h, fn) => Ui.zones.Push({id: id, x: x + Ui.right, y: y, w: w, h: h, fn: fn})
Button(d, id, x, y, w, h, text, fn, look := "") {
    over := Ui.over = id
    fill := look = "main" ? (over ? Ink.lit : Ink.lantern) : (over ? Ink.hot : Ink.field)
    d.Box(x, y, w, h, fill, 6)
    d.Text(text, x, y + h / 2 - 11, w, 15, look = "main" ? Ink.dark : Ink.snow, 2, 1)
    Zone(id, x, y, w, h, fn)
}
OpenPage(name) {
    EndTyping(true)
    Ui.page := name, Ui.scroll := 0
    if (name = "Rod")
        FillRodPick()
    if (name = "Appraise")
        Ui.rolls := {top: 0, first: Roll.Wanted()}
    DrawWindow()
}
DrawFooter(d) {
    d.Box(0, 518, 900, 82, Ink.dock)
    s := Slot.now ? Slot.now.state : State, run := s = "run"
    Button(d, "start", 28, 534, 220, 50, Slot.Other() ? "Switch to " JobName(JobHere()) : run ? StrTitle(JobName(Slot.now ? Slot.now.job : "")) : s = "paused" ? "Resume  (F1)" : "Start " JobName(JobHere()) "  (F1)", (*) => Slot.Other() ? Slot.Switch_() : StartMacro(), run && !Slot.Other() ? "" : "main")
    Button(d, "pause", 260, 534, 130, 50, "Pause  (F2)", (*) => PauseMacro())
    Button(d, "stop", 402, 534, 130, 50, "Stop  (F3)", (*) => StopMacro("Stopped"))
    if (r := Slot.now) && r.w && A_TickCount - Slot.saidAt > 8000 {
        ; what the game in the other window is up to
        if (StrLen(r.text) > 42 || r.more = "")
            FootText(d, r.text, Ink.snow)
        else
            d.Text(r.text, 550, 538, 322, 15, Ink.snow, 1, 2)
        if (r.more != "" && StrLen(r.text) <= 42)
            d.Text(r.more, 550, 560, 322, 14, Ink.fog, 1, 2)
        return
    }
    FootText(d, Ui.page = "Fishing" ? "" : Status, A_TickCount - Slot.saidAt < 8000 ? Ink.snow : Ink.fog)
}

PageFishing(d) {
    ; the last cast, on the game's own bar
    last := CastLog.Length ? CastLog[CastLog.Length] : -1
    d.PowerBar(86, 88, 44, 310, last / 100, 4)
    d.Text(last < 0 ? "–" : last "%", 28, 404, 160, 44, last >= 94 ? Ink.cap : Ink.snow, 3, 1)
    d.Text(last < 0 ? "No casts yet" : last >= 93 ? "Perfect" : CastOff < 0 ? "Let go too early" : "Let go too late", 18, 462, 180, 14, Ink.fog, 1, 1)

    x := 236, run := RunSeconds()
    d.Text(Slot.now && Slot.now.w ? Slot.now.text : Status, x, 78, 630, 36, Ink.snow, 3)
    d.Text(Slot.now && Slot.now.w ? "In the Tab out window" (Slot.now.more != "" ? ": " Slot.now.more : "") : State = "stopped" ? (run ? "Ran for " Clock(run) : "Open Fisch, hold your rod, then press Start") : "Running for " Clock(run), x, 130, 630, 15, Ink.fog)
    if (State != "stopped" && PresentText() != "")
        d.Text(PresentText(), 660, 130, 204, 15, Ink.fog, 1, 2)

    d.Text("Last casts", x, 168, 200, 15, Ink.snow, 2)
    if Stats.casts
        d.Text(Stats.green " of " Stats.casts - Stats.unseen " Perfect", 660, 168, 204, 15, Ink.fog, 1, 2)
    first := Max(0, CastLog.Length - 26)
    loop 26 {
        i := first + A_Index
        d.PowerBar(x + (A_Index - 1) * 24.3, 194, 15, 54, i <= CastLog.Length ? CastLog[i] / 100 : -1, 1.5)
    }
    done := Stats.caught + Stats.unsure, xp := PerHour(Stats.xp), cash := PerHour(Stats.money), rate := PerHour(done)
    for s in [["XP per hour", Stats.xp && xp != "" ? Short(xp) : "–", 138], ["Money per hour", Stats.money && cash != "" ? "C$" Short(cash) : "–", 164], ["Fish per hour", rate != "" ? Round(rate) : "–", 112], ["Caught", done, 82]
        , [Stats.level = Stats.level0 ? "Level" : "Level since you started", Stats.level = "" ? "–" : LevelText(), 150]] {
        sx := A_Index = 1 ? x : sx + wide, wide := s[3]
        d.Text(s[2], sx, 266, wide, 34, A_Index < 3 ? Ink.lantern : Ink.snow, 3)
        d.Text(s[1], sx, 308, wide, 14, Ink.fog)
    }
    if (Stats.xp || Stats.money)
        d.Text("So far: " Commas(Stats.xp) " XP and about C$" Commas(Stats.money) (Stats.best != "" ? ".  Best: " Stats.best ", C$" Short(Stats.bestWorth) : ""), x, 344, 636, 14, Ink.snow)
    else
        d.Text("XP is read from the game. Money is what your fish should sell for.", x, 344, 636, 14, Ink.fog)
    ; the rod in your hand
    d.Box(x, 388, 636, 100, Ink.dock, 6)
    if IsObject(RodPic)
        d.Picture(RodPic, x + 14, 402, 72, 72)
    else
        d.Box(x + 14, 402, 72, 72, Ink.field, 4)
    if (Rod.name != "") {
        d.Text(Rod.name, x + 104, 402, 400, 21, Ink.snow, 2)
        d.Text((Rod.enchant = "" ? "No enchant" : Rod.enchant " enchant") ".  Reel bar " Round(Rod.width * 100) "% wide." (Rod.casts > 4 ? "  " Round(Rod.green / Rod.casts * 100) "% of casts Perfect." : "")
            , x + 104, 434, 420, 14, Ink.fog)
    } else {
        d.Text(RodPic ? "Which rod is this?" : "Your rod shows up here", x + 104, 402, 400, 21, Ink.snow, 2)
        d.Text(RodPic ? "The name couldn't be read. Pick it once and it's remembered." : "It's read from your hotbar when you press Start.", x + 104, 434, 424, 14, Ink.fog)
    }
    Button(d, "rodpage", x + 530, 420, 90, 36, RodPic && Rod.name = "" ? "Pick it" : "Details", (*) => OpenPage("Rod"))
}

PageRod(d) {
    d.Text(Rod.name = "" ? "No rod yet" : Rod.name, 28, 80, 420, 30, Ink.snow, 3)
    d.Text(Rod.name = "" ? "Press Start while holding your rod" : Rod.enchant = "" ? "No enchant" : Rod.enchant " enchant", 28, 120, 420, 15, Ink.fog)
    if IsObject(RodPic)
        d.Picture(RodPic, 28, 160, 150, 150)
    else
        d.Box(28, 160, 150, 150, Ink.dock, 6)
    if (Rod.name != "") {
        rows := [["Control", (Rod.control > 0 ? "+" : "") Round(Rod.control, 2)], ["Reel bar", Round(Rod.width * 100, 1) "% wide"], ["Perfect casts", Rod.casts ? Rod.green " of " Rod.casts : "–"]
            , ["Caught", Rod.caught], ["Got away", Rod.lost]]
        for r in rows {
            y := 160 + (A_Index - 1) * 31
            d.Text(r[1], 200, y, 110, 15, Ink.fog), d.Text(r[2], 310, y, 130, 15, Ink.snow, 2)
        }
    }
    d.Text("Not right? Pick it yourself", 484, 80, 340, 17, Ink.snow, 2)
    PickList(d, Ui.rods, 116, "rod")
    PickList(d, Ui.enchants, 116, "enchant")
    Button(d, "saverod", 484, 424, 168, 40, "Remember this rod", (*) => PickRod())
    d.Text(RodPic ? "Next time it knows this rod by its picture." : "Press Start once first, so it has a picture.", 484, 474, 390, 14, Ink.fog)

    d.Text("Rods it has used", 28, 350, 300, 17, Ink.snow, 2)
    y := 382, n := 0
    for s in StrSplit(IniNames(), "`n") {
        if (SubStr(s, 1, 4) != "Rod " || s = "Rod pictures" || ++n > 4)
            continue
        casts := Number(IniRead(IniFile, s, "casts", 0)), green := Number(IniRead(IniFile, s, "green", 0))
        d.Text(SubStr(s, 5), 28, y, 270, 15, Ink.snow)
        d.Text(IniRead(IniFile, s, "caught", 0) " caught" (casts ? ", " Round(green / casts * 100) "% Perfect" : ""), 300, y, 180, 15, Ink.fog)
        y += 28
    }
    if !n
        d.Text("None yet. Each rod gets its own numbers here.", 28, y, 420, 15, Ink.fog)
}
IniNames() {
    try return IniRead(IniFile)
    return ""
}
; a list to choose from: 11 rows, turn the wheel for more
PickList(d, l, y, id) {
    rows := 11, tall := 26
    l.y := y, l.h := rows * tall + 8, l.top := Max(0, Min(l.names.Length - rows, Round(l.top)))
    d.Box(l.x, y, l.w, l.h, Ink.dock, 6)
    loop rows {
        i := l.top + A_Index, ry := y + 4 + (A_Index - 1) * tall, z := id i
        if (i > l.names.Length)
            break
        if (i = l.pick)
            d.Box(l.x + 4, ry, l.w - 18, tall, Ink.cap, 4)
        else if (Ui.over = z)
            d.Box(l.x + 4, ry, l.w - 18, tall, Ink.field, 4)
        d.Text(l.names[i], l.x + 13, ry + 4, l.w - 34, 14, i = l.pick ? Ink.dark : Ink.snow, i = l.pick ? 2 : 1)
        Zone(z, l.x + 4, ry, l.w - 18, tall, l.HasProp("act") ? ((a, b, *) => (a.act)(a.names[b])).Bind(l, i) : ((a, b, *) => a.pick := b).Bind(l, i))
    }
    bar := Max(24, (l.h - 8) * rows / l.names.Length)
    d.Box(l.x + l.w - 9, y + 4 + (l.h - 8 - bar) * l.top / Max(1, l.names.Length - rows), 4, bar, Ink.hot, 2)
}
FillRodPick() {
    Ui.rods.pick := 0, Ui.enchants.pick := 1
    for i, n in Ui.rods.names
        if (n = Rod.name)
            Ui.rods.pick := i
    for i, n in Ui.enchants.names
        if (n = Rod.enchant)
            Ui.enchants.pick := i
    for l in [Ui.rods, Ui.enchants]
        l.top := l.pick - 4
}
PickRod() {
    global Rod
    if !Ui.rods.pick
        return
    name := Ui.rods.names[Ui.rods.pick], e := Ui.enchants.pick > 1 ? Ui.enchants.names[Ui.enchants.pick] : "", p := Rod.print
    SaveRod()
    Rod := NewRod(name, e), Rod.print := p
    if (p != "") {
        ; forget what this picture meant before
        for line in StrSplit(IniSection("Rod pictures"), "`n")
            if (kv := StrSplit(line, "=", , 2)).Length = 2 && PrintGap(p, Trim(kv[2])) < 0.22
                try IniDelete IniFile, "Rod pictures", kv[1]
        RememberRod(p, name, e)
    }
    SaveRod()
    AddLog("Rod: " RodTitle() " (picked by you)")
    DrawWindow()
}

PageBait(d) {
    y := 76, list := BaitList()
    Head(d, 28, &y, "When one runs out")
    SwitchRow(d, 28, &y, "Switch bait by itself", "When one is used up, it equips the next one", Cfg["BaitAuto"], (*) => PutSetting("BaitAuto", !Cfg["BaitAuto"]))
    d.Text("Your list, used from top to bottom", 28, 172, 380, 15, Ink.snow, 2)
    if !list.Length {
        d.Box(28, 204, 404, 74, Ink.dock, 6)
        d.Text("Nothing here yet. Click the baits you want to", 46, 219, 370, 14, Ink.fog), d.Text("use on the right, the best one first.", 46, 240, 370, 14, Ink.fog)
    }
    loop Min(9, list.Length) {
        i := A_Index, n := list[i], ry := 204 + (i - 1) * 33, used := Baits.out.Has(n), now := State != "stopped" && Baits.was = n && !used
        d.Box(28, ry, 404, 30, Ink.dock, 5)
        if now
            d.Box(28, ry, 4, 30, Ink.cap)
        d.Text(i, 40, ry + 6, 20, 14, Ink.fog, 2), d.Text(n, 62, ry + 6, 190, 14, used ? Ink.fog : Ink.snow, 2)
        d.Text(used ? "used up" : now ? "in use" (Stats.bait = "" ? "" : ", " Commas(Stats.bait) " left") : "", 200, ry + 7, 128, 13, used ? Ink.miss : Ink.cap, 1, 2)
        for b in [["up", 338, i > 1], ["down", 368, i < list.Length], ["x", 398, true]] {
            id := "bt" b[1] i
            if b[3] {
                if (Ui.over = id)
                    d.Box(b[2], ry + 2, 28, 26, Ink.hot, 4)
                if (b[1] = "x")
                    d.Text("×", b[2], ry + 3, 28, 17, Ink.snow, 1, 1)
                else
                    d.Arrow(b[2] + 14, ry + 15, b[1] = "up" ? -5 : 5, Ink.snow)
                Zone(id, b[2], ry + 2, 28, 26, ((k, w, *) => MoveBait(k, w)).Bind(i, b[1]))
            }
        }
    }
    if (list.Length > 9)
        d.Text("and " list.Length - 9 " more", 40, 204 + 9 * 33, 200, 13, Ink.fog)
    d.Text("All baits. Click one to add it", 484, 80, 340, 17, Ink.snow, 2)
    PickList(d, Ui.baits, 116, "bait")
    d.Text("Not on this list?", 484, 424, 130, 15, Ink.fog)
    d.Box(612, 417, 180, 32, Ui.over = "NewBaitv" ? Ink.hot : Ink.field, 5)
    if (Ui.typing != "NewBait")
        d.Text("Type its name", 624, 424, 160, 14, Ink.fog)
    Zone("NewBaitv", 612, 417, 180, 32, (*) => TypeIn("NewBait", 612, 417, 180))
    d.Text("The names have to be written like in the game.", 484, 462, 390, 13, Ink.fog)
}
MoveBait(i, way) {
    list := BaitList()
    if (i > list.Length)
        return
    n := list.RemoveAt(i)
    if (way != "x")
        list.InsertAt(Max(1, Min(list.Length + 1, way = "up" ? i - 1 : i + 1)), n)
    SaveBaits(list)
}
AddBait(name) {
    name := Trim(RegExReplace(name, "[|=\r\n]")), list := BaitList()
    if (name = "" || HasItem(list, name))
        return
    list.Push(name)
    SaveBaits(list)
}
SaveBaits(list) {
    text := ""
    for n in list
        text .= (text = "" ? "" : "|") n
    PutSetting("BaitList", text)
    ; a changed list starts from the top again
    global Baits
    was := Baits.was, left := Baits.left, Baits := NewBaits(), Baits.was := was, Baits.left := left
}
PageWay(d) {
    y := 76, way := WayHere(), place := Spot()
    Head(d, 28, &y, "After a disconnect")
    SwitchRow(d, 28, &y, "Rejoin by itself", "Presses Reconnect, or opens Fisch again", Cfg["Rejoin"], (*) => PutSetting("Rejoin", !Cfg["Rejoin"]))
    SwitchRow(d, 28, &y, "Then go back to my spot", "Needs the GPS item in your hotbar", Cfg["WayBack"], (*) => PutSetting("WayBack", !Cfg["WayBack"]))
    d.Text(Cfg["Server"] = "" ? "Joins a public server" : "Joins your private server", 28, y + 2, 230, 15, Ink.snow, 2)
    d.Text(Cfg["Server"] = "" ? "Copied the link of a private server? Paste it" : "Only its code is saved, on this PC", 28, y + 22, 290, 13, Ink.fog)
    if (Cfg["Server"] = "")
        Button(d, "srvadd", 338, y + 2, 94, 32, "Paste", (*) => PasteServer())
    else
        Button(d, "srvdel", 338, y + 2, 94, 32, "Remove", (*) => PutSetting("Server", ""))
    y += 54
    at := y, RowText(d, 28, &y, "Boat", "Its name in the list. Empty: your fastest one")
    d.Box(292, at + 1, 140, 32, Ui.over = "Boatv" ? Ink.hot : Ink.field, 5)
    if (Ui.typing != "Boat")
        d.Text(Cfg["Boat"] = "" ? "fastest" : Cfg["Boat"], 300, at + 7, 126, 14, Cfg["Boat"] = "" ? Ink.fog : Ink.snow, 2, 1)
    Zone("Boatv", 292, at + 1, 140, 32, ((a, *) => TypeIn("Boat", 292, a, 140)).Bind(at + 1))

    ; showing it the way
    d.Text(Teach.on ? "Watching you" : "Show it a way", 28, 334, 300, 19, Teach.on ? Ink.lantern : Ink.snow, 3)
    if Teach.on {
        d.Text(Teach.note (Teach.boat ? "  (in a boat)" : ""), 28, 366, 404, 15, Ink.snow, 2)
        d.Text(Teach.spots.Length " points so far" (Teach.ship = "" ? "" : ".  Boat: " Teach.ship), 28, 388, 404, 14, Ink.fog)
        Button(d, "teachend", 28, 420, 190, 40, "I'm there  (F6)", (*) => Teach.Stop(true), "main")
        Button(d, "teachno", 230, 420, 110, 40, "Cancel", (*) => Teach.Stop(false))
    } else {
        y := 362
        for t in ["Hold the GPS and press F6.", "Go to your spot like always, by boat, door, snow globe or whistle.", "Look at the water and press F6 again."]
            d.Text(A_Index, 28, y, 20, 15, Ink.lantern, 2), y := d.Para(t, 50, y, 382, 15, Ink.snow, 1, 19) + 6
        Button(d, "teach", 28, 462, 190, 38, way && way.own ? "Show it again  (F6)" : "Start showing  (F6)", (*) => Teach.Start())
        if (way && way.own)
            Button(d, "forget", 230, 462, 150, 38, "Forget this way", (*) => ForgetWay())
    }

    d.Text("Your spot", 484, 76, 300, 19, Ink.snow, 3)
    d.Text(Cfg["SpotName"] = "" ? (place ? "Somewhere without a name" : "Not known yet") : Cfg["SpotName"], 484, 104, 388, 26, place ? Ink.lantern : Ink.snow, 3)
    d.Text(place ? Me.Coords(place) ", looking " WayName(place.h) : "It's noted when you press Start with a GPS in your hotbar", 484, 140, 388, 14, Ink.fog)
    d.Text("How it gets back there", 484, 186, 388, 19, Ink.snow, 3)
    y := 216, plan := Route.Plan()
    for t in plan
        y := d.Para((plan.Length > 1 ? A_Index ".  " : "") t, 484, y, 388, 15, A_Index = 1 ? Ink.cap : Ink.snow, A_Index = 1 ? 2 : 1) + 4
    if !plan.Length
        y := d.Para(place ? "It doesn't know a way back to this place. A Magical Snow Globe in your hotbar helps, or you show it the way once." : "First it needs to know where you fish. Put a GPS in your hotbar (100 C$, by the pond in Moosewood) and press Start at your spot.", 484, y, 388, 15, Ink.lantern) + 4
    else if (plan.Length > 1)
        d.Text("It takes the quickest one. If that doesn't work, the next.", 484, y, 388, 13, Ink.fog), y += 20
    have := ""
    for name, t in Kit
        have .= (have = "" ? "" : ",  ") name " (" t.slot ")"
    d.Text("In your hotbar", 484, y += 12, 300, 15, Ink.snow, 2)
    y := d.Para(have = "" ? "It looks through your hotbar when you press Start." : have, 484, y + 22, 388, 14, Ink.fog) + 14
    if (place || way) {
        Button(d, "tryway", 484, y, 130, 40, "Try it now", (*) => TryWay(), plan.Length ? "main" : "")
        d.Text("It takes you there from where you are.", 628, y + 11, 250, 13, Ink.fog)
    }
}
ForgetWay() {
    for part in ["Ways", "Found ways", "Found walks"]
        try IniDelete IniFile, part, Cfg["SpotName"]
    try IniDelete IniFile, "Way ends", Cfg["SpotName"]
    AddLog("Forgot the way to " Cfg["SpotName"])
}
TryWay() {
    if (State != "stopped") {
        SetStatus("Stop the macro first")
        return
    }
    StartMacro()
    if (State = "run")
        Trip.due := true, Trip.noted := true
}
PasteServer() {
    c := ServerCode(A_Clipboard)
    if (c = "") {
        SetStatus("That's not the link of a private server")
        return
    }
    PutSetting("Server", c)
    AddLog("Private server saved")
}
PageSettings(d) {
    timed := Cfg["CastMode"] = "Timed", nav := Cfg["ShakeMode"] = "Navigation"
    y := 76
    Head(d, 28, &y, "Casting")
    SegRow(d, 28, &y, "Let go", timed ? "After a fixed time" : "On the green cap, every cast", "CastMode", ["Green", "Timed"], ["Perfect", "Timed"])
    if timed
        NumRow(d, 28, &y, "Hold for", "Milliseconds", "CastHold", 50)
    else
        NumRow(d, 28, &y, "Let go early by", "Milliseconds. It tunes this by itself", "LetGoTime", 5)
    NumRow(d, 28, &y, "Wait before the next cast", "Milliseconds. 0 is as soon as possible", "AfterReel", 100)
    y += 10
    Head(d, 28, &y, "Shaking")
    SegRow(d, 28, &y, "Shake by", nav ? "Presses the UI navigation keys" : "Clicks the button it sees", "ShakeMode", ["Clicking", "Keys"], ["Click", "Navigation"])
    if nav {
        KeyRow(d, 28, &y, "UI navigation key", "Same as in your Roblox settings", "NavKey")
    } else
        NumRow(d, 28, &y, "Recast if nothing bites", "Seconds. Sooner if fish usually bite faster", "ShakeTimeout", 5)

    y := 76
    Head(d, 468, &y, "Reeling")
    ColorRow(d, 468, &y)
    SwitchRow(d, 468, &y, "Parry", "For the Oppressor. Right click at the right moment", Cfg["Parry"], (*) => PutSetting("Parry", !Cfg["Parry"]))
    SwitchRow(d, 468, &y, "Show what it sees", "Numbers next to the reel bar (F4)", ShowSight, (*) => ToggleSight())
    y += 10
    Head(d, 468, &y, "General")
    KeyRow(d, 468, &y, "Rod slot", "The hotbar number your rod is in", "RodSlot")
    NumRow(d, 468, &y, "Stop after", "Minutes. 0 keeps going", "StopMinutes", 30)
    SwitchRow(d, 468, &y, "On-screen box", "Small status box at the bottom left of the game", Cfg["ShowHud"], (*) => PutSetting("ShowHud", !Cfg["ShowHud"]))
}
PageItems(d) {
    y := 76, on := Cfg["Present"]
    Head(d, 28, &y, "Bottomless Present")
    SwitchRow(d, 28, &y, "Open it for me", "It's found in your hotbar by its name, in any slot", on, (*) => PutSetting("Present", !Cfg["Present"]))
    if on {
        left := PresentLeft()
        d.Text(left > 0 ? "Next try in " Clock(left) : "Next try is right before the next cast", 468, 108, 260, 15, Ink.lantern, 2)
        d.Text("If the game says to wait, it tries again one", 468, 128, 300, 13, Ink.fog), d.Text("minute after that time.", 468, 145, 300, 13, Ink.fog)
        Button(d, "trynow", 782, 109, 90, 32, "Try now", (*) => PutSetting("PresentAt", ""))
    }
    d.Box(28, 176, 844, 1, Ink.rope)
    d.Text("Between casts it can also switch to an item, click once, then go back to your rod. Good for totems.", 28, 194, 800, 15, Ink.fog)
    loop 2 {
        i := A_Index, x := i = 1 ? 28 : 468, y := 238
        Head(d, x, &y, i = 1 ? "First item" : "Second item")
        SwitchRow(d, x, &y, i = 1 ? "Use it" : "Use this one", "The first time is right after you start", Cfg["Item" i "On"], ((n, *) => PutSetting("Item" n "On", !Cfg["Item" n "On"])).Bind(i))
        KeyRow(d, x, &y, "Hotbar slot", "A number from 1 to 9", "Item" i "Key")
        NumRow(d, x, &y, "Every", "Minutes", "Item" i "Min", 5)
    }
}
PageAlerts(d) {
    y := 76, linked := Cfg["Webhook"] != ""
    Head(d, 28, &y, "Discord")
    if linked {
        d.Box(28, 113, 10, 10, Ink.cap, 5)
        d.Text("Connected to your webhook", 46, 108, 300, 15, Ink.snow, 2)
        Button(d, "hooktest", 28, 140, 130, 36, "Send a test", (*) => TestWebhook(), "main")
        Button(d, "hookbye", 170, 140, 130, 36, "Remove link", (*) => ForgetWebhook())
    } else {
        d.Text("In Discord: channel settings, Integrations, Webhooks,", 28, 106, 400, 14, Ink.fog), d.Text("New Webhook, Copy Webhook URL. Then press this:", 28, 124, 400, 14, Ink.fog)
        Button(d, "hookpaste", 28, 152, 130, 36, "Paste link", (*) => PasteWebhook(), "main")
    }
    d.Text(Discord.said, 28, linked ? 186 : 198, 404, 14, InStr(Discord.said, "Couldn't") || InStr(Discord.said, "not a") || InStr(Discord.said, "doesn't") ? Ink.miss : Ink.fog)
    y := 234
    SwitchRow(d, 28, &y, "Hourly report", "XP, levels, coins, and how many of every fish", Cfg["TellHour"], (*) => PutSetting("TellHour", !Cfg["TellHour"]))
    SwitchRow(d, 28, &y, "Disconnects", "Also when Roblox closes or the macro stops itself", Cfg["TellGone"], (*) => PutSetting("TellGone", !Cfg["TellGone"]))
    SwitchRow(d, 28, &y, "Picture with rare catches", "Only the part with the fish, not the chat", Cfg["TellPicture"], (*) => PutSetting("TellPicture", !Cfg["TellPicture"]))
    d.Text("Anyone with your webhook link can post in that channel. It's saved in", 28, 420, 420, 13, Ink.fog), d.Text("FischMacro.ini, so don't share that file.", 28, 437, 420, 13, Ink.fog)

    y := 76
    Head(d, 468, &y, "Rare catches")
    SwitchRow(d, 468, &y, "Tell me", "When one of these two is true", Cfg["TellRare"], (*) => PutSetting("TellRare", !Cfg["TellRare"]))
    NumRow(d, 468, &y, "Rarer than 1 in", "The chance the game shows after the weight", "RareOne", 100)
    NumRow(d, 468, &y, "Or worth at least", "C$, for fish with a known price", "RareWorth", 1000)
    y += 14
    Head(d, 468, &y, "Bait")
    SwitchRow(d, 468, &y, "Low bait", BaitList().Length && Cfg["BaitAuto"] ? "For the last bait on your list" : "Also when you run out", Cfg["TellBait"], (*) => PutSetting("TellBait", !Cfg["TellBait"]))
    NumRow(d, 468, &y, "Low means under", Stats.bait = "" ? "Your bait is read from the screen" : "You have " Commas(Stats.bait) " now", "BaitLow", 25)
}
PageLog(d) {
    d.Text("Every cast and catch, the newest first.", 28, 84, 500, 15, Ink.fog)
    Button(d, "folder", 672, 74, 200, 36, "Open the problems folder", (*) => OpenFolder())
    y := 128, show := 14
    Ui.scroll := Max(0, Min(Ui.scroll, LogLines.Length - show))
    if !LogLines.Length
        d.Text("Nothing yet. Every cast and catch is listed here.", 28, y, 500, 15, Ink.fog)
    loop Min(show, LogLines.Length - Ui.scroll) {
        l := LogLines[A_Index + Ui.scroll]
        dot := InStr(l.text, "C$") || InStr(l.text, "Opened the") || InStr(l.text, "Level up") ? Ink.lantern : InStr(l.text, "on the green") || InStr(l.text, "Perfect") || InStr(l.text, "Caught") ? Ink.cap : InStr(l.text, "too early") || InStr(l.text, "too late") || InStr(l.text, "got away") ? Ink.miss : Ink.rope
        d.Box(28, y + 6, 8, 8, dot, 4)
        d.Text(l.time, 50, y, 80, 15, Ink.fog), d.Text(l.text, 130, y, 730, 15, Ink.snow)
        y += 27
    }
}
OpenFolder() {
    try DirCreate A_ScriptDir "\problems"
    try Run A_ScriptDir "\problems"
}

; ================================================================= every fish ====
; The list behind the Fish page. The names and prices are also what the reader of the
; catch messages compares with.
class Book {
    static all := 0, names := 0, lists := 0
    static Load() {
        this.lists := [], this.all := [], this.names := Map(), this.names.CaseSense := "Off"
        for part in StrSplit(BookLists(), "/")
            this.lists.Push(StrSplit(part, "|"))
        for part in StrSplit(BookText(), "|") {
            v := StrSplit(part, ";"), c := v[2]
            f := {name: v[1], rare: this.lists[1][this.Num(SubStr(c, 1, 1)) + 1], place: this.lists[2][this.Num(SubStr(c, 2, 2)) + 1], bait: this.lists[3][this.Num(SubStr(c, 4, 2)) + 1]
                , sky: this.lists[4][this.Num(SubStr(c, 6, 1)) + 1], time: SubStr(c, 7, 1) = "D" ? "Day" : SubStr(c, 7, 1) = "N" ? "Night" : "", season: this.lists[5][this.Num(SubStr(c, 8, 1)) + 1]
                , radar: v.Length > 2 ? v[3] : "", price: v.Length > 3 && v[4] != "" ? Number(v[4]) : 0, kg: v.Length > 4 && v[5] != "" ? Number(v[5]) : 0, sum: v.Length > 5 && v[6] != "" ? Number(v[6]) : 0}
            if !f.sum
                f.sum := f.price * f.kg
            f.key := StrLower(f.name " " f.place " " f.bait " " f.rare)
            this.all.Push(f), this.names[f.name] := f
        }
        for v in [["Holiday Relic", 238.1, 21], ["Ribboned Relic", 714.29, 21]]
            if this.names.Has(v[1])
                f := this.names[v[1]], f.price := v[2], f.kg := v[3], f.sum := v[2] * v[3]
    }
    ; 0-9, a-z, A-Z are 0 to 61
    static Num(s) {
        n := 0
        loop parse s
            c := Ord(A_LoopField), n := n * 62 + (c < 58 ? c - 48 : c > 96 ? c - 87 : c - 29)
        return n
    }
    static List() {
        if !this.all
            this.Load()
        return this.all
    }
    static Get(name) {
        this.List()
        return this.names.Has(name) ? this.names[name] : 0
    }
    ; every fish with all these words in its name, place, bait or rarity
    static Find(text, place := "") {
        words := [], out := []
        for w in StrSplit(Trim(RegExReplace(StrLower(text), "\s+", " ")), " ")
            if (w != "")
                words.Push(w)
        for f in this.List() {
            if (place != "" && !InStr(f.place, place) && !(InStr(f.place, "Fischmas 3 areas") && this.Fischmas(place)))
                continue
            for w in words
                if !InStr(f.key, w)
                    continue 2
            out.Push(f)
        }
        return out
    }
    ; the places of this winter's event share most of their fish
    static Fischmas(place) => RegExMatch(place, "North Pole|Gingerbread Town|Tinsel Timberlands|Northstar Castle|Winter Village")
    static order := ["Trash", "Common", "Uncommon", "Unusual", "Rare", "Legendary", "Mythic", "Exotic", "Secret", "Divine Secret", "Apex", "Relic", "Fragment", "Gemstone", "Seed", "Special", "Limited"]
    static Rank(rare) => HasItem(this.order, rare)
    ; the color of its rarity in the game, more or less
    static Tint(rare) {
        static c := Map("Trash", 0xFF8F8F8F, "Common", 0xFF8EBBBF, "Uncommon", 0xFFA1FFA9, "Unusual", 0xFFC087C6, "Rare", 0xFF8A7FE0, "Legendary", 0xFFF0B56D, "Mythic", 0xFFFF3E78, "Exotic", 0xFFFFFFFF, "Secret", 0xFF00FFAA
            , "Divine Secret", 0xFFFFE066, "Apex", 0xFFFF5A2D, "Relic", 0xFF8EE8FF, "Fragment", 0xFFB6F26B, "Gemstone", 0xFF6FD6FF, "Seed", 0xFF9BD55A, "Special", 0xFFFF9BE0, "Limited", 0xFFFFB84D)
        return c.Has(rare) ? c[rare] : 0xFF9DB0CF
    }
}

; The page with every fish: a search box, a list, and everything about the chosen one
PageFish(d) {
    u := Ui.fish, spot := Cfg["SpotName"]
    d.Box(28, 72, 262, 34, Ui.over = "fishfind" ? Ink.hot : Ink.field, 5)
    if (Ui.typing != "FishFind")
        d.Text(u.find = "" ? "Search a name, place or bait" : u.find, 40, 80, 220, 15, u.find = "" ? Ink.fog : Ink.snow, u.find = "" ? 1 : 2)
    Zone("fishfind", 28, 72, 262, 34, (*) => TypeIn("FishFind", 28, 73, 262))
    if (u.find != "" && Ui.typing != "FishFind") {
        d.Text("×", 262, 76, 24, 18, Ui.over = "fishclear" ? Ink.snow : Ink.fog, 1, 1)
        Zone("fishclear", 260, 72, 30, 34, (*) => (u.find := "", u.top := 0))
    }
    ; only what lives where you fish
    Button(d, "fishhere", 298, 72, 134, 34, u.here ? "Show all places" : "Only at my spot", (*) => (u.here := !u.here, u.top := 0), u.here ? "main" : "")
    id := u.find "/" (u.here ? spot : "") "/" u.here "/" u.sort
    if (id != u.id) {
        u.id := id, u.list := u.here && spot = "" ? [] : Book.Find(u.find, u.here ? spot : "")
        if (u.sort != "name")
            SortFish(u.list, u.sort)
        if (u.list.Length && !(u.pick && HasItem(u.list, u.pick)))
            u.pick := u.list[1]
    }
    ; the list. Its titles sort it
    for t in [["name", "Name", 48, 60, 0], ["place", "Where", 208, 60, 0], ["sum", "Usually worth", 316, 100, 2]] {
        on := u.sort = t[1], sid := "sort" t[1]
        d.Text(t[2], t[3], 116, t[4], 13, on ? Ink.lantern : Ui.over = sid ? Ink.snow : Ink.fog, 2, t[5])
        Zone(sid, t[3] - 6, 110, t[4] + 12, 24, ((k, *) => (u.sort := k, u.top := 0)).Bind(t[1]))
    }
    rows := 13, tall := 26, y := 136, n := u.list.Length
    u.top := Max(0, Min(n - rows, Round(u.top)))
    d.Box(28, y, 404, rows * tall + 8, Ink.dock, 6)
    if !n {
        d.Text(u.here && spot = "" ? "It doesn't know your spot yet." : u.here ? "No fish of this list lives only at " spot "." : "No fish with these words.", 46, y + 16, 370, 15, Ink.snow)
        d.Text(u.here && spot = "" ? "It's noted when you press Start with a GPS in your hotbar." : "Try fewer letters, or show all places.", 46, y + 38, 370, 14, Ink.fog)
    }
    loop Min(rows, n - u.top) {
        f := u.list[u.top + A_Index], ry := y + 4 + (A_Index - 1) * tall, on := f = u.pick, zid := "fish" (u.top + A_Index)
        if on
            d.Box(32, ry, 386, tall, Ink.cap, 4)
        else if (Ui.over = zid)
            d.Box(32, ry, 386, tall, Ink.field, 4)
        d.Box(39, ry + 9, 8, 8, on ? Ink.dark : Book.Tint(f.rare), 4)
        d.Text(f.name, 55, ry + 4, 150, 14, on ? Ink.dark : Ink.snow, on ? 2 : 1)
        d.Text(f.place, 208, ry + 5, 142, 13, on ? Ink.dark : Ink.fog)
        d.Text(f.sum ? "C$" Short(f.sum) : "", 352, ry + 5, 62, 13, on ? Ink.dark : Ink.snow, 1, 2)
        Zone(zid, 32, ry, 386, tall, ((a, *) => u.pick := a).Bind(f))
    }
    if (n > rows) {
        bar := Max(24, rows * tall * rows / n)
        d.Box(423, y + 4 + (rows * tall - bar) * u.top / (n - rows), 4, bar, Ink.hot, 2)
    }
    d.Text(Commas(n) (n = 1 ? " fish" : " fish") (u.here && spot != "" ? " at " spot : ""), 28, 492, 200, 13, Ink.fog)
    d.Text("From fischipedia.org, Dec 2026", 232, 492, 200, 13, Ink.fog, 1, 2)
    if !(f := u.pick)
        return
    ; the chosen fish
    y := 72, y := d.Para(f.name, 468, y, 404, 28, Ink.snow, 3, 34)
    d.Box(468, y + 9, 10, 10, Book.Tint(f.rare), 5)
    d.Text(f.rare (RegExMatch(f.place, "Fischmas|FischFright|Fischgiving|Fischfest|Valentides|Event|Easter|Anniversary|Merrylight|Countdown|Takeover") ? ", only during its event" : ""), 486, y + 4, 380, 15, Ink.fog)
    y += 38
    for r in [["Where", f.place], ["Radar spot", f.radar = "" ? "" : StrReplace(f.radar, ",", ", ")], ["Bait", f.bait = "" ? "Any" : f.bait], ["Weather", f.sky = "" ? "Any" : f.sky], ["Time", f.time = "" ? "Any" : f.time], ["Season", f.season = "" ? "Any" : f.season]
        , ["Worth", FishWorth(f)], ["You caught", Stats.fish.Has(f.name) ? Commas(Stats.fish[f.name]) " since you started" : ""]] {
        if (r[2] = "")
            continue
        d.Text(r[1], 468, y, 100, 15, Ink.fog)
        y := d.Para(r[2], 572, y, 300, 15, r[2] = "Any" ? Ink.fog : Ink.snow, r[2] = "Any" ? 1 : 2, 20) + 10
    }
    if (f.bait f.sky f.time f.season != "")
        d.Para("With the right bait, weather, time and season it bites more often.", 468, Max(y + 8, 440), 400, 13, Ink.fog, 1, 18)
    if (f.radar != "")
        Button(d, "fishspot", 468, 478, 190, 30, u.copied = f.name ? "Copied" : "Copy the coordinates", (*) => (A_Clipboard := StrReplace(f.radar, ",", ", "), u.copied := f.name))
    ; go for this one with the harpoon or the spear
    for b in [["Harpoon", "Gun", 98], ["Spear", "Spear", 98]] {
        on := Cfg[b[2] "Fish"] = f.name
        Button(d, "hunt" b[1], 668 + (A_Index - 1) * 106, 478, b[3], 30, b[1] " it", ((p, pre, n, *) => (PutSetting(pre "Fish", n), PutSetting(pre "Mode", "Auto"), OpenPage(p))).Bind(b[1], b[2], f.name), on ? "main" : "")
    }
}
FishWorth(f) {
    if f.sum
        return "C$ " Commas(f.sum) (f.kg ? " at its usual " (f.kg >= 100 ? Commas(f.kg) : Round(f.kg, 2) = Round(f.kg) ? Round(f.kg) : RTrim(Round(f.kg, 2), "0")) " kg" : "")
    return f.price ? "C$ " (f.price >= 100 ? Commas(f.price) : RTrim(RTrim(Round(f.price, 2), "0"), ".")) " per kg" : "Not known"
}
; by place or rarity: the names stay in order. By worth: the most first
SortFish(list, by) {
    text := ""
    for i, f in list
        text .= (by = "sum" ? Format("{:020.2f}", 1e15 - f.sum) : f.place " " Format("{:02}", Book.Rank(f.rare))) "`t" Format("{:05}", i) "`n"
    was := list.Clone(), list.Length := 0
    for line in StrSplit(Sort(RTrim(text, "`n")), "`n")
        list.Push(was[Integer(StrSplit(line, "`t")[2])])
}

; ------------------------------------------------------------ rows of settings
Head(d, x, &y, text) {
    d.Text(text, x, y, 300, 19, Ink.snow, 3)
    y += 32
}
RowText(d, x, &y, text, hint) {
    d.Text(text, x, y, 270, 15, Ink.snow, 2), d.Text(hint, x, y + 20, 292, 13, Ink.fog)
    y += 52
}
NumRow(d, x, &y, text, hint, key, step) {
    at := y - 0, bx := x + 288
    RowText(d, x, &y, text, hint)
    d.Box(bx, at + 1, 116, 32, Ink.field, 5)
    for b in [["-", bx, "–", -step], ["+", bx + 86, "+", step]] {
        id := key b[1]
        if (Ui.over = id)
            d.Box(b[2], at + 1, 30, 32, Ink.hot, 5)
        d.Text(b[3], b[2], at + 5, 30, 17, Ink.snow, 2, 1)
        Zone(id, b[2], at + 1, 30, 32, ((k, s, *) => PutSetting(k, Cfg[k] + s)).Bind(key, b[4]))
    }
    if (Ui.typing != key)
        d.Text(StrLen(Cfg[key]) > 6 ? Short(Cfg[key]) : Cfg[key], bx + 28, at + 6, 60, 15, Ink.snow, 2, 1)
    Zone(key "v", bx + 30, at + 1, 56, 32, ((k, a, b, *) => TypeIn(k, a, b, 56)).Bind(key, bx + 30, at + 1))
}
KeyRow(d, x, &y, text, hint, key) {
    at := y, bx := x + 348
    RowText(d, x, &y, text, hint)
    d.Box(bx, at + 1, 56, 32, Ui.over = key "v" ? Ink.hot : Ink.field, 5)
    if (Ui.typing != key)
        d.Text(Cfg[key], bx, at + 6, 56, 15, Ink.snow, 2, 1)
    Zone(key "v", bx, at + 1, 56, 32, ((k, a, b, *) => TypeIn(k, a, b, 56)).Bind(key, bx, at + 1))
}
SegRow(d, x, &y, text, hint, key, names, values) {
    at := y, w := 76, bx := x + 404 - w * names.Length
    RowText(d, x, &y, text, hint)
    d.Box(bx, at + 1, w * names.Length, 32, Ink.field, 5)
    for i, n in names {
        on := Cfg[key] = values[i], id := key i
        if on
            d.Box(bx + (i - 1) * w, at + 1, w, 32, Ink.cap, 5)
        d.Text(n, bx + (i - 1) * w, at + 7, w, 14, on ? Ink.dark : Ui.over = id ? Ink.snow : Ink.fog, 2, 1)
        Zone(id, bx + (i - 1) * w, at + 1, w, 32, ((k, v, *) => PutSetting(k, v)).Bind(key, values[i]))
    }
}
SwitchRow(d, x, &y, text, hint, on, fn) {
    at := y, bx := x + 352, id := "sw" text
    RowText(d, x, &y, text, hint)
    d.Box(bx, at + 3, 52, 28, on ? Ink.cap : Ui.over = id ? Ink.hot : Ink.field, 14)
    d.Box(on ? bx + 27 : bx + 3, at + 6, 22, 22, on ? Ink.dark : Ink.fog, 11)
    Zone(id, bx, at + 3, 52, 28, fn)
}
ColorRow(d, x, &y) {
    at := y
    RowText(d, x, &y, "Reel colors", "Only needed if your bar has special colors")
    for i, k in ["FishColor", "BarColor", "ArrowColor"]
        d.Box(x + 282 + (i - 1) * 19, at + 9, 15, 15, 0xFF000000 | Integer("0x" Cfg[k]), 3)
    Button(d, "pick", x + 344, at + 1, 60, 32, "Pick", (*) => OpenPicker())
}

; -------------------------------------------------------------- mouse and typing
OnPaint(w, l, m, hwnd) {
    if (hwnd != Ui.g.Hwnd)
        return
    ps := Buffer(80, 0), dc := DllCall("BeginPaint", "ptr", hwnd, "ptr", ps, "ptr")
    Ui.pic.Show(dc)
    DllCall("EndPaint", "ptr", hwnd, "ptr", ps)
    return 0
}
ZoneAt(l) {
    x := (l << 48 >> 48) / Ui.k, y := (l << 32 >> 48) / Ui.k
    for z in Ui.zones
        if (x >= z.x && x < z.x + z.w && y >= z.y && y < z.y + z.h)
            return z
    return {id: "", y: y}
}
OnMouseDown(w, l, m, hwnd) {
    if (hwnd != Ui.g.Hwnd)
        return
    z := ZoneAt(l)
    EndTyping(true)
    if (z.id != "") {
        z.fn.Call()
        Refresh()
    } else if (z.y < 56)
        PostMessage 0xA1, 2, 0, , "ahk_id " hwnd        ; drag the window by its top bar
    else
        DrawWindow()
    return 0
}
OnMouseMove(w, l, m, hwnd) {
    if (hwnd != Ui.g.Hwnd)
        return
    z := ZoneAt(l)
    DllCall("SetCursor", "ptr", DllCall("LoadCursor", "ptr", 0, "ptr", z.id = "" ? 32512 : 32649, "ptr"))
    if (z.id != Ui.over) {
        Ui.over := z.id
        Refresh()
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 2, "ptr", hwnd, t)
        DllCall("TrackMouseEvent", "ptr", t)
    }
}
OnMouseLeave(w, l, m, hwnd) {
    if (hwnd = Ui.g.Hwnd && Ui.over != "") {
        Ui.over := ""
        Refresh()
    }
}
OnWheel(w, l, m, hwnd) {
    if !WinActive("ahk_id " Ui.g.Hwnd)
        return
    turn := (w << 32 >> 48) / 120
    if (Ui.page = "Log")
        Ui.scroll -= turn * 3
    else if (Ui.page = "Bait")
        Ui.baits.top -= turn * 3
    else if (Ui.page = "Fish")
        Ui.fish.top -= turn * 3
    else if (Ui.page = "Appraise")
        Ui.rolls.top -= turn * 3
    else if (Ui.page = "Rod") {
        MouseGetPos &mx, &my
        Ui.g.GetPos(&wx)
        lst := (mx - wx) / Ui.k - Ui.side < Ui.enchants.x - 7 ? Ui.rods : Ui.enchants
        lst.top -= turn * 3
    } else
        return
    DrawWindow()
}
; Redraws now, or a bit later if the macro is in the middle of a cast or reel.
Refresh() {
    if Busy
        Ui.dirty := true
    else
        DrawWindow()
}
TypeIn(key, x, y, w) {
    k := Ui.k, Ui.typing := key
    if Ui.edit
        try Ui.edit.Visible := false
    Ui.g.SetFont("s" Round(11 * k * 96 / A_ScreenDPI) " c" Ui.c.text, "Segoe UI")
    e := Ui.g.AddEdit("x" Round((x + Ui.side + 3) * k) " y" Round((y + 6) * k) " w" Round((w - 6) * k) " h" Round(21 * k) " " (w > 100 ? "" : "Center ") "-E0x200 -Multi Background" Ui.c.field, InStr(key, "New") = 1 ? "" : key = "FishFind" ? Ui.fish.find : Cfg[key])
    Ui.edit := e
    ; the list of fish changes with every letter
    if (key = "FishFind")
        e.OnEvent("Change", (c, *) => (Ui.fish.find := c.Value, Ui.fish.top := 0, DrawWindow()))
    if (key = "GunFish" || key = "SpearFish")
        e.OnEvent("Change", (c, *) => (Ui.fishes := FishLike(c.Value), DrawWindow()))
    e.Focus(), PostMessage(0xB1, 0, -1, e)
    HotIfWinActive "ahk_id " Ui.g.Hwnd
    Hotkey "Enter", (*) => EndTyping(true), "On"
    HotIf
}
EndTyping(keep) {
    if (Ui.typing = "")
        return
    key := Ui.typing, v := Ui.edit.Value, Ui.typing := ""
    Ui.edit.Visible := false
    HotIfWinActive "ahk_id " Ui.g.Hwnd
    try Hotkey "Enter", "Off"
    HotIf
    if (key = "NewBait")
        keep ? AddBait(v) : 0
    else if (key = "NewWant")
        keep ? AddWant(v) : 0
    else if (key = "GunFish" || key = "SpearFish")
        keep ? PutSetting(key, FishNamed(v)) : 0
    else if (key = "SwapDay" || key = "SwapNight" || key = "SwapWet")
        keep ? PutSetting(key, RodNamed(v)) : 0
    else if (key = "FishFind")
        Ui.fish.find := keep ? Trim(v) : "", Ui.fish.top := 0
    else if keep
        PutSetting(key, v)
    Refresh()
}

; ------------------------------------------------------------- box in the game
; as big as fits the game, also when that's on a small monitor
HudSize() => Round(Max(0.7, Min(MonitorFit(View.hwnd).dpi / 96, View.h / 1150)), 3)
BuildHud() {
    global Hud
    k := A_ScreenDPI / 96
    w := Gui("-Caption -DPIScale +AlwaysOnTop +ToolWindow +E0x08000020")
    w.BackColor := "14203A"
    Hud := {win: w, on: false, k: k, pic: Canvas(Round(250 * k), Round(97 * k), k), line: ""}
}
DrawHud() {
    d := Hud.pic, last := CastLog.Length ? CastLog[CastLog.Length] : -1
    d.Clear(Ink.water)
    if (Teach.on || Trip.busy) {
        d.Box(0, 0, 4, 97, Ink.lantern)
        d.Text(Teach.on ? "Learning the way" : Status, 16, 6, 228, 17, Ink.snow, 3)
        d.Text(Teach.on ? Teach.note (Teach.boat ? "  (boat)" : "") : Me.Text(), 16, 28, 228, 14, Ink.lantern, 2)
        d.Text(Teach.on ? (Teach.spots.Length ? "Go ahead.  " Teach.spots.Length " points" (Teach.ship = "" ? "" : ",  " Teach.ship) : "Wait a moment with the GPS in your hand") : "Looking " WayName(Me.h) ".  To " Cfg["SpotName"], 16, 49, 228, 13, Ink.fog)
        d.Text(Teach.on ? "F6 when you're at your spot" : "F2 pause,  F3 stop", 16, 70, 228, 13, Ink.snow)
    } else if (Job = "roll") {
        d.Box(0, 0, 4, 97, Ink.lantern)
        d.Text(Status, 16, 6, 228, 17, Ink.snow, 3)
        d.Text(Roll.tries " of " Commas(Cfg["RollTries"]) " tries,  C$" Commas(Roll.paid) " spent", 16, 28, 228, 14, Ink.lantern, 2)
        d.Text(Roll.now = "" ? "You want: " Roll.Goal() : "Now: " Roll.now, 16, 49, 228, 13, Ink.snow)
        d.Text("F2 pause,  F3 stop", 16, 70, 228, 13, Ink.fog)
    } else {
    if Hunt.On
        d.Box(0, 0, 4, 97, Ink.lantern)
    else
        d.PowerBar(12, 9, 11, 79, last / 100, 1.5)
    d.Text(Status, 34, 6, 210, 17, Ink.snow, 3)
    d.Text(Hunt.On ? Gun.caught " caught,  " (Gun.shots ? Gun.hits " of " Gun.shots " shots hit" : Gun.lost " got away") : (Stats.caught + Stats.unsure) " caught" (last < 0 ? "" : ",  last cast " last "%"), 34, 28, 210, 13, last >= 94 || last < 0 ? Ink.fog : Ink.miss)
    xp := PerHour(Stats.xp), cash := PerHour(Stats.money)
    d.Text((Stats.xp && xp != "" ? Short(xp) " XP" : "– XP") "    " (Stats.money && cash != "" ? "C$" Short(cash) : "C$ –") "   per hour", 34, 49, 212, 14, Ink.lantern, 2)
    d.Text((Stats.level = "" ? "" : "Level " LevelText()) (Stats.level != "" && PresentText() != "" ? ",  " : "") StrReplace(PresentText(), "Present", Stats.level = "" ? "Present" : "present"), 34, 70, 212, 13, Ink.snow)
    }
    if (Hud.on && dc := DllCall("GetDC", "ptr", Hud.win.Hwnd, "ptr")) {
        d.Show(dc)
        DllCall("ReleaseDC", "ptr", Hud.win.Hwnd, "ptr", dc)
    }
}

; Minimizes the settings window if it covers Roblox.
GetGuiOutOfTheWay() {
    try {
        if (WinGetMinMax("ahk_id " Ui.g.Hwnd) = -1)
            return
        Ui.g.GetPos(&x, &y, &w, &h)
        if (x < View.x + View.w && x + w > View.x && y < View.y + View.h && y + h > View.y) {
            if TabIn.on
                Ui.g.Hide()
            else
                Ui.g.Minimize()
            Sleep 300
        }
    }
}

; =========================================================== color picker ====
ClosePicker() {
    global Picker
    if Picker {
        Picker.win.Destroy()
        Picker := 0
    }
}

; Takes a picture of the reel area, then lets you click the colors in it.
OpenPicker() {
    global Picker
    hwnd := FindRoblox()
    if (!hwnd || !ReadView(hwnd)) {
        SetStatus("Open Roblox and join Fisch first")
        return
    }
    shot := Grabber()
    shot.Grab(View, View.w * 0.29, View.h * 0.78, Round(View.w * 0.42), Round(View.h * 0.19))
    if (State = "run")
        PauseMacro()
    ClosePicker()
    c := Ui.c
    g := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox", "Pick colors")
    g.BackColor := c.bg
    g.SetFont("s9 c" c.text, "Segoe UI")
    wide := Max(shot.w, 470)
    g.AddText("x12 y10 w" wide " h20", "Choose what to set, then click the middle of it in the picture.")
    Picker := {win: g, shot: shot, vw: View.w, vh: View.h, key: "FishColor", segs: []}
    for o in [["Fish line", "FishColor"], ["Bar", "BarColor"], ["Arrow", "ArrowColor"]] {
        t := g.AddText("x" (12 + (A_Index - 1) * 96) " y36 w92 h26 Center 0x200 Background" c.field, o[1])
        t.OnEvent("Click", ((k, *) => PickTarget(k)).Bind(o[2]))
        Picker.segs.Push({ctl: t, key: o[2]})
    }
    t := g.AddText("x" (12 + 3 * 96) " y36 w130 h26 Center 0x200 Background" c.field, "New picture")
    t.OnEvent("Click", (*) => (ClosePicker(), Sleep(250), OpenPicker()))
    pic := g.AddPicture("x12 y72 w" shot.w " h" shot.h, "HBITMAP:" shot.Picture())
    pic.OnEvent("Click", PickAt)
    Picker.pic := pic
    Picker.result := g.AddText("x12 y" (82 + shot.h) " w" wide " h40 c" c.dim, "")
    g.OnEvent("Close", (*) => ClosePicker())
    PickTarget("FishColor")
    CheckPicture()
    g.Show("w" (wide + 24) " h" (shot.h + 130))
}
PickTarget(key) {
    Picker.key := key
    for s in Picker.segs {
        on := (s.key = key)
        s.ctl.Opt("Background" (on ? Ui.c.accent : Ui.c.field) " c" (on ? Ui.c.dark : Ui.c.text))
        s.ctl.Redraw()
    }
}
PickAt(*) {
    MouseGetPos &mx, &my
    pt := Buffer(8), NumPut("int", mx, "int", my, pt)
    DllCall("ScreenToClient", "ptr", Picker.pic.Hwnd, "ptr", pt)
    x := NumGet(pt, 0, "int"), y := NumGet(pt, 4, "int")
    if (x < 0 || y < 0 || x >= Picker.shot.w || y >= Picker.shot.h)
        return
    PutSetting(Picker.key, Format("{:06X}", Picker.shot.Pixel(x, y)))
    CheckPicture()
}
CheckPicture() {
    r := FindReel(Picker.shot, Picker.vw, Picker.vh)
    if !r
        msg := "With these colors the macro does NOT see the reel bar in this picture. "
            . "Take the picture while you are reeling, then pick the fish line and the bar."
    else
        msg := "The macro sees the reel.  Fish line: yes.  Bar: " (r.barL >= 0 ? "yes" : "no")
            . ".  Arrow: " (r.arrL >= 0 ? "yes" : "no") "."
    Picker.result.Text := msg
}

; at the right of the buttons: one line, or a few when it's long
FootText(d, text, color) {
    n := Ceil(StrLen(text) / 42)
    if (n < 2)
        d.Text(text, 550, 549, 322, 15, color, 1, 2)
    else
        d.Para(text, 550, 559 - 10 * Min(n, 4), 322, 14, color, 1, 19)
}
