# Windows PowerShell 5.1 ou PowerShell 7 no Windows
[CmdletBinding()]
param(
    [ValidatePattern('^[a-zA-Z0-9_-]{1,32}$')]
    [string]$Perfil = 'Conta2',
    [switch]$Atalho,
    [switch]$Verificar
)
$ErrorActionPreference = 'Stop'
if ($Perfil -match '^(CON|AUX|PRN|NUL|COM\d|LPT\d)$') { throw 'Nome reservado pelo Windows.' }
$local = [Environment]::GetFolderPath('LocalApplicationData')
$base = Join-Path $local "CodexProfiles\$Perfil"
$dados = Join-Path $base 'codex-home'
$web = Join-Path $base 'web-data'
$cfg = Join-Path $dados 'config.toml'
$original = Join-Path $HOME '.codex\config.toml'
$pacote = Get-AppxPackage -Name OpenAI.Codex | Sort-Object Version -Descending | Select-Object -First 1
if (!$pacote) { throw 'Instale o Codex para Windows pela Microsoft Store.' }
$app = Join-Path $pacote.InstallLocation 'app\ChatGPT.exe'
if (!(Test-Path -LiteralPath $app -PathType Leaf)) { throw 'Executavel do Codex nao encontrado.' }

function Read-CodexOptions([string]$Arquivo) {
    $opcoes = @{}
    if (Test-Path -LiteralPath $Arquivo) {
        $secao = ''
        foreach ($linha in (Get-Content -LiteralPath $Arquivo -Encoding UTF8)) {
            if ($linha -match '^\s*\[(.+)\]') { $secao = $Matches[1]; continue }
            if ($linha -match '^\s*(\w+)\s*=\s*([^#]+)') {
                $opcoes["$secao.$($Matches[1])"] = $Matches[2].Trim().Trim('"',"'")
            }
        }
    }
    return $opcoes
}

$orig = Read-CodexOptions $original
if ($Verificar) {
    foreach ($arquivo in $original,$cfg) {
        $o = Read-CodexOptions $arquivo
        [pscustomobject]@{
            Config = $arquivo
            Existe = Test-Path -LiteralPath $arquivo
            Sandbox = $o['windows.sandbox']
            Aprovacao = $o['.approval_policy']
            Plugins = ($o.Keys | Where-Object { $_ -like 'plugins.*.enabled' -and $o[$_] -eq 'true' } | Sort-Object) -join ', '
        }
    }
    return
}

if (!(Test-Path -LiteralPath $cfg)) {
    if (Test-Path -LiteralPath $base) { throw 'Pasta existente sem config. Escolha outro nome.' }
    New-Item -ItemType Directory -Path $dados,$web -Force | Out-Null
    $linhas = @('cli_auth_credentials_store = "file"')
    if ($orig['windows.sandbox'] -eq 'unelevated') {
        $linhas += @('','[windows]','sandbox = "unelevated"')
    }
    [IO.File]::WriteAllLines($cfg,[string[]]$linhas,[Text.UTF8Encoding]::new($false))
}
if ((Read-CodexOptions $cfg)['.cli_auth_credentials_store'] -ne 'file') {
    throw 'O perfil deve usar cli_auth_credentials_store = "file" no inicio do config.toml.'
}
if ($Atalho) {
    $desktop = [Environment]::GetFolderPath('Desktop')
    $link = Join-Path $desktop "Codex - $Perfil.lnk"
    if (Test-Path -LiteralPath $link) { throw 'Atalho ja existe.' }
    $atalhoCom = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
    $atalhoCom.TargetPath = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $atalhoCom.Arguments = '-NoProfile -ExecutionPolicy RemoteSigned -File "' + $PSCommandPath + '" -Perfil ' + $Perfil
    $atalhoCom.WorkingDirectory = $HOME
    $atalhoCom.IconLocation = "$app,0"
    $atalhoCom.WindowStyle = 7
    $atalhoCom.Save()
}
$anterior = $env:CODEX_HOME
try {
    $env:CODEX_HOME = $dados
    Start-Process -FilePath $app -WorkingDirectory $HOME -ArgumentList ('--user-data-dir="' + $web + '"')
} finally {
    $env:CODEX_HOME = $anterior
}
