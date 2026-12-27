# dit.ps1 — Windows native PowerShell CLI wrapper for Dit (0.13.0-alpha).
# Bootstraps the portable self-hosted LLVM IR compiler (compiler/ditc.ll) with clang.
# Note: not yet verified on a physical Windows host.
param(
    [Parameter(Position = 0)]
    [string]$Cmd = "help",
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Rest
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$BuildDir = Join-Path $Root "build"
$Ditc = Join-Path $BuildDir "ditc.exe"

function Ensure-Ditc {
    if (-not (Test-Path $Ditc)) {
        if (-not (Get-Command clang -ErrorAction SilentlyContinue)) {
            throw "clang is required on Windows to bootstrap compiler/ditc.ll"
        }
        New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null
        $ir = Join-Path $Root "compiler/ditc.ll"
        & clang -O3 -Wno-override-module -x ir $ir -o $Ditc
        if ($LASTEXITCODE -ne 0) { throw "failed to build ditc.exe" }
    }
}

function Emit-IR([string]$Src, [bool]$StripMain) {
    Ensure-Ditc
    New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null
    $outLL = Join-Path $BuildDir "out.ll"
    $lines = Get-Content -Path $Src | Where-Object { $_ -notmatch '^\s*#' }
    ($lines -join "`n") + "`n" | & $Ditc > $outLL
    if ($LASTEXITCODE -ne 0) { throw "ditc failed on $Src" }
    if ($StripMain) {
        $skip = $false
        $filtered = foreach ($l in (Get-Content -Path $outLL)) {
            if ($l -match '^define i32 @main\(\)') { $skip = $true; continue }
            if ($skip -and $l -match '^\}') { $skip = $false; continue }
            if (-not $skip) { $l }
        }
        Set-Content -Path $outLL -Value $filtered
    }
    return $outLL
}

switch ($Cmd) {
    "help" {
        @"
Dit — Windows PowerShell CLI (version 0.13.0-alpha)

  .\dit.ps1 new api [dir]                       Scaffold HTTP + SQLite API project
  .\dit.ps1 run <file.dt>                       Compile with ditc.ll + clang and run
  .\dit.ps1 build [--debug] [--lib|--plugin] <file.dt> [out]
  .\dit.ps1 embedded <thumbv6m|thumbv7em|rv32imc|host> <file.dt> <out.o> [--sram 16|32|64]
"@
    }
    "new" {
        if ($Rest.Count -lt 1 -or $Rest[0] -ne "api") { throw "usage: .\dit.ps1 new api [dir]" }
        $dest = if ($Rest.Count -ge 2) { $Rest[1] } else { "my-api" }
        if (Test-Path $dest) { throw "destination '$dest' already exists" }
        New-Item -ItemType Directory -Force -Path $dest | Out-Null
        Copy-Item (Join-Path $Root "apps/todo-api/logic.dt") $dest
        Copy-Item (Join-Path $Root "apps/todo-api/server.c") $dest
        Copy-Item (Join-Path $Root "apps/todo-api/README.md") $dest
        Write-Host "created API project: $dest"
        Write-Host "next: .\dit.ps1 build --lib $dest\logic.dt $dest\logic.obj && clang -Os $dest\server.c $dest\logic.obj -lsqlite3 -lws2_32 -o $dest\api-server.exe"
    }
    "run" {
        if ($Rest.Count -lt 1) { throw "usage: .\dit.ps1 run <file.dt>" }
        $ll = Emit-IR -Src $Rest[0] -StripMain $false
        $bin = Join-Path $BuildDir "out.exe"
        & clang -O3 -Wno-override-module -x ir $ll -o $bin
        if ($LASTEXITCODE -ne 0) { throw "clang failed" }
        & $bin
    }
    "build" {
        $debug = $false; $lib = $false; $plugin = $false
        $argsList = New-Object System.Collections.Generic.List[string]
        foreach ($a in $Rest) {
            if ($a -eq "--debug") { $debug = $true }
            elseif ($a -eq "--lib") { $lib = $true }
            elseif ($a -eq "--plugin") { $plugin = $true }
            else { $argsList.Add($a) }
        }
        if ($argsList.Count -lt 1) { throw "usage: .\dit.ps1 build [--debug] [--lib|--plugin] <file.dt> [out]" }
        $src = $argsList[0]
        $ll = Emit-IR -Src $src -StripMain ($lib -or $plugin)
        $gflag = if ($debug) { "-g" } else { $null }
        if ($plugin) {
            $out = if ($argsList.Count -ge 2) { $argsList[1] } else { Join-Path $BuildDir (([IO.Path]::GetFileNameWithoutExtension($src)) + ".dll") }
            $cflags = @("-Os", "-shared", "-Wno-override-module", "-x", "ir", $ll, "-o", $out)
            if ($gflag) { $cflags = @($gflag) + $cflags }
            & clang @cflags
        } elseif ($lib) {
            $out = if ($argsList.Count -ge 2) { $argsList[1] } else { [IO.Path]::ChangeExtension($src, ".obj") }
            $cflags = @("-Os", "-c", "-Wno-override-module", "-x", "ir", $ll, "-o", $out)
            if ($gflag) { $cflags = @($gflag) + $cflags }
            & clang @cflags
        } else {
            $out = if ($argsList.Count -ge 2) { $argsList[1] } else { Join-Path $BuildDir (([IO.Path]::GetFileNameWithoutExtension($src)) + ".exe") }
            $cflags = @("-Os", "-Wno-override-module", "-x", "ir", $ll, "-o", $out)
            if ($gflag) { $cflags = @($gflag) + $cflags }
            & clang @cflags
        }
        if ($LASTEXITCODE -ne 0) { throw "clang failed" }
        Write-Host "built: $out"
    }
    "embedded" {
        if ($Rest.Count -lt 3) { throw "usage: .\dit.ps1 embedded <thumbv6m|thumbv7em|rv32imc|host> <file.dt> <out.o> [--sram 16|32|64]" }
        $target = $Rest[0]; $src = $Rest[1]; $out = $Rest[2]
        $sramKb = 16
        for ($i = 3; $i -lt $Rest.Count; $i++) {
            if ($Rest[$i] -eq "--sram" -and ($i + 1) -lt $Rest.Count) { $sramKb = [int]$Rest[++$i] }
        }
        $slots = switch ($sramKb) { 16 { 4096 } 32 { 8192 } 64 { 16384 } default { throw "--sram must be 16, 32, or 64" } }
        $ll = Emit-IR -Src $src -StripMain $true
        $userFns = New-Object System.Collections.Generic.List[string]
        $keep = $false
        foreach ($line in (Get-Content -Path $ll)) {
            if ($line -match '^define i32 @dit_f[0-9]+') { $keep = $true }
            if ($keep) { $userFns.Add($line) }
            if ($keep -and $line -match '^\}') { $keep = $false; $userFns.Add("") }
        }
        $nostd = (Get-Content -Path (Join-Path $Root "compiler/dit_nostd.ll") -Raw) -replace '4096', "$slots"
        $nostdPath = Join-Path $BuildDir "emb_nostd.ll"
        Set-Content -Path $nostdPath -Value ($nostd + "`n" + ($userFns -join "`n"))
        $triple = switch ($target) {
            "thumbv6m"  { "thumbv6m-none-eabi" }
            "thumbv7em" { "thumbv7em-none-eabihf" }
            "rv32imc"   { "riscv32-unknown-elf" }
            "host"      { "" }
            default     { throw "unsupported target '$target'" }
        }
        if ($triple) {
            & clang "--target=$triple" -ffreestanding -nostdlib -Os -Wno-override-module -c -x ir $nostdPath -o $out
        } else {
            & clang -ffreestanding -nostdlib -Os -Wno-override-module -c -x ir $nostdPath -o $out
        }
        if ($LASTEXITCODE -ne 0) { throw "clang failed" }
        Write-Host "built no_std object ($target, ${sramKb}KB SRAM): $out"
    }
    default {
        throw "unknown command '$Cmd' (run .\dit.ps1 help)"
    }
}
