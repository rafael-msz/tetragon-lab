# Operação do dia a dia

**[101]** = terminal de root na VM 101 ([WIN] `ssh -p $P101 "$ADMIN_L1@$H101"` e `sudo -i`). **[102]** = VM 102. **[PVE]** = Proxmox. **[WIN]** = PowerShell, começando pela linha de carga do guia (passo 1.2).

## Ligar e desligar o lab

| O quê | No Proxmox | No VirtualBox |
|---|---|---|
| Ligar | [PVE] `qm start 102` e, **1 minuto depois**, `qm start 101`. O atacante só quando for atacar: `pct start 103` | [WIN] `& $VBM startvm wazuh --type headless`, 1 minuto depois `& $VBM startvm EBPF --type headless`; o atacante: `& $VBM startvm atacante --type headless` |
| Desligar | [PVE] `pct stop 103; qm shutdown 101; qm shutdown 102` | [WIN] `foreach ($v in 'atacante','EBPF','wazuh') { & $VBM controlvm $v acpipowerbutton }` |
| Conferir depois de ligar | [101] `hp-verifica-l1` (espere ~3 min o Wazuh subir) | o mesmo |

Desligue a VM 101 quando não estiver usando o lab: a isca tem saída de rede (`ARQUITETURA.md`, "Limites").

## Ver os alertas

- **Painel:** o endereço que a linha de carga mostra em `painel=` (Proxmox: `https://IP_102`; VirtualBox: `https://127.0.0.1:8443`), usuário `admin` (senha no seu cofre).
  - **Threat Hunting → Events:** a lista de alertas. Buscas prontas em `docs/CAMPOS.md` e `docs/TESTES.md`.
  - **Agents:** o estado do agente `honeypot` (deve estar **Active**).
- **Terminal:** [102] `sudo tail -f /var/ossec/logs/alerts/alerts.json` (Ctrl+C para sair).

## Políticas do Tetragon

O lab começa sem políticas. Há três lugares para elas (detalhes e comandos em `kit/exemplos-politicas/README.md`):

| Pasta (VM 101) | Quando é carregada | Para quê |
|---|---|---|
| `/etc/tetragon/tetragon.tp.d` | sempre (ao iniciar o Tetragon) e com `tetra tracingpolicy add` | as suas políticas permanentes |
| `/usr/local/lib/hp/contencao` | pela escalada automática, ou por `hp-periodo contencao` | contenção |
| `/usr/local/lib/hp/corte` | por `hp-periodo corte on` | corte de sessão |

Depois de pôr ou tirar um `.yaml` das duas últimas: `hp-politicas-hash`.

## Período de coleta

| Comando ([101]) | Efeito |
|---|---|
| `hp-periodo status` | lista as políticas carregadas no Tetragon |
| `hp-periodo monitoramento` | **repouso (padrão):** tira as políticas de contenção. A contenção só entra pela escalada |
| `hp-periodo contencao` | carrega a contenção desde já e a deixa no `tetragon.tp.d` (como `hp-contencao-<arquivo>.yaml`), para valer também depois de um reboot: o 1º escape também é bloqueado |

## Escalada automática

**Como está configurada:**

1. **Regras-gatilho** (VM 102, `tetragon_zz_escalada_rules.xml` e `tetragon_rules.xml`): 110041 e 110042 (login na isca + uso do Docker) e 110103 e 110104 (cadeias com escrita sensível, que dependem da política `escape-mount`).
2. **Bloco do `ossec.conf` do manager** (VM 102, `/var/ossec/etc/ossec.conf`, vem de `kit/vm102/ossec.conf`):
   ```xml
   <command>
     <name>hp-escalada</name>
     <executable>hp-escalada-contencao.sh</executable>
     <timeout_allowed>no</timeout_allowed>
   </command>
   <active-response>
     <command>hp-escalada</command>
     <location>local</location>
     <rules_id>110041,110042,110103,110104</rules_id>
   </active-response>
   ```
   `location local` = o script roda no **agente** que gerou o alerta (a VM 101). Para mudar os gatilhos, edite o `rules_id` e reinicie o manager.
