# so-aguirre · Mi servidor en producción

## 1. Información general y qué es

**Autor:** Julio Alexander Aguirre Villa  
**Servidor:** `srv-aguirre`  
**Sistema operativo:** Ubuntu Server 26.04 (Kernel `7.0.0`, `x86_64`)  
**Usuario administrativo:** `vboxuser`  
**Dirección IP:** `192.168.1.17`  
**Acceso remoto:** SSH, puerto `22` (`ssh vboxuser@192.168.1.17` o alias `ssh srv` con reenvío `127.0.0.1:2222 -> 22`)  
**Zona horaria:** `America/Bogota` (`-05`)

Este servidor implementa una infraestructura Linux endurecida para producción con separación de roles y privilegios mínimos (`sudo`, SGID y ACLs), servicio web de estado gestionado y aislado con `systemd` (`estado.service` en el puerto `8080`), almacenamiento dinámico mediante LVM con opciones restrictivas, respaldos incrementales automatizados con enlaces duros (`respaldo.timer`), contenedor Docker aislado (`estado-c` en `127.0.0.1:8081`), firewall UFW activo y auditoría comparativa de seguridad con Lynis.

---

## 2. Estructura del repositorio

```text
so-aguirre/
├── README.md
├── scripts/
│   ├── almacenamiento.sh
│   ├── contenedor.sh
│   └── respaldo.sh
├── docs/
│   ├── lynis-linea-base.txt
│   └── lynis-final.txt
└── config/
    ├── 10-endurecimiento.conf
    ├── 99-hardening.conf
    ├── estado.service
    ├── estado.service.d/
    │   └── hardening.conf
    ├── respaldo.service
    ├── respaldo.timer
    ├── respaldos-fstab.txt
    └── sudoers-beto


Reconstruir desde cero
1. Instalación y SSH con llaves: instalación base de Ubuntu Server (srv-aguirre), zona horaria America/Bogota y acceso remoto mediante llave pública para vboxuser.

2. Usuarios, grupos, /srv/proyecto, sudo y SSH: creación de grupos y cuentas, despliegue de config/sudoers-beto en /etc/sudoers.d/beto, permisos 2770 con ACLs en /srv/proyecto y endurecimiento SSH con config/10-endurecimiento.conf.

3. Límite de procesos y kernel: configuración de TasksMax=20 y parámetros del kernel mediante config/99-hardening.conf en /etc/sysctl.d/.

4. Servicio estado, UFW y actualizaciones automáticas: despliegue de config/estado.service y config/estado.service.d/hardening.conf, habilitación del firewall UFW y actualizaciones automáticas de seguridad.

5. Discos, LVM, fstab y respaldos: ejecución de scripts/almacenamiento.sh, montaje persistente con config/respaldos-fstab.txt, instalación de scripts/respaldo.sh y activación de config/respaldo.service y config/respaldo.timer.

6. Docker y scripts/contenedor.sh: instalación de docker.io y creación del contenedor aislado estado-c mediante scripts/contenedor.sh.


Usuario,Grupo adicional,Función
vboxuser,"sudo, docker, adm, entre otros",Administración
carla,auditoria,Auditoría
beto,Ninguno,Usuario estándar
ana,desarrollo,Desarrollo
Se crearon los grupos auditoria y desarrollo para controlar el acceso a los recursos compartidos.

Permisos sudo personalizados
Se configuraron permisos específicos para limitar las operaciones administrativas:

El usuario beto puede ejecutar como root únicamente el reinicio del servicio SSH mediante /usr/bin/systemctl restart ssh (archivo config/sudoers-beto).

Comprobar los permisos:

sudo -l -U beto
sudo visudo -c

Directorios compartidos y ACL
Se configuraron los directorios:

Plaintext
/srv/proyecto
/srv/proyecto/codigo
Ambos utilizan:

Propietario: root.

Grupo: desarrollo.

Permisos: 2770.

Bit SGID para heredar el grupo del directorio.

ACL para permitir que el grupo auditoria consulte los archivos.

La ACL predeterminada de los directorios permite que los archivos y subdirectorios nuevos hereden los permisos correspondientes.

Consultar los permisos:

Bash
ls -ld /srv/proyecto /srv/proyecto/codigo
getfacl -p /srv/proyecto
getfacl -p /srv/proyecto/codigo
Comprobar los grupos y usuarios:

Bash
getent group
id carla
id beto
id ana
Archivos SUID
Se revisaron los archivos que tienen activo el bit SUID:

Bash
sudo find / -xdev -perm -4000 -type f 2>/dev/null
Todos los binarios detectados residen dentro de /usr/bin y /usr/lib (0 binarios fuera de estas rutas estándar). Entre ellos se identificó /usr/libexec/pam-tmpdir/pam-tmpdir-helper, perteneciente al paquete libpam-tmpdir, junto con utilidades estándar del sistema (su, sudo.ws, passwd, chsh, chfn, gpasswd, newgrp, mount, umount, fusermount3, ntfs-3g, dbus-daemon-launch-helper y ssh-keysign).

Este ejecutable utiliza SUID para realizar las operaciones necesarias para crear directorios temporales privados por usuario. Su presencia se documenta como parte de la revisión de seguridad; no se eliminó porque pertenece a un paquete del sistema.

Consideración de seguridad
El usuario administrativo vboxuser pertenece al grupo docker. El acceso al daemon de Docker puede permitir obtener privilegios equivalentes a root sobre el host.

4. Servicio de estado
Se implementó un servidor HTTP con Python, administrado por systemd.

Archivo HTML: /srv/estado/index.html

Puerto: 8080

Unidad: estado.service

Características:

Inicio automático con el sistema.

Reinicio automático ante fallos.

Usuario dinámico sin privilegios administrativos.

Límite de memoria de 100 MB.

Máximo de 20 tareas.

Restricciones del sistema de archivos.

Protección de dispositivos, kernel y espacios de nombres.

Eliminación de capabilities.

Restricciones de llamadas al sistema.

El servicio utiliza DynamicUser=yes, por lo que systemd administra un usuario dinámico (estado) para ejecutarlo sin privilegios administrativos.

Comprobaciones
Consultar el estado:

Bash
sudo systemctl status estado.service
Comprobar el inicio automático:

Bash
systemctl is-enabled estado.service
Consultar la página:

Bash
curl [http://127.0.0.1:8080](http://127.0.0.1:8080)
Consultar los límites:

Bash
systemctl show estado.service \
-p User -p DynamicUser -p MemoryMax -p TasksMax -p Restart
Comprobar la protección de systemd:

Bash
sudo systemd-analyze security estado.service --no-pager
El resultado de exposición de seguridad comprobado fue 2.4, inferior al límite solicitado de 7.

Prueba de recuperación ante fallos
Se comprobó que systemd reinicia el servicio cuando el proceso termina inesperadamente:

Bash
sudo systemctl kill -s KILL estado.service
sleep 6
sudo systemctl status estado.service
curl [http://127.0.0.1:8080](http://127.0.0.1:8080)
Se verificó que el servicio volviera a ejecutarse después de recibir la señal KILL.

5. Almacenamiento LVM
Se configuró LVM para administrar el almacenamiento destinado a los respaldos (scripts/almacenamiento.sh).

Grupo de volúmenes: datos

Volumen lógico: respaldos

Punto de montaje: /srv/respaldos

Tamaño aproximado del volumen lógico: 3.00 GiB

Sistema de archivos: ext4

Configuración física
El grupo de volúmenes datos (9.99 GiB totales) está compuesto por dos volúmenes físicos:

/dev/sdb1: aproximadamente 5 GB.

/dev/sdc: aproximadamente 5 GB.

El volumen lógico respaldos tiene un tamaño de 3.00 GiB, dejando 6.99 GiB libres en VFree.

LVM permite agrupar el espacio de ambos dispositivos, pero esta configuración no constituye una copia redundante ni protege por sí sola frente al fallo de uno de los discos.

Montaje permanente
La configuración de montaje se encuentra en /etc/fstab (config/respaldos-fstab.txt):

Fragmento de código
UUID=0a717241-54a5-4d18-a10a-0b795ac2fdc8 /srv/respaldos ext4 defaults,nodev,nosuid,noexec 0 2
Se utilizan las siguientes opciones:

nodev: impide utilizar archivos de dispositivo en el volumen.

nosuid: evita aplicar privilegios SUID y SGID desde el volumen.

noexec: impide ejecutar directamente programas desde el volumen.

Comprobaciones
Bash
sudo pvs
sudo vgs
sudo lvs
lsblk
df -h /srv/respaldos
findmnt /srv/respaldos
6. Sistema de respaldos automáticos
Se creó un script de respaldo en:

Plaintext
/usr/local/sbin/respaldo.sh
La copia del script incluida en el proyecto se encuentra en:

Plaintext
scripts/respaldo.sh
Ambos archivos se comprobaron y no presentan diferencias.

El script realiza copias de:

/srv/proyecto

/srv/estado

Los respaldos se almacenan en /srv/respaldos, se identifican mediante fecha y hora y se conserva un máximo de siete copias.

Se utiliza rsync con las opciones -aAX, que permiten conservar atributos, permisos, propietarios y ACL. También se utilizan enlaces duros (--link-dest) para aprovechar archivos que no han cambiado entre respaldos.

Administración mediante systemd
La ejecución está administrada por:

respaldo.service: servicio de tipo oneshot.

respaldo.timer: temporizador de ejecución diaria.

La programación está configurada para las 02:00:00 (-05, hora de Colombia).

El servicio requiere que el volumen /srv/respaldos esté montado antes de ejecutar el script (RequiresMountsFor=/srv/respaldos).

Comprobaciones
Consultar el temporizador:

Bash
systemctl list-timers respaldo.timer --all
Consultar el servicio:

Bash
sudo systemctl status respaldo.service
Ejecutar un respaldo manual:

Bash
sudo systemctl start respaldo.service
Consultar los registros:

Bash
sudo journalctl -u respaldo.service -n 20 --no-pager
Consultar los respaldos:

Bash
sudo ls -lah /srv/respaldos
sudo ls -lah /srv/respaldos/ultimo
Prueba de restauración
Se comprobó la recuperación de un archivo real del proyecto:

Plaintext
/srv/proyecto/codigo/prueba.txt
El archivo pertenecía al grupo desarrollo y tenía una ACL que permitía al grupo auditoria leerlo.

Se ejecutó un respaldo manual:

Bash
sudo systemctl start respaldo.service
Se comprobó la existencia de la copia:

Bash
sudo ls -l /srv/respaldos/ultimo/proyecto/codigo/
Posteriormente se apartó el archivo original y se restauró desde el respaldo:

Bash
sudo mv /srv/proyecto/codigo/prueba.txt \
/srv/proyecto/codigo/prueba.perdido

sudo cp -a \
/srv/respaldos/ultimo/proyecto/codigo/prueba.txt \
/srv/proyecto/codigo/prueba.txt
Se verificó el contenido:

Bash
cat /srv/proyecto/codigo/prueba.txt
Se comprobó la propiedad y los permisos:

Bash
ls -l /srv/proyecto/codigo/prueba.txt
getfacl /srv/proyecto/codigo/prueba.txt
La prueba confirmó que el archivo recuperó su contenido, propietario, grupo y ACL.

7. Contenedor Docker aislado
Se implementó el contenedor estado-c utilizando la imagen:

Plaintext
python:3.12-alpine
El script de creación se encuentra en:

Plaintext
scripts/contenedor.sh
Características de seguridad
Usuario nobody (UID 65534).

Todas las capabilities eliminadas mediante --cap-drop ALL.

Sistema de archivos raíz de solo lectura.

Opción no-new-privileges:true.

Límite de memoria de 128 MiB.

Límite de CPU de 0.50.

Máximo de 20 procesos.

Directorio /app montado como solo lectura.

Directorio temporal /tmp con noexec, nosuid y nodev.

Puerto 8081 publicado únicamente en 127.0.0.1.

Crear el contenedor
Bash
bash ~/so-aguirre/scripts/contenedor.sh
El script elimina el contenedor anterior si existe y crea uno nuevo con las restricciones indicadas.

Comprobaciones
Consultar el contenedor:

Bash
sudo docker ps
Consultar el usuario:

Bash
sudo docker exec estado-c id
Consultar la configuración:

Bash
sudo docker inspect estado-c
Comprobar el acceso HTTP:

Bash
curl [http://127.0.0.1:8081](http://127.0.0.1:8081)
Comprobar que el sistema de archivos es de solo lectura:

Bash
sudo docker exec estado-c touch /app/prueba.txt
La operación falla por el montaje de solo lectura.

La configuración del contenedor se verificó mediante docker inspect, comprobando el usuario, las capabilities, la memoria, el sistema de archivos y el puerto publicado.

8. Endurecimiento de seguridad (Hardening)
Se utilizó Lynis para evaluar la seguridad del servidor antes y después de aplicar medidas de endurecimiento.

Cambios realizados
Cambio 1 (DEB-0280 y PKGS-7394): Instalación de libpam-tmpdir (para proporcionar directorios temporales privados por usuario) y apt-show-versions (para auditar versiones y parches de paquetes). Comprobado con sudo lynis audit system --quick, cerrando ambas sugerencias en docs/lynis-final.txt.

Cambio 2 (SSH-7408): Creación de /etc/ssh/sshd_config.d/10-endurecimiento.conf (config/10-endurecimiento.conf) para impedir el acceso directo de root, reducir intentos de autenticación SSH a tres, desactivar el reenvío X11, desactivar el reenvío TCP y del agente SSH, limitar sesiones simultáneas y activar registro detallado (LogLevel VERBOSE). Comprobado con sudo sshd -t, sudo systemctl restart ssh y sudo sshd -T.

Cambio 3 (KRNL-6000): Creación de /etc/sysctl.d/99-hardening.conf (config/99-hardening.conf) para restringir punteros del kernel (kernel.kptr_restrict=2), deshabilitar volcados de memoria de procesos SUID (fs.suid_dumpable=0) y desactivar el envío de redirecciones IPv4 (send_redirects=0), manteniendo ip_forward=1 para Docker. Comprobado con sudo sysctl --system y verificación de estado.service y estado-c.

Estos cambios se aplicaron para reducir la superficie de ataque y limitar los privilegios y accesos innecesarios.

Configuración SSH
Archivo:

Plaintext
/etc/ssh/sshd_config.d/10-endurecimiento.conf
Configuración aplicada:

Ini, TOML
PermitRootLogin no
MaxAuthTries 3
X11Forwarding no
LogLevel VERBOSE
ClientAliveCountMax 2
AllowTcpForwarding no
AllowAgentForwarding no
MaxSessions 2
TCPKeepAlive no
Se deshabilita el inicio directo de sesión como root y se endurecen los límites de sesión y reenvío.

Antes de aplicar cambios se validó la configuración:

Bash
sudo sshd -t
Después se reinició el servicio:

Bash
sudo systemctl restart ssh
Se comprobó la configuración efectiva:

Bash
sudo sshd -T | grep -E '^(permitrootlogin|maxauthtries|x11forwarding|loglevel|allowtcpforwarding|allowagentforwarding)'
Firewall UFW
Se configuró UFW con las siguientes políticas:

Entrada predeterminada: denegada.

Salida predeterminada: permitida.

Aplicación OpenSSH: permitida.

Comprobaciones:

Bash
sudo ufw status numbered
sudo ufw show added
sudo ufw app list
El puerto SSH 22 permanece permitido para administrar el servidor.

El servicio HTTP de estado utiliza el puerto 8080 y el contenedor utiliza el puerto 8081 publicado únicamente en localhost. No se abrieron esos puertos para conexiones externas.

Parámetros de red
Se desactivó el envío de redirecciones IPv4 mediante los parámetros:

Plaintext
net.ipv4.conf.all.send_redirects=0
net.ipv4.conf.default.send_redirects=0
Se conservó ip_forward=1, necesario para el funcionamiento de la red de Docker.

Auditorías Lynis
Los informes se encuentran en:

Plaintext
docs/lynis-linea-base.txt
docs/lynis-final.txt
Resultados:

Auditoría	Índice de hardening
Inicial	59
Final	67
La auditoría final registró:

Índice de hardening: 67.

Pruebas realizadas: 261.

Sugerencias pendientes: 38.

Resultado global: Great, no warnings.

Las sugerencias pendientes representan recomendaciones adicionales de Lynis. No deben confundirse con advertencias de seguridad detectadas en el resultado global.

Repetir una auditoría
Bash
sudo lynis audit system --quick
Consultar el índice registrado:

Bash
sudo grep '^hardening_index=' /var/log/lynis-report.dat
9. Sincronización horaria
Se utiliza Chrony para sincronizar el reloj del servidor mediante NTP.

Comprobaciones:

Bash
timedatectl
chronyc tracking
chronyc sources -v
La sincronización se verificó con:

Plaintext
System clock synchronized: yes
NTP service: active
La zona horaria del servidor está configurada en America/Bogota (-05).

10. Verificación general del servidor
Los siguientes comandos permiten comprobar los principales componentes durante la demostración:

Información del sistema
Bash
hostname
ip addr
uname -r
timedatectl
Usuarios y permisos
Bash
getent group
id carla
id beto
id ana

ls -ld /srv/proyecto /srv/proyecto/codigo
getfacl -p /srv/proyecto
Almacenamiento
Bash
sudo pvs
sudo vgs
sudo lvs
lsblk
df -h
findmnt /srv/respaldos
Servicios y respaldos
Bash
sudo systemctl status estado.service
systemctl list-timers respaldo.timer --all
sudo journalctl -u respaldo.service -n 20 --no-pager
Docker
Bash
sudo docker ps
sudo docker inspect estado-c
curl [http://127.0.0.1:8081](http://127.0.0.1:8081)
Seguridad
Bash
sudo ufw status verbose
sudo sshd -t
sudo systemd-analyze security estado.service --no-pager
sudo lynis audit system --quick
11. Conclusión
El proyecto implementa un servidor Ubuntu con separación de usuarios, permisos restrictivos, grupos y ACL, servicios administrados por systemd, almacenamiento LVM, respaldos automáticos con posibilidad de restauración, aislamiento mediante Docker y medidas de endurecimiento de seguridad.

Las pruebas realizadas permiten comprobar:

La separación de funciones y privilegios entre usuarios.

El funcionamiento de los permisos SGID y las ACL.

El inicio automático y la recuperación del servicio estado.service.

El montaje seguro del volumen de respaldos.

La ejecución automática de respaldos mediante systemd.

La recuperación de archivos conservando contenido, propiedad y ACL.

El aislamiento del contenedor Docker.

La aplicación de medidas de endurecimiento SSH y firewall.

La evaluación de Lynis mostró una mejora del índice de hardening de 59 a 67, con 261 pruebas realizadas y 38 sugerencias pendientes en la auditoría final.

Este documento recoge la configuración, las evidencias y las comprobaciones realizadas en el servidor srv-aguirre.


### Cómo dejarlo idéntico en GitHub y en tu VM
1. Haz clic en el botón **copiar** de la esquina superior derecha del bloque Markdown de arriba.
2. Abre `[https://github.com/Julio3215/so-aguirre/edit/main/README.md](https://github.com/Julio3215/so-aguirre/edit/main/README.md)`, selecciona todo (`Ctrl + A`), pégalo y pulsa **Commit changes...**.
3. En tu terminal SSH (`vboxuser@srv-aguirre:~/so-aguirre$`), ejecuta `git pull origin main` para sincronizar el archivo en tu servidor.
