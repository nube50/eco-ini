# AGENT-RESTORE-PLAYBOOK — Restauración Asistida V3 (Agnóstico de Motor)

> **Audiencia:** Cualquier agente CLI con acceso a shell (**`agy`**, **`qwen`**, **`codex`**, **`claude`** u otro asistente genérico). **NO depende de `agy`.**
> **Objetivo:** Restaurar el ecosistema completo del teléfono de Jhay (Android + Termux + Ubuntu `proot-distro`) de forma segura, reanudable ante **Signal 9** y resiliente en red móvil inestable.

---

## Prerrequisitos mínimos

Solo se necesita que el usuario (Jhay) tenga a mano:
1. **PAT temporal de GitHub** (o sesión `gh auth login`) con acceso a repos privados `nube50/disco-ecosistema` y `nube50/core-agy-tel` (revocable al terminar).
2. **Frase maestra** para descifrar `red/red.enc` y `vault.enc` (se guarda localmente en `/root/.agy-vault-key` con `chmod 600`; nunca se sube a GitHub).

---

## Reglas de oro anti-fallo (obligatorias)

1. **Secuencial siempre (anti-Signal 9):** Android Phantom Process Killer mata Termux si hay >32 subprocesos concurrentes. Prohibido paralelizar `apt-get`, `npm`, `pip` o `cmake`.
2. **Lotes pequeños y ligeros:** `apt-get install -y --no-install-recommends` en lotes de ≤5 paquetes; compilaciones C++ (`whisper.cpp`) siempre con **`-j2`**.
3. **Descargas reanudables:** todo binario/tarball/modelo grande con **`curl -fSL -C - --retry 5 --retry-delay 3`**.
4. **Node.js por tarball ARM64:** evitar `apt-get install npm` (dispara ~300 paquetes `node-*` lentos en red móvil).
5. **No pisar el motor vivo:** nunca sobrescribir SQLite, tokens OAuth ni historiales de un agente que está ejecutándose.
6. **Cero secretos en texto plano:** no imprimir ni escribir claves (`nvapi-`, `cfut_`, PATs, UUIDs) en logs, reportes ni repositorios.

---

## Checkpoint reanudable (`/root/.restore-v3-state.json`)

Registra cada sub-paso completado antes de avanzar para retomar al instante si Android envía **Signal 9**:

```json
{
  "version": "3.0",
  "engine": "agy|qwen|codex|claude|generic",
  "updated_at": "YYYY-MM-DDTHH:MM:SSZ",
  "steps": {
    "capa0_red": {"status": "done", "ts": "...", "detail": "VPS IP + :2080 + :9090 OK"},
    "paso_a_mobile_net": {"status": "pending"},
    "paso_b_vault_accesos": {"status": "pending"},
    "paso_c_repos": {"status": "pending"},
    "paso_d_ubuntu_pkgs": {"status": "pending"},
    "paso_d_node_clis": {"status": "pending"},
    "paso_d_voz": {"status": "pending"},
    "paso_d_termux": {"status": "pending"},
    "paso_e_validacion": {"status": "pending"},
    "paso_f_sesiones": {"status": "pending"}
  }
}
```

### Recuperación tras `Signal 9`
1. Reabrir Termux y entrar a Ubuntu:
   ```bash
   proot-distro login ubuntu --bind /storage:/storage
   ```
2. Verificar/reparar `dpkg` antes de seguir:
   ```bash
   dpkg --audit
   dpkg --configure -a
   ```
3. Leer `/root/.restore-v3-state.json`, relanzar `agy-network keepalive start --unstable` y continuar desde el primer paso cuyo `status != "done"`.

---

## Capa 0 — Red primero (2 min, antes de instalar el stack)

Desde Termux puro (o con agente mínimo):
```bash
# Opción rápida recomendada vía portal seguro (solo Red/Disco)
curl -sL https://ini.culturaagentica.com/install.sh | bash -s -- --only-red
```
*(También disponible directo vía `raw.githubusercontent.com/nube50/eco-ini/main/install.sh`, o manualmente copiando `SimbaBox-2.2.2-670-arm64-v8a.apk` e importando `redconfig-global.json` con el switch **"The JSON set is outbound" APAGADO**).*

**Validación obligatoria de Capa 0:**
```bash
# 1. Proxy local :2080 activo
curl -s -o /dev/null -w "%{http_code}\n" --max-time 10 -x http://127.0.0.1:2080 https://cp.cloudflare.com/generate_204
# Esperado: 204

# 2. Salida por IP del VPS cultura (verificar contra IP configurada en redconfig-global.json / ssh cultura)
curl -s --max-time 10 -x http://127.0.0.1:2080 https://api.ipify.org; echo ""

# 3. Clash API local :9090 viva
curl -s --max-time 5 http://127.0.0.1:9090/version; echo ""
```
> Marcar `capa0_red` = `done` en `/root/.restore-v3-state.json`.

