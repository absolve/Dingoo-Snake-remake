<#
一键重建 extracted/ 和 game/assets/ 里的资源。

用法（在仓库根目录或任意位置都行）：
    & tools\rebuild.ps1
    & tools\rebuild.ps1 -App "oldgame\Dingoo Snake (English).app"

默认从仓库里的 oldgame/ 取原版包，换机器后 clone 下来就能直接跑。

可选参数：
    -App <path>     原版程序包路径，默认 oldgame/Dingoo Snake (English).app
    -Python <exe>   指定 python 解释器（默认走 PATH 里的 python）
    -Rate <hz>      pcm 采样率，默认 16000；听着不对可试 8000 / 22050 / 44100

前置条件：本机有 Python 3.8+，脚本只用标准库，不需要装任何包。
步骤与 README 里的命令行一一对应，重复执行会覆盖旧产物。
#>

param(
    [string]$App = 'oldgame/Dingoo Snake (English).app',
    [string]$Python = 'python',
    [int]$Rate = 16000
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root

function Invoke-Step {
    param([string]$Label, [string[]]$Arguments)
    Write-Host ">> $Label" -ForegroundColor Cyan
    & $Python @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Label 失败，退出码 $LASTEXITCODE"
    }
}

try {
    if (-not (Test-Path -LiteralPath $App)) {
        throw "找不到原版程序包：$App"
    }

    Invoke-Step '解包容器（CCDL -> 资源包 + rawd_code.bin）' @('tools/unpack_app.py', $App, 'extracted')
    Invoke-Step '贴图转换 pack1（中文版）' @('tools/decode_s3dtex.py', 'extracted/pack1_050000', 'extracted/png/pack1')
    Invoke-Step '贴图转换 pack2（英文版）' @('tools/decode_s3dtex.py', 'extracted/pack2_200000', 'extracted/png/pack2')
    Invoke-Step '音频转换 pack1' @('tools/pcm_to_wav.py', 'extracted/pack1_050000', 'extracted/wav/pack1', '--rate', "$Rate")
    Invoke-Step '音频转换 pack2' @('tools/pcm_to_wav.py', 'extracted/pack2_200000', 'extracted/wav/pack2', '--rate', "$Rate")
    Invoke-Step '关卡导出（JSON + 预览 PNG）' @('tools/map_export.py', 'extracted/pack1_050000', 'extracted/maps')
    Invoke-Step '生成资源清单 docs/asset-inventory.csv' @('tools/make_inventory.py', 'extracted', 'docs/asset-inventory.csv')
    Invoke-Step '整理进 Godot 工程（一套基准 + 差异版）' @('tools/stage_assets.py', 'extracted', 'game/assets')

    Write-Host ''
    Write-Host '完成。产物：extracted/、game/assets/、docs/asset-inventory.csv' -ForegroundColor Green
}
finally {
    Pop-Location
}
