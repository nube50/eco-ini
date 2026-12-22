# eco-ini

Bootstrap público ligero (cero secretos) para iniciar la restauración del ecosistema desde cero.

## Teléfono (Termux Android)

```bash
curl -sL https://raw.githubusercontent.com/nube50/eco-ini/main/install.sh | bash
```

Opciones del menú (compatible con `curl | bash` leyendo desde `/dev/tty`):
1. **Solo Red/Disco (2 min):** clona `nube50/disco-ecosistema` en `/sdcard/DISCO-ECOSISTEMA` y ejecuta `bash rescate-red.sh`.
2. **Ecosistema completo:** clona `nube50/core-agy-tel` en `~/core-agy-tel` y ejecuta `bash restore.sh --all`.
3. **Ambos:** restaura Red/Disco y luego el ecosistema completo.

## VPS `cultura` (Ubuntu 22.04/24.04 limpio, como `root`)

```bash
curl -sL https://raw.githubusercontent.com/nube50/eco-ini/main/ini-vps-eco.sh | bash
```

1. Instala dependencias mínimas (`git`, `curl`, `openssl`, `tar`, `gzip`, `zstd`, `jq`).
2. Autentica GitHub (`gh auth login` o PAT en `/root/.git-credentials`).
3. Clona `nube50/cultura-respaldo` en `/root/cultura-respaldo`.
4. Ejecuta `restore-vps.sh` + `verify-vps-restore.sh` (soporta `--no-sessions` y `--skip-verify`).

> **Seguridad:** Este repositorio es público y no contiene credenciales, tokens, IPs ni perfiles privados.