3. **A Active Response** (VM 101, `/var/ossec/active-response/bin/hp-escalada-contencao.sh`): confere o hash da pasta, copia cada `.yaml` para dentro do contêiner do Tetragon e o carrega com `tetra tracingpolicy add`. Pula o que já está carregado. Registra em `/var/log/hp/active-response.log` (regras 110033 e 110035).
4. **A pasta das políticas:** `/usr/local/lib/hp/contencao` (todo `.yaml` dela; hash em `SHA256SUMS`, gerado pelo `hp-politicas-hash`).

**Quanto tempo a contenção fica:** até você rodar `hp-periodo monitoramento`, ou até o Tetragon reiniciar (`docker restart tetragon`, reboot da VM 101). Ela é carregada ao vivo e **não** vai para o `tetragon.tp.d`. Enquanto estiver carregada, uma nova cadeia só registra "ja carregada".

## Corte de sessão

| Comando ([101]) | Efeito |
|---|---|
| `hp-periodo corte on` | carrega todo `.yaml` de `/usr/local/lib/hp/corte` e liga o respondedor. Sem nenhum `.yaml`, avisa e não liga |
| `hp-periodo corte off` | desliga (padrão) |
| `hp-periodo corte status` | mostra se está ligado |
| `tail -f /var/log/hp/corte-sessao.log` | acompanha os cortes |

O respondedor (`hp-corte-sessao`) só age sobre a política cujo nome está em `CORTE_POLITICA` no `/etc/hp/lab.env` (padrão `corte-sessao`). Se a sua política tiver outro nome, mude essa linha e rode `hp-periodo corte off; hp-periodo corte on`. O corte não sobrevive a reboot nem ao restart do Tetragon.

## Webhook

Há **dois caminhos** até o mesmo receptor de teste (`hp-webhook-receptor`, VM 102, porta 8099), que grava tudo em `/var/log/hp-webhook/recebidos.jsonl`:

| | Integração do manager | Notifications do indexer |
|---|---|---|
| Quem envia | o `wazuh-integratord` (manager) | o plugin Notifications do *indexer*, acionado pelo painel |
| Quando | **todo** alerta que passa no filtro (aqui: nível ≥ 12), na hora | quando um **monitor** do painel acha resultados, ou no botão de teste |
| O que envia | o alerta inteiro, em JSON | um **texto** que você escreve (com variáveis do monitor) |
| Onde se configura | `ossec.conf` do manager, bloco `<integration>` | o painel: **Explore → Notifications** e **Explore → Alerting** |
| No receptor | `"caminho": "/wazuh"`, `"alerta": {…}` | `"caminho": "/notifications"`, `"texto": "…"` |
| Bom para | encaminhar cada alerta grave a outro sistema (SOAR, chat) | um aviso resumido, com o seu texto, quando uma busca der resultado |

**Envio manual pela linha de comando** (simula qualquer um dos dois):

```bash
# [102]
curl -s -X POST -H 'Content-Type: application/json' -d '{"teste":"mensagem manual","nivel":12}' http://127.0.0.1:8099/manual; echo
sudo tail -n 1 /var/log/hp-webhook/recebidos.jsonl
```

**Deve aparecer:** `{"ok":true}` e a linha com `"caminho": "/manual"`.

**Integração do manager** (já configurada pelo guia):

```xml
<integration>
  <name>custom-webhook</name>
  <hook_url>http://127.0.0.1:8099/wazuh</hook_url>
  <level>12</level>
  <alert_format>json</alert_format>
</integration>
```

Para mudar o nível mínimo, edite o `<level>` e reinicie o manager. Falhas de entrega ficam em `/var/ossec/logs/integrations.log`.

**Canal pelo painel (Notifications):** o guia (Fase 7.2) cria o canal `hp-webhook-receptor` pelo `hp-canal-webhook`. Para criar ou conferir **pela interface**:

