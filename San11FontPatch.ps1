<#
  三国志11 威力加强版（繁体中文版）简体字库补丁
  字形：霞鹜文楷 LXGW WenKai
  用法：由 安装.bat / 还原.bat 调用，一般不需要直接运行本脚本。
#>

param(
    [string]$Action   = 'install',
    [string]$GamePath = '',
    [switch]$NoPause
)

if ($env:SAN11FONT_NOPAUSE -eq '1') { $NoPause = $true }

$ErrorActionPreference = 'Stop'
$Root      = $PSScriptRoot
$Tool      = [IO.Path]::Combine($Root, 'bin\San11Font.exe')
$BigFont   = [IO.Path]::Combine($Root, 'font\LXGW_24px.bmp')
$SmallFont = [IO.Path]::Combine($Root, 'font\LXGW_16px.bmp')
$BakDir    = [IO.Path]::Combine($Root, 'backup')
$LogFile   = [IO.Path]::Combine($Root, '安装日志.txt')

function Say([string]$t, [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }
function Rule { Say ('-' * 64) 'DarkGray' }

function Wait-Key {
    if ($NoPause) { return }
    Read-Host '按回车退出' | Out-Null
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Add-Log([string]$t) {
    try {
        Add-Content -Path $LogFile -Value ("[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $t) -Encoding UTF8
    } catch { }
}

function Invoke-Tool([string[]]$ToolArgs) {
    $out = & $Tool @ToolArgs 2>&1
    Start-Sleep -Milliseconds 500
    return $out
}

function Get-SlotHash([string]$Res, [string]$Slot) {
    $tmp = [IO.Path]::Combine($env:TEMP, ("san11_check_" + $Slot + "_" + [guid]::NewGuid().ToString('N') + ".bmp"))
    try {
        Invoke-Tool @('-r', $Res, $tmp, $Slot, '2') | Out-Null
        if (-not (Test-Path -LiteralPath $tmp)) { return $null }
        return (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    }
}

function Get-Candidates {
    $out = New-Object System.Collections.Generic.List[string]
    if ($GamePath) { $out.Add($GamePath.Trim().Trim('"')) }

    $keys = @(
        'HKCU:\Software\KOEI\San11PK Tc',
        'HKCU:\Software\WOW6432Node\KOEI\San11PK Tc',
        'HKLM:\SOFTWARE\KOEI\San11PK Tc',
        'HKLM:\SOFTWARE\WOW6432Node\KOEI\San11PK Tc'
    )
    foreach ($k in $keys) {
        try {
            $v = (Get-ItemProperty -Path $k -Name 'InstallInfo' -ErrorAction Stop).InstallInfo
            if ($v) { $out.Add($v) }
        } catch { }
    }

    $steamRoots = New-Object System.Collections.Generic.List[string]
    foreach ($k in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')) {
        try {
            $sp = (Get-ItemProperty -Path $k -Name 'SteamPath' -ErrorAction Stop).SteamPath
            if ($sp) { $steamRoots.Add($sp) }
        } catch { }
    }
    foreach ($sr in @($steamRoots)) {
        $vdf = [IO.Path]::Combine($sr, 'steamapps\libraryfolders.vdf')
        if (Test-Path -LiteralPath $vdf) {
            try {
                $txt = Get-Content -Path $vdf -Raw -Encoding UTF8
                foreach ($m in [regex]::Matches($txt, '"path"\s+"([^"]+)"')) {
                    $p = $m.Groups[1].Value.Replace('\\', '\')
                    if ($p -and -not $steamRoots.Contains($p)) { $steamRoots.Add($p) }
                }
            } catch { }
        }
    }
    foreach ($sr in @($steamRoots)) {
        $out.Add([IO.Path]::Combine($sr, 'steamapps\common\San11WPK'))
    }

    $defaults = @(
        'C:\Program Files (x86)\Steam', 'C:\Program Files\Steam',
        'D:\Steam', 'E:\Steam', 'F:\Steam',
        'D:\Program Files\Steam', 'D:\Program Files (x86)\Steam',
        'E:\Program Files\Steam', 'D:\Games\Steam',
        'D:\SteamLibrary', 'E:\SteamLibrary', 'F:\SteamLibrary'
    )
    foreach ($d in $defaults) {
        $out.Add([IO.Path]::Combine($d, 'steamapps\common\San11WPK'))
    }
    return $out
}

function Resolve-Resource([string]$Dir) {
    if (-not $Dir) { return $null }
    $d = $Dir.Trim().Trim('"').TrimEnd('\')
    if (-not $d) { return $null }
    $a = [IO.Path]::Combine($d, 'media\san11pkres.bin')
    if (Test-Path -LiteralPath $a) { return (Resolve-Path -LiteralPath $a).Path }
    $b = [IO.Path]::Combine($d, 'san11pkres.bin')
    if (Test-Path -LiteralPath $b) { return (Resolve-Path -LiteralPath $b).Path }
    return $null
}

# ---------------------------------------------------------------- 提权
if (-not (Test-Admin)) {
    Say '需要管理员权限，正在重新以管理员身份启动...' 'Yellow'
    $line = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Action {1}' -f $PSCommandPath, $Action
    if ($GamePath) { $line += ' -GamePath "{0}"' -f $GamePath }
    if ($NoPause) { $line += ' -NoPause' }
    try {
        Start-Process -FilePath 'powershell.exe' -ArgumentList $line -Verb RunAs
    } catch {
        Say '提权被取消，未做任何修改。' 'Red'
        Start-Sleep -Seconds 3
    }
    exit
}

# ---------------------------------------------------------------- 标题
Say ''
Say '  三国志11 简体字库补丁 · 霞鹜文楷' 'Cyan'
Say '  San11 PK Simplified Chinese Font Patch' 'DarkGray'
Rule

if (-not (Test-Path -LiteralPath $Tool)) {
    Say '[×] 缺少 bin\San11Font.exe，压缩包不完整。' 'Red'; Wait-Key; exit 1
}
if (-not (Test-Path -LiteralPath $BigFont)) {
    Say '[×] 缺少 font\LXGW_24px.bmp，压缩包不完整。' 'Red'; Wait-Key; exit 1
}
if (-not (Test-Path -LiteralPath $SmallFont)) {
    Say '[×] 缺少 font\LXGW_16px.bmp，压缩包不完整。' 'Red'; Wait-Key; exit 1
}

# ---------------------------------------------------------------- 定位游戏
$res = $null
foreach ($c in (Get-Candidates)) {
    $res = Resolve-Resource $c
    if ($res) { break }
}

if (-not $res) {
    Say '没有自动找到游戏目录。' 'Yellow'
    Say '可以：把游戏文件夹（含 media\san11pkres.bin 的那一层）拖到 安装.bat 图标上，' 'Yellow'
    Say '      或者现在直接输入游戏目录后回车。' 'Yellow'
    Say ''
    $manual = Read-Host '游戏目录'
    $res = Resolve-Resource $manual
}
if (-not $res) {
    Say ''
    Say '[×] 仍找不到 media\san11pkres.bin，安装中止，未做任何修改。' 'Red'
    Add-Log 'ABORT: resource not found'
    Wait-Key
    exit 1
}

$resSize = (Get-Item -LiteralPath $res).Length
Say ("游戏资源：{0}" -f $res)
Say ("文件大小：{0:N0} 字节" -f $resSize)
if ($resSize -lt 100MB) {
    Say '[!] 这个资源文件偏小，可能不是《三国志11 威力加强版 繁体中文版》。' 'Yellow'
    $go = Read-Host '仍要继续吗？输入 Y 继续，其它键退出'
    if ($go -notmatch '^[Yy]') { exit 1 }
}
Rule

$slots = @(
    @{ Slot = '4871'; Src = $BigFont;   Bak = 'original_4871.bmp' },
    @{ Slot = '4852'; Src = $BigFont;   Bak = 'original_4852.bmp' },
    @{ Slot = '4851'; Src = $SmallFont; Bak = 'original_4851.bmp' }
)

# ---------------------------------------------------------------- 安装
if ($Action -eq 'install') {

    $proc = Get-Process -Name 'San11WPK' -ErrorAction SilentlyContinue
    if ($proc) {
        Say '[×] 游戏正在运行。请先完全退出游戏，再重新双击安装。' 'Red'
        Add-Log 'ABORT: game running'
        Wait-Key
        exit 1
    }

    if (-not (Test-Path -LiteralPath $BakDir)) {
        New-Item -ItemType Directory -Path $BakDir -Force | Out-Null
    }

    Say '[1/4] 备份原字库（只做一次，之后重复安装不会覆盖它）' 'Cyan'
    foreach ($s in $slots) {
        $bak = [IO.Path]::Combine($BakDir, $s.Bak)
        if (Test-Path -LiteralPath $bak) {
            Say ("      槽位 {0}：已有备份，保留不动" -f $s.Slot) 'DarkGray'
            continue
        }
        Invoke-Tool @('-r', $res, $bak, $s.Slot, '2') | Out-Null
        if (-not (Test-Path -LiteralPath $bak) -or (Get-Item -LiteralPath $bak).Length -lt 1MB) {
            Say ("      [×] 槽位 {0} 备份失败，安装中止，游戏文件未被修改。" -f $s.Slot) 'Red'
            Add-Log ("ABORT: backup failed slot " + $s.Slot)
            Wait-Key
            exit 1
        }
        Say ("      槽位 {0} -> backup\{1}" -f $s.Slot, $s.Bak) 'DarkGray'
    }

    Say '[2/4] 写入简体字库' 'Cyan'
    foreach ($s in $slots) {
        Say ("      槽位 {0} 写入中..." -f $s.Slot) 'DarkGray'
        Invoke-Tool @('-w', $res, $s.Src, $s.Slot, '2') | Out-Null
    }

    Say '[3/4] 回读校验' 'Cyan'
    $bad = @()
    foreach ($s in $slots) {
        $want = (Get-FileHash -LiteralPath $s.Src -Algorithm SHA256).Hash
        $got  = Get-SlotHash $res $s.Slot
        if ($got -and $got -eq $want) {
            Say ("      槽位 {0}：一致" -f $s.Slot) 'Green'
        } else {
            Say ("      槽位 {0}：不一致" -f $s.Slot) 'Red'
            $bad += $s
        }
    }

    if ($bad.Count -gt 0) {
        Say '[4/4] 校验未通过，正在自动还原原字库...' 'Yellow'
        foreach ($s in $slots) {
            $bak = [IO.Path]::Combine($BakDir, $s.Bak)
            if (Test-Path -LiteralPath $bak) {
                Invoke-Tool @('-w', $res, $bak, $s.Slot, '2') | Out-Null
            }
        }
        Say '已还原到安装前状态。请把 安装日志.txt 发给作者。' 'Yellow'
        Add-Log ('FAIL: verify mismatch ' + (($bad | ForEach-Object { $_.Slot }) -join ','))
        Wait-Key
        exit 1
    }

    Say '[4/4] 完成' 'Cyan'
    Rule
    Say '  安装成功，现在可以启动游戏。' 'Green'
    Say '  以后想恢复原版字体，双击 还原.bat 即可。' 'Gray'
    Rule
    Add-Log ("INSTALL OK: " + $res)
    Wait-Key
    exit 0
}

# ---------------------------------------------------------------- 还原
if ($Action -eq 'restore') {

    if (-not (Test-Path -LiteralPath $BakDir)) {
        Say '[×] 没有找到 backup 目录，说明本补丁不是用这个包安装的。' 'Red'
        Say '    可以在 Steam 里右键游戏 → 属性 → 已安装文件 → 验证文件完整性来恢复。' 'Yellow'
        Wait-Key
        exit 1
    }

    $proc = Get-Process -Name 'San11WPK' -ErrorAction SilentlyContinue
    if ($proc) {
        Say '[×] 游戏正在运行。请先完全退出游戏，再重新双击还原。' 'Red'
        Wait-Key
        exit 1
    }

    Say '[1/3] 写回原字库' 'Cyan'
    $missing = @()
    foreach ($s in $slots) {
        $bak = [IO.Path]::Combine($BakDir, $s.Bak)
        if (-not (Test-Path -LiteralPath $bak)) { $missing += $s.Slot; continue }
        Say ("      槽位 {0} 还原中..." -f $s.Slot) 'DarkGray'
        Invoke-Tool @('-w', $res, $bak, $s.Slot, '2') | Out-Null
    }
    if ($missing.Count -gt 0) {
        Say ("[!] 缺少备份的槽位：{0}，这些槽位未还原。" -f ($missing -join ', ')) 'Yellow'
    }

    Say '[2/3] 回读校验' 'Cyan'
    $ok = $true
    foreach ($s in $slots) {
        $bak = [IO.Path]::Combine($BakDir, $s.Bak)
        if (-not (Test-Path -LiteralPath $bak)) { continue }
        $want = (Get-FileHash -LiteralPath $bak -Algorithm SHA256).Hash
        $got  = Get-SlotHash $res $s.Slot
        if ($got -and $got -eq $want) {
            Say ("      槽位 {0}：一致" -f $s.Slot) 'Green'
        } else {
            Say ("      槽位 {0}：不一致" -f $s.Slot) 'Red'
            $ok = $false
        }
    }

    Say '[3/3] 完成' 'Cyan'
    Rule
    if ($ok) {
        Say '  已恢复原版字体。' 'Green'
        Add-Log ("RESTORE OK: " + $res)
    } else {
        Say '  还原未完全成功，建议在 Steam 里验证游戏文件完整性。' 'Yellow'
        Add-Log ("RESTORE PARTIAL: " + $res)
    }
    Rule
    Wait-Key
    exit 0
}

Say '未知操作。' 'Red'
exit 1
