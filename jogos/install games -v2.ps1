# Força TLS 1.2 para evitar falhas de conexão HTTPS no PowerShell
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$PastaRaiz     = $PSScriptRoot
$PastaImages   = Join-Path $PastaRaiz "images"
$ArquivoConfig = Join-Path $PastaRaiz "config.txt"

# ==============================================================================
# CONFIGURAÇÃO DO RETROARCH E CORES
# ==============================================================================
$RetroArchExe = "D:\Retrogames\retroarch.exe"
$PastaCores   = "D:\Retrogames\cores"

# Mapeamento: Extensão da ROM -> Nome da DLL do Core no RetroArch
$MapaCores = @{
    ".sfc"  = "snes9x_libretro.dll"                  # Super Nintendo (SNES)
    ".smc"  = "snes9x_libretro.dll"                  # Super Nintendo (SNES)
    ".md"   = "genesis_plus_gx_libretro.dll"         # Mega Drive / Genesis
    ".gen"  = "genesis_plus_gx_libretro.dll"         # Mega Drive / Genesis
    ".smd"  = "genesis_plus_gx_libretro.dll"         # Mega Drive / Genesis
    ".bin"  = "genesis_plus_gx_libretro.dll"         # Mega Drive
    ".nes"  = "nestopia_libretro.dll"                # Nintendinho (NES)
    ".gba"  = "mgba_libretro.dll"                    # Game Boy Advance
    ".gbc"  = "gambatte_libretro.dll"                # Game Boy Color
    ".gb"   = "gambatte_libretro.dll"                # Game Boy
    ".n64"  = "mupen64plus_next_libretro.dll"        # Nintendo 64
    ".z64"  = "mupen64plus_next_libretro.dll"        # Nintendo 64
    ".v64"  = "mupen64plus_next_libretro.dll"        # Nintendo 64
    ".nds"  = "desmume_libretro.dll"                 # Nintendo DS
    ".iso"  = "pcsx_rearmed_libretro.dll"            # PS1 / PSP
    ".chd"  = "swanstation_libretro.dll"             # PlayStation 1 (PS1)
    ".pbp"  = "swanstation_libretro.dll"             # PlayStation 1 (PS1)
    ".cso"  = "ppsspp_libretro.dll"                  # PSP
}
# ==============================================================================

if (-not (Test-Path $PastaImages)) {
    New-Item -Path $PastaImages -ItemType Directory | Out-Null
}

$ApiKey = ""
if (Test-Path $ArquivoConfig) {
    $ApiKey = (Get-Content $ArquivoConfig -Raw).Trim()
}

if ([string]::IsNullOrWhiteSpace($ApiKey)) {
    Add-Type -AssemblyName Microsoft.VisualBasic
    $ApiKey = [Microsoft.VisualBasic.Interaction]::InputBox("Insira sua chave da API da SteamGridDB:", "Configuração de API", "")
    if ([string]::IsNullOrWhiteSpace($ApiKey)) {
        Write-Host "Chave não fornecida. Encerrando." -ForegroundColor Red
        Pause
        exit
    }
    $ApiKey.Trim() | Set-Content $ArquivoConfig
}

# Cabeçalho com User-Agent para evitar bloqueio da API e do CDN de imagens
$Cabecalho = @{
    "Authorization" = "Bearer $ApiKey"
    "User-Agent"    = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
}
$BaseApi = "https://www.steamgriddb.com/api/v2"

# OBS: Se o index.html estiver na MESMA pasta deste script, mude "jogos/images" para "images"
$PastaWebRelativa     = "jogos/images"
$ImagemPadraoRelativa = "$PastaWebRelativa/appplayer1.png"
$ImagemPadraoFisica   = Join-Path $PastaImages "appplayer1.png"

$WshShell = New-Object -ComObject WScript.Shell

$ExtensoesValidas = @(".lnk", ".url") + $MapaCores.Keys
$Arquivos = Get-ChildItem -Path $PastaRaiz -Recurse -Depth 1 | Where-Object { $_.Extension.ToLower() -in $ExtensoesValidas }

