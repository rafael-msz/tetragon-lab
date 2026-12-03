# Problemas conhecidos: sintoma, causa e solução

Os códigos (P1, P2…) são citados no `GUIA_INSTALACAO.md`. Os rótulos ([WIN], [PVE], [101], [102], [ATK]) estão explicados no começo do guia.

---

**P1. O instalador do Wazuh termina com `ERROR: Could not load the changes.`**
- **Causa:** máquina lenta. O banco de dados (*indexer*) fica com as senhas de demonstração, e os outros serviços já usam as novas: aparece `401 Unauthorized` no `filebeat test output`.
- **Solução** (VM 102), com os clientes parados:
  ```bash
  sudo systemctl stop filebeat wazuh-dashboard wazuh-manager
  sudo JAVA_HOME=/usr/share/wazuh-indexer/jdk/ /usr/share/wazuh-indexer/plugins/opensearch-security/tools/securityadmin.sh \
    -f /etc/wazuh-indexer/backup/internal_users.yml -t internalusers -icl -nhnv \
    -cacert /etc/wazuh-indexer/certs/root-ca.pem -cert /etc/wazuh-indexer/certs/admin.pem \
    -key /etc/wazuh-indexer/certs/admin-key.pem -h 127.0.0.1
  D=/etc/wazuh-indexer/opensearch-security; sudo cp -a $D/internal_users.yml $D/internal_users.yml.demo
  sudo install -o wazuh-indexer -g wazuh-indexer -m 640 /etc/wazuh-indexer/backup/internal_users.yml $D/internal_users.yml
  sudo systemctl start wazuh-manager filebeat wazuh-dashboard
  ```
  Deve aparecer `Done with success`. Depois, siga o passo 2.4 do guia.

**P2. O indexer não sobe depois de reiniciar a VM 102** (`systemctl is-active wazuh-indexer` dá `failed`; o log tem `AccessDeniedException: /etc/wazuh-indexer/backup`).
- **Causa:** o instalador deixa um diretório de backup dentro da configuração.
- **Solução:** `sudo mv /etc/wazuh-indexer/backup /root/wazuh-indexer-backup` e `sudo systemctl start wazuh-indexer`. Espere 2 minutos.

**P3. Foi instalado o Wazuh 4.14.11 em vez do 4.14.10.**
- **Causa:** usar o instalador do site (`packages.wazuh.com/4.14/wazuh-install.sh`), que hoje instala a 4.14.11; ou um `apt upgrade` sem o `apt-mark hold`.
- **Solução:** use só o `kit/vm102/wazuh-install.sh-4.14.10` (SHA256 `db5f8d37…`). Se já instalou a versão errada, volte ao snapshot anterior ou recrie a VM 102.

**P4. O `apt-get update` dá `Err:` ou `Could not connect`, um download falha, ou um hash da Fase 1 não bate.**
- **Causa:** o espelho do Ubuntu está fora do ar (em 30/11/2026, o `archive.ubuntu.com` não respondia), o arquivo saiu do endereço (versões antigas mudam de lugar) ou o arquivo publicado mudou.
- **Solução:**
  - para o espelho, troque `MIRROR` no `lab.env` (ex.: `http://br.archive.ubuntu.com/ubuntu` ou `http://archive.ubuntu.com/ubuntu`) e refaça o passo;
  - se a ISO do 26.04 não baixar de nenhum dos dois endereços do guia, procure `ubuntu-26.04-live-server-amd64.iso` em <https://old-releases.ubuntu.com/releases/> e confira o hash;
  - se um hash não bater mesmo depois de baixar de novo, **não siga**: o arquivo não é o validado.

**P5. Depois do reboot, `uname -r` não mostra `7.0.0-42-generic`.**
- **Causa:** o GRUB não achou a entrada com esse nome.
- **Solução** (root, VM 101): `grep -E "menuentry|submenu" /boot/grub/grub.cfg | cut -c1-100`. Ache o texto exato da entrada do 7.0.0-42, ajuste o `GRUB_DEFAULT` em `/etc/default/grub` (formato `"Advanced options for Ubuntu>Ubuntu, with Linux 7.0.0-42-generic"`), rode `update-grub` e `reboot`.

**P6. Um `docker pull …@sha256:…` falha** (`manifest unknown` ou `not found`).
- **Causa:** a imagem com aquele digest foi retirada do registro.
- **Solução:** peça a quem montou o lab original o arquivo `imagens-lab.tar.zst` e carregue-o com `zstd -dc imagens-lab.tar.zst | docker load`. Sem ele, a versão exata não pode ser reproduzida: anote no relatório.

