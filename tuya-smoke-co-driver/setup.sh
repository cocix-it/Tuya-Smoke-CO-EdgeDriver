#!/bin/bash
# Crea il driver nella cartella Desktop

DEST="$HOME/Desktop/EdgeDrivers for Tuya by Cocix/tuya-smoke-co"

mkdir -p "$DEST/src"
mkdir -p "$DEST/profiles"

echo "Cartella creata: $DEST"
echo ""
echo "Copia i file manualmente oppure esegui i comandi seguenti:"
echo ""
echo "  cp config.yaml       \"$DEST/\""
echo "  cp fingerprints.yaml \"$DEST/\""
echo "  cp profiles/*.yaml   \"$DEST/profiles/\""
echo "  cp src/init.lua      \"$DEST/src/\""