1. No painel, menu ☰ → **Explore → Notifications → Channels** → **Create channel**. **[a confirmar]** os nomes exatos no painel 4.14.
2. **Name:** `hp-webhook-receptor`. **Channel type:** **Custom webhook**.
3. **Define endpoints by:** Webhook URL. **Webhook URL:** `http://127.0.0.1:8099/notifications` (ou `http://IP_102:8099/notifications`, se o guia precisou desse caminho no 7.2).
4. **Method:** POST. **Webhook headers:** `Content-Type` = `text/plain`.
5. **Send test message**: no receptor aparece uma linha `"caminho": "/notifications"` com o texto de teste. **Create**.

**Monitor com a sua mensagem** (envia pelo canal quando uma busca achar alertas):

1. Menu ☰ → **Explore → Alerting → Monitors** → **Create monitor**.
2. **Name:** `honeypot-graves`. **Monitor type:** Per query monitor. **Monitor defining method:** Extraction query editor. **Schedule:** a cada 1 minuto.
3. **Data source / Index:** `wazuh-alerts-*`. **Query:**
   ```json
   {
     "size": 0,
     "query": { "bool": { "filter": [
       { "range": { "rule.level": { "gte": 12 } } },
       { "range": { "timestamp": { "gte": "{{period_end}}||-1m", "lte": "{{period_end}}" } } }
     ] } }
   }
   ```
4. **Triggers → Add trigger:** Name `achou`; Severity `1`; condição `ctx.results[0].hits.total.value > 0`.
5. **Actions:** Channel `hp-webhook-receptor`; **Message:** o seu texto, por exemplo:
   ```
   Honeypot: {{ctx.results.0.hits.total.value}} alerta(s) de nivel >= 12 no ultimo minuto ({{ctx.periodStart}} a {{ctx.periodEnd}}).
   ```
6. **Create**. Provoque um alerta grave (ex.: o T3 do `TESTES.md`, que gera a 110040) e, em até 2 minutos, confira o receptor: uma linha `"caminho": "/notifications"` com o seu texto.

**[a confirmar]** os nomes dos campos e das variáveis (`{{ctx…}}`) do Alerting no painel 4.14.

## A isca

| O quê | Como ([101]) |
|---|---|
| Recriar a isca do zero (~3 min) | `systemd-run --unit=hp-rebuild-l2 --collect /usr/local/sbin/hp-rebuild-l2` e acompanhar com `journalctl -u hp-rebuild-l2 -f -o cat` |
| Guardar o que o atacante deixou antes de recriar | `hp-export-l2` (em `/var/lib/hp-evidencias`; o `hp-rebuild-l2` já faz isso sozinho) |
| Trocar as credenciais da isca | `nano /etc/hp/isca-ssh.conf` e depois `hp-isca-ssh`. Use só senhas fracas e falsas |
| Entrar na isca como administrador | `docker exec -it host-falso bash` (sair: `exit`) |

## Voltar ao estado limpo

> **No Proxmox:** [PVE] `qm rollback 101 ouro-AAAAMMDD`, `qm rollback 102 ouro-AAAAMMDD` e `pct rollback 103 ouro-AAAAMMDD` (o nome aparece em `qm listsnapshot 101`). Depois, `qm start` nas VMs.
> **No VirtualBox:** desligue as VMs; [WIN] `foreach ($v in 'EBPF','wazuh','atacante') { & $VBM snapshot $v restore ouro-AAAAMMDD }` (o nome aparece em `& $VBM snapshot EBPF list`).

## Nunca faça

- Reiniciar `docker`, `containerd` ou `sysbox` na VM 101 sem rodar o `hp-rebuild-l2` em seguida (`PROBLEMAS.md`, P10).
- `apt upgrade` sem conferir depois `uname -r` (7.0.0-42) e as versões travadas (`apt-mark showhold`).
- Reaproveitar as credenciais da isca em qualquer outro lugar.
- Deixar a VM 101 ligada sem uso: a isca tem saída de rede.
