# Metadata (mostrado em amarelo)
$Global:SafTech_Meta = @{
    Nome        = 'SAFTECH - Network Toolbox'
    Versao     = '1.0.0'
    CriadoPor   = 'Weslen'
    UltimaATT = (Get-Item $PSCommandPath).LastWriteTime.ToString('dd/MM/yyyy')
}


<# ================= SAFTECH Network Toolbox =================
   Autor: Weslen + ChatGPT
   Requisitos: Windows 10/11/Server (PowerShell 5+), executar como Admin para alguns itens
   Uso:
     - Abrir PowerShell como Administrador
     - Set-ExecutionPolicy -Scope Process Bypass
     - C:\Tools\SafTech-NetTool.ps1
#>

# ------------------ Config ------------------
$Global:SafTech_LogDir = "C:\Temp\SafTech-Logs"
$null = New-Item -Path $SafTech_LogDir -ItemType Directory -Force -ErrorAction SilentlyContinue
$Global:SafTech_Brand = @"
 ######     ##       #######  ############  #######   ######   ##   ##
##    ##   ####      ##            ##       ##       ##    ##  ##   ##
##         ##  ##    ##            ##       ##       ##        ##   ##
 ######   #######    #####         ##       #####    ##        #######
      ##  ##   ##    ##            ##       ##       ##        ##   ##
##    ##  ##   ##    ##            ##       ##       ##    ##  ##   ##
 ######   ##   ##    ##            ##       #######   ######   ##   ##
        SAFTECH - Network Toolbox
"@

function Show-Header {
    Clear-Host

    # Cabeçalho atual (sem mudanças)
    Write-Host $SafTech_Brand -ForegroundColor Cyan
    Write-Host ("="*62)
    Write-Host (" Data/Hora: {0}" -f (Get-Date)) -ForegroundColor DarkGray
    Write-Host (" Logs em  : {0}" -f $SafTech_LogDir) -ForegroundColor DarkGray
    Write-Host ("="*62)

    # Infos amarelas depois do cabeçalho
    $m   = $Global:SafTech_Meta
    $pad = 22
    Write-Host ((" Nome".PadRight($pad,'.')) + ": " + $m.Nome)         -ForegroundColor DarkGray
    Write-Host ((" Versao".PadRight($pad,'.')) + ": " + $m.Versao)     -ForegroundColor DarkGray
    Write-Host ((" Criado por".PadRight($pad,'.')) + ": " + $m.CriadoPor) -ForegroundColor DarkGray
    Write-Host ((" Data ultima versao".PadRight($pad,'.')) + ": " + $m.UltimaATT) -ForegroundColor DarkGray
    Write-Host ""  # linha em branco pra respirar
}


# ------------------ Funções de Rede ------------------

function ST-NICInfo {
    Show-Header
    Write-Host "Interfaces e IPs" -ForegroundColor Yellow
    $out = Get-NetIPConfiguration | Select InterfaceAlias,IPv4Address,IPv4DefaultGateway,DnsServer,InterfaceDescription
    $out | Format-Table -AutoSize
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){ Save-Output "NICInfo" ($out | Out-String) }
    Pause-Enter
}

function ST-RoutesARP {
    Show-Header
    Write-Host "Rotas e ARP" -ForegroundColor Yellow
    $routes = Get-NetRoute | Sort DestinationPrefix
    $arp = arp -a
    $routes | ft -AutoSize
    Write-Host "`n--- ARP ---`n"
    $arp
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){
        Save-Output "RoutesARP" (($routes | Out-String) + "`n--- ARP ---`n" + ($arp | Out-String))
    }
    Pause-Enter
}

function ST-ListeningPorts {
    Show-Header
    Write-Host "Portas em escuta" -ForegroundColor Yellow
    $conns = Get-NetTCPConnection -State Listen |
        Select LocalAddress,LocalPort,OwningProcess |
        ForEach-Object {
            $_ | Add-Member -NotePropertyName Proc -NotePropertyValue (Try{(Get-Process -Id $_.OwningProcess -ErrorAction Stop).ProcessName}catch{"NA"}) -PassThru
        }
    $conns | Sort LocalPort | ft -AutoSize
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){ Save-Output "ListeningPorts" ($conns | Out-String) }
    Pause-Enter
}

