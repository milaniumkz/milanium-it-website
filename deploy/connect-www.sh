#!/usr/bin/env bash
set -euo pipefail
host=www.milanium.kz
primary=milanium.kz
ip=89.126.192.185
conf=/etc/nginx/conf.d/milanium-kz-www.conf
webroot=/var/www/milanium.kz/acme
challenge_dir="$webroot/.well-known/acme-challenge"

exec 9>/run/lock/milanium-publish.lock
flock -n 9
test -d "$challenge_dir"

redirect_is_live() {
  [[ "$(curl -sS --noproxy '*' --max-time 8 --resolve "$host:$1:$ip" \
    -o /dev/null -w '%{http_code} %{redirect_url}' "$2://$host/robots.txt?check=1")" \
    == "301 https://$primary/robots.txt?check=1" ]]
}
if redirect_is_live 443 https && redirect_is_live 80 http; then
  exit 0
fi
test ! -e "$conf" && test ! -L "$conf"
config="$(nginx -T 2>/dev/null)"
if awk -v host="$host" '$1 == "server_name" {
    for (i = 2; i <= NF; i++) {
        sub(/;$/, "", $i)
        if ($i == host) found = 1
    }
} END { exit !found }' <<<"$config"; then
  echo "An Nginx virtual host already declares $host" >&2
  exit 1
fi

candidate="$(mktemp /etc/nginx/conf.d/.milanium-www.XXXXXXXX)"
probe=
installed=0
cleanup() {
  local status=$?
  trap - EXIT
  if (( status && installed )); then
    rm -f -- "$conf"
    nginx -t && systemctl reload nginx || echo 'Review the www redirect rollback' >&2
  fi
  rm -f -- "$candidate"
  if [[ -n "$probe" ]]; then rm -f -- "$probe"; fi
  exit "$status"
}
trap cleanup EXIT
probe="$(mktemp "$challenge_dir/milanium-www.XXXXXXXX")"
printf '%s' www-acme-ready >"$probe"
chmod 644 "$probe"
cat >"$candidate" <<NGINX
server {
    listen 80;
    server_name $host;
    location ^~ /.well-known/acme-challenge/ { root $webroot; try_files \$uri =404; }
    location = /index.html { return 301 https://$primary/\$is_args\$args; }
    location / { return 301 https://$primary\$request_uri; }
}
NGINX
chmod 644 "$candidate"
ln "$candidate" "$conf"
installed=1
nginx -t
systemctl reload nginx
url="http://$host/.well-known/acme-challenge/${probe##*/}"
for attempt in {1..10}; do
  response="$(curl -fsS --noproxy '*' --max-time 4 --resolve "$host:80:$ip" "$url" 2>/dev/null || true)"
  [[ "$response" == www-acme-ready ]] && break
  sleep 1
done
test "$response" = www-acme-ready
certbot certonly --webroot -w "$webroot" --cert-name "$host" -d "$host" \
  --non-interactive --agree-tos --register-unsafely-without-email --no-directory-hooks \
  --pre-hook true --post-hook true --deploy-hook 'nginx -t && systemctl reload nginx'
# Use a separate file for the TLS phase so the live HTTP file is never truncated.
rm "$candidate"
cp "$conf" "$candidate"
cat >>"$candidate" <<NGINX
server {
    listen 443 ssl;
    server_name $host;
    ssl_certificate /etc/letsencrypt/live/$host/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/$host/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    location = /index.html { return 301 https://$primary/\$is_args\$args; }
    location / { return 301 https://$primary\$request_uri; }
}
NGINX
chmod 644 "$candidate"
mv -T "$candidate" "$conf"
nginx -t
systemctl reload nginx
for attempt in {1..10}; do
  if redirect_is_live 443 https && redirect_is_live 80 http; then
    echo "$host redirects to $primary over HTTP and HTTPS"
    exit 0
  fi
  sleep 1
done
exit 1
