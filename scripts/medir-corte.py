#!/usr/bin/env python3
# -*- coding: utf-8 -*-
# Passo 27: junta as 3 fontes e mede o corte de sessao.
#   - lado do servidor (exec -> corte): /var/log/hp/corte-sessao.log, campo latencia_exec_corte
#     (criterio dos 100 ms); tambem exec -> evento recebido (latencia_recebido_corte).
#   - lado do atacante (envio -> fechamento): JSON do atacante (kit/atacante/atacante.py),
#     linhas evento=cmd, passo=download, sessao_caiu=true, dt = t_resposta - t_envio.
#   - alertas (opcional): conta 110050/110051/110052/110053/110017 na janela.
# uso: medir-corte.py --atacante FILE --corte FILE [--alerts FILE --ini EPOCH --fim EPOCH]
import argparse, json, statistics as st

def carrega(path):
    out = []
    try:
        for ln in open(path, encoding="utf-8"):
            ln = ln.strip()
            if ln:
                try: out.append(json.loads(ln))
                except json.JSONDecodeError: pass
    except OSError:
        pass
    return out

def resumo(vals, rotulo, limite=None):
    vals = [v for v in vals if v is not None]
    if not vals:
        print("  %-34s N=0" % rotulo); return
    vals.sort()
    n = len(vals)
    p95 = vals[min(n - 1, int(round(0.95 * (n - 1))))]
    linha = "  %-34s N=%-3d mediana=%.3f s  p95=%.3f s  max=%.3f s" % (
        rotulo, n, st.median(vals), p95, vals[-1])
    if limite is not None:
        ok = sum(1 for v in vals if v <= limite)
        linha += "  <=%.0fms: %d/%d (%.0f%%)" % (limite * 1000, ok, n, 100.0 * ok / n)
    print(linha)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--atacante")
    ap.add_argument("--corte")
    ap.add_argument("--alerts")
    ap.add_argument("--ini", type=float, default=0)
    ap.add_argument("--fim", type=float, default=9e12)
    a = ap.parse_args()

    print("=== Lado do servidor: respondedor (corte-sessao.log) ===")
    if a.corte:
        c = carrega(a.corte)
        cortadas = [e for e in c if e.get("evento") == "cortada"]
        resumo([e.get("latencia_exec_corte") for e in cortadas], "exec -> corte (SIGKILL do sshd)", limite=0.1)
        resumo([e.get("latencia_recebido_corte") for e in cortadas], "evento recebido -> corte")
        resumo([(e.get("t_evento_recebido", 0) - e.get("t_exec")) for e in cortadas
                if e.get("t_exec") and e.get("t_evento_recebido")], "exec -> evento recebido (gRPC)")
        falhas = [e for e in c if e.get("evento") in ("erro", "corte_sem_sshd", "corte_recusado", "corte_tarde")]
        print("  cortes: %d  | falhas/sem-sshd/recusa/tarde: %d" % (len(cortadas), len(falhas)))
        for e in falhas:
            print("    - %s: %s" % (e.get("evento"), e.get("motivo", "")))

    print("=== Lado do atacante: envio -> fechamento do canal ===")
    if a.atacante:
        at = carrega(a.atacante)
        dl = [e for e in at if e.get("evento") == "cmd" and e.get("passo") == "download"]
        caiu = [e for e in dl if e.get("sessao_caiu")]
        resumo([e.get("dt") for e in caiu], "download -> sessao caiu")
        for modo in ("shell", "exec"):
            for var in ("wget", "curl"):
                sub = [e for e in caiu if e.get("modo") == modo and e.get("variante") == var]
                resumo([e.get("dt") for e in sub], "  %s/%s" % (modo, var))
        nao = [e for e in dl if not e.get("sessao_caiu")]
        print("  downloads: %d  | sessao caiu: %d  | nao caiu: %d" % (len(dl), len(caiu), len(nao)))

    if a.alerts:
        print("=== Alertas na janela (%s a %s) ===" % (a.ini, a.fim))
        import datetime
        cont = {}
        for e in carrega(a.alerts):
            try:
                t = datetime.datetime.strptime(e["timestamp"][:23], "%Y-%m-%dT%H:%M:%S.%f").replace(
                    tzinfo=datetime.timezone.utc).timestamp()
            except Exception:
                continue
            if a.ini <= t <= a.fim:
                rid = e.get("rule", {}).get("id", "?")
                cont[rid] = cont.get(rid, 0) + 1
        for rid in sorted(cont):
            if rid in ("110050", "110051", "110052", "110053", "110054", "110017",
                       "110010", "110040", "110032", "110033", "110018", "110028"):
                print("  regra %s: %d" % (rid, cont[rid]))

if __name__ == "__main__":
    main()