**P7. `REMOTE HOST IDENTIFICATION HAS CHANGED!` ao entrar por SSH.**
- **Causa:** a máquina foi recriada com o mesmo endereço e tem uma "impressão digital" nova.
- **Solução** ([WIN], depois da linha de carga):
  - Proxmox: `ssh-keygen -R $IP_102` (ou `$IP_101`, `$IP_103`, `$PVE_IP`);
  - VirtualBox: `ssh-keygen -R "[127.0.0.1]:$P102"` (ou `$P101`, `$P103`).
  
  Entre de novo, respondendo `yes`.

**P8. `Permission denied (publickey)` ao entrar na VM 102 (Proxmox).**
- **Causa:** a chave do seu PC não estava em `/root/chave-notebook.pub` quando a VM foi criada.
- **Solução:**
  1. Refaça o bloco [WIN] do passo 1.4 ("No Proxmox").
  2. Apague a VM: interface → 102 → More → Remove, ou [PVE] `qm stop 102; qm destroy 102`.
  3. Refaça o 2.1.

**P9. A escalada ou o corte dizem que o hash não confere** (`ERRO: hash das politicas de contencao nao confere`, alerta 110035, ou `hash nao confere em /usr/local/lib/hp/corte`).
- **Causa:** um `.yaml` foi posto, tirado ou mudado na pasta sem gerar o `SHA256SUMS` de novo.
- **Solução** (root, VM 101): `hp-politicas-hash` e, para conferir, `hp-politicas-hash --conferir`. Se você não mexeu na pasta, veja quem mexeu (alertas 550, 553 e 554 do Wazuh, com o caminho do arquivo).

**P10. A isca para de responder, ou `docker exec host-falso …` dá `unsafe procfs detected`.**
- **Causa:** `docker`, `containerd` ou `sysbox` foram reiniciados (por você ou por uma atualização) e o Sysbox perdeu o contêiner.
- **Solução** (root, VM 101): `systemd-run --unit=hp-rebuild-l2 --collect /usr/local/sbin/hp-rebuild-l2` e depois `hp-verifica-l1`.

**P11. Uma cadeia não dispara a escalada** (o `active-response.log` não ganha linha nova).
- **Causa:** menos de 10 minutos desde a última cadeia: o Wazuh ainda "lembra" dos eventos anteriores e não repete a correlação; ou a contenção já está carregada (aí o log diz `ja carregada`).
- **Solução:** espere 10 minutos e repita, ou reinicie o manager ([102] `sudo systemctl restart wazuh-manager` e espere 1 minuto). Confira também `hp-periodo status`.

**P12. A escalada só registra `AVISO: nenhuma politica`.**
- **Causa:** a pasta `/usr/local/lib/hp/contencao` está vazia (é o estado em que o lab é entregue).
- **Solução:** ponha as suas políticas de contenção (ou os exemplos) nela e rode `hp-politicas-hash`: `kit/exemplos-politicas/README.md`.

**P13. O agente aparece `Disconnected` no Wazuh.**
- **Solução:**
  1. [101] `systemctl status wazuh-agent` e `grep -E "ERROR|Connected" /var/ossec/logs/ossec.log | tail`.
  2. Confira se o `<address>` do agente é o `IP_102`: `grep address /var/ossec/etc/ossec.conf`.
  3. Reinicie: `systemctl restart wazuh-agent`.

**P14. O painel não abre.**
- **Endereço:** Proxmox `https://IP_102`; VirtualBox `https://127.0.0.1:8443` (a linha de carga mostra em `painel=`).
- **Solução:** [102] `systemctl is-active wazuh-dashboard wazuh-indexer`. O indexer leva até 3 minutos depois do boot. Não rode programas pesados na VM 102. No VirtualBox, confira também o P19.

**P15. Bloco colado na janela errada.**
- **Sintomas:**
  - **Bloco Linux no PowerShell:** `O token '&&' não é um separador…`, `sed não é reconhecido` ou `'.' não é reconhecido`.
  - **Bloco [WIN] no Git Bash ou no MSYS2** (prompt `usuario@PC UCRT64 ~` ou `MINGW64`): `scp: stat local "\kit\..."`, porque o `$PASTA` fica vazio fora do PowerShell.
  - **Bloco [WIN] sem a linha de carga:** `ssh` mostra só `usage: ssh [-46AaCf…]`, ou o `scp` dá `@:: No such file or directory` (as variáveis estão vazias). Rode a linha de carga (passo 1.2) e repita.
  - **Bloco [WIN] dentro do Proxmox ou de uma VM:** `Permission denied (publickey)` (a chave usada é a da máquina Linux, não a do seu Windows) e `scp: stat local "\\kit\\…": No such file or directory`.