function ST-TestPing {
    Show-Header
    $target = Read-Host "Destino (IP/Domínio)"; if(-not $target){ return }
    Write-Host "Testando conectividade..." -ForegroundColor Yellow
    $r = Test-NetConnection $target -InformationLevel Detailed -ErrorAction SilentlyContinue
    $r | fl
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){ Save-Output "TestPing-$target" ($r | Out-String) }
    Pause-Enter
}

function ST-TestPort {
    Show-Header
    $RemoteHost = Read-Host "Host/IP"
    $Port       = [int](Read-Host "Porta TCP")
    if(-not $RemoteHost -or -not $Port){ return }
    Write-Host ("Testando {0}:{1} ..." -f $RemoteHost, $Port) -ForegroundColor Yellow
    $r = Test-NetConnection $RemoteHost -Port $Port -InformationLevel Detailed
    $r | Format-List
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){
        Save-Output ("TestPort-{0}-{1}" -f $RemoteHost, $Port) ($r | Out-String)
    }
    Pause-Enter
}

function ST-Traceroute {
    Show-Header
    $host = Read-Host "Host/IP para traceroute"; if(-not $host){ return }
    $r = Test-NetConnection $host -TraceRoute
    $r | fl
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){ Save-Output "Traceroute-$host" ($r | Out-String) }
    Pause-Enter
}

function ST-ScanSubnet {
    Show-Header
    $base = Read-Host "Prefixo base (ex: 192.168.1)"
    if(-not $base){return}
    Write-Host "Varredura rapida de hosts ativos em $base.0/24 ..." -ForegroundColor Yellow
    $alive = 1..254 | ForEach-Object {
        $ip = "$base.$_"
        if(Test-Connection -Quiet -Count 1 -TimeoutSeconds 1 $ip){ $ip }
    }
    $alive | Sort-Object | ForEach-Object { Write-Host $_ -ForegroundColor Green }
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){ Save-Output "Scan-$base" (($alive | Out-String)) }
    Pause-Enter
}

function ST-DNSResolve {
    Show-Header
    $name = Read-Host "FQDN (ex: contoso.com)"; if(-not $name){return}
    $srv  = Read-Host "Resolver usando DNS (vazio = padrão do sistema)"
    $args = @{ Name=$name; Type=@("A","AAAA","CNAME","MX") }
    if($srv){ $args.Server = $srv }
    $r = Resolve-DnsName @args -ErrorAction SilentlyContinue
    $r | ft -AutoSize
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){ Save-Output "DNS-$name" ($r | Out-String) }
    Pause-Enter
}

function ST-RenewIPClearDNS {
    Show-Header
    Write-Host "Limpando cache DNS..." -ForegroundColor Yellow
    Clear-DnsClientCache
    Write-Host "Renovando DHCP nas interfaces conectadas..." -ForegroundColor Yellow
    Get-NetIPInterface -AddressFamily IPv4 -Connected | ForEach-Object {
        ipconfig /release $_.InterfaceAlias | Out-Null
        ipconfig /renew  $_.InterfaceAlias | Out-Null
    }
    Write-Host "Concluido." -ForegroundColor Green
    Pause-Enter
}

function ST-ResetStack {
    Show-Header
    Write-Host "Este procedimento redefine Winsock e TCP/IP. Pode exigir reinicializacao." -ForegroundColor Yellow
    if((Read-Host "Prosseguir? (digite SIM)") -ne "SIM"){ return }
    netsh winsock reset
    netsh int ip reset
    Write-Host "Feito. Reinicie o computador." -ForegroundColor Green
    Pause-Enter
}

