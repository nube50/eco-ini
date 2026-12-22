# eco-ini

Bootstrap público ligero (cero secretos) para iniciar la restauración del ecosistema desde **Termux** en Android.

## Uso rápido (1 comando)

```bash
curl -sL https://raw.githubusercontent.com/nube50/eco-ini/main/install.sh | bash
```

El instalador:
1. Verifica/instala dependencias mínimas en Termux (`git`, `curl`, `openssl`, `tar`, `gzip`).
2. Autentica GitHub por **GitHub CLI (`gh auth login`)** o **PAT** (guardado en `~/.git-credentials` con permisos `600`).
3. Presenta 3 opciones (compatible con `curl | bash` leyendo desde `/dev/tty`):
   - **1) Solo Red/Disco (2 min):** clona `nube50/disco-ecosistema` en `/sdcard/DISCO-ECOSISTEMA` (pide permiso de almacenamiento si falta) y ejecuta `bash /sdcard/DISCO-ECOSISTEMA/rescate-red.sh`.
   - **2) Ecosistema completo:** clona `nube50/core-agy-tel` en `~/core-agy-tel` y ejecuta `bash ~/core-agy-tel/restore.sh --all`.
   - **3) Ambos:** restaura Red/Disco y luego el ecosistema completo.

> **Seguridad:** Este repositorio es público y no contiene credenciales, tokens, IPs ni perfiles privados.
