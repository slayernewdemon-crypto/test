# Laptop Lock Screen
# Change your unlock password here:
$script:CorrectPassword = "Sales@1920"

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$hookSource = @"
using System;
using System.Diagnostics;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public class LockInputHooks {
    private const int WH_KEYBOARD_LL = 13;
    private const int WH_MOUSE_LL = 14;
    private const int WM_KEYDOWN = 0x0100;
    private const int WM_SYSKEYDOWN = 0x0104;
    private const int WM_KEYUP = 0x0101;
    private const int WM_SYSKEYUP = 0x0105;
    private const int WM_LBUTTONDOWN = 0x0201;
    private const int WM_LBUTTONUP = 0x0202;
    private const int WM_RBUTTONDOWN = 0x0204;
    private const int WM_RBUTTONUP = 0x0205;
    private const int WM_MBUTTONDOWN = 0x0207;
    private const int WM_MBUTTONUP = 0x0208;
    private const int WM_MOUSEWHEEL = 0x020A;
    private const int WM_XBUTTONDOWN = 0x020B;
    private const int WM_XBUTTONUP = 0x020C;

    private static LowLevelProc _keyboardProc = KeyboardCallback;
    private static LowLevelProc _mouseProc = MouseCallback;
    private static IntPtr _keyboardHook = IntPtr.Zero;
    private static IntPtr _mouseHook = IntPtr.Zero;
    private static bool _allowTyping = false;
    private static bool _unlocked = false;
    private static Rectangle _passwordRect = Rectangle.Empty;
    private static Rectangle _buttonRect = Rectangle.Empty;

    public static void SetAllowTyping(bool allow) { _allowTyping = allow; }
    public static void SetUnlocked(bool unlocked) { _unlocked = unlocked; }
    public static void SetClickZones(Rectangle passwordRect, Rectangle buttonRect) {
        _passwordRect = passwordRect;
        _buttonRect = buttonRect;
    }

    public static void Install() {
        using (Process curProcess = Process.GetCurrentProcess())
        using (ProcessModule curModule = curProcess.MainModule) {
            IntPtr hMod = GetModuleHandle(curModule.ModuleName);
            _keyboardHook = SetWindowsHookEx(WH_KEYBOARD_LL, _keyboardProc, hMod, 0);
            _mouseHook = SetWindowsHookEx(WH_MOUSE_LL, _mouseProc, hMod, 0);
        }
    }

    public static void Uninstall() {
        if (_keyboardHook != IntPtr.Zero) { UnhookWindowsHookEx(_keyboardHook); _keyboardHook = IntPtr.Zero; }
        if (_mouseHook != IntPtr.Zero) { UnhookWindowsHookEx(_mouseHook); _mouseHook = IntPtr.Zero; }
    }

    private static bool IsEscapeOrSystemKey(int vkCode) {
        bool alt = (Control.ModifierKeys & Keys.Alt) == Keys.Alt;
        bool ctrl = (Control.ModifierKeys & Keys.Control) == Keys.Control;
        bool shift = (Control.ModifierKeys & Keys.Shift) == Keys.Shift;

        // Always block keys / combos that leave or escape the lock screen
        if (vkCode == 0x1B) return true;                         // Esc
        if (vkCode == 0x5B || vkCode == 0x5C) return true;        // Win
        if (vkCode == 0x5D) return true;                          // Apps / context menu
        if (vkCode == 0x2C) return true;                          // PrintScreen
        if (vkCode >= 0x70 && vkCode <= 0x87) return true;        // F1-F24
        if (vkCode == 0x09 && alt) return true;                   // Alt+Tab
        if (vkCode == 0x1B && alt) return true;                   // Alt+Esc
        if (vkCode == 0x73 && alt) return true;                   // Alt+F4
        if (vkCode == 0x1B && ctrl) return true;                  // Ctrl+Esc
        if (vkCode == 0x1B && ctrl && shift) return true;         // Ctrl+Shift+Esc
        if (alt && vkCode != 0xA4 && vkCode != 0xA5) return true; // any Alt+key (except Alt alone)
        // Block Ctrl+key combos (no clipboard / task shortcuts while locked)
        if (ctrl && vkCode != 0x11 && vkCode != 0xA2 && vkCode != 0xA3) return true;
        return false;
    }

    private static bool IsPasswordCharKey(int vkCode) {
        // Letters, numbers, numpad, editing, and common password symbols
        return
            (vkCode >= 0x30 && vkCode <= 0x39) ||   // 0-9
            (vkCode >= 0x41 && vkCode <= 0x5A) ||   // A-Z
            (vkCode >= 0x60 && vkCode <= 0x6F) ||   // numpad
            vkCode == 0x08 || vkCode == 0x2E ||     // Backspace, Delete
            vkCode == 0x25 || vkCode == 0x27 ||     // Left, Right
            vkCode == 0x24 || vkCode == 0x23 ||     // Home, End
            vkCode == 0x09 || vkCode == 0x0D ||     // Tab, Enter
            vkCode == 0x14 || vkCode == 0x20 ||     // CapsLock, Space
            vkCode == 0x10 || vkCode == 0xA0 || vkCode == 0xA1 || // Shift
            // OEM / punctuation used in passwords (@ # $ % & * etc.)
            vkCode == 0xBA || vkCode == 0xBB || vkCode == 0xBC ||
            vkCode == 0xBD || vkCode == 0xBE || vkCode == 0xBF ||
            vkCode == 0xC0 || vkCode == 0xDB || vkCode == 0xDC ||
            vkCode == 0xDD || vkCode == 0xDE;
    }

    private static IntPtr KeyboardCallback(int nCode, IntPtr wParam, IntPtr lParam) {
        if (_unlocked) return CallNextHookEx(_keyboardHook, nCode, wParam, lParam);

        if (nCode >= 0) {
            int vkCode = Marshal.ReadInt32(lParam);
            bool isKeyEvent =
                wParam == (IntPtr)WM_KEYDOWN ||
                wParam == (IntPtr)WM_SYSKEYDOWN ||
                wParam == (IntPtr)WM_KEYUP ||
                wParam == (IntPtr)WM_SYSKEYUP;

            if (isKeyEvent) {
                if (IsEscapeOrSystemKey(vkCode)) return (IntPtr)1;

                if (!_allowTyping) return (IntPtr)1;

                if (!IsPasswordCharKey(vkCode)) return (IntPtr)1;
            }
        }
        return CallNextHookEx(_keyboardHook, nCode, wParam, lParam);
    }

    private static IntPtr MouseCallback(int nCode, IntPtr wParam, IntPtr lParam) {
        if (_unlocked) return CallNextHookEx(_mouseHook, nCode, wParam, lParam);

        if (nCode >= 0) {
            int msg = wParam.ToInt32();
            bool isClickOrWheel =
                msg == WM_LBUTTONDOWN || msg == WM_LBUTTONUP ||
                msg == WM_RBUTTONDOWN || msg == WM_RBUTTONUP ||
                msg == WM_MBUTTONDOWN || msg == WM_MBUTTONUP ||
                msg == WM_MOUSEWHEEL ||
                msg == WM_XBUTTONDOWN || msg == WM_XBUTTONUP;

            if (isClickOrWheel) {
                MSLLHOOKSTRUCT hookStruct = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));
                Point pt = new Point(hookStruct.pt.x, hookStruct.pt.y);
                // Slightly padded zones so clicks always register
                Rectangle pwd = Rectangle.Inflate(_passwordRect, 8, 8);
                Rectangle btn = Rectangle.Inflate(_buttonRect, 8, 8);
                bool inPassword = pwd.Contains(pt);
                bool inButton = btn.Contains(pt);

                if (msg == WM_LBUTTONDOWN || msg == WM_LBUTTONUP) {
                    if (!(inPassword || inButton)) return (IntPtr)1;
                } else {
                    return (IntPtr)1;
                }
            }
        }
        return CallNextHookEx(_mouseHook, nCode, wParam, lParam);
    }

    private delegate IntPtr LowLevelProc(int nCode, IntPtr wParam, IntPtr lParam);

