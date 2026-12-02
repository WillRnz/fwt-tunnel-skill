param(
    [ValidateSet('salvar', 'listar', 'usar', 'iniciar', 'ajuda')][string]$Acao = 'salvar',
    [string]$Dominio,
    [string]$Rota = '/',
    [int]$Porta,
    [switch]$Terminal
)

$ErrorActionPreference = 'Stop'

function Get-NormalizedDomain([string]$Value) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $value = ($Value.Trim() -replace '^https?://', '') -split '[/#?]', 2 | Select-Object -First 1
    $value = ($value -replace ':\d+$', '').TrimEnd('.').ToLowerInvariant()
    if ($value.Length -le 255 -and $value -match '^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$') {
        return $value
    }
}

function Get-ProfilePath([string]$Domain) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $hash = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Domain))).Replace('-', '').ToLowerInvariant()
        return Join-Path $profilesRoot "$hash.json"
    } finally {
        $sha.Dispose()
    }
}

function Read-LocalConfig([string]$Path) {
    if ([IO.File]::Exists($Path)) {
        return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    }
}

function Save-Profile([string]$Domain, [string]$Token) {
    [void][IO.Directory]::CreateDirectory($profilesRoot)
    $path = Get-ProfilePath $Domain
    $draft = Join-Path $profilesRoot ([Guid]::NewGuid().ToString() + '.tmp')
    try {
        $data = @{ host = $Domain; token = $Token } | ConvertTo-Json -Compress
        [IO.File]::WriteAllText($draft, $data, [Text.UTF8Encoding]::new($false))
        if ([IO.File]::Exists($path)) {
            [IO.File]::Replace($draft, $path, [NullString]::Value)
        } else {
            [IO.File]::Move($draft, $path)
        }
    } finally {
        [IO.File]::Delete($draft)
    }
}