---

## Paso A — Estabilidad de red móvil (CLI universal)

```bash
# Activar keepalive desacoplado con setsid -f (5s para red móvil inestable)
agy-network keepalive start --unstable
sleep 2 && agy-network keepalive status

# Aplicar perfil resiliente (npm maxsockets=4, git postBuffer/lowSpeed, apt retries, pip retries)
agy-network mobile-profile apply
agy-network mobile-profile status
```
*(Si `agy-network` aún no está clonado, clonar primero Paso C usando el PAT temporal o aplicar `npm`/`git`/`apt`/`pip` equivalentes y volver al Paso A inmediatamente).*

> Marcar `paso_a_mobile_net` = `done`.

---

## Paso B — Bóveda (`vault.enc`) y accesos

1. Si `agy` está vivo (`pgrep -x agy`), proteger el token OAuth en caliente:
   ```bash
   AGY_VAULT_SKIP_LIVE_AGY=1 bash /data/data/com.termux/files/home/core-agy-tel/vault.sh unpack
   ```
   Si `agy` NO está vivo (p. ej. restaurando desde `qwen`, `codex` o `claude`):
   ```bash
   bash /data/data/com.termux/files/home/core-agy-tel/vault.sh unpack
   ```
2. Registrar las **3 rutas `safe.directory`** de `DISCO-ECOSISTEMA` (Android resuelve `/sdcard` como `/mnt/sdcard` y `/storage/emulated/0`):
   ```bash
   for d in /sdcard/DISCO-ECOSISTEMA /mnt/sdcard/DISCO-ECOSISTEMA /storage/emulated/0/DISCO-ECOSISTEMA; do
     git config --global --get-all safe.directory | grep -Fxq "$d" || git config --global --add safe.directory "$d"
   done
   ```
3. Autodetectar el UID real de Termux desde `id -Gn` (ej. `aid_all_a321` o `aid_u0_a321_cache` → `u0_a321`), actualizar `Host termux` en `/root/.ssh/config` y limpiar host keys viejas:
   ```bash
   ssh-keygen -R "[localhost]:8022" >/dev/null 2>&1 || true
   ssh-keygen -R "[127.0.0.1]:8022" >/dev/null 2>&1 || true
   id -Gn   # buscar aid_all_a([0-9]+) o aid_u0_a([0-9]+)_cache -> u0_a<N>
   ```
4. Verificar accesos desbloqueados:
   ```bash
   gh auth status
   ssh -o ConnectTimeout=8 -o BatchMode=yes cultura hostname
   ssh -o ConnectTimeout=8 -o BatchMode=yes termux whoami
   cf whoami
   tg status
   ```
5. Una vez `gh auth status` funcione, **eliminar cualquier PAT temporal** de `~/.git-credentials` y revocarlo en GitHub.

> Marcar `paso_b_vault_accesos` = `done`.

---

## Paso C — Repositorios canónicos

Rutas fijas del ecosistema (incluso dentro de Ubuntu `proot`):
- `DISCO_DIR="/sdcard/DISCO-ECOSISTEMA"` (`nube50/disco-ecosistema`)
- `CORE_DIR="/data/data/com.termux/files/home/core-agy-tel"` (`nube50/core-agy-tel`)
- *(Opcional)* `/root/eco-ini` (`nube50/eco-ini`)

```bash
[ -d /sdcard/DISCO-ECOSISTEMA/.git ] || git clone https://github.com/nube50/disco-ecosistema.git /sdcard/DISCO-ECOSISTEMA
[ -d /data/data/com.termux/files/home/core-agy-tel/.git ] || git clone https://github.com/nube50/core-agy-tel.git /data/data/com.termux/files/home/core-agy-tel
```
*(Verificar que `ESTADO-VIGENTE.md` coincida en ambos repos; correr `/usr/local/bin/eco-doctor` más adelante).*

> Marcar `paso_c_repos` = `done`.

---

## Paso D — Stack Ubuntu y Termux (estrictamente secuencial)

1. **Paquetes Ubuntu (`paso_d_ubuntu_pkgs`):**
   - `apt-get update -qq`
   - `DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends` en lotes de ≤5 paquetes desde `core-agy-tel/brain/packages/ubuntu-packages.txt` (omitiendo `nodejs` y `npm`).
   - O usar `bash /data/data/com.termux/files/home/core-agy-tel/restore.sh --all --inside-ubuntu` que ya incorpora checkpoints, lotes secuenciales, tarball Node, CLIs y `voz`.
