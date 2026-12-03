# Políticas do Tetragon: exemplos

O lab é instalado **sem nenhuma política** (`/etc/tetragon/tetragon.tp.d` vazio). Sem política, o Tetragon já registra toda execução (`process_exec`) e todo fim de processo (`process_exit`). As políticas acrescentam o resto: arquivos, conexões, chamadas do kernel e ações (matar, negar).

Estes arquivos são as políticas da versão 1 do lab, validadas no kernel 7.0.0-42 com o Tetragon v1.7.0. Use-os como modelo para escrever as suas. Cada uma tem os comentários de como foi testada no próprio `.yaml`.

## As políticas

| Arquivo | Nome (`metadata.name`) | O que faz | Ação | Regra do Wazuh |
|---|---|---|---|---|
| `escape-mount.yaml` | `escape-mount` | escrita, a partir de L2/L3, em arquivos sensíveis (`/etc/crontab`, `/etc/passwd`, `/etc/shadow`, `/etc/sudoers`, `/etc/ld.so.preload`, `sshd_config`, `authorized_keys`), inclusive pela raiz do host montada num contêiner | só observa (Post) | 110013; e as cadeias 110103 e 110104 |
| `conexao-saida.yaml` | `conexao-saida` | toda conexão TCP aberta de L2/L3 (menos para 127.0.0.0/8) | só observa | 110017 |
| `mineracao-pool.yaml` | `mineracao-pool` | conexão de L2/L3 a portas típicas de pool de mineração (3333, 4444, 5555…) | só observa | 110014 |
| `contencao/escape-mount-contencao.yaml` | `escape-mount-contencao` | a mesma seleção da `escape-mount`, no hook LSM, **negando** a escrita (EPERM) | nega (Override) | 110019 |
| `contencao/escape-mount-contencao-sys.yaml` | `escape-mount-contencao-sys` | a mesma coisa nas chamadas `open`/`openat`; continua valendo se o Tetragon morrer | nega | 110025 |
| `contencao/cliente-docker-contencao.yaml` | `cliente-docker-contencao` | nega o exec de `docker`, `ctr` e `nerdctl` em L2/L3 (hook LSM) | nega | 110024 |
| `contencao/cliente-docker-contencao-sys.yaml` | `cliente-docker-contencao-sys` | o mesmo, nas chamadas `execve`/`execveat` | nega | 110026 |
| `host-armadilha-post.yaml` | `host-armadilha` | qualquer processo de L1, fora o Tetragon, o agente e o systemd, que leia ou escreva os arquivos do próprio sensor (`/etc/tetragon`, `/var/log/tetragon`, `/var/ossec/etc`, `/var/ossec/logs`) | só observa | 110018 |
| `host-armadilha-sigkill.yaml` | `host-armadilha` | o mesmo, **matando** o processo | mata (Sigkill) | 110018 |
| `corte-sessao.yaml` | `corte-sessao` | `wget`, `curl` ou `busybox` executados dentro de uma sessão SSH da isca | mata o processo e avisa o respondedor, que derruba a sessão | 110050; o respondedor gera a 110051 |
| `recon-sessao.yaml` | `recon-sessao` | comandos de reconhecimento (`uname`, `whoami`, `id`, `cat`, `free`, `w`, `ps`, `nproc`, `crontab`) numa sessão SSH da isca | só observa | 110054; 5 em 60 s geram a 110053 |

**O nome importa.** As regras do Wazuh casam pelo campo `policy_name`, que é o `metadata.name` do `.yaml`. Se você escrever uma política com outro nome, crie a regra dela no `zz_regras_personalizadas.xml` (modelo 1 do arquivo; `docs/REGRAS.md`).

Cuidados:
- A `host-armadilha` em Sigkill mata **também o seu** `cat` ou `nano` nesses arquivos, e qualquer manutenção neles. Comece pela versão Post.
- As políticas de contenção **negam** operações dentro da isca. Com elas carregadas, o atacante vê "Operation not permitted".

## Como carregar (VM 101, como root)

Os arquivos estão no kit copiado para a VM 101, em `/home/<ADMIN_L1>/exemplos-politicas/` (Fase 4 do guia). Há três lugares, um para cada uso:

**1. Política permanente** (carregada sempre, inclusive depois de um reboot): pasta `/etc/tetragon/tetragon.tp.d`.
```bash
# [101] (root) ex.: escape-mount
. /etc/hp/lab.env; cd /home/$ADMIN_L1/exemplos-politicas
install -m 644 escape-mount.yaml /etc/tetragon/tetragon.tp.d/
docker exec tetragon tetra --server-address unix:///var/run/tetragon/tetragon.sock tracingpolicy add /etc/tetragon/tetragon.tp.d/escape-mount.yaml
hp-periodo status
```
O Tetragon lê essa pasta ao iniciar; o `tracingpolicy add` carrega agora, sem reiniciar.

**2. Contenção da escalada automática:** pasta `/usr/local/lib/hp/contencao`. A escalada carrega **todo** `.yaml` dessa pasta quando o Wazuh vê uma cadeia de ataque.
```bash
# [101] (root)
. /etc/hp/lab.env; install -m 644 /home/$ADMIN_L1/exemplos-politicas/contencao/*.yaml /usr/local/lib/hp/contencao/
hp-politicas-hash
```

**3. Corte de sessão:** pasta `/usr/local/lib/hp/corte`. O `hp-periodo corte on` carrega todo `.yaml` dessa pasta; o respondedor só age sobre a política cujo nome está em `CORTE_POLITICA` no `lab.env` (padrão `corte-sessao`).
```bash
# [101] (root)
. /etc/hp/lab.env; install -m 644 /home/$ADMIN_L1/exemplos-politicas/corte-sessao.yaml /usr/local/lib/hp/corte/
hp-politicas-hash
hp-periodo corte on
```

**Sempre que puser ou tirar um `.yaml` das pastas 2 e 3, rode `hp-politicas-hash`.** Sem isso, a escalada e o corte se recusam a carregar (o hash não confere).

## Como descarregar

| O quê | Comando ([101], root) |
|---|---|
| uma política permanente | `docker exec tetragon tetra --server-address unix:///var/run/tetragon/tetragon.sock tracingpolicy delete <nome>` e `rm /etc/tetragon/tetragon.tp.d/<arquivo>.yaml` |
| a contenção carregada pela escalada | `hp-periodo monitoramento` |
| o corte | `hp-periodo corte off` |

## Como testar uma política nova antes de usá-la

1. Confira a sintaxe carregando-a: se o `tracingpolicy add` der erro, a mensagem diz o campo errado.
2. `hp-periodo status`: a política aparece como `enabled`.
3. Faça a ação que ela deve pegar (pelo atacante, Fase 6 do guia) e procure no painel: `rule.id:110000 and data.process_kprobe.policy_name:<nome>` (ou `process_lsm`, se for hook LSM).
