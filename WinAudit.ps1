# ==============================================================
#  SCRIPT DE AUDITORIA - Windows PowerShell
#  Verifica: Rede, Sistema, Servicos e Logs de Eventos
#  Saida: apenas arquivo de log
# ==============================================================

param(
    [string]$LogPath = "$env:USERPROFILE\Desktop\Troubleshooting_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"
)

function Write-Section {
    param([string]$Title)
    $linha = "=" * 60
    $msg = "`n$linha`n  $Title`n$linha"
    Add-Content -Path $LogPath -Value $msg
}

function Write-Log {
    param([string]$Message)
    Add-Content -Path $LogPath -Value $Message
}

function Write-OK   { param([string]$m) Write-Log "  [OK]     $m" }
function Write-WARN { param([string]$m) Write-Log "  [AVISO]  $m" }
function Write-FAIL { param([string]$m) Write-Log "  [FALHA]  $m" }

# Garantir que o diretorio de destino existe
$logDir = Split-Path -Path $LogPath -Parent
if (-not (Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}

# Cabecalho
$header = "==============================================================" + "`r`n" +
          "  RELATORIO DE AUDITORIA DO WINDOWS" + "`r`n" +
          "  Computador : $env:COMPUTERNAME" + "`r`n" +
          "  Usuario    : $env:USERNAME" + "`r`n" +
          "  Data/Hora  : $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')" + "`r`n" +
          "  Log salvo em: $LogPath" + "`r`n" +
          "=============================================================="
Add-Content -Path $LogPath -Value $header

# ==============================================================
# 1. INFORMACOES DO SISTEMA
# ==============================================================
Write-Section "1. INFORMACOES DO SISTEMA"

$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem

Write-Log "  Sistema Operacional : $($os.Caption) ($($os.OSArchitecture))"
Write-Log "  Versao/Build        : $($os.Version)"
Write-Log "  Ultimo boot         : $($os.LastBootUpTime)"
Write-Log "  Fabricante/Modelo   : $($cs.Manufacturer) $($cs.Model)"

$uptime = (Get-Date) - $os.LastBootUpTime
Write-Log "  Uptime              : $([int]$uptime.TotalHours)h $($uptime.Minutes)m"

if ($uptime.TotalDays -gt 30) {
    Write-WARN "Sistema sem reinicializacao ha mais de 30 dias ($([int]$uptime.TotalDays) dias)."
} else {
    Write-OK "Uptime dentro do normal."
}

# ==============================================================
# 2. DESEMPENHO - CPU, MEMORIA E DISCO
# ==============================================================
Write-Section "2. DESEMPENHO - CPU, MEMORIA E DISCO"

$cpu     = Get-CimInstance Win32_Processor
$cpuLoad = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
Write-Log "  CPU        : $($cpu.Name)"
Write-Log "  Uso de CPU : $cpuLoad%"
if ($cpuLoad -gt 85)     { Write-FAIL "CPU acima de 85%! Verifique processos." }
elseif ($cpuLoad -gt 60) { Write-WARN "CPU com uso elevado ($cpuLoad%)." }
else                     { Write-OK   "CPU normal ($cpuLoad%)." }

$ramTotal = [math]::Round($cs.TotalPhysicalMemory / 1GB, 2)
$ramFree  = [math]::Round($os.FreePhysicalMemory / 1MB / 1024, 2)
$ramUsed  = [math]::Round($ramTotal - $ramFree, 2)
$ramPct   = [math]::Round(($ramUsed / $ramTotal) * 100, 1)
Write-Log "  Memoria    : $ramUsed GB usados de $ramTotal GB ($ramPct%)"
if ($ramPct -gt 90)     { Write-FAIL "Memoria critica ($ramPct% em uso)." }
elseif ($ramPct -gt 75) { Write-WARN "Memoria com uso elevado ($ramPct%)." }
else                    { Write-OK   "Memoria normal ($ramPct%)." }

Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Used -gt 0 } | ForEach-Object {
    $total = [math]::Round(($_.Used + $_.Free) / 1GB, 2)
    $used  = [math]::Round($_.Used / 1GB, 2)
    $pct   = [math]::Round(($_.Used / ($_.Used + $_.Free)) * 100, 1)
    Write-Log "  Disco [$($_.Name)] : $used GB usados de $total GB ($pct%)"
    if ($pct -gt 90)     { Write-FAIL "Disco [$($_.Name)] quase cheio ($pct%)!" }
    elseif ($pct -gt 75) { Write-WARN "Disco [$($_.Name)] com uso elevado ($pct%)." }
    else                 { Write-OK   "Disco [$($_.Name)] normal ($pct%)." }
}

# ==============================================================
# 3. REDE E CONECTIVIDADE
# ==============================================================
Write-Section "3. REDE E CONECTIVIDADE"

$adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" }
if ($adapters) {
    $adapters | ForEach-Object {
        Write-Log "  Adaptador ativo : $($_.Name) | $($_.InterfaceDescription) | $($_.LinkSpeed)"
    }
} else {
    Write-FAIL "Nenhum adaptador de rede ativo encontrado."
}

Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike "127.*" } | ForEach-Object {
    Write-Log "  IP: $($_.IPAddress) / Prefixo: $($_.PrefixLength) [$($_.InterfaceAlias)]"
}

$gateways = Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue
$gateways | ForEach-Object { Write-Log "  Gateway padrao : $($_.NextHop)" }

$dns = Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses }
$dns | ForEach-Object { Write-Log "  DNS [$($_.InterfaceAlias)] : $($_.ServerAddresses -join ', ')" }

$targets = @(
    @{ Host = "8.8.8.8";    Label = "Google DNS (Internet)" },
    @{ Host = "1.1.1.1";    Label = "Cloudflare DNS (Internet)" },
    @{ Host = "google.com"; Label = "google.com (Resolucao DNS)" }
)

foreach ($t in $targets) {
    $ping = Test-Connection -ComputerName $t.Host -Count 2 -Quiet -ErrorAction SilentlyContinue
    if ($ping) { Write-OK   "Ping para $($t.Label) OK." }
    else       { Write-FAIL "Ping para $($t.Label) FALHOU." }
}

Write-Log ""
Write-Log "  Portas em escuta (TCP):"
Get-NetTCPConnection -State Listen |
    Select-Object LocalPort, OwningProcess |
    Sort-Object LocalPort -Unique |
    Select-Object -First 15 | ForEach-Object {
        $proc = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
        Write-Log "    Porta $($_.LocalPort) -> $($proc.Name) (PID $($_.OwningProcess))"
    }

# ==============================================================
# 4. SERVICOS CRITICOS
# ==============================================================
Write-Section "4. SERVICOS CRITICOS DO WINDOWS"

$servicosCriticos = @(
    "wuauserv",
    "WinDefend",
    "Dnscache",
    "LanmanServer",
    "Spooler",
    "W32Time",
    "EventLog"
)

foreach ($svc in $servicosCriticos) {
    $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
    if ($null -eq $s)                { Write-WARN "Servico '$svc' nao encontrado." }
    elseif ($s.Status -eq "Running") { Write-OK   "$($s.DisplayName) esta em execucao." }
    else                             { Write-FAIL  "$($s.DisplayName) esta com status: $($s.Status)" }
}

# ==============================================================
# 5. TOP 10 PROCESSOS
# ==============================================================
Write-Section "5. TOP 10 PROCESSOS (CPU + MEMORIA)"

Write-Log "  --- Top CPU ---"
Get-Process | Sort-Object CPU -Descending | Select-Object -First 10 | ForEach-Object {
    Write-Log ("  {0,-30} CPU: {1,8:N1}s   MEM: {2,6:N0} MB" -f $_.Name, $_.CPU, ($_.WorkingSet64/1MB))
}

Write-Log ""
Write-Log "  --- Top Memoria ---"
Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 10 | ForEach-Object {
    Write-Log ("  {0,-30} MEM: {1,6:N0} MB" -f $_.Name, ($_.WorkingSet64/1MB))
}

# ==============================================================
# 6. LOGS DE EVENTOS - ULTIMAS 24H
# ==============================================================
Write-Section "6. LOGS DE EVENTOS - ULTIMAS 24H (Erros e Avisos)"

$since      = (Get-Date).AddHours(-24)
$logSources = @("System", "Application")

foreach ($src in $logSources) {
    Write-Log ""
    Write-Log "  [ Log: $src ]"
    $eventos = Get-WinEvent -FilterHashtable @{
        LogName   = $src
        Level     = 1, 2, 3
        StartTime = $since
    } -MaxEvents 10 -ErrorAction SilentlyContinue

    if ($eventos) {
        $eventos | ForEach-Object {
            $nivel = switch ($_.Level) { 1 {"CRITICO"} 2 {"ERRO"} 3 {"AVISO"} default {"INFO"} }
            Write-Log ("  [{0}] {1} | {2} | {3}" -f $nivel, $_.TimeCreated.ToString("dd/MM HH:mm"), $_.ProviderName, ($_.Message -split "`n")[0])
        }
    } else {
        Write-OK "Nenhum erro/aviso encontrado nas ultimas 24h no log $src."
    }
}

# ==============================================================
# RODAPE
# ==============================================================
$footer = "`n" + ("=" * 60) + "`n  TROUBLESHOOTING CONCLUIDO: $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')`n" + ("=" * 60)
Add-Content -Path $LogPath -Value $footer

# ==============================================================
# AVISO FINAL - Pop-up de conclusao
# ==============================================================
Add-Type -AssemblyName PresentationFramework
[System.Windows.MessageBox]::Show(
    "Auditoria concluido!`n`nLog salvo em:`n$LogPath",
    "Auditoria",
    [System.Windows.MessageBoxButton]::OK,
    [System.Windows.MessageBoxImage]::Information
) | Out-Null
