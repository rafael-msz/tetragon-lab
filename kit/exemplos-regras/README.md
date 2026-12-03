# Regras do Wazuh: exemplos

O arquivo `exemplos_regras.xml` guarda regras da versão 1 do lab que **não são instaladas**. Cada uma depende de algo que o lab atual não tem. Os IDs delas ficam reservados: não os reaproveite.

| Regra | Nível | O que detecta | Do que depende |
|---|---|---|---|
| 110027 | 14 | alguém em L1 carregou, removeu, ativou ou desativou uma política pelo `tetra` | só do Tetragon. **Atenção:** os seus próprios `hp-periodo` também disparam. Se ativar, troque o `<if_sid>` da 110032 para `110027` |
| 110028 | 14 | o Tetragon descarregou um sensor (política removida ou Tetragon parando) | do log `/var/log/hp/tetragon-ctr.log`, que o lab já envia (serviço `hp-tetragon-log`) |
| 110029 | 8 | o Tetragon carregou um sensor | o mesmo log |
| 110030 | 10 | rajada: 1500 eventos do Tetragon em 30 s (o log pode rodar antes de o agente ler) | só do Tetragon. Com a 110000 no nível 3, avalie o volume antes |
| 110031 | 5 | a Active Response pausou a isca | do script `hp-pausa-isca`, que não existe nesta versão |
| 110034 | 14 | mudança nos arquivos da escalada (`/usr/local/lib/hp/contencao`) ou nos scripts de Active Response | do FIM em tempo real, que o lab já faz (`ossec.conf` do agente). Sem ela, a mudança aparece pelas regras padrão 550, 553 e 554 |
| 110055 | 14 | mudança na pasta do corte (`/usr/local/lib/hp/corte`) ou no respondedor | o mesmo FIM |
| 110120 | 3 | batimento do canário: o `process_exec` de `/usr/local/bin/hp-canario` em L1 | de um timer que rode esse script a cada minuto (o canário saiu desta versão) |
| 110121 | 12 | sensor mudo: sem batimento há mais de 5 min | de um script no manager que confira o batimento e escreva `SEM_BATIMENTO` em `/var/log/hp-canario-check.log` (saiu desta versão) |
| 110122 | 12 | agente `honeypot` desconectado (filha da padrão 504) | só do Wazuh |
| 110123 | 12 | agente `honeypot` parado (filha da padrão 506) | só do Wazuh |

## Como ativar uma regra

1. [102] Abra o seu arquivo de regras: `sudo nano /var/ossec/etc/rules/zz_regras_personalizadas.xml`.
2. Copie a regra (de `<rule` até `</rule>`) para **dentro** do `<group>` desse arquivo.
3. Confira e aplique:
   ```bash
   # [102]
   sudo /var/ossec/bin/wazuh-analysisd -t && sudo systemctl restart wazuh-manager
   ```
   Se aparecer `ERROR`, a mensagem diz a linha. O manager continua com as regras antigas até o `restart`.
4. Teste a regra no `wazuh-logtest` antes de esperar um ataque: `docs/REGRAS.md`.
