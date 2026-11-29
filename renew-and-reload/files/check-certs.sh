#!/usr/bin/env bash
# Check what each service actually serves, not what its renewal job says.
#
#   check-certs.sh <endpoints file> [minimum days left]
#
# The endpoints file has one service per line: the address and port to connect
# to, then the name the certificate must be valid for. Blank lines and lines
# starting with # are ignored.
#
#   10.0.1.1:443    router.example.net
#   10.0.1.2:443    node-a.example.net
#
# A service passes when it serves a certificate, the chain is trusted, the name
# matches and the certificate has at least the minimum days left (default 14).
# Needs openssl and GNU date. Exit status is non-zero if any service fails.

set -u

list=${1:?usage: check-certs.sh <endpoints file> [minimum days left]}
min=${2:-14}

now=$(date +%s)
pass=0
fail=0

while read -r addr name _; do
  case "$addr" in ''|'#'*) continue ;; esac

  if [ -z "${name:-}" ]; then
    printf 'FAIL  %s: the line has no name\n' "$addr"; fail=$((fail + 1)); continue
  fi

  out=$(echo | timeout 10 openssl s_client -connect "$addr" -servername "$name" \
          -verify_hostname "$name" 2>/dev/null)
  end=$(printf '%s\n' "$out" | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)

  if [ -z "$end" ]; then
    printf 'FAIL  %-28s %s: no certificate served\n' "$name" "$addr"; fail=$((fail + 1)); continue
  fi

  verify=$(printf '%s\n' "$out" | sed -n 's/^ *Verify return code: //p' | head -n 1)
  days=$(( ( $(date -d "$end" +%s) - now ) / 86400 ))

  if [ "${verify%% *}" != "0" ]; then
    printf 'FAIL  %-28s %s: not trusted for this name (%s)\n' "$name" "$addr" "$verify"
    fail=$((fail + 1))
  elif [ "$days" -lt "$min" ]; then
    printf 'FAIL  %-28s %s: %d days left, minimum is %d\n' "$name" "$addr" "$days" "$min"
    fail=$((fail + 1))
  else
    printf 'PASS  %-28s %s: %d days left\n' "$name" "$addr" "$days"
    pass=$((pass + 1))
  fi
done < "$list"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
