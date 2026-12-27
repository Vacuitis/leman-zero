#!/bin/bash
# usage : meshy.sh <dossier source dans /mnt/project-files/meshy> <nom dans natif/tiers/meshy> <taille texture>
# Part de final_vif.glb (couleurs au réglage « fort » choisi par Nico le 27.12, fabriqué par le fil des modèles avec vif.py),
# réduit les textures et les passe en WebP.
M=/mnt/project-files/meshy; D=/home/user/leman-zero/natif/tiers/meshy
npx --yes @gltf-transform/cli resize "$M/$1/final_vif.glb" /tmp/gt/r_$2.glb --width $3 --height $3 >/dev/null 2>&1 \
 && npx --yes @gltf-transform/cli webp /tmp/gt/r_$2.glb $D/$2.glb --quality 88 >/dev/null 2>&1 || echo "ECHEC $1"
rm -f /tmp/gt/r_$2.glb