function ST-FirewallRules {
    Show-Header
    Write-Host "Regras de Firewall (Entrada habilitadas por porta)" -ForegroundColor Yellow
    $r = Get-NetFirewallRule -Direction Inbound -Enabled True |
         Get-NetFirewallPortFilter |
         Select Name,Protocol,LocalPort,RemotePort
    $r | ft -AutoSize
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){ Save-Output "FW-Rules" ($r | Out-String) }
    Pause-Enter
}

function ST-LatencyLog {
    Show-Header
    $dest = Read-Host "Destino (IP/Dominio)"; if(-not $dest){return}
    $secs = [int](Read-Host "Duracao em segundos (ex: 300)"); if(-not $secs){return}
    $file = Join-Path $SafTech_LogDir ("Latency-{0}-{1}.csv" -f $dest,(Get-Date -Format "yyyyMMdd-HHmmss"))
    Write-Host "Medindo latencia por $secs segundos..." -ForegroundColor Yellow
    1..$secs | ForEach-Object {
        $tc = Test-Connection $dest -Count 1 -ErrorAction SilentlyContinue
        [pscustomobject]@{
            Timestamp = Get-Date
            Alive     = [bool]$tc
            LatencyMs = if($tc){ $tc.Latency } else { $null }
        } | Export-Csv $file -NoTypeInformation -Append
        Start-Sleep -Seconds 1
    }
    Write-Host "CSV gerado: $file" -ForegroundColor Green
    Pause-Enter
}

function ST-MTUProbe {
    Show-Header
    $host = Read-Host "Host/IP para testar MTU (ex: 8.8.8.8)"; if(-not $host){return}
    $size = 1472  # 1500 - 28 (IP+ICMP)
    while($size -gt 500){
        $res = ping $host -f -l $size
        if($res -match "fragmentation"){ $size -= 10 } else { $size -= 1 }
        Write-Host ("Testando tamanho: {0}" -f $size)
    }
    Write-Host ("MTU efetiva aproximada ~{0}" -f ([int]($size+28))) -ForegroundColor Green
    Pause-Enter
}

function ST-WiFiInfo {
    Show-Header
    Write-Host "Informacoes Wi-Fi" -ForegroundColor Yellow
    netsh wlan show interfaces
    Pause-Enter
}

function ST-SMBServer {
    Show-Header
    Write-Host "Compartilhamentos e sessoes SMB (servidor)" -ForegroundColor Yellow
    $s1 = Get-SmbShare | Select Name,Path,Description
    $s2 = Get-SmbSession | Select ClientComputerName,UserName,NumOpens
    $s1 | ft -AutoSize
    Write-Host "`n--- Sessoes ---`n"
    $s2 | ft -AutoSize
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){
        Save-Output "SMB-Server" (($s1 | Out-String) + "`n--- Sessoes ---`n" + ($s2 | Out-String))
    }
    Pause-Enter
}

function ST-VPNStatus {
    Show-Header
    Write-Host "Conexoes VPN do Windows" -ForegroundColor Yellow
    $vpn = Get-VpnConnection -ErrorAction SilentlyContinue |
           Select Name,ServerAddress,ConnectionStatus,SplitTunneling
    if($vpn){ $vpn | ft -AutoSize } else { Write-Host "Nenhuma conexao VPN configurada." -ForegroundColor DarkYellow }
    Pause-Enter
}

# ===================== SUPORTE DE ENDPOINT (16 FUNÇÕES) =====================

