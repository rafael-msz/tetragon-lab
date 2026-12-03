#!/bin/bash
# scripts/verifica-pasta.sh -- confere o proprio repositorio (para quem o mantem). Ignora .git/ e historico/.
#   bash scripts/verifica-pasta.sh           confere: orfaos, referencias quebradas, MANIFESTs, CRLF, EDITE_AQUI
#   bash scripts/verifica-pasta.sh --gerar   regera kit/MANIFEST.sha256 e scripts/MANIFEST.sha256 (depois de mudar arquivos)
# Roda no Git Bash, MSYS2 ou Linux, a partir de qualquer diretorio.
# Orfao = arquivo de kit/ ou scripts/ que nenhum documento nem script cita (pelo nome ou por "<pasta>/*").
# Referencia quebrada = caminho citado num .md que nao existe na pasta (menos no MUDANCAS_*, que cita o que saiu).
set -u
R=$(cd "$(dirname "$0")/.." && pwd); cd "$R" || exit 2
gera(){ (cd kit && find . -type f ! -name MANIFEST.sha256 ! -name lab.env | sort | xargs sha256sum > MANIFEST.sha256)
        (cd scripts && find . -type f ! -name MANIFEST.sha256 | sort | xargs sha256sum > MANIFEST.sha256); }
if [ "${1:-}" = "--gerar" ]; then gera; echo "MANIFESTs regerados"; fi
falhas=0
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
# corpus: todos os .md e todos os arquivos de texto de kit/ e scripts/
find . \( -path ./.git -o -path ./historico \) -prune -o -type f \( -name '*.md' -o -path './kit/*' -o -path './scripts/*' \) ! -name MANIFEST.sha256 ! -name '*.deb' -print0 |
  while IFS= read -r -d '' f; do printf '%s\t' "$f"; tr '\n' ' ' < "$f"; echo; done > "$TMP/corpus"
echo "== arquivos orfaos (deve ficar vazio)"
find kit scripts -type f ! -name MANIFEST.sha256 | sort | while read -r f; do
  b=$(basename "$f"); p=$(basename "$(dirname "$f")")
  if grep -v -F "./$f	" "$TMP/corpus" | grep -qF -- "$b"; then continue; fi
  if grep -qF -- "$p/*" "$TMP/corpus"; then continue; fi
  echo "ORFAO: $f"
done | tee "$TMP/orfaos"
[ -s "$TMP/orfaos" ] && falhas=1
echo "== referencias quebradas nos .md (deve ficar vazio)"
for md in $(find . \( -path ./.git -o -path ./historico \) -prune -o -name '*.md' ! -name 'MUDANCAS_*' -print | sort); do   # MUDANCAS_* cita de proposito o que saiu
  grep -oE '(^|[^A-Za-z0-9_.:/-])(kit|scripts|docs)/[A-Za-z0-9_.*/-]*[A-Za-z0-9_*/]' "$md" | sed -E 's/^[^ksd]//' | sort -u | while read -r ref; do
    ok=0; for g in $ref; do [ -e "$g" ] && ok=1; done
    [ $ok = 1 ] || echo "QUEBRADA: $md -> $ref"
  done
  grep -oE '(^|[ "(`=])(sbin|etc|lib-hp|systemd|logrotate|tetragon|ossec|ar-bin|rules|decoders|integrations)/[A-Za-z0-9_.*/-]*[A-Za-z0-9_*]' "$md" \
    | sed -E 's/^[ "(`=]//' | sort -u | while read -r ref; do
    ok=0; for base in kit/vm101 kit/vm102; do for g in $base/$ref; do [ -e "$g" ] && ok=1; done; done
    [ $ok = 1 ] || echo "QUEBRADA: $md -> $ref (relativo a kit/vm101 ou kit/vm102)"
  done
done | tee "$TMP/quebradas"
[ -s "$TMP/quebradas" ] && falhas=1
echo "== MANIFESTs"
(cd kit && sha256sum -c --quiet MANIFEST.sha256) && echo "kit: OK" || { echo "kit: FALHA"; falhas=1; }
(cd scripts && sha256sum -c --quiet MANIFEST.sha256) && echo "scripts: OK" || { echo "scripts: FALHA"; falhas=1; }
echo "== fins de linha do Windows (CRLF) (deve ficar vazio)"
grep -rlI --exclude-dir=.git $'\r' . | grep -v '\.zip$' | tee "$TMP/crlf"; [ -s "$TMP/crlf" ] && falhas=1
echo "== kit/lab.env ainda e o modelo (EDITE_AQUI)?"
grep -q '^[^#]*EDITE_AQUI' kit/lab.env && echo "sim (correto para distribuir a pasta)" || echo "NAO: ha valores de uma rede real; volte ao modelo antes de enviar a pasta"
[ $falhas = 0 ] && echo "RESULTADO: OK" || echo "RESULTADO: ha problemas acima"
exit $falhas