#pragma warning disable 0649
    private struct POINT { public int x; public int y; }
#pragma warning restore 0649
    [StructLayout(LayoutKind.Sequential)]
    private struct MSLLHOOKSTRUCT {
        public POINT pt;
        public uint mouseData;
        public uint flags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr SetWindowsHookEx(int idHook, LowLevelProc lpfn, IntPtr hMod, uint dwThreadId);

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UnhookWindowsHookEx(IntPtr hhk);

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

    [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    private static extern IntPtr GetModuleHandle(string lpModuleName);

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hWnd);

    public static void EnsureForeground(IntPtr hwnd) {
        if (GetForegroundWindow() != hwnd) {
            SetForegroundWindow(hwnd);
        }
    }
}
"@

try {
    Add-Type -TypeDefinition $hookSource -ReferencedAssemblies System.Windows.Forms, System.Drawing -ErrorAction Stop
} catch {
    if ($_.Exception.Message -notmatch "already exists") { throw }
}

$script:Unlocked = $false
$script:CoverForms = New-Object System.Collections.Generic.List[System.Windows.Forms.Form]

function Update-ClickZones {
    $pwdScreen = $passwordBox.RectangleToScreen($passwordBox.ClientRectangle)
    $btnScreen = $unlockBtn.RectangleToScreen($unlockBtn.ClientRectangle)
    [LockInputHooks]::SetClickZones(
        [System.Drawing.Rectangle]::FromLTRB($pwdScreen.Left, $pwdScreen.Top, $pwdScreen.Right, $pwdScreen.Bottom),
        [System.Drawing.Rectangle]::FromLTRB($btnScreen.Left, $btnScreen.Top, $btnScreen.Right, $btnScreen.Bottom)
    )
}

