Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName Microsoft.VisualBasic

$PastaRaiz     = $PSScriptRoot
$PastaImages   = Join-Path $PastaRaiz "images"
$ArquivoConfig = Join-Path $PastaRaiz "config.txt"

if (-not (Test-Path $PastaImages)) {
    New-Item -Path $PastaImages -ItemType Directory | Out-Null
}

# --- CONFIGURAÇÃO DA API ---
$ApiKey = ""
if (Test-Path $ArquivoConfig) {
    $ApiKey = (Get-Content $ArquivoConfig -Raw).Trim()
}

if ([string]::IsNullOrWhiteSpace($ApiKey)) {
    $ApiKey = [Microsoft.VisualBasic.Interaction]::InputBox("Insira sua chave da API da SteamGridDB:", "Configuração de API", "")
    if ([string]::IsNullOrWhiteSpace($ApiKey)) {
        Write-Host "Chave não fornecida. Encerrando." -ForegroundColor Red
        Pause
        exit
    }
    $ApiKey.Trim() | Set-Content $ArquivoConfig
}

$Cabecalho = @{ "Authorization" = "Bearer $ApiKey" }

$ImagemPadraoRelativa = "dock/images/image_938e7ca4.jpg"
$ImagemPadraoFisica   = Join-Path $PastaImages "appplayer1.png"

# --- BUSCA DE ATALHOS ---
$WshShell = New-Object -ComObject WScript.Shell
$Atalhos  = Get-ChildItem -Path $PastaRaiz -Recurse -Depth 1 | Where-Object { $_.Extension -in @(".lnk", ".url") }

if ($Atalhos.Count -eq 0) {
    Write-Host "Nenhum arquivo .lnk ou .url encontrado." -ForegroundColor Red
    Pause
    exit
}

$ProtocolosUsados    = @{}
$ImagensAssociadas   = @{} # Guarda os nomes exatos dos arquivos de imagem em uso
$ListaParaJson       = @()
$ExtensoesSuportadas = @(".png", ".jpg", ".jpeg", ".webp", ".ico", ".gif")

# Preserva imagens padrão contra a limpeza automática
$ImagensAssociadas["appplayer1.png"]     = $true
$ImagensAssociadas["image_938e7ca4.jpg"] = $true

# --- FUNÇÃO AUXILIAR: EXTRAIR ÍCONE DO ATALHO ---
function Export-IconeAtalho {
    param (
        [string]$CaminhoAlvo,
        [string]$IconLocation,
        [string]$DestinoPng
    )
    try {
        $CaminhoIcone = $CaminhoAlvo
        if (-not [string]::IsNullOrWhiteSpace($IconLocation)) {
            $Partes = $IconLocation -split ','
            $PossivelCaminho = $Partes[0].Trim()
            if (-not [string]::IsNullOrWhiteSpace($PossivelCaminho) -and (Test-Path $PossivelCaminho)) {
                $CaminhoIcone = $PossivelCaminho
            }
        }

        if (Test-Path $CaminhoIcone) {
            $Icone = [System.Drawing.Icon]::ExtractAssociatedIcon($CaminhoIcone)
            if ($Icone) {
                $Bitmap = $Icone.ToBitmap()
                $Bitmap.Save($DestinoPng, [System.Drawing.Imaging.ImageFormat]::Png)
                $Bitmap.Dispose()
                $Icone.Dispose()
                return $true
            }
        }
    } catch {
        # Ignora silenciosamente se não for possível extrair
    }
    return $false
}

