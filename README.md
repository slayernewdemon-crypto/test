# Laptop Security Lock

Fullscreen password lock at Windows sign-in. Unlocking closes this session only — **auto-start stays on**.

## What to put on GitHub (minimal)

Push only these files:

| File | Needed? |
|------|---------|
| `lock.ps1` | Yes — the lock screen |
| `install.ps1` | Yes — one-setup installer |
| `remove-startup.bat` | Yes — disable auto-start |
| `start.bat` | Optional — local double-click setup |
| `README.md` | Optional — docs |
| `index.html` | No — not used by the lock |

Do **not** push `launch-silent.vbs` (old helper; not used anymore).

---

## Simplest way to run (recommended)

### 1. Push to GitHub

1. Create a public repo (public = less “suspicious” to AV than unknown downloads).
2. Edit `install.ps1` → replace `YOURUSER` with your GitHub username.
3. Push the minimal files above.

### 2. On each PC — two safe commands

Avoid `irm | iex` when you can (AV often treats that like malware). Prefer download-then-run:

```powershell
irm https://raw.githubusercontent.com/YOURUSER/simple-desktop-app/main/install.ps1 -OutFile install.ps1
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Installer will:
1. Download the app zip from GitHub  
2. Install to `%LOCALAPPDATA%\LaptopSecurityLock`  
3. Create a clear scheduled task: **Laptop Security Lock**  
4. Ask to add a Windows Defender exclusion for that folder  
5. Launch the lock  

### Local folder (no Git)

```bat
start.bat
```

---

## Password

Default: `Sales@1920` — change at the top of `lock.ps1`.

---

## Antivirus (honest answer)

This tool uses keyboard/mouse locking. That behavior overlaps with malware, so **Defender may warn**. You cannot make hooks 100% invisible to AV.

What keeps false positives low:

1. **Public GitHub** + clear README (what you are doing now)
2. **No .vbs**, no obfuscation, no packed .exe
3. **Named scheduled task** instead of a hidden Startup dropper
4. **Defender exclusion** for `%LOCALAPPDATA%\LaptopSecurityLock` (installer offers this)
5. **Download then run** `install.ps1` instead of piping to `iex`

If Windows still blocks it:  
**Windows Security → Virus & threat protection → Manage settings → Exclusions → Add folder**  
→ `%LOCALAPPDATA%\LaptopSecurityLock`

---

## Disable auto-start

```bat
remove-startup.bat
```

Or: `schtasks /Delete /TN "Laptop Security Lock" /F`

---

## Notes

- Unlocking with the correct password does **not** remove auto-start.
- **Ctrl+Alt+Delete** still works (Windows security).
- Keep a normal Windows sign-in PIN/password too.
