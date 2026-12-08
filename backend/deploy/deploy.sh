#!/usr/bin/env bash
# Pubblica TwoSeats sul server: compila backend e app web sul Mac, copia i file e riavvia il servizio.
# Uso: deploy/deploy.sh ubuntu@IP_DEL_SERVER
set -euo pipefail

SERVER="${1:?Uso: deploy/deploy.sh ubuntu@IP_DEL_SERVER}"
KEY="${SSH_KEY:-$HOME/.ssh/oracle_twoseats}"
SSH="ssh -i $KEY"
BACKEND="$(cd "$(dirname "$0")/.." && pwd)"
MOBILE="${MOBILE_DIR:-$BACKEND/../cinemapp_mobile}"
FLUTTER="${FLUTTER:-$HOME/flutter-3.47/bin/flutter}"

echo "== Compilo il backend"
(cd "$BACKEND" && ./mvnw -q -DskipTests package)
JAR="$(ls "$BACKEND"/target/*.jar | grep -v plain | head -1)"

echo "== Compilo l'app web"
# Codice di questa pubblicazione: finisce nell'app, in build_id.txt e negli indirizzi dei file,
# così nessun browser (né Cloudflare) usa la versione vecchia e l'app aperta si accorge dell'aggiornamento
BUILD_ID="$(date +%Y%m%d%H%M%S)"
WEB="$MOBILE/build/web"
(cd "$MOBILE" && "$FLUTTER" build web --release \
  --dart-define=BUILD_ID="$BUILD_ID")
printf "%s" "$BUILD_ID" > "$WEB/build_id.txt"
# Niente service worker: Flutter lo registra ancora per default (è deprecato) e servirebbe solo versioni vecchie
perl -0pi -e 's/_flutter\.loader\.load\(\{\s*serviceWorkerSettings:\s*\{.*?\}\s*\}\);/_flutter.loader.load({});/s' "$WEB/flutter_bootstrap.js"
grep -q "_flutter.loader.load({});" "$WEB/flutter_bootstrap.js" || { echo "service worker ancora presente"; exit 1; }
sed -i '' "s#\"mainJsPath\":\"main.dart.js\"#\"mainJsPath\":\"main.dart.js?v=$BUILD_ID\"#" "$WEB/flutter_bootstrap.js"
sed -i '' "s#src=\"flutter_bootstrap.js\"#src=\"flutter_bootstrap.js?v=$BUILD_ID\"#" "$WEB/index.html"
grep -q "main.dart.js?v=$BUILD_ID" "$WEB/flutter_bootstrap.js" || { echo "flutter_bootstrap.js non aggiornato"; exit 1; }
grep -q "flutter_bootstrap.js?v=$BUILD_ID" "$WEB/index.html" || { echo "index.html non aggiornato"; exit 1; }

echo "== Copio i file sul server"
rsync -az -e "$SSH" "$JAR" "$SERVER:/tmp/app.jar"
rsync -az --delete -e "$SSH" "$MOBILE/build/web/" "$SERVER:/tmp/web/"
rsync -az -e "$SSH" "$BACKEND/secrets.properties" "$SERVER:/tmp/secrets.properties"

echo "== Installo e riavvio"
$SSH "$SERVER" 'sudo bash -s' <<'REMOTE'
set -euo pipefail
install -o twoseats -g twoseats -m 644 /tmp/app.jar /opt/twoseats/app.jar
install -o twoseats -g twoseats -m 600 /tmp/secrets.properties /opt/twoseats/secrets.properties
rsync -a --delete /tmp/web/ /opt/twoseats/web/
chown -R twoseats:twoseats /opt/twoseats/web
rm -rf /tmp/app.jar /tmp/web /tmp/secrets.properties
systemctl restart twoseats
for i in $(seq 1 60); do
  if curl -fs -o /dev/null http://127.0.0.1:8080/; then echo "Backend acceso."; exit 0; fi
  sleep 2
done
echo "Il backend non risponde: journalctl -u twoseats -n 80"; exit 1
REMOTE