function Enable-PasswordTyping {
    [LockInputHooks]::SetAllowTyping($true)
    if (-not $passwordBox.Focused -and -not $unlockBtn.Focused) {
        $passwordBox.Focus()
    }
}

function New-CoverForm {
    param([System.Windows.Forms.Screen]$Screen)

    $form = New-Object System.Windows.Forms.Form
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
    $form.Bounds = $Screen.Bounds
    $form.BackColor = [System.Drawing.Color]::FromArgb(12, 18, 28)
    $form.TopMost = $true
    $form.ShowInTaskbar = $false
    $form.ControlBox = $false
    $form.KeyPreview = $true
    $form.Cursor = [System.Windows.Forms.Cursors]::No

    $form.Add_FormClosing({
        param($sender, $e)
        if (-not $script:Unlocked) { $e.Cancel = $true }
    })

    return $form
}

function Unlock-Session {
    # Unlock only closes this session. Auto-startup is NEVER removed here.
    # Startup stays enabled until the user runs remove-startup.bat.
    $script:Unlocked = $true
    [LockInputHooks]::SetUnlocked($true)
    [LockInputHooks]::SetAllowTyping($true)
    [LockInputHooks]::Uninstall()

    foreach ($f in $script:CoverForms) { $f.Close() }
    [System.Windows.Forms.Application]::Exit()
}

$primary = [System.Windows.Forms.Screen]::PrimaryScreen
$main = New-CoverForm -Screen $primary
$main.Cursor = [System.Windows.Forms.Cursors]::Default

$panel = New-Object System.Windows.Forms.Panel
$panel.Width = 420
$panel.Height = 260
$panel.Left = [Math]::Max(0, ($main.ClientSize.Width - $panel.Width) / 2)
$panel.Top = [Math]::Max(0, ($main.ClientSize.Height - $panel.Height) / 2)
$panel.BackColor = [System.Drawing.Color]::FromArgb(18, 30, 44)
$panel.Cursor = [System.Windows.Forms.Cursors]::Default
$main.Controls.Add($panel)

$title = New-Object System.Windows.Forms.Label
$title.Text = "SECURITY LOCK"
$title.ForeColor = [System.Drawing.Color]::FromArgb(61, 214, 195)
$title.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$title.AutoSize = $true
$title.Left = 36
$title.Top = 28
$panel.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = "Enter password to unlock"
$subtitle.ForeColor = [System.Drawing.Color]::FromArgb(230, 240, 238)
$subtitle.Font = New-Object System.Drawing.Font("Segoe UI", 16, [System.Drawing.FontStyle]::Bold)
$subtitle.AutoSize = $true
$subtitle.Left = 36
$subtitle.Top = 58
$panel.Controls.Add($subtitle)

$hint = New-Object System.Windows.Forms.Label
$hint.Text = "Click the box and type. Escape keys stay blocked."
$hint.ForeColor = [System.Drawing.Color]::FromArgb(150, 170, 168)
$hint.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$hint.AutoSize = $true
$hint.Left = 36
$hint.Top = 95
$panel.Controls.Add($hint)

