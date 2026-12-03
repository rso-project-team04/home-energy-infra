#!/bin/sh
# Ustvari ali posodobi streame za home-energy
set -eu #ob napaki se ustavi

: "${NATS_URL:=nats://nats:4222}"
export NATS_URL

# počakaj, da je NATS dosegljiv (max 2 min)
i=0
until nats account info >/dev/null 2>&1; do
  i=$((i + 1))
  [ "$i" -lt 60 ] || { echo "NATS ni dosegljiv" >&2; exit 1; }
  sleep 2
done

# stream ustvari, če ga ni, sicer ga posodobi.
# Vrste shranjevanja (disk/pomnilnik) NATS ne dovoli spremeniti,
# zato je --storage samo pri ustvarjanju.
# oznaka na vsakem streamu: kdo ga upravlja
OZNAKA="managed-by=home-energy-infra"

stream() {
  ime=$1
  shift
  if nats stream info "$ime" >/dev/null 2>&1; then
    echo "== $ime obstaja, posodabljam"
    nats stream edit "$ime" "$@" --metadata "$OZNAKA" --force
  else
    echo "== $ime ne obstaja, ustvarjam"
    nats stream add "$ime" "$@" --metadata "$OZNAKA" --storage file --defaults
  fi
}

stream TELEMETRY     --subjects 'telemetry.>' --max-age 7d  --max-bytes 512MB --dupe-window 2m
stream DEVICE_EVENTS --subjects 'device.>'    --max-age 30d --max-bytes 128MB --dupe-window 2m
stream DLQ           --subjects 'dlq.>'       --max-age 30d --max-bytes 128MB --dupe-window 2m

nats stream ls
