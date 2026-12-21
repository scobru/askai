$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$base = $env:APPDATA
if (-not $base) { $base = Join-Path $HOME '.config' }
$Config = Join-Path $base 'askai/config.json'
$OpenRouter = 'https://openrouter.ai/api/v1'

function Die($msg) { [Console]::Error.WriteLine("Errore: $msg"); exit 1 }

function Select-Item($title, $items) {
    Write-Host $title
    for ($i = 0; $i -lt $items.Count; $i++) { Write-Host ("{0}) {1}" -f ($i + 1), $items[$i]) }
    $n = 0
    do { $ok = [int]::TryParse((Read-Host 'Scelta'), [ref]$n) } until ($ok -and $n -ge 1 -and $n -le $items.Count)
    $items[$n - 1]
}

function Setup {
    $provider = Select-Item 'Provider:' @('openrouter', 'ollama')
    $url = ''
    $key = ''
    if ($provider -eq 'ollama') {
        $url = Read-Host 'URL Ollama [http://localhost:11434]'
        if (-not $url) { $url = 'http://localhost:11434' }
        if ($url -notmatch '://') { $url = "http://$url" }
        $url = $url.TrimEnd('/')
        try { $tags = Invoke-RestMethod "$url/api/tags" } catch { Die "Ollama non raggiungibile su $url (e' avviato?)." }
        $models = @($tags.models | ForEach-Object { $_.name })
        if ($models.Count -eq 0) { Die 'nessun modello installato. Scaricane uno: ollama pull llama3.2' }
    } else {
        $secure = Read-Host 'API key OpenRouter (invio = usa OPENROUTER_API_KEY)' -AsSecureString
        # cifrata con DPAPI (leggibile solo dal tuo utente Windows)
        if ($secure.Length) { $key = ConvertFrom-SecureString $secure }
        elseif (-not $env:OPENROUTER_API_KEY) { Die 'serve una API key.' }
        try { $list = Invoke-RestMethod "$OpenRouter/models" } catch { Die 'impossibile scaricare la lista modelli.' }
        # solo i modelli gratuiti; openrouter/free sceglie da solo
        $models = @('openrouter/free') + @($list.data.id | Where-Object { $_ -like '*:free' } | Sort-Object)
    }
    $model = Select-Item 'Modello:' $models
    New-Item -ItemType Directory -Force (Split-Path $Config) | Out-Null
    @{ provider = $provider; model = $model; url = $url; key = $key } | ConvertTo-Json | Set-Content $Config -Encoding UTF8
    Write-Host "Salvato in $Config ($provider, $model)."
}

if ($args.Count -and $args[0] -eq '--setup') { Setup; exit 0 }
if (-not $args.Count) {
    [Console]::Error.WriteLine('Uso: askai "comando per fare questo"')
    [Console]::Error.WriteLine('     askai --setup')
    exit 1
}

if (-not (Test-Path $Config) -and -not $env:OPENROUTER_API_KEY) { Setup }
if (Test-Path $Config) { $cfg = Get-Content $Config -Raw | ConvertFrom-Json }
else { $cfg = [pscustomobject]@{ provider = 'openrouter'; model = 'openrouter/free'; url = ''; key = '' } }

$headers = @{}
if ($cfg.provider -eq 'ollama') {
    $api = "$($cfg.url)/v1"
} else {
    $api = $OpenRouter
    $key = $env:OPENROUTER_API_KEY
    if (-not $key -and $cfg.key) {
        $key = (New-Object Net.NetworkCredential('', (ConvertTo-SecureString $cfg.key))).Password
    }
    if (-not $key) { Die 'API key mancante. Esegui: askai --setup' }
    $headers.Authorization = "Bearer $key"
}

$body = @{
    model    = $cfg.model
    messages = @(
        @{ role = 'system'; content = 'Sei un assistente esperto di Windows e PowerShell da terminale. Rispondi in modo conciso e diretto: fornisci prima il comando esatto e poi una breve spiegazione se necessaria. Rispondi nella stessa lingua usata nel prompt.' }
        @{ role = 'user'; content = ($args -join ' ') }
    )
} | ConvertTo-Json -Depth 4

try {
    $r = Invoke-WebRequest "$api/chat/completions" -Method Post -Headers $headers -UseBasicParsing `
        -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body))
    # PowerShell 5.1 sbaglia la codifica degli accenti: decodifica UTF-8 a mano
    $json = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) | ConvertFrom-Json
} catch {
    $msg = "$($_.ErrorDetails.Message)"
    if (-not $msg) { $msg = $_.Exception.Message }
    Die "$($cfg.provider): $msg"
}
if ($json.error) { Die "$($cfg.provider): $($json.error.message)" }
$json.choices[0].message.content