2. **Node.js + CLIs (`paso_d_node_clis`):**
   - Tarball oficial ARM64 `node-v22.x-linux-arm64.tar.xz` con `curl -fSL -C -` → `/usr/local`.
   - `npm config set maxsockets 4`.
   - Instalar secuencialmente: `@qwen-code/qwen-code`, `wrangler`, `cf@latest`.
   - `python3 -m pip install --break-system-packages --retries 5 --timeout 60 termuxgui`.
   - `sing-box` ARM64 (`v1.11.15`) en `/usr/local/bin/sing-box` con `curl -fSL -C -`.
3. **Voz offline `/opt/voz/` (`paso_d_voz`):**
   - Piper ARM64 `2023.11.14-2` + voz `es_MX-claude-high.onnx` (**tag obligatorio `v1.0.0`**).
   - Whisper `ggml-base-q5_1.bin` (`curl -fSL -C -`).
   - `whisper.cpp` compilado con **`cmake --build build -j2 --target whisper-cli`**.
   - 5 cues WAV: `ok.wav`, `warn.wav`, `err.wav`, `mic-start.wav`, `mic-end.wav`.
4. **Termux nativo vía `ssh termux` (`paso_d_termux`):**
   - Preferir `apt-get` (no `pkg`) cuando `sources.list` ya exista para evitar subprocesos extra del selector de mirrors.
   - Restaurar `brain/termux/.bashrc` (con auto-`sshd`), `termux.properties` y `~/bin/*`.
   - Paquetes de `brain/packages/termux-packages.txt` de forma secuencial.

---

## Paso E — Validación UI, salud y E2E

```bash
# Permisos y API Android (vía ssh termux o Termux nativo)
ssh termux 'pm list packages | grep -E "termux|simbabox"; termux-battery-status'
notify-android "Restore V3" "Validación de notificaciones OK"
cultura-panel --status || true

# Voz offline y herramientas
voz estado

# Salud del ecosistema (5/5 OK, 0 crit)
/usr/local/bin/eco-doctor

# Verificación integral E2E (genera reporte en /sdcard/Download/reportes-agy/)
bash /data/data/com.termux/files/home/core-agy-tel/restore.sh --check
```

> Marcar `paso_e_validacion` = `done`.

---

## Paso F — Sesiones adaptativo según el motor vivo

Evalúa qué motores están corriendo **antes** de tocar bases o historiales:

```bash
pgrep -x agy  >/dev/null 2>&1 && echo "AGY=VIVO"  || echo "AGY=INACTIVO"
pgrep -x qwen >/dev/null 2>&1 && echo "QWEN=VIVO" || echo "QWEN=INACTIVO"
```

- **Si corre `agy` (`AGY=VIVO`):**
  - NO sobrescribir `*.db`, `conversation_summaries.db`, `antigravity-oauth-token-unified`, `history.jsonl` ni `jetski_state.pbtxt`.
  - Confirmar que se generó **`/root/finalizar-sesiones-agy.sh`**.
  - Indicar a Jhay que tras `/exit` ejecute desde Termux:
    ```bash
    proot-distro login ubuntu --bind /storage:/storage -- bash /root/finalizar-sesiones-agy.sh
    ```
  - *(Los chats de `qwen` pueden restaurarse si `QWEN=INACTIVO`.)*

- **Si corre `qwen` (`QWEN=VIVO`):**
  - Restaurar `brain/qwen-code/` y `sessions/qwen-chats/` con `rsync --ignore-existing` (o excluyendo el `.jsonl` de la sesión actual para no pisarla).
  - Verificar que las variables `QWEN_CUSTOM_API_KEY_*` se carguen desde `/root/.agy-secrets/*.env` (nunca en texto plano en `settings.json` ni `.bashrc`).
  - Si `AGY=INACTIVO`, las sesiones SQLite de `agy` SÍ pueden restaurarse directamente.

- **Si corre cualquier otro agente genérico (`codex`, `claude`, shell CLI sin `agy` ni `qwen` vivos):**
  - Si `AGY=INACTIVO`, restaurar directamente `sessions/conversations/*.db`, `conversation_summaries.db`, `brain/`, `annotations/`, `history.jsonl`, `jetski_state.pbtxt`, `jetbox_summaries_proto.pb` (limpiando `*.db-wal`/`*.db-shm` previos).
  - Si `QWEN=INACTIVO`, restaurar directamente `brain/qwen-code/` y `sessions/qwen-chats/`.
  - Cerrar siempre con `/usr/local/bin/eco-doctor` y `bash ~/core-agy-tel/restore.sh --check`.

> Marcar `paso_f_sesiones` = `done` y recordar a Jhay revocar el PAT temporal de GitHub si se creó uno.
