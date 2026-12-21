# askai

Chiedi un comando Linux dal terminale, con OpenRouter o con Ollama in locale.

## Requisiti

`bash`, `curl`, `jq` (es. `sudo apt install curl jq`). Per il locale: [Ollama](https://ollama.com) avviato con almeno un modello (`ollama pull llama3.2`).

## Linux

```bash
git clone https://github.com/scobru/askai && cd askai
sudo install -m 755 askai /usr/local/bin/askai
askai --setup
```

## Windows

Usa `askai.ps1` (PowerShell 5.1 o successivo, niente `jq`); `askai.cmd` lo lancia da cmd e PowerShell. Risponde con comandi PowerShell invece che Linux.

```powershell
git clone https://github.com/scobru/askai
$dir = "$env:LOCALAPPDATA\askai"
New-Item -ItemType Directory -Force $dir
Copy-Item askai\askai.ps1, askai\askai.cmd $dir
[Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path','User') + ";$dir", 'User')
```

Riapri il terminale, poi `askai --setup`. La configurazione sta in `%APPDATA%\askai\config.json`, con la API key cifrata (DPAPI).

## Uso

```bash
askai "trova i file più grandi di 100MB"
```

`askai --setup` sceglie provider (openrouter / ollama) e modello; per OpenRouter elenca i modelli gratuiti. Su Linux la configurazione sta in `~/.config/askai/config` (permessi 600; se inserisci la API key viene salvata lì in chiaro).

Per non salvare la key, premi invio al setup ed esporta `OPENROUTER_API_KEY`. La variabile, se presente, ha la precedenza. Senza configurazione, con la sola variabile, usa `openrouter/free`.

## Test

```bash
./test.sh          # Linux
.\test.ps1         # Windows
```
