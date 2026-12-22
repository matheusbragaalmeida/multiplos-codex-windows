param([switch]$Testar)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
$janela = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText("$PSScriptRoot\Painel.xaml"))
foreach ($controle in 'Perfis','Titulo','Detalhe','Nome','Criar','Abrir','Atualizar','Fonte','Lista','Busca','Estado','Assunto','Texto','Salvar','Handoff') {
    Set-Variable -Name $controle -Value $janela.FindName($controle)
}
$base = Join-Path $HOME 'AppData\Local\CodexProfiles'
$node = "$HOME\.cache\codex-runtimes\codex-primary-runtime\dependencies\node\bin\node.exe"
if (!(Test-Path $node)) { $node = (Get-Command node.exe -ErrorAction SilentlyContinue).Source }
$script:itens = @()
$script:ocupado = $false

function Read-Historico([string]$Chave) {
    if (!$node) { throw 'Instale Node.js 24 para ler o histórico local.' }
    if ($Chave -and $Chave -notmatch '^[a-z0-9_-]+$') { throw 'Identificador inválido.' }
    $p = New-Object Diagnostics.Process
    $p.StartInfo.FileName = $node
    $p.StartInfo.Arguments = '--no-warnings "' + $PSScriptRoot + '\Historico.cjs" ' + $script:perfilAtual + ' ' + $Chave
    $p.StartInfo.UseShellExecute = $false
    $p.StartInfo.CreateNoWindow = $true
    $p.StartInfo.RedirectStandardOutput = $true
    $p.StartInfo.RedirectStandardError = $true
    $p.StartInfo.StandardOutputEncoding = [Text.Encoding]::UTF8
    try {
        [void]$p.Start()
        $erro = $p.StandardError.ReadToEndAsync()
        $resultado = $p.StandardOutput.ReadToEndAsync()
        if (!$p.WaitForExit(20000)) { $p.Kill(); throw 'A leitura demorou demais. Tente atualizar.' }
        if ($p.ExitCode) { throw 'Falha ao ler a sessão. Confira o Node.js 24 e o formato do banco. As cópias continuam disponíveis.' }
        return ($resultado.Result | ConvertFrom-Json).valor
    } finally { $p.Dispose() }
}

function Reset-Leitor {
    $Salvar.IsEnabled = $false
    $Texto.Clear()
    $Assunto.Text = 'Selecione uma conversa'
}
function Update-Lista {
    Reset-Leitor
    $Lista.Items.Clear()
    foreach ($item in $script:itens) {
        if ($item.Nome.IndexOf($Busca.Text,[StringComparison]::CurrentCultureIgnoreCase) -ge 0) {
            [void]$Lista.Items.Add($item)
        }
    }
    $Estado.Text = "Conversas encontradas: $($Lista.Items.Count)   ·   Leitura local"
    if (!$Lista.Items.Count) {
        $Assunto.Text = 'Nenhuma conversa encontrada'
        $Texto.Text = 'Confira a busca e a origem do histórico. Novas conversas aparecem após atualizar.'
    }
}

