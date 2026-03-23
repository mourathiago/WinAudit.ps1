# WinAudit.ps1

Script PowerShell de auditoria e troubleshooting para Windows. Coleta informações do sistema, desempenho, rede, serviços e logs de eventos, salvando tudo em um arquivo de log com classificação automática de status.

---

## Funcionalidades

| # | Modulo | O que verifica |
|---|--------|----------------|
| 1 | **Informacoes do Sistema** | OS, versao, fabricante, modelo, uptime |
| 2 | **Desempenho** | Uso de CPU, memoria RAM e espaco em disco |
| 3 | **Rede e Conectividade** | IP, gateway, DNS, ping, portas TCP abertas |
| 4 | **Servicos Criticos** | Windows Update, Defender, DNS Client, Spooler e outros |
| 5 | **Top Processos** | Top 10 por CPU e por consumo de memoria |
| 6 | **Logs de Eventos** | Erros e avisos das ultimas 24h (System + Application) |

Cada item e classificado automaticamente como:
- `[OK]` - dentro do normal
- `[AVISO]` - requer atencao
- `[FALHA]` - problema identificado

Ao finalizar, exibe um pop-up de confirmacao com o caminho do log gerado.

---

## Requisitos

- Windows 10 ou superior
- PowerShell 5.1+
- Execucao como **Administrador** (recomendado)

---

## Como usar

### Opcao 1 — ExecutionPolicy Bypass (recomendado)
```powershell
PowerShell -ExecutionPolicy Bypass -File ".\WinAudit.ps1"
```

### Opcao 2 — Definir politica de execucao (uma vez)
```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
.\WinAudit.ps1
```

### Especificar caminho do log
```powershell
PowerShell -ExecutionPolicy Bypass -File ".\WinAudit.ps1" -LogPath "C:\Logs\relatorio.log"
```

---

## Parametros

| Parametro | Tipo | Padrao | Descricao |
|-----------|------|--------|-----------|
| `-LogPath` | String | `Desktop\Troubleshooting_YYYYMMDD_HHMMSS.log` | Caminho completo para o arquivo de log |

---

## Exemplo de saida (log)

```
==============================================================
  RELATORIO DE TROUBLESHOOTING
  Computador : DESKTOP-ABC123
  Usuario    : joao
  Data/Hora  : 23/03/2026 14:30:22
==============================================================

============================================================
  1. INFORMACOES DO SISTEMA
============================================================
  Sistema Operacional : Microsoft Windows 11 Pro (64-bit)
  Versao/Build        : 10.0.22631
  Uptime              : 5h 12m
  [OK]     Uptime dentro do normal.

============================================================
  2. DESEMPENHO - CPU, MEMORIA E DISCO
============================================================
  Uso de CPU : 14%
  [OK]     CPU normal (14%).
  Memoria    : 9.2 GB usados de 16 GB (57.5%)
  [OK]     Memoria normal (57.5%).
  Disco [C] : 120 GB usados de 476 GB (25.2%)
  [OK]     Disco [C] normal (25.2%).
```

---

## Licenca

MIT — livre para usar, modificar e distribuir.


