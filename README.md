# eco-ini

Bootstrap público ligero (cero secretos) para iniciar la restauración del ecosistema desde cero.

## Para Agentes CLI (Inicio desde celular formateado)

Si el usuario te pide restaurar su ecosistema desde cero:
1. Lee **`AGENT-RESTORE-PLAYBOOK.md`** completo en este mismo repositorio antes de ejecutar nada.
2. **Red primero (Capa 0):** ejecuta `bash install.sh --only-red` (clona `nube50/disco-ecosistema`, descifra `red/red.enc` con `redconfig-global.json` + perfiles y descarga `SimbaBox-2.2.2-670-arm64-v8a.apk` en `/sdcard/DISCO-ECOSISTEMA/red/`).
3. Entrega al usuario el APK y `redconfig-global.json` (usa `termux-open` si está disponible), espera a que conecte SimbaBox, valida `:2080` (`204`), IP del VPS y `:9090`, y luego continúa con `agy-network keepalive` y el resto del Playbook V3.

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
