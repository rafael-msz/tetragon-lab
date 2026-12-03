# scripts/carrega-lab.ps1 -- le o kit\lab.env e prepara as variaveis do PowerShell (Windows).
# Nao rode este arquivo direto: os blocos [WIN] do guia o carregam com
#   . ([scriptblock]::Create((Get-Content -Raw "$PASTA\scripts\carrega-lab.ps1")))
# (assim funciona mesmo com a execucao de scripts bloqueada no Windows).
# Cria uma variavel para cada linha do lab.env ($IP_101, $ADMIN_L1...) e, conforme a PLATAFORMA:
#   $H101 $H102 $H103  endereco para o SSH de cada maquina   (Proxmox: o IP; VirtualBox: 127.0.0.1)
#   $P101 $P102 $P103  porta do SSH                          (Proxmox: 22;   VirtualBox: PORTA_10x)
#   $PAINEL            endereco do painel do Wazuh
#   $VBM               caminho do VBoxManage.exe (so no VirtualBox: snapshots e Rede NAT)
if (-not $PASTA) { $PASTA = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local' }
if (-not (Test-Path "$PASTA\kit\lab.env")) { Write-Host "NAO ACHEI $PASTA\kit\lab.env : confira a pasta (passo 1.2 do guia)"; return }
Get-Content "$PASTA\kit\lab.env" | ForEach-Object {
  $l = ($_ -split '#')[0].Trim()
  if ($l -match '^([A-Z_0-9]+)=(.*)$') { Set-Variable -Name $Matches[1] -Value $Matches[2].Trim() -Scope Global }
}
if ($PLATAFORMA -eq 'virtualbox') {
  $global:H101 = '127.0.0.1'; $global:H102 = '127.0.0.1'; $global:H103 = '127.0.0.1'
  $global:P101 = $PORTA_101; $global:P102 = $PORTA_102; $global:P103 = $PORTA_103
  $global:PAINEL = "https://127.0.0.1:$PORTA_PAINEL"
} else {
  $global:H101 = $IP_101; $global:H102 = $IP_102; $global:H103 = $IP_103
  $global:P101 = 22; $global:P102 = 22; $global:P103 = 22
  $global:PAINEL = "https://$IP_102"
}
$global:PASTA = $PASTA
$global:VBM = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'   # so usado no VirtualBox
"lab.env: plataforma=$PLATAFORMA  VM101=${H101}:$P101  VM102=${H102}:$P102  atacante=${H103}:$P103  painel=$PAINEL"
