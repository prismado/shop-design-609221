#!/bin/bash

# -- Backup von lokalen Upload-Dateien zu S3-Speicher

MC="minio-client"

UPLOAD_DIR="/var/www/apps/www-new.auctionline.ch/html/upload"
TARGET="s3-algo/backup-ssg/auctionline/upload/"
# TARGET="local/backup-ssg/auctionline/upload/"

# Beispiele:
# 14.07.2026, 09:xx Uhr → 607140
# 14.07.2026, 15:xx Uhr → 607141
# 14.07.2026, 22:xx Uhr → 607142
DATE_PART="$(date +%Y%m%d)"
HOUR="$(date +%H)"
PREFIX="${DATE_PART:3}${HOUR:0:1}"

cd "$UPLOAD_DIR" || exit 1

shopt -s nullglob

files=(dhl_"${PREFIX}"*.pdf)

if ((${#files[@]} == 0)); then
    echo "Keine Dateien für das Muster dhl_${PREFIX}*.pdf gefunden."
    exit 0
fi

printf '%s\n' "${files[@]}"

"$MC" cp "${files[@]}" "$TARGET"


# -----------------------------------------------------------------------
files=(dn_*_"${PREFIX}".pdf)

if ((${#files[@]} == 0)); then
    echo "Keine Dateien für das Muster dn_*_${PREFIX}.pdf gefunden."
    exit 0
fi

printf '%s\n' "${files[@]}"

"$MC" cp "${files[@]}" "$TARGET"
