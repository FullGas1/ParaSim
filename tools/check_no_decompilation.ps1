# Fails if a tracked file contains decompiler / disassembler output.
# Project rule: decompilation output must never be pushed to a remote (only conclusions and original code).
$ErrorActionPreference = 'Stop'
$pattern = 'FUN_[0-9a-fA-F]{6,}|DAT_[0-9a-fA-F]{6,}|undefined[248]\b|\bparam_[0-9]+\b|__thiscall|func_0x[0-9a-fA-F]+'
$hits = git grep -n -I -E $pattern -- . ':(exclude)tools/check_no_decompilation.ps1'
$tracked = git ls-files '*.c'
if ($hits -or $tracked) {
    Write-Host 'Decompilation output detected in tracked files:'
    $hits | ForEach-Object { Write-Host "  $_" }
    $tracked | ForEach-Object { Write-Host "  tracked .c file: $_" }
    exit 1
}
Write-Host 'OK: no decompilation output in tracked files.'
exit 0