function ST-Inventory {
    Show-Header
    $cs  = Get-CimInstance Win32_ComputerSystem
    $os  = Get-CimInstance Win32_OperatingSystem
    $bio = Get-CimInstance Win32_BIOS
    $c   = Get-CimInstance Win32_Processor
    $d   = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
    $obj = [pscustomobject]@{
      Computer   = $env:COMPUTERNAME
      User       = $cs.UserName
      Manufacturer = $cs.Manufacturer
      Model      = $cs.Model
      Serial     = $bio.SerialNumber
      OS         = "$($os.Caption) $($os.Version)"
      UptimeDays = [int]((Get-Date) - $os.LastBootUpTime).TotalDays
      CPU        = $c.Name
      RAM_GB     = [math]::Round($cs.TotalPhysicalMemory/1GB,1)
      C_Free_GB  = [math]::Round($d.FreeSpace/1GB,1)
    }
    $obj | Format-List
    if(Read-Host "Exportar para CSV? (s/N)" -eq "s"){
        $csv = Join-Path $SafTech_LogDir "Inventory.csv"
        $obj | Export-Csv $csv -Append -NoTypeInformation
        Write-Host "CSV: $csv" -ForegroundColor Green
    }
    Pause-Enter
}

function ST-ListApps {
    Show-Header
    $paths = @(
      "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
      "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"
    )
    $apps = Get-ItemProperty $paths\* -ErrorAction SilentlyContinue |
      Where-Object DisplayName |
      Select-Object DisplayName,DisplayVersion,Publisher,InstallDate |
      Sort-Object DisplayName
    $apps | Out-GridView -Title "Programas instalados (feche a janela para voltar)" -ErrorAction SilentlyContinue
    if(Read-Host "Salvar CSV? (s/N)" -eq "s"){
        $csv = Join-Path $SafTech_LogDir ("Apps-{0}.csv" -f (Get-Date).ToString("yyyyMMdd-HHmmss"))
        $apps | Export-Csv $csv -NoTypeInformation
        Write-Host "CSV: $csv" -ForegroundColor Green
    }
    Pause-Enter
}

function ST-ExportEVTX {
    Show-Header
    $dias = [int](Read-Host "Quantos dias de logs? (padrao 3)") ; if(!$dias){ $dias=3 }
    $ms   = $dias * 24 * 60 * 60 * 1000
    $out  = Join-Path $SafTech_LogDir ("EVTX-{0}" -f (Get-Date -Format "yyyyMMdd-HHmmss"))
    New-Item $out -ItemType Directory -Force | Out-Null
    $logs = "System","Application","Microsoft-Windows-WindowsUpdateClient/Operational","Microsoft-Windows-GroupPolicy/Operational"
    foreach($l in $logs){
      $dest = Join-Path $out ($l.Split('/')[-1] + ".evtx")
      wevtutil epl $l $dest /q:"*[System[TimeCreated[timediff(@SystemTime) <= $ms]]]" 2>$null
    }
    Write-Host "Exportado em: $out" -ForegroundColor Green
    Pause-Enter
}

function ST-StartAutoServices {
    Show-Header
    $svc = Get-Service | Where-Object { $_.StartType -eq 'Automatic' -and $_.Status -ne 'Running' }
    if(-not $svc){ Write-Host "Todos os servicos automaticos estao em execucao." -ForegroundColor Green; Pause-Enter; return }
    $svc | Format-Table Name, Status, StartType
    if(Read-Host "Tentar iniciar todos? (s/N)" -eq "s"){
        $svc | Start-Service -ErrorAction SilentlyContinue
        Get-Service $svc.Name | Format-Table Name, Status
    }
    Pause-Enter
}

function ST-ResetWU {
    Show-Header
    Write-Host "ATENCAO: Reset de componentes do Windows Update." -ForegroundColor Yellow
    if((Read-Host "Confirmar? Digite SIM") -ne "SIM"){ return }
    $ts = Get-Date -Format "yyyyMMdd-HHmmss"
    Stop-Service wuauserv,bits,cryptsvc,msiserver -Force -ErrorAction SilentlyContinue
    foreach($p in @("$env:windir\SoftwareDistribution","$env:windir\System32\catroot2")){
        if(Test-Path $p){
            Rename-Item $p "$p.$ts.bak" -ErrorAction SilentlyContinue
        }
    }
    Start-Service wuauserv,bits,cryptsvc,msiserver
    Write-Host "Concluido. Verifique Atualizacoes." -ForegroundColor Green
    Pause-Enter
}