$passwordBox = New-Object System.Windows.Forms.TextBox
$passwordBox.Left = 36
$passwordBox.Top = 130
$passwordBox.Width = 348
$passwordBox.Font = New-Object System.Drawing.Font("Segoe UI", 14)
$passwordBox.UseSystemPasswordChar = $true
$passwordBox.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$passwordBox.BackColor = [System.Drawing.Color]::FromArgb(10, 16, 24)
$passwordBox.ForeColor = [System.Drawing.Color]::White
$panel.Controls.Add($passwordBox)

$status = New-Object System.Windows.Forms.Label
$status.Text = ""
$status.ForeColor = [System.Drawing.Color]::FromArgb(255, 120, 120)
$status.Font = New-Object System.Drawing.Font("Segoe UI", 9)
$status.AutoSize = $true
$status.Left = 36
$status.Top = 168
$panel.Controls.Add($status)

$unlockBtn = New-Object System.Windows.Forms.Button
$unlockBtn.Text = "Unlock"
$unlockBtn.Left = 36
$unlockBtn.Top = 195
$unlockBtn.Width = 348
$unlockBtn.Height = 40
$unlockBtn.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$unlockBtn.BackColor = [System.Drawing.Color]::FromArgb(61, 214, 195)
$unlockBtn.ForeColor = [System.Drawing.Color]::FromArgb(10, 20, 28)
$unlockBtn.Font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$unlockBtn.FlatAppearance.BorderSize = 0
$unlockBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
$panel.Controls.Add($unlockBtn)

function Test-Password {
    if ($passwordBox.Text -ceq $script:CorrectPassword) {
        Unlock-Session
    } else {
        $status.Text = "Incorrect password. System remains locked."
        $passwordBox.Clear()
        Enable-PasswordTyping
    }
}

$unlockBtn.Add_Click({ Test-Password })
$passwordBox.Add_KeyDown({
    param($sender, $e)
    if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
        $e.SuppressKeyPress = $true
        Test-Password
    }
})

# Typing stays enabled while locked so focus flicker never "hangs" the keyboard.
$passwordBox.Add_GotFocus({ Enable-PasswordTyping })
$passwordBox.Add_Click({ Enable-PasswordTyping })
$passwordBox.Add_MouseDown({ Enable-PasswordTyping })
$passwordBox.Add_Enter({ Enable-PasswordTyping })
$panel.Add_Click({
    Enable-PasswordTyping
})
$main.Add_Click({
    Enable-PasswordTyping
})

$main.Add_Move({ Update-ClickZones })
$main.Add_Resize({ Update-ClickZones })
$panel.Add_Move({ Update-ClickZones })
$passwordBox.Add_LocationChanged({ Update-ClickZones })
$unlockBtn.Add_LocationChanged({ Update-ClickZones })

foreach ($screen in [System.Windows.Forms.Screen]::AllScreens) {
    if ($screen.Equals($primary)) { continue }
    $script:CoverForms.Add((New-CoverForm -Screen $screen))
}
$script:CoverForms.Add($main)

[LockInputHooks]::Install()
[LockInputHooks]::SetAllowTyping($true)
[LockInputHooks]::SetUnlocked($false)

foreach ($f in $script:CoverForms) {
    if (-not $f.Equals($main)) { $f.Show() }
}

$main.Add_Shown({
    Update-ClickZones
    Enable-PasswordTyping
    [LockInputHooks]::EnsureForeground($main.Handle)
})

# Keep form on top while locked — without stealing typing focus
$topTimer = New-Object System.Windows.Forms.Timer
$topTimer.Interval = 1000
$topTimer.Add_Tick({
    if ($script:Unlocked) { return }

    foreach ($f in $script:CoverForms) {
        $f.TopMost = $true
    }

    [LockInputHooks]::EnsureForeground($main.Handle)
    Update-ClickZones

    # Keep letters/numbers usable; only re-focus box if neither box nor button has focus
    [LockInputHooks]::SetAllowTyping($true)
    if (-not $passwordBox.Focused -and -not $unlockBtn.Focused) {
        $passwordBox.Focus()
    }
})
$topTimer.Start()

try {
    [System.Windows.Forms.Application]::Run($main)
} finally {
    $topTimer.Stop()
    [LockInputHooks]::Uninstall()
}
