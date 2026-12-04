# Guía: instalar NixOS con el flake `desktop` (NVIDIA + EAC/Fortnite)

Esta guía sirve para instalar NixOS en un PC nuevo usando el host `desktop` de
[`pezfisk/nixos-config`](https://github.com/pezfisk/nixos-config), adaptándolo a
tu hardware. **No es una ISO**: primero instalas un NixOS normal y después
aplicas el flake.

> **Aviso importante**
>
> El host `desktop` está hecho para el PC de Marc (CPU AMD, RTX 2060 SUPER, dos
> monitores `DP-3`/`HDMI-A-1`, usuario `marc`). Vas a tener que cambiar como
> mínimo el usuario, el nombre del equipo y el `hardware-configuration.nix`. Si
> no cambias este último, el sistema intentará arrancar con los UUID de los
> discos de Marc y no arrancará.

---

## 0. Requisitos

Para el camino completo, con EAC y Fortnite, necesitas:

- PC **x86_64 con UEFI** (no BIOS legacy), **Secure Boot** y **TPM 2.0**.
- GPU **NVIDIA**:
  - Turing o posterior (GTX 16xx, RTX 20xx/30xx/40xx/50xx): módulos **open**.
  - Maxwell, Pascal o Volta (GTX 9xx/10xx, Titan V): módulos **propietarios
    580**. `eacnix` lo soporta con el kernel LTS de Bazzite, pero es soporte
    limitado y menos probado.
  - Anterior a Maxwell: no hay soporte para la ruta de EAC.
- Unos 80 GB libres en el disco, un USB de 8 GB e internet.
- Copia de seguridad de todo lo que haya en el disco que vas a borrar.

EAC Linux v2 exige Secure Boot, TPM 2.0, UEFI, IOMMU y un kernel firmado por
un fabricante de confianza. El flake usa `eacnix` con el kernel firmado de
Bazzite y un servicio propio de EAC; por eso la ruta "NixOS EAC" es distinta
del arranque normal.

> **Portátiles con gráficos híbridos (Optimus)**: esta guía asume una torre con
> GPU NVIDIA dedicada. En un portátil hay que añadir configuración PRIME
> (`hardware.nvidia.prime`) y eso no está cubierto aquí.

---

## 1. Prepara el USB

1. Descarga la ISO **gráfica** de NixOS (la stable actual, p. ej. 26.11) desde
   <https://nixos.org/download/>. La ISO solo se usa para instalar; el flake
   después trae sus propias versiones.
2. Escríbela al USB:
   - En Windows/macOS: BalenaEtcher o USBImager.
   - En Linux:

     ```bash
     lsblk
     sudo dd if=nixos-graphical-*.iso of=/dev/sdX bs=4M conv=fsync oflag=direct status=progress
     ```

     Cambia `/dev/sdX` por el USB, no por el disco del sistema.

---

## 2. Configura la UEFI/BIOS

Antes de arrancar el USB:

- Modo de arranque **UEFI**; desactiva CSM/Legacy.
- **Secure Boot: desactivado** durante la instalación (la ISO y `systemd-boot`
  no están firmados).
- **TPM**: activa `fTPM` (AMD) o `PTT` (Intel). Si el PC no tiene TPM 2.0,
  mira la sección 13.
- **IOMMU**: activa `AMD-Vi`/`SVM` o `VT-d`. Si hay opción de protección DMA
  antes del arranque, actívala.
- **Fast Boot**: desactívalo.

> Si haces dual boot con Windows y BitLocker, apunta la clave de recuperación
> antes de tocar el TPM.

---

## 3. Instala un NixOS base

Arranca el USB en modo UEFI y usa el instalador gráfico:

1. Idioma, ubicación y teclado.
2. Crea tu usuario **con el mismo nombre que vas a poner en el flake** (por
   ejemplo `marc` o `alex`). Es importante: el flake define ese usuario y su
   `uid = 1000`.
3. Elige un escritorio temporal (GNOME vale). El flake lo sustituirá por niri.
4. Permite software no libre (NVIDIA lo necesita).
5. Particionado:
   - Lo más sencillo: **Erase disk** + swap.
   - Si quieres cifrar el disco, activa LUKS en el instalador.
   - No uses ZFS: la ruta de EAC no puede cargar módulos compilados localmente.
6. Instala y reinicia.

Comprueba que has arrancado en UEFI y que hay TPM:

```bash
[ -d /sys/firmware/efi ] && echo "UEFI OK"
cat /sys/class/tpm/tpm0/tpm_version_major   # debe imprimir 2
```

---

## 4. Trae el flake a `~/nixos`

Primero haz un **fork** del repo en GitHub (botón *Fork*). Después:

```bash
nix-shell -p git

git clone https://github.com/TU_USUARIO/nixos-config.git ~/nixos
cd ~/nixos
git remote add upstream https://github.com/pezfisk/nixos-config.git
```

Si no has hecho fork, puedes clonar el original y cambiar el remoto:

```bash
git clone https://github.com/pezfisk/nixos-config.git ~/nixos
cd ~/nixos
git remote rename origin upstream
git remote add origin https://github.com/TU_USUARIO/nixos-config.git
git push -u origin main
```

Clónalo en `~/nixos`: los atajos de fish y la configuración de `nh` asumen esa
ruta.

---

## 5. Usa el hardware de *tu* PC

Copia el archivo que generó el instalador para tu disco:

```bash
cp /etc/nixos/hardware-configuration.nix \
   ~/nixos/hosts/desktop/hardware-configuration.nix
```

Ese archivo contiene los UUID de tus particiones (y la configuración LUKS si la
elegiste). **No lo edites a mano**: si cambias discos o particiones, vuelve a
generarlo y cópialo otra vez.

> El archivo `modules/hardware-configuration.nix` del repo es otro (lo usan los
> hosts `default` y `vm`). El host `desktop` usa
> `hosts/desktop/hardware-configuration.nix`.

---

## 6. Cambia el usuario

Elige un nombre de usuario sin mayúsculas, espacios ni acentos (por ejemplo
`alex`). Hay que cambiarlo en varios sitios.

### 6.1 `modules/users.nix`

```nix
users.users.TUNOMBRE = {
  isNormalUser = true;
  uid = 1000;
  shell = pkgs.fish;
  extraGroups = [ "networkmanager" "wheel" "libvirtd" "video" "input" "uinput" ];
};
```

Deja `uid = 1000` si es una instalación nueva: el primer usuario del instalador
tiene ese UID. Si reutilizas un `/home` de otra distro, usa el UID que ya
tuviera.

### 6.2 `hosts/desktop/home.nix`

```nix
home.username = "TUNOMBRE";
home.homeDirectory = "/home/TUNOMBRE";
```

### 6.3 `hosts/desktop/configuration.nix`

Cambia estas referencias:

- `services.easyanticheat.user = "TUNOMBRE";`
- Las dos apariciones de `user = "marc";` dentro de `services.greetd`.
- `home-manager.users.TUNOMBRE = import ./home.nix;`
- `programs.nh.flake = "/home/TUNOMBRE/nixos";`

Opcional pero recomendable: cambia también el valor por defecto del módulo de
EAC en `modules/eac-service.nix`:

```nix
default = "TUNOMBRE";
```

La configuración ya lo sobrescribe, pero así no queda ningún `marc` suelto.

### 6.4 Atajo: cambiar todas las referencias de golpe

Si no quieres ir archivo por archivo, desde `~/nixos` puedes hacerlo con un
solo comando. Solo toca archivos de texto que git tiene seguidos: no entra en
`.git`, no toca binarios y no modifica esta guía ni el script antiguo.

```bash
cd ~/nixos

NUEVO=alex
[[ $NUEVO =~ ^[a-z_][a-z0-9_-]*$ ]] || { echo "Nombre de usuario no válido"; exit 1; }

git grep -Ilz -w -- 'marc' \
  ':!docs' ':!build_new_machine.sh' ':!nohup.out' ':!result' \
  | xargs -0 -r sed -i "s/\\bmarc\\b/$NUEVO/g"
```

Revisa el resultado antes de seguir:

```bash
git diff
```

### 6.5 Comprueba que no queda nada

```bash
grep -rn '"marc"\|users\.marc\|/home/marc' modules hosts/desktop
```

No debe quedar ninguna referencia real (los comentarios dan igual). El comando
también cambia los hosts `default` y `vm`; es inofensivo si no los usas.

---

## 7. Nombre del equipo, Wake-on-LAN y hosts

En `hosts/desktop/configuration.nix`:

```nix
networking.hostName = "TU-PC";
```

El servicio de Wake-on-LAN está atado a la interfaz `enp39s0` de Marc:

```nix
systemd.services.wol-enable = {
  ...
  ExecStart = "${pkgs.ethtool}/bin/ethtool -s enp39s0 wol g";
};
```

Mira tu interfaz con:

```bash
ip -br link
```

y cambia `enp39s0` por la tuya. Si no usas Wake-on-LAN, borra o comenta el
bloque entero.

También hay una entrada que bloquea dos dominios de BattlEye:

```nix
networking.hosts = {
  "0.0.0.0" = [ "paradise-s1.battleye.com" "test-s1.battleye.com" ];
};
```

Fortnite usa EAC, no BattlEye. Si no sabes por qué está, bórrala: puede romper
otros juegos que usan BattlEye (Rust, PUBG, DayZ, ARK...).

---

## 8. NVIDIA: elige el driver correcto

Mira qué tarjeta tienes:

```bash
lspci -nn | grep -Ei 'vga|3d|display'
```

Busca el modelo. Referencia rápida:

| GPU | Familia | Configuración |
| --- | --- | --- |
| RTX 50xx, 40xx, 30xx, 20xx; GTX 16xx | Turing o posterior | `open = true`, driver `latest`, eacnix `"open"` |
| GTX 10xx, Titan X (Pascal) | Pascal | `open = false`, driver `legacy_580`, eacnix `"proprietary"` |
| GTX 9xx, Titan X (Maxwell) | Maxwell | `open = false`, driver `legacy_580`, eacnix `"proprietary"` |
| Titan V | Volta | `open = false`, driver `legacy_580`, eacnix `"proprietary"` |
| Anterior a Maxwell | Fermi/Kepler | Sin soporte para la ruta EAC |

### 8.1 Turing o posterior (lo que trae el repo por defecto)

En `hosts/desktop/configuration.nix`:

```nix
hardware.nvidia = {
  ...
  open = true;
  package = config.boot.kernelPackages.nvidiaPackages.latest;
};

eacnix.nvidia.flavor = "open";
```

Si tu tarjeta es moderna y funciona bien con `nvidia-open`, **no cambies
nada**: el repo ya viene así. Puedes confirmarlo con:

```bash
grep -nE 'open =|nvidiaPackages|flavor' hosts/desktop/configuration.nix
```

Debe aparecer `open = true`, `nvidiaPackages.latest` y
`eacnix.nvidia.flavor = "open"`. Si por lo que sea estuviera en la variante
propietaria, vuelve a ponerla así:

```bash
sed -i \
  -e 's/open = false;/open = true;/' \
  -e 's/nvidiaPackages\.legacy_580/nvidiaPackages.latest/' \
  -e 's/flavor = "proprietary";/flavor = "open";/' \
  hosts/desktop/configuration.nix
```

No toques nada más.

### 8.2 Maxwell, Pascal o Volta

```nix
hardware.nvidia = {
  ...
  open = false;
  package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
};

eacnix.nvidia.flavor = "proprietary";
```

`eacnix` usará automáticamente el kernel LTS de Bazzite. Es la única rama
propietaria que Universal Blue firma; el soporte es limitado, así que revisa
`sudo eacnix-check` después.

Si la compilación del driver falla con el kernel Xanmod del repo, cambia
también:

```nix
boot.kernelPackages = pkgs.linuxPackages_latest;
```

### 8.3 Qué no cambies

Déjalo tal cual salvo que sepas lo que haces:

- `nixpkgs.config.nvidia.acceptLicense = true;`
- `boot.kernelModules = [ "ntsync" "nvidia-uvm" ];`
- `services.xserver.videoDrivers = [ "nvidia" ];`
- `hardware.nvidia.modesetting.enable = true;`
- `hardware.nvidia-container-toolkit` (Docker con NVIDIA).

---

## 9. Monitores y niri

El flake arranca **niri** con `greetd`. La configuración de
`dotfiles/niri/config.kdl` tiene los monitores de Marc:

```kdl
output "DP-3" { ... }
output "HDMI-A-1" { ... }
```

y una línea de arranque:

```kdl
spawn-at-startup "sh" "-c" "sleep 1 && niri msg action focus-monitor DP-3"
```

Si tus monitores no se llaman así, niri arrancará igual, pero el layout no
será el tuyo. Después del primer arranque, mira los nombres reales:

```bash
niri msg outputs
```

y edita `dotfiles/niri/config.kdl`: cambia los nombres, las resoluciones o
borra los bloques `output` que no uses. Cambia también (o borra) la línea de
`focus-monitor`.

`dotfiles/hypr/hyprland.conf` también tiene `DP-3`/`HDMI-A-1`, pero solo
importa si activas Hyprland; por defecto se usa niri.

---

## 10. Aplica el flake

Revisa los cambios antes de construir:

```bash
cd ~/nixos
git diff
```

Y lanza el cambio:

```bash
sudo nixos-rebuild switch --flake ~/nixos#desktop
```

- La primera vez descarga y compila bastante; puede tardar.
- Si falla, **no reinicies**: el sistema anterior sigue funcionando.
- Si `nixos-rebuild` dice que flakes está deshabilitado, añade esto a
  `/etc/nixos/configuration.nix`, ejecuta `sudo nixos-rebuild switch` una vez y
  vuelve a probar:

  ```nix
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  ```

Cuando termine:

```bash
sudo reboot
```

Si algo va mal y no arranca la interfaz, en el menú de `systemd-boot` elige la
generación anterior.

Ya dentro del sistema, a partir de aquí puedes usar:

```bash
nh os switch ~/nixos#desktop
```

o seguir con `nixos-rebuild`.

Guarda tus cambios en tu fork cuando todo funcione:

```bash
cd ~/nixos
git add -A
git commit -m "Adaptar el host desktop a mi PC"
git push
```

---

## 11. Prepara EAC y Secure Boot

Comprueba el estado:

```bash
mokutil --sb-state          # Secure Boot: disabled de momento
# si mokutil no está: sudo bootctl status | grep -i secure
cat /sys/class/tpm/tpm0/tpm_version_major
```

### 11.1 Inscribe la clave MOK de Bazzite

El kernel y los módulos NVIDIA de Bazzite están firmados por Universal Blue.
Hay que inscribir su clave una vez:

```bash
sudo eacnix-enroll-mok
```

Te pedirá una contraseña temporal. Reinicia. Aparecerá la pantalla azul de
**MokManager**:

1. *Enroll MOK* → *Continue* → *Yes*.
2. Introduce la contraseña temporal.
3. *Reboot*.

### 11.2 Prueba la entrada EAC

Con Secure Boot todavía desactivado:

```bash
sudo eac-reboot
```

Eso arranca una vez la entrada "NixOS EAC". Dentro:

```bash
sudo eacnix-check
```

Todavía fallará el apartado de Secure Boot (está desactivado); es normal. Sirve
para comprobar que el resto de la cadena funciona.

### 11.3 Activa Secure Boot

En la UEFI:

- Activa **Secure Boot**.
- **No borres las claves de Microsoft**: el shim de Fedora está firmado por
  Microsoft.
- Pon "NixOS EAC" el primero en el orden de arranque, o selecciónalo desde el
  menú de arranque del firmware.

Arranca "NixOS EAC" y comprueba:

```bash
sudo eacnix-check
```

Debería pasar todos los requisitos. En algunas placas AMD aparece un aviso de
IOMMU en modo passthrough; es un problema conocido del driver AMD y `eacnix`
lo marca como warning. Los `fail` no los ignores.

### 11.4 Muy importante: entrada normal vs. entrada EAC

La entrada normal usa `systemd-boot`, que **no está firmado**. Con Secure Boot
activado, la entrada normal no arranca; solo arranca la cadena de EAC
(shim → grub → kernel de Bazzite). Tienes tres opciones:

1. **Recomendada para Fortnite**: deja Secure Boot activado y usa siempre
   "NixOS EAC" como entrada de arranque.
2. Desactiva Secure Boot cuando quieras la entrada normal, pero entonces EAC
   no pasará la comprobación y Fortnite no arrancará.
3. Activar `lanzaboote` para firmar también la entrada normal. El flake lo
   importa pero lo tiene comentado; es un paso avanzado (claves propias con
   `sbctl` + claves de Microsoft). `eacnix` es compatible, pero no está
   configurado en este repo.

---

## 12. Instala Fortnite

Con la entrada "NixOS EAC", Secure Boot activado y `eacnix-check` en verde:

1. Abre **Epic Games Launcher** desde el menú de aplicaciones o con:

   ```bash
   epic-games-launcher
   ```

   El flake usa un paquete propio (`pkgs/epic-games-launcher`) que sí permite
   el arranque en Linux; no instales la versión de Flatpak ni la de nixpkgs sin
   el parche.

2. Inicia sesión con tu cuenta de Epic.
3. Instala Fortnite. El launcher descargará GE-Proton la primera vez.
4. Arranca el juego. El servicio de EAC se inicia solo cuando el juego se
   conecta a su socket.

Comprueba el servicio:

```bash
systemctl status easyanticheat_eos.socket
systemctl status easyanticheat_eos
```

Y los permisos del usuario:

```bash
ls -l /var/lib/easyanticheat_eos/authorizedusers/
```

Debe existir un archivo con tu UID (normalmente `1000`).

Si EAC se queja:

```bash
sudo eacnix-check
journalctl -u easyanticheat_eos -b --no-pager
journalctl -b -g eac --no-pager
```

Recuerda: Fortnite solo funciona en la entrada **NixOS EAC** con Secure Boot
activado. En la entrada normal no.

---

## 13. Si no tienes TPM 2.0 o no quieres EAC

Puedes usar el flake sin la ruta de EAC. En `hosts/desktop/configuration.nix`:

1. Quita el import:

   ```nix
   imports = [
     ../../generic.nix
     # ../../modules/eac-service.nix
     ...
   ];
   ```

2. Comenta el bloque `eacnix = { ... };` entero.
3. Comenta el bloque `specialisation.eac.configuration...`.
4. Comenta el bloque `services.easyanticheat = { ... };`.
5. Opcionalmente, quita `epic-games-launcher` de `environment.systemPackages`.

Después puedes dejar Secure Boot desactivado y usar la entrada normal. La GPU
NVIDIA seguirá funcionando con el driver normal.

---

## 14. Mantenimiento

Actualizar el flake:

```bash
cd ~/nixos
nix flake update
git diff flake.lock
sudo nixos-rebuild switch --flake ~/nixos#desktop
```

Si una actualización rompe algo, vuelve atrás:

```bash
git checkout flake.lock
sudo nixos-rebuild switch --flake ~/nixos#desktop
```

O arranca una generación anterior desde `systemd-boot`.

Limpieza:

```bash
sudo nix-collect-garbage -d          # borra generaciones antiguas
nh clean all --keep 5                # conserva las 5 últimas
```

El flake ya configura `programs.nh.clean` para limpiar semanalmente en el host
`desktop`.

Recibir cambios de Marc:

```bash
cd ~/nixos
git fetch upstream
git merge upstream/main
```

Tus archivos editados (`configuration.nix`, `home.nix`, `users.nix`,
`hardware-configuration.nix`) pueden dar conflictos; resuélvelos a mano.

---

## 15. Problemas típicos

| Síntoma | Qué mirar |
| --- | --- |
| `nixos-rebuild` falla al evaluar | Revisa el error: casi siempre es una opción mal escrita o un usuario que no existe (`services.easyanticheat.user`, `greetd`, `home-manager.users`). |
| Falla la compilación de NVIDIA | Prueba `pkgs.linuxPackages_latest` en `boot.kernelPackages`; en Pascal/Maxwell usa `legacy_580`. |
| Pantalla negra tras el cambio | Arranca la generación anterior en `systemd-boot`; revisa `journalctl -b -1` y `nvidia-smi`. |
| No hay red | NetworkManager está activo: `nmtui`. |
| El servicio de Wake-on-LAN falla | Cambia `enp39s0` por tu interfaz o bórralo. |
| `eacnix-check` falla en `secure-boot` | Secure Boot está desactivado o has arrancado la entrada normal. |
| `eacnix-check` falla en `tpm` | Activa fTPM/PTT en la UEFI. |
| `eacnix-check` falla en `signed-kernel` | Estás en la entrada normal; arranca "NixOS EAC". |
| `eacnix-check` falla en `mok` | `mokutil --list-enrolled`: solo deben estar las claves de Microsoft y Universal Blue. |
| Con Secure Boot activado no arranca nada | Desactiva Secure Boot, arranca la generación anterior y revisa la entrada EAC. |
| Los monitores salen mal | `niri msg outputs` y edita `dotfiles/niri/config.kdl`. |
| `nh` no encuentra el flake | Revisa `programs.nh.flake` (`/home/TUNOMBRE/nixos`) y que el repo esté ahí. |
| No puedo usar `sudo` | Tu usuario debe estar en `wheel`; ponle contraseña con `passwd`. |
| `home-manager` ha creado archivos `.bak` | Es normal: hace copia de los archivos que ya existían. |

---

## Apéndice A: instalación manual (btrfs/LUKS)

Si prefieres particionar a mano en vez de usar el instalador gráfico:

```bash
sudo -i
lsblk

# Ejemplo con /dev/nvme0n1. ¡CAMBIA EL DISCO!
parted /dev/nvme0n1 -- mklabel gpt
parted /dev/nvme0n1 -- mkpart ESP fat32 1MiB 1GiB
parted /dev/nvme0n1 -- set 1 esp on
parted /dev/nvme0n1 -- mkpart root btrfs 1GiB 100%

mkfs.fat -F 32 -n boot /dev/nvme0n1p1
mkfs.btrfs -L nixos /dev/nvme0n1p2

mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount /dev/disk/by-label/boot /mnt/boot

nixos-generate-config --root /mnt
```

Para LUKS, antes de `mkfs.btrfs`:

```bash
cryptsetup luksFormat /dev/nvme0n1p2
cryptsetup open /dev/nvme0n1p2 cryptroot
mkfs.btrfs -L nixos /dev/mapper/cryptroot
mount /dev/disk/by-label/nixos /mnt
```

El `hardware-configuration.nix` generado ya incluirá el dispositivo LUKS.

Después:

```bash
mkdir -p /mnt/home/TUNOMBRE
git clone https://github.com/TU_USUARIO/nixos-config.git /mnt/home/TUNOMBRE/nixos
cp /mnt/etc/nixos/hardware-configuration.nix \
   /mnt/home/TUNOMBRE/nixos/hosts/desktop/hardware-configuration.nix
# edita usuario, hostname, NVIDIA... dentro de /mnt/home/TUNOMBRE/nixos
chown -R 1000:1000 /mnt/home/TUNOMBRE

nixos-install --flake /mnt/home/TUNOMBRE/nixos#desktop

# contraseña del usuario (nixos-install solo pide la de root)
nixos-enter --root /mnt -c 'passwd TUNOMBRE'
reboot
```

---

## Apéndice B: los scripts del repo

El `README.md` menciona `build_new_machine.sh`, pero está pensado para el host
`default` y no para `desktop`:

- Hace un `sed` de `marc` por todo el repo, incluido `.git`.
- Regenera `modules/hardware-configuration.nix`, que el host `desktop` **no**
  importa (usa `hosts/desktop/hardware-configuration.nix`).

Para el host `desktop`, sigue los pasos manuales de esta guía. Si quieres usar
`rebuild.sh --host desktop`, funciona una vez hechos los cambios, pero ten en
cuenta que hace `git commit` y `git push` automáticamente.
