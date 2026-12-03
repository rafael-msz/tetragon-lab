#!/bin/bash
# /var/ossec/active-response/bin/hp-escalada-contencao.sh (agente da VM 101, root:wazuh 750).
# Escalada automatica: o manager chama esta AR numa cadeia de ataque (regras 110041, 110042, 110103, 110104;
# bloco <active-response> do ossec.conf do manager) e ela carrega AO VIVO no Tetragon TODO *.yaml da pasta
# /usr/local/lib/hp/contencao, sem mexer no tetragon.tp.d.
# - Hash: so carrega se todos os .yaml estiverem no SHA256SUMS da pasta, com o hash certo
#   (o SHA256SUMS e gerado por "hp-politicas-hash").
# - Cada arquivo entra no conteiner do Tetragon por "docker cp" (/tmp/hp-contencao) e o tetra o carrega dali.
#   No manager, a regra 110032 registra esse "tetra tracingpolicy add".
# - Pula a politica que ja estiver carregada (pelo nome em metadata.name). Idempotente (flock).
# - Pasta vazia: so registra um AVISO (nada a carregar).
# - Fica carregada ate "hp-periodo monitoramento" ou ate o Tetragon reiniciar.
# - Do alerta so se extrai o id da regra (digitos).
read -r -t 5 INPUT || true
LOG=/var/log/hp/active-response.log
D(){ echo "$(date '+%b %e %H:%M:%S') $(hostname) hp-escalada:"; }
RID=$(printf '%s' "$INPUT" | /usr/bin/python3 -c 'import sys,json; print(json.load(sys.stdin)["parameters"]["alert"]["rule"]["id"])' 2>/dev/null | tr -cd '0-9')
exec 9>/run/hp-escalada.lock; flock -w 60 9 || exit 0
SRC=/usr/local/lib/hp/contencao
T="/usr/bin/docker exec tetragon tetra --server-address unix:///var/run/tetragon/tetragon.sock"
nome(){ awk '/^metadata:/{m=1;next} m&&/^[^ ]/{m=0} m&&/^ +name:/{v=$2; gsub(/["'\'']/,"",v); print v; exit}' "$1"; }
ls "$SRC"/*.yaml >/dev/null 2>&1 || { echo "$(D) AVISO: nenhuma politica em $SRC; nada carregado (regra ${RID:-?})" >> "$LOG"; exit 0; }
if ! /usr/local/sbin/hp-politicas-hash --conferir "$SRC" >/dev/null 2>&1; then
  echo "$(D) ERRO: hash das politicas de contencao nao confere (rode hp-politicas-hash); nada carregado (regra ${RID:-?})" >> "$LOG"; exit 1
fi
CARREGADAS=$($T tracingpolicy list 2>/dev/null | awk 'NR>1{print $2}')
/usr/bin/docker exec tetragon mkdir -p /tmp/hp-contencao
novas=""; falhas=""
for y in "$SRC"/*.yaml; do
  p=$(nome "$y"); [ -n "$p" ] || { falhas="$falhas $(basename "$y")(sem-nome)"; continue; }
  printf '%s\n' "$CARREGADAS" | grep -qx "$p" && continue
  if /usr/bin/docker cp "$y" "tetragon:/tmp/hp-contencao/$(basename "$y")" >/dev/null 2>&1 &&
     $T tracingpolicy add "/tmp/hp-contencao/$(basename "$y")" >/dev/null 2>&1; then novas="$novas $p"; else falhas="$falhas $p"; fi
done
if [ -n "$falhas" ]; then echo "$(D) ERRO: falhou ao carregar:$falhas (regra ${RID:-?})" >> "$LOG"; fi
if [ -n "$novas" ]; then echo "$(D) contencao carregada pela escalada (regra ${RID:-?}):$novas" >> "$LOG"
elif [ -z "$falhas" ]; then echo "$(D) contencao ja carregada, nada a fazer (regra ${RID:-?})" >> "$LOG"; fi
exit 0
