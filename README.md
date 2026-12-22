# eco-ini

Bootstrap público ligero (cero secretos) para iniciar la restauración del ecosistema desde cero.

## Teléfono (Termux Android)

```bash
curl -sL https://raw.githubusercontent.com/nube50/eco-ini/main/install.sh | bash
```

1. **Solo Red/Disco (2 min):** clona `nube50/disco-ecosistema` en `/sdcard/DISCO-ECOSISTEMA` y ejecuta `bash rescate-red.sh`.
2. **Ecosistema completo:** clona `nube50/core-agy-tel` en `~/core-agy-tel` y ejecuta `bash restore.sh --all`.
3. **Ambos:** restaura Red/Disco y luego el ecosistema completo.

## VPS `cultura` (Ubuntu 22.04/24.04 limpio, como `root`)

```bash
curl -sL https://raw.githubusercontent.com/nube50/eco-ini/main/ini-vps-eco.sh | bash
```

Menú interactivo (o flags `--all`, `--only-vpn`, `--only-apps`, `--pos-2apps`, `--skip-vpn`, `--ip <IP>`, `--no-sessions`, `--skip-verify`):
1. **Todo completo** (`--all`): Apps POS + `v2ray/x-ui` + NPM + `stunnel`/`ws-epro`/`dropbear` + `qwen-cultura`.
2. **Solo VPN** (`--only-vpn`): restaura rápido `x-ui/v2ray` con `x-ui.db` y usuario VPN actual intacto corriendo + NPM + `stunnel@8080/8443` + `ws-epro` + `dropbear`.
3. **Solo Apps POS** (`--only-apps`): `tenampa`, `jmbar`, `tenampa-club`, NPM, `loyalty.sqlite` y `qwen-cultura` sin tocar `x-ui`.
4. **Solo 2 Apps POS** (`--pos-2apps`): despliega únicamente `bar50` (`tenampa`) y `jmbar` en VPS (Nginx directo) o en **GitHub Codespaces** (emergencia con túnel Cloudflare):
   ```bash
   # En Codespace con túnel rápido trycloudflare.com:
   curl -sL https://raw.githubusercontent.com/nube50/eco-ini/main/ini-vps-eco.sh | bash -s -- --pos-2apps --cf-quick-tunnel

   # En Codespace con túnel oficial Cloudflare (dominios propios):
   curl -sL https://raw.githubusercontent.com/nube50/eco-ini/main/ini-vps-eco.sh | bash -s -- --pos-2apps --cf-tunnel-token "<TOKEN>"
   ```

> **Seguridad:** Este repositorio es público y no contiene credenciales, tokens, IPs ni perfiles privados.