if ($Arquivos.Count -eq 0) {
    Write-Host "Nenhum atalho ou ROM encontrada." -ForegroundColor Red
    Pause
    exit
}

$ProtocolosUsados = @{}
$ListaParaJson    = @()

foreach ($arquivo in $Arquivos) {
    $NomeJogo  = $arquivo.BaseName.Trim()
    $BaseProto = ($NomeJogo -replace '[^a-zA-Z0-9]', '').ToLower()
    if ([string]::IsNullOrWhiteSpace($BaseProto)) { $BaseProto = "jogo" }

    $Protocolo = $BaseProto
    $idx = 2
    while ($ProtocolosUsados.ContainsKey($Protocolo)) {
        $Protocolo = "$BaseProto$idx"
        $idx++
    }
    $ProtocolosUsados[$Protocolo] = $true

    $RegPath      = "HKCU:\Software\Classes\$Protocolo"
    $ComandoFinal = ""
    $ExtAtual     = $arquivo.Extension.ToLower()

    # 1. Caso seja um atalho (.lnk)
    if ($ExtAtual -eq ".lnk") {
        $Shortcut      = $WshShell.CreateShortcut($arquivo.FullName)
        $Alvo          = $Shortcut.TargetPath
        $Argumentos    = $Shortcut.Arguments
        $PastaTrabalho = $Shortcut.WorkingDirectory

        if ([string]::IsNullOrWhiteSpace($Alvo)) { continue }

        $ExtAlvo = [System.IO.Path]::GetExtension($Alvo).ToLower()

        if ($MapaCores.ContainsKey($ExtAlvo)) {
            $CoreNome = $MapaCores[$ExtAlvo]
            $CoreDll  = Join-Path $PastaCores $CoreNome
            if (-not (Test-Path $CoreDll)) {
                Write-Host "  [AVISO CORE] DLL não encontrada em: $CoreDll" -ForegroundColor Red
            }
            $PastaRetro   = Split-Path -Path $RetroArchExe -Parent
            $ComandoFinal = "cmd.exe /c start `"`" /d `"$PastaRetro`" `"$RetroArchExe`" -L `"$CoreDll`" `"$Alvo`""
            Write-Host "  [RetroArch Atalho] $NomeJogo ($ExtAlvo) -> $CoreNome" -ForegroundColor Magenta
        }
        else {
            if ([string]::IsNullOrWhiteSpace($PastaTrabalho)) {
                $PastaTrabalho = if (Test-Path $Alvo) { Split-Path -Path $Alvo -Parent } else { $PastaRaiz }
            }

            if ([string]::IsNullOrWhiteSpace($Argumentos)) {
                $ComandoFinal = "cmd.exe /c start `"`" /d `"$PastaTrabalho`" `"$Alvo`""
            } else {
                $ComandoFinal = "cmd.exe /c start `"`" /d `"$PastaTrabalho`" `"$Alvo`" $Argumentos"
            }
        }
    }
    # 2. Caso seja um atalho web (.url)
    elseif ($ExtAtual -eq ".url") {
        $Conteudo   = Get-Content -Path $arquivo.FullName -ErrorAction SilentlyContinue
        $UrlDestino = ""

        foreach ($linha in $Conteudo) {
            if ($linha -match "^URL=(.+)$") { $UrlDestino = $Matches[1].Trim() }
        }

        if ([string]::IsNullOrWhiteSpace($UrlDestino)) { continue }
        $ComandoFinal = "cmd.exe /c start `"`" `"$UrlDestino`""
    }
    # 3. Caso a própria ROM esteja direto na pasta do script
    elseif ($MapaCores.ContainsKey($ExtAtual)) {
        $CoreNome = $MapaCores[$ExtAtual]
        $CoreDll  = Join-Path $PastaCores $CoreNome
        if (-not (Test-Path $CoreDll)) {
            Write-Host "  [AVISO CORE] DLL não encontrada em: $CoreDll" -ForegroundColor Red
        }
        $PastaRetro   = Split-Path -Path $RetroArchExe -Parent
        $CaminhoRom   = $arquivo.FullName
        $ComandoFinal = "cmd.exe /c start `"`" /d `"$PastaRetro`" `"$RetroArchExe`" -L `"$CoreDll`" `"$CaminhoRom`""
        Write-Host "  [RetroArch ROM Direta] $NomeJogo ($ExtAtual) -> $CoreNome" -ForegroundColor Magenta
    }

    # Registra o protocolo no Windows
    New-Item -Path $RegPath -Force | Out-Null
    Set-ItemProperty -Path $RegPath -Name "(Default)" -Value "URL:Protocolo $NomeJogo"
    New-ItemProperty -Path $RegPath -Name "URL Protocol" -Value "" -PropertyType String -Force | Out-Null

    $CommandPath = "$RegPath\shell\open\command"
    New-Item -Path $CommandPath -Force | Out-Null
    Set-ItemProperty -Path $CommandPath -Name "(Default)" -Value $ComandoFinal

    # Busca de Capa na SteamGridDB
    $ImagemOk           = $false
    $CaminhoImgRelativo = ""

    $ImagemExistente = Get-ChildItem -Path $PastaImages -Filter "$Protocolo.*" -ErrorAction SilentlyContinue | Select-Object -First 1

    if ($ImagemExistente) {
        $CaminhoImgRelativo = "$PastaWebRelativa/$($ImagemExistente.Name)"
        $ImagemOk = $true
    } else {
        try {
            $NomeLimpo = ($NomeJogo -replace '\s*[\(\[].*?[\)\]]', '').Trim()
            if ([string]::IsNullOrWhiteSpace($NomeLimpo)) { $NomeLimpo = $NomeJogo }

            $BuscaUrl = "$BaseApi/search/autocomplete/" + [uri]::EscapeDataString($NomeLimpo)
            $Resposta = Invoke-RestMethod -Uri $BuscaUrl -Headers $Cabecalho -Method Get

            if ($Resposta.success -and $Resposta.data.Count -gt 0) {
                $GameId       = $Resposta.data[0].id
                $GridUrl      = "$BaseApi/grids/game/$GameId`?mimes=image/jpeg,image/png"
                $GridResposta = Invoke-RestMethod -Uri $GridUrl -Headers $Cabecalho -Method Get

                if ($GridResposta.success -and $GridResposta.data.Count -gt 0) {
                    $ImageUrl = $GridResposta.data[0].url
                    $Extensao = [System.IO.Path]::GetExtension(($ImageUrl -split '\?')[0])
                    if ([string]::IsNullOrWhiteSpace($Extensao)) { $Extensao = ".jpg" }

                    $NomeArquivoImg     = "$Protocolo$Extensao"
                    $CaminhoImgFisico   = Join-Path $PastaImages $NomeArquivoImg
                    $CaminhoImgRelativo = "$PastaWebRelativa/$NomeArquivoImg"

                    Invoke-WebRequest -Uri $ImageUrl -Headers @{ "User-Agent" = "Mozilla/5.0" } -OutFile $CaminhoImgFisico -UseBasicParsing
                    $ImagemOk = $true
                }
            }
        } catch {
            Write-Host "  [Aviso API] Erro ao buscar capa para $NomeJogo : $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }

    if (-not $ImagemOk) {
        if (Test-Path $ImagemPadraoFisica) {
            $CaminhoImgRelativo = $ImagemPadraoRelativa
        } else {
            $CaminhoImgRelativo = ""
        }
    }

    $ListaParaJson += [PSCustomObject]@{
        nome      = $NomeJogo
        protocolo = "$Protocolo`://play"
        icone     = $CaminhoImgRelativo
    }

    Write-Host "[OK] $NomeJogo -> $Protocolo`://play ($CaminhoImgRelativo)" -ForegroundColor Green
}

$JsonString = $ListaParaJson | ConvertTo-Json -Depth 2
if ($ListaParaJson.Count -eq 1) { $JsonString = "[$JsonString]" }

$ConteudoJS = "const JOGOS_AUTOMATICOS = $JsonString;"
$CaminhoJS  = Join-Path $PastaRaiz "jogos.js"
$Utf8NoBom  = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($CaminhoJS, $ConteudoJS, $Utf8NoBom)

