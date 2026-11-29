# so-aguirre · Mi servidor en producción

## 1. Información general y qué es

**Autor:** Julio Alexander Aguirre Villa  
**Servidor:** `srv-aguirre`  
**Sistema operativo:** Ubuntu Server 26.04 (Kernel `7.0.0`, `x86_64`)  
**Usuario administrativo:** `vboxuser`  
**Dirección IP:** `192.168.1.17`  
**Acceso remoto:** SSH, puerto `22` (`ssh vboxuser@192.168.1.17` o alias `ssh srv` con reenvío `127.0.0.1:2222 -> 22`)  
**Zona horaria:** `America/Bogota` (`-05`)

Este servidor implementa una infraestructura Linux endurecida para producción con separación de roles y privilegios mínimos (`sudo`, SGID y ACLs), servicio web de estado gestionado con `systemd` (`estado.service` en puerto `8080`), almacenamiento dinámico LVM con opciones restrictivas, respaldos incrementales automatizados (`respaldo.timer`), contenedor Docker aislado (`estado-c` en `127.0.0.1:8081`), firewall UFW activo y auditoría comparativa con Lynis.
