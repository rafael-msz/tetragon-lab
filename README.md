# tetragon-lab

> Detecção e contenção de ataques a contêineres com **eBPF (Cilium Tetragon)** e **Wazuh**, num **honeypot de alta interação**.
> Projeto acadêmico em três protótipos: **observar → conter → enganar e correlacionar**.

![tetragon](https://img.shields.io/badge/Cilium%20Tetragon-v1.7.0-blue)
![wazuh](https://img.shields.io/badge/Wazuh-4.14.10-blue)
![proxmox](https://img.shields.io/badge/Proxmox-validado%2003%2F12%2F2026-green)
![virtualbox](https://img.shields.io/badge/VirtualBox-a%20testar-orange)
![mitre](https://img.shields.io/badge/MITRE%20ATT%26CK-Containers-red)

## Sumário

- [O problema](#o-problema)
- [O que o lab faz](#o-que-o-lab-faz)
- [Arquitetura](#arquitetura)
- [Evolução: os três protótipos](#evolução-os-três-protótipos)
- [Início rápido](#início-rápido)
- [Estrutura do repositório](#estrutura-do-repositório)
- [Documentação](#documentação)
- [Resultados](#resultados)
- [Limitações e trabalhos futuros](#limitações-e-trabalhos-futuros)
- [Avisos de segurança](#avisos-de-segurança)

## O problema

Servidores Docker expostos são atacados o tempo todo: senha fraca no SSH, API do Docker aberta, download de mineradores, fuga do contêiner para o host (*container escape*). Os logs comuns mostram pouco. O log do SSH registra o login, mas não o que foi digitado, e um comando escondido em base64 passa sem deixar rastro.

O **eBPF** permite observar e bloquear essas ações **dentro do kernel**, no momento em que acontecem, sem instalar nada nos contêineres. Mas o eBPF decide evento a evento, sem memória. Para reconhecer uma **sequência** de passos (login, depois Docker, depois fuga), é preciso uma camada de correlação. Este projeto junta as duas.

## O que o lab faz

Uma **isca** finge ser um servidor Docker mal configurado: SSH com senha fraca e a API do Docker sem senha. O atacante entra, e **os comandos rodam de verdade**. Tudo é observado em dois níveis:

- **Cilium Tetragon v1.7.0 (eBPF):** vê cada programa executado no kernel e sabe de que camada ele veio: o servidor (L1), a isca (L2) ou um contêiner criado pelo atacante (L3). Com políticas, também mata processos (`Sigkill`) ou nega chamadas (`Override`) na hora.
- **Wazuh 4.14.10:** transforma os eventos em alertas, reconhece **cadeias** de ataque no tempo e reage:
  - **escalada:** carrega a contenção no Tetragon ao vivo;
  - **corte de sessão:** derruba a sessão SSH que tentou baixar um programa;
  - **webhook:** envia os alertas graves para fora.

São três máquinas: **VM 101** (honeypot), **VM 102** (Wazuh) e o **atacante** de teste.

## Arquitetura

```mermaid
flowchart LR
  ATK["Atacante<br/>atacante.py"]
  subgraph V101["VM 101 - servidor (L1)"]
    ISCA["Isca (L2)<br/>sshd real + Docker<br/>contêiner Sysbox"]
    L3["Contêineres<br/>do atacante (L3)"]
    TET["Tetragon<br/>eBPF no kernel"]
    AGT["Agente Wazuh"]
    ISCA -.cria.-> L3
    TET -.observa e bloqueia.-> ISCA
    TET -.observa e bloqueia.-> L3
    TET -.eventos JSON.-> AGT
  end
  subgraph V102["VM 102 - Wazuh"]
    MGR["Manager<br/>regras e correlação"]
    PNL["Indexer + painel"]
    REC["Receptor de webhook"]
  end
  ATK -- "SSH 2222 / API 2375" --> ISCA
  AGT -- "1514/tcp" --> MGR
  MGR -- "Active Response: escalada" --> AGT
  MGR --> PNL
  MGR -- "webhook" --> REC
```

Os diagramas completos ficam em [`docs/ARQUITETURA.md`](docs/ARQUITETURA.md): todas as portas, o papel de cada componente, como o Tetragon usa o eBPF (ganchos, mapas, kernel e espaço do usuário), o caminho de um evento, a escalada, o corte e o webhook.

## Evolução: os três protótipos

| # | Protótipo | Pergunta | O que entregou | Onde está |
|---|---|---|---|---|
| 1 | **Observabilidade** | O que dá para ver de um contêiner a partir do host? | Processos, arquivos e rede de todos os contêineres, com o Tetragon num servidor Docker | [`historico/prototipos-1-e-2`](historico/prototipos-1-e-2/README.md) |
| 2 | **Contenção** | Dá para barrar o ataque no kernel? | 9 políticas por técnica MITRE; a cadeia de escape pelo `docker.sock` morre no `execve` (`Sigkill`, código 137) | [`historico/prototipos-1-e-2`](historico/prototipos-1-e-2/README.md) |
| 3 | **Honeypot + correlação** | E uma sequência de passos, com um atacante de verdade? | Isca de alta interação, Wazuh com cadeias no tempo, escalada automática, corte de sessão em ~80 ms e webhook | **esta raiz** |

O protótipo 2 mostrou o limite do eBPF: ele decide por evento e não sabe o que aconteceu antes. O protótipo 3 acrescenta o Wazuh para correlacionar no tempo e reagir, e a isca para ter um atacante real a observar. Os slides das entregas anteriores estão em [`historico/prototipos-1-e-2/slides/`](historico/prototipos-1-e-2/slides/).

## Início rápido

O lab inteiro leva **~5 h** no Proxmox, em 8 fases com snapshot no fim de cada uma. O guia foi escrito para quem nunca usou máquina virtual nem terminal Linux.

**Precisa de:**
- um **Proxmox VE 9** (8 GB de RAM, 128 GB de disco, cabo de rede) **ou** um **VirtualBox 7** num PC com 16 GB de RAM;
- um **Windows 10 ou 11** com PowerShell e OpenSSH;
- internet.

**Passos:**

1. Baixe o repositório para a **Área de Trabalho**, numa pasta chamada `Honeypot-Lab-Local`. Os blocos do guia procuram a pasta por esse nome.
   ```powershell
   git clone https://github.com/rafael-msz/tetragon-lab.git (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Honeypot-Lab-Local')
   ```
2. Preencha o [`kit/lab.env`](kit/lab.env): a plataforma, os IPs e os nomes do seu lab. É o único arquivo que você edita.
3. Siga o [`GUIA_INSTALACAO.md`](GUIA_INSTALACAO.md): a **Parte 0A** (Proxmox) **ou** a **0B** (VirtualBox), e depois as **Fases 1 a 8**.

| Fase | O que instala | Aceite |
|---|---|---|
| 1 | chave SSH, `lab.env`, ISOs e hashes | `KIT_OK` e os hashes conferem |
| 2 | VM 102 com o Wazuh 4.14.10 | `Installation finished` |
| 3 | VM 101: kernel 7.0.0-42, Docker, Sysbox, agente | `0 165536 65536` (o root do contêiner não é o root da VM) |
| 4 | Tetragon (sem políticas) e a isca | `_ping: OK`, `L2_OK` |
| 5 | regras do Wazuh e o agente ligado | `id: '110010'` no `wazuh-logtest` |
| 6 | o atacante | o perfil A roda e aparece no painel |
| 7 | escalada, webhook e corte | 4 políticas carregadas, `"caminho": "/wazuh"`, `SESSAO CAIU` |
| 8 | validação e snapshot "ouro" | `hp-verifica-l1`: 38 OK |

**Com o lab pronto,** para ver um ataque:

```bash
# no atacante
python3 ~/atacante.py --perfil A                         # reconhecimento e persistência
python3 ~/atacante.py --perfil B --variante ofuscada     # download escondido em base64
```

Depois, no painel do Wazuh, procure `rule.id:110040` (login na isca), `rule.id:110300` (o marcador do ataque) e `rule.id:110010` (o `wget`, inclusive o escondido). O roteiro completo está em [`docs/TESTES.md`](docs/TESTES.md).

## Estrutura do repositório

```
tetragon-lab/
├── README.md                    este arquivo
├── GUIA_INSTALACAO.md           o passo a passo do zero (Proxmox e VirtualBox)
├── docs/
│   ├── ARQUITETURA.md           diagramas: máquinas, portas, eBPF, fluxos de resposta
│   ├── RELATORIO_EXPERIMENTOS.md  testes, medições e evidências
│   ├── TESTES.md                como rodar cada teste e o que esperar
│   ├── OPERACAO.md              o dia a dia: políticas, escalada, corte, webhook
│   ├── REGRAS.md                cada regra do Wazuh e do que ela depende
│   ├── CAMPOS.md                os campos dos eventos e como filtrar no painel
│   ├── PROBLEMAS.md             erros conhecidos e a solução
│   └── GLOSSARIO.md             as palavras novas
├── kit/                         configurações prontas para replicar
│   ├── lab.env                  o único arquivo que você edita
│   ├── vm101/                   honeypot: Tetragon, isca, agente, scripts hp-*
│   ├── vm102/                   Wazuh: regras, decoders, integração, receptor
│   ├── atacante/                atacante.py (perfis A e B)
│   ├── exemplos-politicas/      TracingPolicies de exemplo: contenção, corte, escape, rede
│   ├── exemplos-regras/         regras do Wazuh de exemplo
│   └── MANIFEST.sha256          hashes do kit
├── scripts/                     utilitários do Windows e dos testes
└── historico/
    └── prototipos-1-e-2/        políticas, scripts, docs e slides das entregas anteriores
```

**Onde está cada tipo de código:**
- **Programas eBPF:** as políticas `TracingPolicy` (YAML) que o Tetragon compila em programas BPF. Exemplos em [`kit/exemplos-politicas/`](kit/exemplos-politicas/README.md); as do protótipo 2 ficam em [`historico/prototipos-1-e-2/policies/`](historico/prototipos-1-e-2/policies/).
- **Controle em espaço do usuário:** o respondedor do corte ([`kit/vm101/sbin/hp-corte-sessao`](kit/vm101/sbin/hp-corte-sessao)), a escalada ([`kit/vm101/ar-bin/hp-escalada-contencao.sh`](kit/vm101/ar-bin/hp-escalada-contencao.sh)) e o controle de períodos ([`kit/vm101/sbin/hp-periodo`](kit/vm101/sbin/hp-periodo)).
- **Correlação:** as regras do Wazuh em [`kit/vm102/rules/`](kit/vm102/rules/).
- **Automação:** os scripts `hp-*` da VM 101, o [`atacante.py`](kit/atacante/atacante.py) e os utilitários em [`scripts/`](scripts/).

## Documentação

| Para | Leia |
|---|---|
| entender o lab | [`docs/ARQUITETURA.md`](docs/ARQUITETURA.md) |
| instalar | [`GUIA_INSTALACAO.md`](GUIA_INSTALACAO.md), com [`docs/PROBLEMAS.md`](docs/PROBLEMAS.md) e [`docs/GLOSSARIO.md`](docs/GLOSSARIO.md) ao lado |
| testar e demonstrar | [`docs/TESTES.md`](docs/TESTES.md) |
| operar e escrever políticas e regras | [`docs/OPERACAO.md`](docs/OPERACAO.md), [`kit/exemplos-politicas/README.md`](kit/exemplos-politicas/README.md), [`docs/REGRAS.md`](docs/REGRAS.md), [`docs/CAMPOS.md`](docs/CAMPOS.md) |
| ver os resultados | [`docs/RELATORIO_EXPERIMENTOS.md`](docs/RELATORIO_EXPERIMENTOS.md) |

## Resultados

Resumo do [relatório de experimentos](docs/RELATORIO_EXPERIMENTOS.md):

| Medida | Resultado |
|---|---|
| Reconstrução do zero no Proxmox, só pelo guia | concluída em 03/12/2026, todas as fases aceitas |
| Criação da isca | 57 s |
| Escalada (cadeia → 4 políticas de contenção carregadas no kernel) | funcionou; ~12 s na validação de 23/11 |
| Corte de sessão (`wget` e variante ofuscada em base64) | 4/4 na reconstrução; 20/20 na validação de 23/11 |
| Latência do corte, lado do servidor (N = 100) | mediana 80 ms, p95 148 ms |
| Webhook (alerta → receptor) | ~1,4 s |
| Eventos descartados pelo Wazuh | 0 em 105 005 |

## Limitações e trabalhos futuros

- **VirtualBox:** o guia tem a Parte 0B, mas ela ainda não foi executada. É o próximo teste.
- **A isca tem saída de rede** e, no Proxmox, fica visível na rede de casa. Um firewall para a isca e a quarentena automática existiram numa versão anterior e foram tirados para simplificar a reprodução.
- **O primeiro passo de uma cadeia passa:** a escalada reage depois do evento. Para bloquear desde o início, carregue a contenção antes (`hp-periodo contencao`).
- **Volume:** todo evento do Tetragon vira alerta no Wazuh. Filtrar no kernel e no agente é o próximo ajuste.
- **Próximos passos:** levar a isca a uma VPS com tráfego real, escrever políticas de rede e arquivos para o honeypot, e medir o custo de CPU do Tetragon com e sem políticas.

## Avisos de segurança

- As únicas credenciais escritas no repositório são as **da isca** (`admin/admin`, `root/123456`). São **fracas de propósito**. Nunca as reaproveite.
- O `kit/lab.env` do repositório é um **modelo** (`EDITE_AQUI`). Não faça commit do seu `lab.env` preenchido. Para o Git ignorar as suas mudanças: `git update-index --skip-worktree kit/lab.env`.
- A isca roda os comandos do atacante de verdade. Use o lab só numa rede sua ou isolada, e desligue a VM 101 quando não estiver usando.
- Não faça commit de logs nem de evidências: eles têm dados das máquinas (o `.gitignore` já bloqueia os mais comuns).

## Para quem mantém o repositório

Depois de mudar arquivos em `kit/` ou `scripts/`, rode `bash scripts/verifica-pasta.sh --gerar` (Git Bash ou Linux). Ele regera os `MANIFEST.sha256` e lista os arquivos órfãos, as referências quebradas e os fins de linha do Windows, que devem vir vazios. O `.gitattributes` mantém os arquivos em LF, que é o que as VMs Linux esperam.

## Licença e autores

GPL-3.0, ver [`LICENSE`](LICENSE). O `kit/vm102/wazuh-install.sh-4.14.10` é o instalador oficial do Wazuh (GPL-2.0), guardado na versão usada. Autores: Rafael e Ronnald, projeto acadêmico.
