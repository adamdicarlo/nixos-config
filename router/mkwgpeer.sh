#!/usr/bin/env nix-shell
#!nix-shell -i bash --packages wireguard-tools qrencode
#shellcheck shell=bash
# Generate a WireGuard client config for roddy and show it as a QR code.
# Usage: mkwgpeer.sh <device-name> <vpn-ip>   e.g. mkwgpeer.sh ipad 10.0.1.4
# Then add the printed public key as a peer in router/wireguard.nix.
name=$1
ip=$2
if [ -z "$name" ] || [ -z "$ip" ]; then
  echo >&2 "Usage: $0 <device-name> <vpn-ip>   (e.g. $0 ipad 10.0.1.4)"
  exit 1
fi
if ! [[ $ip =~ ^10\.0\.1\.([0-9]+)$ ]] || ((BASH_REMATCH[1] < 2 || BASH_REMATCH[1] > 254)); then
  echo >&2 "Error: vpn-ip must be in 10.0.1.2-10.0.1.254 (10.0.1.1 is roddy)"
  exit 1
fi

set -e
umask 077
git_root=$(git rev-parse --show-toplevel)

if grep -q "ip = \"$ip\";" "$git_root/router/wireguard.nix"; then
  echo >&2 "Error: $ip is already assigned to a peer in router/wireguard.nix"
  exit 1
fi

d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
wg genkey >"$d/key"
server_pub=$(AGENIX_RULES="$git_root/agenix-rules.nix" agenix -d "$git_root/secrets/roddy_wg_private_key.age" | wg pubkey)
cat >"$d/$name.conf" <<EOF
[Interface]
PrivateKey = $(cat "$d/key")
Address = $ip/32
DNS = 10.0.1.1

[Peer]
PublicKey = $server_pub
Endpoint = vpn.sleeping-panda.net:51820
AllowedIPs = 10.0.0.0/24, 10.0.1.0/24
PersistentKeepalive = 25
EOF

qrencode -t ansiutf8 <"$d/$name.conf"
echo "$name ($ip) public key: $(wg pubkey <"$d/key")"