function ST-ClearSpooler {
    Show-Header
    Stop-Service Spooler -Force -ErrorAction SilentlyContinue
    Remove-Item "C:\Windows\System32\spool\PRINTERS\*" -Force -ErrorAction SilentlyContinue
    Start-Service Spooler
    Write-Host "Fila de impressao limpa." -ForegroundColor Green
    Pause-Enter
}

function ST-DiskSmart {
    Show-Header
    try{
        $pd = Get-PhysicalDisk -ErrorAction Stop | Select FriendlyName,MediaType,HealthStatus,OperationalStatus,Size
        $pd | ft -AutoSize
    }catch{
        $wmi = Get-CimInstance -Namespace root\wmi -Class MSStorageDriver_FailurePredictStatus -ErrorAction SilentlyContinue |
              Select InstanceName, PredictFailure
        if($wmi){ $wmi | ft -AutoSize } else { Write-Host "Info S.M.A.R.T. indisponivel nesta controladora." -ForegroundColor DarkYellow }
    }
    Pause-Enter
}

function ST-TopProcs {
    Show-Header
    Write-Host "Top 10 CPU" -ForegroundColor Yellow
    $topCPU = Get-Process | Sort-Object CPU -Desc | Select-Object -First 10 Name,Id,CPU,PM
    $topCPU | ft -AutoSize
    Write-Host "`nTop 10 Memoria (PM)" -ForegroundColor Yellow
    $topMem = Get-Process | Sort-Object PM -Desc | Select-Object -First 10 Name,Id,CPU,PM
    $topMem | ft -AutoSize
    if(Read-Host "Salvar em arquivo? (s/N)" -eq "s"){
        Save-Output "TopProcs" (($topCPU | Out-String) + "`n" + ($topMem | Out-String))
    }
    Pause-Enter
}

function ST-BigFoldersProfile {
    Show-Header
    $root = $env:USERPROFILE
    Write-Host "Calculando tamanhos no perfil: $root (pode demorar)..." -ForegroundColor Yellow
    $dirs = Get-ChildItem $root -Directory -ErrorAction SilentlyContinue
    $res = foreach($d in $dirs){
        $sum = (Get-ChildItem $d.FullName -Recurse -ErrorAction SilentlyContinue |
                 Measure-Object Length -Sum).Sum
        [pscustomobject]@{ Path=$d.FullName; GB=[math]::Round(($sum/1GB),2) }
    }
    $top = $res | Sort-Object GB -Desc | Select-Object -First 20
    $top | ft -AutoSize
    if(Read-Host "Salvar CSV? (s/N)" -eq "s"){
        $csv = Join-Path $SafTech_LogDir ("TopPastasPerfil-{0}.csv" -f (Get-Date).ToString("yyyyMMdd-HHmmss"))
        $top | Export-Csv $csv -NoTypeInformation
        Write-Host "CSV: $csv" -ForegroundColor Green
    }
    Pause-Enter
}

function ST-OneDriveReset {
    Show-Header
    $exe = Join-Path $env:LOCALAPPDATA "Microsoft\OneDrive\OneDrive.exe"
    if(!(Test-Path $exe)){ Write-Host "OneDrive.exe nao encontrado." -ForegroundColor DarkYellow; Pause-Enter; return }
    & $exe /reset
    Start-Sleep 8
    & $exe
    Write-Host "OneDrive reiniciado." -ForegroundColor Green
    Pause-Enter
}

function ST-TeamsCache {
    Show-Header
    Write-Host "Limpando cache do Microsoft Teams (classico e novo)..." -ForegroundColor Yellow
    taskkill /F /IM Teams.exe /IM ms-teams.exe /IM Update.exe 2>$null
    Remove-Item "$env:APPDATA\Microsoft\Teams\*" -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item "$env:LOCALAPPDATA\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\*" -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Concluido. Abra o Teams novamente." -ForegroundColor Green
    Pause-Enter
}