- **Solução:** olhe o **prompt** antes de colar (tabela no começo do guia). Os blocos **[WIN]** rodam só no PowerShell. Os blocos **[PVE]**, **[101]**, **[102]** e **[ATK]** rodam **dentro** da máquina: entre antes, e use `exit` para voltar. Nada se estraga: rode de novo na janela certa.

**P16. Os comandos da VM 101 dão `Permission denied` ou `command not found` para `docker` e `hp-…`.**
- **Causa:** você não está como root.
- **Solução:** rode `sudo -i` antes. O prompt deve terminar em `#`.

**P17. Sem DNS na VM** (`SEM DNS`, `Temporary failure resolving`, ou o instalador do Wazuh parado ~8 min por etapa e terminando com `ERROR: Cannot import Wazuh GPG key`).
- **Causa:** o DNS do `lab.env` não responde. Muitos roteadores (ex.: `192.168.0.1`) não respondem ao DNS de máquinas com IP fixo; algumas redes (ex.: a de uma faculdade) bloqueiam DNS externo, como o `1.1.1.1`.
- **Teste** (na VM): `getent hosts packages.wazuh.com || echo SEM_DNS`. Para testar um servidor específico: `resolvectl query packages.wazuh.com`.
- **Solução:**
  1. Proxmox: use `DNS=1.1.1.1`. VirtualBox: se o `1.1.1.1` não responder, teste o DNS do próprio VirtualBox, `10.0.50.1` **[a confirmar]**, ou o DNS que a rede da faculdade indicar.
  2. [WIN] mude o `DNS` no `lab.env`.
  3. **VM criada pelo cloud-init (VM 102 no Proxmox), ainda sem nada instalado:** [PVE] `qm stop 102; qm destroy 102 --purge 1`, [WIN] `ssh-keygen -R $IP_102`, e refaça a Fase 2 desde o 2.1.
  4. **VM instalada pela ISO:** dentro dela, `sudo sed -i -E 's/^(\s*- )[0-9.]+$/\1NOVO_DNS/' /etc/netplan/*.yaml && sudo netplan apply` (troca a linha `- 1.1.1.1` da lista `nameservers`; troque `NOVO_DNS` pelo endereço) **[a confirmar]**.
  5. **CT 103 (Proxmox):** [PVE] `pct set 103 --nameserver 1.1.1.1` e reinicie o CT.

**P18. VirtualBox: as VMs estão muito lentas, ou aparece uma tartaruga verde na barra de baixo da janela da VM.**
- **Causa:** o Hyper-V do Windows está ligado, e o VirtualBox roda por cima dele.
- **Solução:** refaça o passo 0B.2 do guia e reinicie o computador.

**P19. VirtualBox: `ssh: connect to host 127.0.0.1 port 2201: Connection refused` (ou 2202, 2203, ou o painel em 8443).**
- **Causa:** a VM está desligada, o adaptador de rede dela não está na **Rede NAT HoneypotNAT**, o IP fixo dela não é o da tabela do 0B.4, ou falta a regra de redirecionamento.
- **Solução:**
  1. Confira se a VM está ligada e se a janela dela mostra `<nome> login:`.
  2. VirtualBox → a VM → **Configurações → Rede**: "Rede NAT", "HoneypotNAT".
  3. [WIN] `& $VBM natnetwork list`: as quatro regras do 0B.4 devem aparecer. Se faltar, rode de novo o bloco do 0B.4.
  4. Dentro da VM (pela janela dela): `ip -4 addr` deve mostrar o IP da tabela.

**P20. O canal do Notifications não entrega ao receptor** (o `hp-canal-webhook testar` dá erro, ou nada chega com `"caminho": "/notifications"`).
- **Causa provável:** o indexer recusa enviar para `127.0.0.1`.
- **Solução:** o bloco "só se o teste acima falhou" do passo 7.2 do guia (o receptor passa a escutar também no `IP_102`). No Proxmox, isso deixa o receptor visível na rede de casa: ele só grava o que recebe.

**P21. `cd: /home/vmadmin/vm101: No such file or directory`, seguido de vários `install: cannot stat …`** (ou `PARE: o lab.env diz ADMIN_L1=…` no 3.4).
- **Causa:** o `ADMIN_L1` do `lab.env` não é o usuário criado no instalador do Ubuntu (tela "Pick a username"). Os blocos [101] procuram os arquivos em `/home/$ADMIN_L1`.
- **Solução:**
  1. [101] (root) `sed -i "s/^ADMIN_L1=.*/ADMIN_L1=$SUDO_USER/" /etc/hp/lab.env && grep ^ADMIN_L1 /etc/hp/lab.env`
  2. No Windows, corrija o mesmo valor em `kit\lab.env`.
  3. Refaça desde o 3.5: os blocos podem ser repetidos sem estragar nada.
