# Test senza rete: cmdlet web e Read-Host sostituiti da finti.
$ErrorActionPreference = 'Stop'
$env:APPDATA = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid())
$env:OPENROUTER_API_KEY = ''
$script = Join-Path $PSScriptRoot 'askai.ps1'
function Check($ok, $what) { if (-not $ok) { throw "FALLITO: $what" } }

function global:Read-Host($Prompt, [switch]$AsSecureString) {
    $a = $global:answers.Dequeue()
    if ($AsSecureString) { ConvertTo-SecureString $a -AsPlainText -Force } else { $a }
}
function global:Invoke-RestMethod($Uri) {
    if ($Uri -like '*/api/tags') { '{"models":[{"name":"llama3.2:latest"},{"name":"qwen:7b"}]}' | ConvertFrom-Json }
    else { '{"data":[{"id":"a/b:free"},{"id":"c/paid"}]}' | ConvertFrom-Json }
}
function global:Invoke-WebRequest($Uri, $Method, $Headers, $ContentType, $Body, [switch]$UseBasicParsing) {
    $global:sent = @{ uri = $Uri; auth = $Headers.Authorization; body = [Text.Encoding]::UTF8.GetString($Body) | ConvertFrom-Json }
    $bytes = [Text.Encoding]::UTF8.GetBytes('{"choices":[{"message":{"content":"citt\u00e0"}}]}')
    [pscustomobject]@{ RawContentStream = New-Object IO.MemoryStream (, $bytes) }
}
function Answer { $global:answers = New-Object Collections.Queue; foreach ($a in $args) { $global:answers.Enqueue($a) } }

Answer '2' '' '2'; & $script --setup
$out = & $script elenca file
Check ($out -eq "citt$([char]0xE0)") 'risposta'
Check ($sent.uri -eq 'http://localhost:11434/v1/chat/completions') 'url ollama'
Check ($sent.body.model -eq 'qwen:7b') 'modello ollama'
Check ($sent.body.messages[1].content -eq 'elenca file') 'prompt'

Answer '1' 'sk-test' '2'; & $script --setup
$null = & $script x
Check ($sent.body.model -eq 'a/b:free') 'modello openrouter'
Check ($sent.auth -eq 'Bearer sk-test') 'key salvata'

Remove-Item -Recurse -Force $env:APPDATA
$env:OPENROUTER_API_KEY = 'sk-env'
$null = & $script x
Check ($sent.body.model -eq 'openrouter/free' -and $sent.auth -eq 'Bearer sk-env') 'solo variabile'
'OK'