function ST-OutlookRebuildOST {
    Show-Header
    Write-Host "ATENCAO: Vai recriar arquivos OST (resincroniza). O Outlook sera fechado." -ForegroundColor Yellow
    if((Read-Host "Confirmar? Digite SIM") -ne "SIM"){ return }
    taskkill /F /IM OUTLOOK.EXE 2>$null
    $ost = Join-Path $env:LOCALAPPDATA "Microsoft\Outlook"
    Get-ChildItem $ost -Filter *.ost -ErrorAction SilentlyContinue |
      Rename-Item -NewName { $_.Name + ".bak" } -ErrorAction SilentlyContinue
    Start-Process outlook.exe
    Write-Host "Outlook iniciado para re-sync." -ForegroundColor Green
    Pause-Enter
}

function ST-MapDrive {
    Show-Header
    Write-Host "[1] Mapear unidade" ; Write-Host "[2] Remover todas as mapeadas"
    $op = Read-Host "Opcao"; if($op -eq "2"){ net use * /delete /y; Write-Host "Removidas." -ForegroundColor Green; Pause-Enter; return }
    $share = Read-Host "Caminho do compartilhamento (\\servidor\pasta)"; if(!$share){return}
    $drv = Read-Host "Letra (ex: X)"; if(!$drv){return}
    $cred = Read-Host "Usar credenciais? (s/N)"
    if($cred -eq "s"){
        $c = Get-Credential
        New-PSDrive -Name $drv -PSProvider FileSystem -Root $share -Persist -Credential $c -ErrorAction SilentlyContinue
    } else {
        New-PSDrive -Name $drv -PSProvider FileSystem -Root $share -Persist -ErrorAction SilentlyContinue
    }
    Write-Host "Concluido." -ForegroundColor Green
    Pause-Enter
}

function ST-PSRemotingBatch {
    Show-Header
    $list = Read-Host "Computadores (separe por virgula) ex: PC01,PC02"
    if(-not $list){ return }
    $cmd  = Read-Host "Comando PowerShell a executar (ex: Get-Service wuauserv)"
    if(-not $cmd){ $cmd = "hostname" }
    $sb = [ScriptBlock]::Create($cmd)
    $pcs = $list.Split(",") | ForEach-Object { $_.Trim() } | Where-Object {$_}
    Invoke-Command -ComputerName $pcs -ScriptBlock $sb -ErrorAction SilentlyContinue |
      Format-Table -AutoSize
    Pause-Enter
}

function ST-BitLockerStatus {
    Show-Header
    try {
      $r = Get-BitLockerVolume | Select MountPoint,VolumeStatus,ProtectionStatus,EncryptionMethod,AutoUnlockEnabled
      $r | ft -AutoSize
    } catch {
      Write-Host "BitLocker cmdlets indisponiveis nesta edicao do Windows." -ForegroundColor DarkYellow
    }
    Pause-Enter
}

function ST-ADQuick {
    Show-Header
    if(-not (Get-Module -ListAvailable -Name ActiveDirectory)){
        Write-Host "Modulo ActiveDirectory nao encontrado neste host." -ForegroundColor DarkYellow
        Pause-Enter; return
    }
    Import-Module ActiveDirectory
    $u = Read-Host "SAM/UPN do usuario (ex: j.silva ou j.silva@dominio)"
    if(-not $u){ return }
    Write-Host "[1] Desbloquear conta" ; Write-Host "[2] Resetar senha + exigir troca no logon" ; Write-Host "[0] Voltar"
    $op = Read-Host "Opcao"
    switch($op){
        "1" { Unlock-ADAccount $u -ErrorAction SilentlyContinue; Write-Host "Conta desbloqueada (se estava bloqueada)." -ForegroundColor Green }
        "2" {
            $pwd = Read-Host "Nova senha temporaria" -AsSecureString
            try{
                Set-ADAccountPassword $u -Reset -NewPassword $pwd
                Set-ADUser $u -ChangePasswordAtLogon $true
                Write-Host "Senha redefinida e troca exigida." -ForegroundColor Green
            }catch{ Write-Host ("Falha ao redefinir senha: {0}" -f $_.Exception.Message) -ForegroundColor Red }
        }
        default { }
    }
    Pause-Enter
}