function Get-VerifiedDomain([string]$Token) {
    if ($Token -cnotmatch '^fwt_[0-9a-f]{48}$') { return $null }

    foreach ($region in 'br01', 'br02', 'us01') {
        try {
            $request = Invoke-WebRequest -UseBasicParsing -TimeoutSec 8 -MaximumRedirection 0 `
                -Uri "https://server-$region.fwt.app.br/tunnel?defaults=true" -Headers @{ 'X-Auth-Token' = $Token }
            $domain = Get-NormalizedDomain ($request.Content | ConvertFrom-Json).host
            if ($domain) { return $domain }
        } catch {
            if ([int]$_.Exception.Response.StatusCode -eq 401) { return $null }
        }
    }

    throw 'Não foi possível consultar o FWT. Confira a conexão e tente novamente.'
}

function Set-ActiveKey([string]$Token) {
    & $fwt auth $Token *> $null
    return $LASTEXITCODE -eq 0
}

function Save-PreviousKey([string]$NextDomain, [string]$NextKey) {
    if ($activeKey -and $activeKey -cne $NextKey -and $activeKey -cnotin $profiles.token) {
        $oldDomain = Get-VerifiedDomain $activeKey
        if ($oldDomain -and $oldDomain -cne $NextDomain -and -not [IO.File]::Exists((Get-ProfilePath $oldDomain))) {
            Save-Profile $oldDomain $activeKey
        }
    }
}

function Read-FwtKeyFromWindow {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $window = New-Object System.Windows.Forms.Form
    try {
        $window.Text = 'Configurar chave de acesso FWT'
        $window.ClientSize = [System.Drawing.Size]::new(440, 152)
        $window.StartPosition = 'CenterScreen'
        $window.FormBorderStyle = 'FixedDialog'
        $window.MaximizeBox = $false
        $window.MinimizeBox = $false
        $window.TopMost = $true

        $instruction = New-Object System.Windows.Forms.Label
        $instruction.Location = [System.Drawing.Point]::new(16, 14)
        $instruction.Size = [System.Drawing.Size]::new(408, 47)
        $instruction.Text = 'Cole a chave do painel do FWT. O domínio desta chave ficará ativo neste computador.'

        $inputBox = New-Object System.Windows.Forms.TextBox
        $inputBox.Location = [System.Drawing.Point]::new(16, 64)
        $inputBox.Size = [System.Drawing.Size]::new(408, 24)
        $inputBox.UseSystemPasswordChar = $true

        $save = New-Object System.Windows.Forms.Button
        $save.Text = 'Salvar chave'
        $save.Location = [System.Drawing.Point]::new(210, 106)
        $save.Size = [System.Drawing.Size]::new(106, 29)
        $save.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $save.Enabled = $false
        $inputBox.Add_TextChanged({ $save.Enabled = -not [string]::IsNullOrWhiteSpace($inputBox.Text) })

        $cancel = New-Object System.Windows.Forms.Button
        $cancel.Text = 'Cancelar'
        $cancel.Location = [System.Drawing.Point]::new(326, 106)
        $cancel.Size = [System.Drawing.Size]::new(98, 29)
        $cancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel

        $window.Controls.AddRange(@($instruction, $inputBox, $save, $cancel))
        $window.AcceptButton = $save
        $window.CancelButton = $cancel
        $window.ActiveControl = $inputBox

        if ($window.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            return $inputBox.Text.Trim()
        }
    } finally {
        $window.Dispose()
    }
}

try {
    if ($Acao -ne 'listar') {
        $architecture = $env:PROCESSOR_ARCHITEW6432
        if (-not $architecture) { $architecture = $env:PROCESSOR_ARCHITECTURE }
        if ($architecture -ne 'AMD64') {
            Write-Host 'Este pacote do FWT inclui o cliente para Windows x64.'
            exit 1
        }
        $fwt = Join-Path (Split-Path -Parent $PSScriptRoot) 'bin/windows-x64/fwt.exe'
        if (-not [IO.File]::Exists($fwt)) {
            Write-Host 'O cliente FWT não foi encontrado no pacote. Reinstale o plugin.'
            exit 1
        }
    }

    if ($Acao -eq 'ajuda') {
        & $fwt help
        exit $LASTEXITCODE
    }

    if ($Acao -eq 'iniciar') {
        if ($Porta -lt 1 -or $Porta -gt 65535) {
            Write-Host 'Informe uma porta entre 1 e 65535.'
            exit 1
        }
        # Com entrada via pipe, o cliente não oferece a atualização da instalação convencional.
        '' | & $fwt start $Rota $Porta
        exit $LASTEXITCODE
    }

    $configRoot = Join-Path $env:APPDATA 'fwt'
    $profilesRoot = Join-Path $configRoot 'perfis-codex'
    $activeKey = (Read-LocalConfig (Join-Path $configRoot 'config.json')).token
    $profiles = @(
        if ([IO.Directory]::Exists($profilesRoot)) {
            Get-ChildItem -LiteralPath $profilesRoot -Filter '*.json' -File | ForEach-Object { Read-LocalConfig $_.FullName }
        }
    )

    if ($Acao -eq 'listar') {
        foreach ($profile in $profiles | Sort-Object host) {
            if ($profile.host -and $profile.host -ceq (Get-NormalizedDomain $profile.host)) {
                if ($activeKey -and $activeKey -ceq $profile.token) {
                    Write-Host "$($profile.host) (ativo)"
                } else {
                    Write-Host $profile.host
                }
            }
        }
        if (-not $profiles.Count) { Write-Host 'Nenhum domínio salvo no plugin.' }
        if ($activeKey -and $activeKey -cnotin $profiles.token) { Write-Host 'O FWT já tem uma chave ativa sem perfil salvo.' }
        exit 0
    }

    $expected = Get-NormalizedDomain $Dominio
    if (($Dominio -or $Acao -eq 'usar') -and -not $expected) {
        Write-Host 'Informe um domínio válido, como app.exemplo.com.'
        exit 1
    }

    if ($Acao -eq 'usar') {
        $profile = Read-LocalConfig (Get-ProfilePath $expected)
        if ($profile.host -cne $expected -or $profile.token -cnotmatch '^fwt_[0-9a-f]{48}$') {
            Write-Host "Nenhuma chave salva para $expected. Configure uma chave para esse domínio."
            exit 1
        }
        Save-PreviousKey $expected $profile.token
        if (-not (Set-ActiveKey $profile.token)) {
            Write-Host 'O FWT não conseguiu ativar essa chave. Tente novamente.'
            exit 1
        }
        Write-Host "Domínio ativo: $expected"
        exit 0
    }

    if ($Terminal) {
        Write-Host 'O domínio desta chave ficará ativo neste computador.'
        $hiddenKey = Read-Host 'Cole a chave ou pressione Enter para cancelar' -AsSecureString
        $keyBuffer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($hiddenKey)
        try {
            $key = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($keyBuffer).Trim()
        } finally {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($keyBuffer)
            $hiddenKey.Dispose()
        }
    } else {
        $key = Read-FwtKeyFromWindow
    }

    if ([string]::IsNullOrWhiteSpace($key)) {
        Write-Host 'Configuração cancelada.'
        exit 2
    }

    $domain = Get-VerifiedDomain $key
    if (-not $domain) {
        Write-Host 'Chave inválida ou indisponível. Confira a chave no painel do FWT.'
        exit 1
    }
    if ($expected -and $expected -cne $domain) {
        Write-Host "Esta chave pertence a $domain. O domínio informado foi $expected. Nenhuma chave foi trocada."
        exit 1
    }

    Save-PreviousKey $domain $key
    Save-Profile $domain $key
    if (-not (Set-ActiveKey $key)) {
        Write-Host "Chave salva para $domain. O FWT não conseguiu ativá-la. Tente selecionar esse domínio novamente."
        exit 1
    }
    Write-Host "Chave salva. Domínio ativo: $domain"
} catch {
    if ($_.Exception.Message -eq 'Não foi possível consultar o FWT. Confira a conexão e tente novamente.') {
        Write-Host $_.Exception.Message
    } else {
        Write-Host 'Não foi possível acessar os perfis locais do FWT. Tente novamente.'
    }
    exit 1
} finally {
    $key = $null
}
