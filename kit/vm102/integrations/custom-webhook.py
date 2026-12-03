# /var/ossec/integrations/custom-webhook.py (manager, root:wazuh 750) -- 21/11 (RELATORIO, Passo 25, V3).
# Webhook de saida. O wazuh-integratord chama o wrapper custom-webhook (copia do "shuffle") com:
#   argv[1] = arquivo com o alerta (JSON), argv[2] = api_key (nao usada), argv[3] = hook_url.
# Faz um POST do alerta inteiro. Uma tentativa so; a falha vai para /var/ossec/logs/integrations.log.
import datetime
import json
import sys
import urllib.request

LOG = "/var/ossec/logs/integrations.log"


def log(msg):
    with open(LOG, "a") as f:
        f.write(f"{datetime.datetime.now().isoformat(timespec='seconds')} custom-webhook: {msg}\n")


def main():
    alert_file, hook = sys.argv[1], sys.argv[3]
    with open(alert_file) as f:
        alert = json.load(f)
    rid = alert.get("rule", {}).get("id", "?")
    req = urllib.request.Request(hook, data=json.dumps(alert).encode(),
                                 headers={"Content-Type": "application/json"}, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=5) as r:
            r.read()
    except Exception as e:  # destino fora do ar, timeout, HTTP != 2xx
        log(f"falha ao enviar o alerta da regra {rid} para {hook}: {e}")
        sys.exit(1)


if __name__ == "__main__":
    main()
