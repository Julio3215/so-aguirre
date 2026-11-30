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
