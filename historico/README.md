# Histórico

As entregas anteriores do projeto, guardadas como foram apresentadas. O lab atual (protótipo 3) fica na raiz do repositório.

| Pasta | Conteúdo |
|---|---|
| [`prototipos-1-e-2/`](prototipos-1-e-2/README.md) | Protótipo 1 (observabilidade, 30/09/2026) e protótipo 2 (contenção, 28/10/2026): as 9 políticas por técnica MITRE, os scripts `01` a `05`, os documentos e os slides das duas entregas |

## Como o projeto evoluiu

1. **Observabilidade (protótipo 1).** O Tetragon num servidor Docker vê, a partir do host, os processos, os arquivos e a rede de todos os contêineres, sem instalar nada neles.
2. **Contenção (protótipo 2).** A mesma política que observa passa a conter, trocando só a ação: `Post` → `Sigkill` ou `Override`. A cadeia de escape pelo `docker.sock` morre no primeiro passo. Limite encontrado: o eBPF decide por evento e não correlaciona uma sequência no tempo.
3. **Honeypot e correlação (protótipo 3, a raiz).** Uma isca de alta interação atrai o ataque. O Wazuh correlaciona os passos no tempo e reage: carrega a contenção no Tetragon (escalada), corta sessões e envia webhooks.

O plano do protótipo 3, como foi escrito na época do protótipo 2, está em [`prototipos-1-e-2/docs/prototipo-3-honeypot.md`](prototipos-1-e-2/docs/prototipo-3-honeypot.md). O que mudou em relação ao plano: o lab ficou num Proxmox local (não numa VPS), e a isca virou um servidor Docker inteiro dentro de um contêiner Sysbox.
