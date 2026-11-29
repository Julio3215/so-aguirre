#!/usr/bin/env bash
# almacenamiento.sh — volumen de datos para los respaldos, en una VM nueva
# Uso: sudo ./almacenamiento.sh /dev/sdb /dev/sdc
set -euo pipefail

D1=${1:?Falta el primer disco, por ejemplo /dev/sdb}
D2=${2:?Falta el segundo disco, por ejemplo /dev/sdc}

for d in "$D1" "$D2"; do
  if [[ ! -b $d ]]; then
    echo "$d no es un disco"; exit 1
  fi
  if [[ $(lsblk -n -o NAME "$d" | wc -l) -gt 1 || -n $(lsblk -n -o FSTYPE "$d" | tr -d '[:space:]') ]]; then
    echo "$d ya tiene particiones o datos: no se toca"; exit 1
  fi
done

parted "$D1" --script mklabel gpt mkpart datos 1MiB 100% set 1 lvm on
udevadm settle
P1=$(lsblk -n -o PATH "$D1" | sed -n 2p)

pvcreate "$P1"
pvcreate "$D2"
vgcreate datos "$P1" "$D2"
lvcreate -L 3G -n respaldos datos
mkfs.ext4 -L respaldos /dev/datos/respaldos

mkdir -p /srv/respaldos
UUID=$(blkid -s UUID -o value /dev/datos/respaldos)
if ! grep -q "$UUID" /etc/fstab; then
  echo "UUID=$UUID /srv/respaldos ext4 defaults,nodev,nosuid,noexec 0 2" >> /etc/fstab
fi

systemctl daemon-reload
mount -a
findmnt /srv/respaldos
vgs datos