function Update-Fonte {
    if ($script:ocupado -or $Fonte.SelectedIndex -lt 0) { return }
    $script:itens = @()
    $Busca.Clear()
    try {
        if ($Fonte.SelectedIndex -eq 0) {
            $script:itens = @(foreach ($linha in (Read-Historico)) {
                $tipo = if ($linha.archived) { 'Arquivada' } else { 'Ativa' }
                $rotulo = if ($linha.title) { $linha.title } else { 'Sem título' }
                [pscustomobject]@{ Nome=$rotulo; Tipo=$tipo; Chave=$linha.id }
            })
        } else {
            $pasta = $script:copias[$Fonte.SelectedIndex-1]
            $script:itens = @(foreach ($arquivo in (Get-ChildItem -LiteralPath $pasta.FullName -Filter 'conversa-*.md' -File | Sort-Object Name)) {
                if ($arquivo.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                $rotulo = (Get-Content -LiteralPath $arquivo.FullName -Encoding UTF8 -TotalCount 1) -replace '^# ',''
                [pscustomobject]@{ Nome=[string]$rotulo; Tipo='Cópia local'; Arquivo=$arquivo.FullName }
            })
        }
        Update-Lista
    } catch { Update-Lista; $Estado.Text = $_.Exception.Message }
}

function Update-Perfil {
    if ($script:ocupado -or $Perfis.SelectedIndex -lt 0) { return }
    $script:ocupado = $true
    try {
        $Titulo.Text = $Perfis.SelectedItem
        $script:perfilAtual = if ($Perfis.SelectedIndex -eq 0) { '-' } else { $Perfis.SelectedItem }
        $script:copias = @()
        $raiz = "$HOME\.codex"
        if ($script:perfilAtual -ne '-') {
            $raiz = "$base\$script:perfilAtual\codex-home"
            $script:copias = @(Get-ChildItem "$base\$script:perfilAtual" -Directory | Where-Object {
                $_.Name -match '^Historico-\d{13}$' -and !($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and (Test-Path "$($_.FullName)\INDICE.md")
            } | Sort-Object Name -Descending)
        }
        $cfg = @(Get-Content -LiteralPath "$raiz\config.toml" -Encoding UTF8 -ErrorAction SilentlyContinue)
        $quantidade = @($cfg | Where-Object { $_ -match '^\[plugins\.' }).Count
        $modo = ($cfg | Where-Object { $_ -match '^sandbox\s*=' } | Select-Object -First 1) -replace '[^a-zA-Z_-]','' -replace '^sandbox',''
        if (!$modo) { $modo = 'padrão' }
        $Detalhe.Text = "$quantidade plugins configurados   ·   Sandbox $modo"
        $Fonte.Items.Clear()
        [void]$Fonte.Items.Add('Conversas do perfil')
        foreach ($pasta in $script:copias) {
            $data = [DateTimeOffset]::FromUnixTimeMilliseconds([long]$pasta.Name.Substring(10)).LocalDateTime
            [void]$Fonte.Items.Add('Cópia '+$data.ToString('dd/MM/yy HH:mm'))
        }
        $Fonte.SelectedIndex = 0
    } finally { $script:ocupado = $false }
    Update-Fonte
    if (!$script:itens.Count -and $script:copias.Count) { $Fonte.SelectedIndex = 1 }
}
function Update-Perfis([string]$Selecionado) {
    $script:ocupado = $true
    $Perfis.Items.Clear()
    [void]$Perfis.Items.Add('Principal')
    if (Test-Path $base) {
        foreach ($dir in (Get-ChildItem $base -Directory | Sort-Object Name)) {
            if ($dir.Name -match '^[a-zA-Z0-9_-]{1,32}$' -and $dir.Name -notin '-','Principal' -and
                (Test-Path "$($dir.FullName)\codex-home\config.toml")) { [void]$Perfis.Items.Add($dir.Name) }
        }
    }
    $Perfis.SelectedIndex = [Math]::Max(0,$Perfis.Items.IndexOf($Selecionado))
    $script:ocupado = $false
    Update-Perfil
}

$Perfis.Add_SelectionChanged({ Update-Perfil })
$Fonte.Add_SelectionChanged({ Update-Fonte })
$Busca.Add_TextChanged({ Update-Lista })
$Atualizar.Add_Click({ Update-Perfis $Perfis.SelectedItem })
$Lista.Add_SelectionChanged({
    $item = $Lista.SelectedItem
    if (!$item) { return }
    Reset-Leitor
    try {
        $Assunto.Text = $item.Nome
        $conteudo = if ($item.Arquivo) { [IO.File]::ReadAllText($item.Arquivo) } else { Read-Historico $item.Chave }
        if ($conteudo) {
            $Texto.Text = $conteudo
            $Texto.ScrollToHome()
            $Salvar.IsEnabled = $true
        } else { $Texto.Text = 'Registro sem mensagens de texto recuperáveis.' }
    } catch { $Estado.Text = $_.Exception.Message }
})
$Salvar.Add_Click({
    $dialogo = New-Object Microsoft.Win32.SaveFileDialog
    $dialogo.Filter = 'Markdown (*.md)|*.md'
    $dialogo.FileName = 'conversa.md'
    if ($dialogo.ShowDialog($janela)) {
        try {
            $saida = $Texto.Text
            if (!$Lista.SelectedItem.Arquivo) { $saida = "# $($Assunto.Text)`r`n`r`n$saida" }
            [IO.File]::WriteAllText($dialogo.FileName,$saida)
            $Estado.Text = 'Conversa salva em Markdown.'
        } catch { $Estado.Text = $_.Exception.Message }
    }
})
$Criar.Add_Click({
    $novo = $Nome.Text.Trim()
    try {
        if ($novo -notmatch '^[a-zA-Z0-9_-]{1,32}$' -or $novo -in 'Principal','-') { throw 'Use letras sem acentos, números, hífen ou sublinhado. Escolha um nome diferente de Principal.' }
        if (Test-Path "$base\$novo") { throw 'Já existe uma pasta com esse nome.' }
        & "$PSScriptRoot\Perfis.ps1" -Perfil $novo -Atalho
        $Nome.Clear()
        Update-Perfis $novo
    } catch { $Estado.Text = $_.Exception.Message }
})
$Handoff.Add_Click({
    try {
        if (!$node) { throw 'Instale Node.js 24.' }
        $origem = $Perfis.SelectedItem
        $id = $Lista.SelectedItem.Chave
        if ($id -notmatch '^[a-zA-Z0-9_-]+$') { $id = '' }
        if (!$id) { $id = '-' }
        Start-Process -FilePath $node -ArgumentList @(('"' + $PSScriptRoot + '\Handoff.cjs"'),$origem,"$id") -WorkingDirectory $PSScriptRoot
    } catch { $Estado.Text = $_.Exception.Message }
})
$Abrir.Add_Click({
    try {
        if ($script:perfilAtual -eq '-') {
            $pacote = Get-AppxPackage OpenAI.Codex | Sort-Object Version -Descending | Select-Object -First 1
            $antigo = $env:CODEX_HOME
            try {
                $env:CODEX_HOME = $null
                Start-Process -FilePath (Join-Path $pacote.InstallLocation 'app\ChatGPT.exe') -WorkingDirectory $HOME
            } finally { $env:CODEX_HOME = $antigo }
        } else { & "$PSScriptRoot\Perfis.ps1" -Perfil $script:perfilAtual }
        $Estado.Text = 'Abertura solicitada. Confira a conta na janela do Codex.'
    } catch { $Estado.Text = $_.Exception.Message }
})
Update-Perfis 'Principal'
if ($Testar) {
    $janela.Measure([Windows.Size]::new(1100,700))
    $janela.Arrange([Windows.Rect]::new(0,0,1100,700))
    $janela.UpdateLayout()
    for ($i=0; $i -lt $Perfis.Items.Count; $i++) {
        $Perfis.SelectedIndex = $i
        for ($j=0; $j -lt $Fonte.Items.Count; $j++) {
            $Fonte.SelectedIndex = $j
            $n = $Lista.Items.Count
            if ($n) {
                $Lista.SelectedIndex = 0
                if (!$Texto.Text) { throw $Estado.Text }
                $Busca.Text = [guid]::NewGuid().ToString()
                if ($Lista.Items.Count) { throw 'Filtro falhou' }
                $Busca.Clear()
                if ($Lista.Items.Count -ne $n) { throw 'Falha ao limpar filtro' }
            }
            Write-Output "Perfil $i / fonte $j / $n registros / $($Estado.Text)"
        }
    }
    $janela.Close()
} else { [void]$janela.ShowDialog() }