# --- PROCESSAMENTO DOS ATALHOS ---
foreach ($arquivo in $Atalhos) {
    $NomeApp   = $arquivo.BaseName.Trim()
    $BaseProto = ($NomeApp -replace '[^a-zA-Z0-9]', '').ToLower()
    if ([string]::IsNullOrWhiteSpace($BaseProto)) { $BaseProto = "app" }

    $Protocolo = $BaseProto
    $idx = 2
    while ($ProtocolosUsados.ContainsKey($Protocolo)) {
        $Protocolo = "$BaseProto$idx"
        $idx++
    }
    $ProtocolosUsados[$Protocolo] = $true

    $RegPath      = "HKCU:\Software\Classes\$Protocolo"
    $ComandoFinal = ""
    $Alvo         = ""
    $IconLocation = ""

    if ($arquivo.Extension -eq ".lnk") {
        $Shortcut      = $WshShell.CreateShortcut($arquivo.FullName)
        $Alvo          = $Shortcut.TargetPath
        $Argumentos    = $Shortcut.Arguments
        $PastaTrabalho = $Shortcut.WorkingDirectory
        $IconLocation  = $Shortcut.IconLocation

        if ([string]::IsNullOrWhiteSpace($Alvo)) { continue }
        if ([string]::IsNullOrWhiteSpace($PastaTrabalho)) {
            $PastaTrabalho = if (Test-Path $Alvo) { Split-Path -Path $Alvo -Parent } else { $PastaRaiz }
        }

        if ([string]::IsNullOrWhiteSpace($Argumentos)) {
            $ComandoFinal = "cmd.exe /c start `"`" /d `"$PastaTrabalho`" `"$Alvo`""
        } else {
            $ComandoFinal = "cmd.exe /c start `"`" /d `"$PastaTrabalho`" `"$Alvo`" $Argumentos"
        }
    }
    elseif ($arquivo.Extension -eq ".url") {
        $Conteudo   = Get-Content -Path $arquivo.FullName -ErrorAction SilentlyContinue
        $UrlDestino = ""

        foreach ($linha in $Conteudo) {
            if ($linha -match "^URL=(.+)$") { $UrlDestino = $Matches[1].Trim() }
            if ($linha -match "^IconFile=(.+)$") { $IconLocation = $Matches[1].Trim() }
        }

        if ([string]::IsNullOrWhiteSpace($UrlDestino)) { continue }
        $ComandoFinal = "cmd.exe /c start `"`" `"$UrlDestino`""
    }

    # Registra Protocolo no Windows
    New-Item -Path $RegPath -Force | Out-Null
    Set-ItemProperty -Path $RegPath -Name "(Default)" -Value "URL:Protocolo $NomeApp"
    New-ItemProperty -Path $RegPath -Name "URL Protocol" -Value "" -PropertyType String -Force | Out-Null

    $CommandPath = "$RegPath\shell\open\command"
    New-Item -Path $CommandPath -Force | Out-Null
    Set-ItemProperty -Path $CommandPath -Name "(Default)" -Value $ComandoFinal

    # --- LÓGICA DE ASSOCIAÇÃO DE IMAGEM ---
    $ImagemOk           = $false
    $CaminhoImgRelativo = ""

    # 1. Escanear pasta 'images' procurando pelo NOME DO ATALHO ou pelo NOME DO PROTOCOLO
    $TodasImagens = Get-ChildItem -Path $PastaImages -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension.ToLower() -in $ExtensoesSuportadas }
    
    $ImagemPorNomeAtalho = $TodasImagens | Where-Object { $_.BaseName -eq $NomeApp } | Select-Object -First 1
    $ImagemPorProtocolo  = $TodasImagens | Where-Object { $_.BaseName -eq $Protocolo } | Select-Object -First 1

    if ($ImagemPorNomeAtalho) {
        $NomeFinalImg = "$Protocolo$($ImagemPorNomeAtalho.Extension.ToLower())"
        $DestinoFinal = Join-Path $PastaImages $NomeFinalImg

        if ($ImagemPorNomeAtalho.Name -ne $NomeFinalImg) {
            Move-Item -Path $ImagemPorNomeAtalho.FullName -Destination $DestinoFinal -Force
        }

        $CaminhoImgRelativo = "dock/images/$NomeFinalImg"
        $ImagensAssociadas[$NomeFinalImg] = $true
        $ImagemOk = $true
        Write-Host "  [Imagem Local] Encontrada pelo nome do atalho: $($ImagemPorNomeAtalho.Name) -> $NomeFinalImg" -ForegroundColor DarkCyan
    }
    elseif ($ImagemPorProtocolo) {
        $CaminhoImgRelativo = "dock/images/$($ImagemPorProtocolo.Name)"
        $ImagensAssociadas[$ImagemPorProtocolo.Name] = $true
        $ImagemOk = $true
    }

    # 2. Se não achou local, busca na API SteamGridDB
    if (-not $ImagemOk) {
        try {
            $BuscaUrl = "https://www.steamgriddb.com/api/v2/search/autocomplete/$([uri]::EscapeDataString($NomeApp))"
            $Resposta = Invoke-RestMethod -Uri $BuscaUrl -Headers $Cabecalho -Method Get

            if ($Resposta.data.Count -gt 0) {
                $GameId       = $Resposta.data[0].id
                $GridUrl      = "https://www.steamgriddb.com/api/v2/grids/game/$GameId`?mimes=image/jpeg,image/png"
                $GridResposta = Invoke-RestMethod -Uri $GridUrl -Headers $Cabecalho -Method Get

                if ($GridResposta.data.Count -gt 0) {
                    $ImageUrl = $GridResposta.data[0].url
                    $Extensao = [System.IO.Path]::GetExtension($ImageUrl)
                    if ([string]::IsNullOrWhiteSpace($Extensao)) { $Extensao = ".jpg" }

                    $NomeArquivoImg     = "$Protocolo$Extensao"
                    $CaminhoImgFisico   = Join-Path $PastaImages $NomeArquivoImg
                    $CaminhoImgRelativo = "dock/images/$NomeArquivoImg"

                    Invoke-WebRequest -Uri $ImageUrl -OutFile $CaminhoImgFisico
                    $ImagensAssociadas[$NomeArquivoImg] = $true
                    $ImagemOk = $true
                }
            }
        } catch {
            Write-Host "  [Aviso API] Erro ao buscar capa para $NomeApp : $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }

    # 3. Se não achou na API, extrai o ícone PNG diretamente do arquivo de atalho (.lnk / .url)
    if (-not $ImagemOk) {
        $NomeArquivoImg   = "$Protocolo.png"
        $CaminhoImgFisico = Join-Path $PastaImages $NomeArquivoImg

        if (Export-IconeAtalho -CaminhoAlvo $Alvo -IconLocation $IconLocation -DestinoPng $CaminhoImgFisico) {
            $CaminhoImgRelativo = "dock/images/$NomeArquivoImg"
            $ImagensAssociadas[$NomeArquivoImg] = $true
            $ImagemOk = $true
            Write-Host "  [Ícone Extraído] Ícone do atalho salvo em: $NomeArquivoImg" -ForegroundColor Magenta
        }
    }

    # 4. Fallback para imagem padrão
    if (-not $ImagemOk) {
        if (Test-Path $ImagemPadraoFisica) {
            $CaminhoImgRelativo = $ImagemPadraoRelativa
        } else {
            $CaminhoImgRelativo = ""
        }
    }

    $ListaParaJson += [PSCustomObject]@{
        nome      = $NomeApp
        protocolo = "$Protocolo`://play"
        icone     = $CaminhoImgRelativo
    }

    Write-Host "[OK] $NomeApp -> $Protocolo`://play ($CaminhoImgRelativo)" -ForegroundColor Green
}

# --- LIMPEZA DE IMAGENS ÓRFÃS NA PASTA 'IMAGES' ---
Write-Host "`nVerificando imagens não associadas na pasta 'images'..." -ForegroundColor Cyan
$ArquivosNaPastaImages = Get-ChildItem -Path $PastaImages -File -ErrorAction SilentlyContinue
$RemovidasCount = 0

foreach ($img in $ArquivosNaPastaImages) {
    if (-not $ImagensAssociadas.ContainsKey($img.Name)) {
        Remove-Item -Path $img.FullName -Force -ErrorAction SilentlyContinue
        Write-Host "  [Removida] Imagem sem aplicativo associado apagada: $($img.Name)" -ForegroundColor DarkYellow
        $RemovidasCount++
    }
}

if ($RemovidasCount -eq 0) {
    Write-Host "  Nenhuma imagem órfã encontrada." -ForegroundColor Gray
}

# --- GERAÇÃO DO ARQUIVO ATALHOS.JS ---
$JsonString = $ListaParaJson | ConvertTo-Json -Depth 2
if ($ListaParaJson.Count -eq 1) { $JsonString = "[$JsonString]" }

$ConteudoJS = "const ATALHOS_AUTOMATICOS = $JsonString;"
$CaminhoJS  = Join-Path $PastaRaiz "atalhos.js"
$Utf8NoBom  = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($CaminhoJS, $ConteudoJS, $Utf8NoBom)

Write-Host "`nArquivo 'atalhos.js' gerado com sucesso! Basta recarregar o launcher." -ForegroundColor Cyan
Pause
