#!/usr/bin/env python3
# scripts/lab-alertas-desde.py (VM 102, como root): lista os alertas do Wazuh de uma janela de tempo.
# Uso: sudo python3 ~/scripts/lab-alertas-desde.py <EPOCH_INICIO> [EPOCH_FIM] [--tudo]
#   EPOCH = segundos desde 1970 (no Linux: date +%s). Anote antes do teste.
#   Sem --tudo, esconde os alertas genericos do Tetragon (110000 e 110005), que sao muitos com a 110000 no
#   nivel 3, e o ruido do proprio manager (login/sudo/PAM do agente 000).
# Saida: epoch, agente, regra, nivel, descricao, hora do evento no Tetragon, IP de origem.
import json, sys, datetime
args = [a for a in sys.argv[1:] if not a.startswith('--')]
tudo = '--tudo' in sys.argv
if not args:
    sys.exit('uso: sudo python3 lab-alertas-desde.py <EPOCH_INICIO> [EPOCH_FIM] [--tudo]')
ini = float(args[0]); fim = float(args[1]) if len(args) > 1 else 9e12
ruido = {'5501', '5502', '5715', '5402', '5407', '510'}
genericas = {'110000', '110005'}
for l in open('/var/ossec/logs/alerts/alerts.json'):
    try:
        a = json.loads(l)
        t = datetime.datetime.strptime(a['timestamp'][:28], '%Y-%m-%dT%H:%M:%S.%f%z').timestamp()
    except Exception:
        continue
    if not (ini <= t <= fim):
        continue
    r = a['rule']
    if r['id'] in ruido and a.get('agent', {}).get('id') == '000':
        continue
    if r['id'] in genericas and not tudo:
        continue
    d = a.get('data', {})
    ev = d.get('time', '') if isinstance(d.get('time', ''), str) else ''
    print(f"{t:.3f} ag={a.get('agent',{}).get('id')} {r['id']:>6} n{r['level']:<2} {r.get('description','')[:75]} | ev={ev[11:23]} src={d.get('srcip','')}")