# ------------------ Menu ------------------
function SafTech-Menu {
    while($true){
        Show-Header
        Write-Host "=== Redes ==="
        Write-Host "[1]  Info de NIC / IP"
        Write-Host "[2]  Rotas + ARP"
        Write-Host "[3]  Portas em escuta"
        Write-Host "[4]  Teste de conectividade (ping detalhado)"
        Write-Host "[5]  Teste de PORTA TCP"
        Write-Host "[6]  Traceroute"
        Write-Host "[7]  Varredura /24 (hosts vivos)"
        Write-Host "[8]  Resolver DNS"
        Write-Host "[9]  Renovar IP + Limpar DNS"
        Write-Host "[10] Reset pilha TCP/IP (requer reboot)"
        Write-Host "[11] Regras de Firewall (entrada)"
        Write-Host "[12] Log de Latencia -> CSV"
        Write-Host "[13] Descobrir MTU (PMTUD manual)"
        Write-Host "[14] Info Wi-Fi"
        Write-Host "[15] SMB (shares & sessoes)"
        Write-Host "[16] Status VPN"

        Write-Host "`n=== Suporte de endpoint ==="
        Write-Host "[17] Inventario rapido -> CSV"
        Write-Host "[18] Programas instalados -> CSV"
        Write-Host "[19] Exportar Logs EVTX (3-30 dias)"
        Write-Host "[20] Servicos automaticos parados (start)"
        Write-Host "[21] Reset Windows Update"
        Write-Host "[22] Limpar fila de impressao (Spooler)"
        Write-Host "[23] Saude do disco (S.M.A.R.T.)"
        Write-Host "[24] Top CPU/Memoria agora"
        Write-Host "[25] Maiores pastas do perfil"
        Write-Host "[26] OneDrive reset"
        Write-Host "[27] Teams - limpar cache"
        Write-Host "[28] Outlook - recriar OST"
        Write-Host "[29] Mapear/Remover unidade de rede"
        Write-Host "[30] PSRemoting em lote"
        Write-Host "[31] BitLocker - status"
        Write-Host "[32] AD - desbloquear/reset senha"
        Write-Host "[0]  Sair"

        $opt = Read-Host "Escolha uma opcao"
        switch($opt){
            "1"  { ST-NICInfo }
            "2"  { ST-RoutesARP }
            "3"  { ST-ListeningPorts }
            "4"  { ST-TestPing }
            "5"  { ST-TestPort }
            "6"  { ST-Traceroute }
            "7"  { ST-ScanSubnet }
            "8"  { ST-DNSResolve }
            "9"  { ST-RenewIPClearDNS }
            "10" { ST-ResetStack }
            "11" { ST-FirewallRules }
            "12" { ST-LatencyLog }
            "13" { ST-MTUProbe }
            "14" { ST-WiFiInfo }
            "15" { ST-SMBServer }
            "16" { ST-VPNStatus }

            "17" { ST-Inventory }
            "18" { ST-ListApps }
            "19" { ST-ExportEVTX }
            "20" { ST-StartAutoServices }
            "21" { ST-ResetWU }
            "22" { ST-ClearSpooler }
            "23" { ST-DiskSmart }
            "24" { ST-TopProcs }
            "25" { ST-BigFoldersProfile }
            "26" { ST-OneDriveReset }
            "27" { ST-TeamsCache }
            "28" { ST-OutlookRebuildOST }
            "29" { ST-MapDrive }
            "30" { ST-PSRemotingBatch }
            "31" { ST-BitLockerStatus }
            "32" { ST-ADQuick }

            "0"  { break }
            default { Write-Host "Opcao invalida." -ForegroundColor Red; Start-Sleep 1 }
        }
    }
}

# ------------------ Exec ------------------
SafTech-Menu
