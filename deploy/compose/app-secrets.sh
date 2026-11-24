#!/bin/sh
# Makes the local secrets auth needs (E0.19), once: the RSA signing key and the first admin. They are written to compose/.env, which is
# gitignored, and only where the name has no value yet; a value that is set is never changed. Nothing secret is printed.
set -eu
umask 077

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
env_file="$here/.env"
trap 'rm -f "$env_file.tmp"' EXIT
[ -f "$env_file" ] || { echo "missing compose/.env; copy compose/.env.example to compose/.env first" >&2; exit 1; }

# the value of NAME in .env, empty if the line is missing or has no value
get() { sed -n "s/^$1=//p" "$env_file" | tail -n 1 | tr -d '\r"'; }
set_value() { # NAME VALUE: replaces an empty `NAME=` line or appends one
  if grep -q "^$1=" "$env_file"; then
    grep -v "^$1=" "$env_file" > "$env_file.tmp"
    printf '%s=%s\n' "$1" "$2" >> "$env_file.tmp"
    mv "$env_file.tmp" "$env_file"
  else
    [ -z "$(tail -c1 "$env_file")" ] || echo >> "$env_file" # a file without a final newline must not get the new line glued on
    printf '%s=%s\n' "$1" "$2" >> "$env_file"
  fi
}

created=""
if [ -z "$(get ADMIN_EMAIL)" ]; then
  set_value ADMIN_EMAIL "admin@example.test"
  created="$created ADMIN_EMAIL"
fi
if [ -z "$(get ADMIN_PASSWORD)" ]; then
  # 24 random bytes in hex: long enough for the service's rules, no shell or env-file special characters
  set_value ADMIN_PASSWORD "$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n')"
  created="$created ADMIN_PASSWORD"
fi
if [ -z "$(get AUTH_JWT_PRIVATE_KEY_PEM)" ]; then
  # the auth image makes the key (`genkey`); it goes into .env as one double-quoted line with \n for the line breaks
  docker image inspect pp/auth:dev >/dev/null 2>&1 || docker build -q -t pp/auth:dev "$here/../../identity-edge/auth" >/dev/null
  raw=$(docker run --rm pp/auth:dev genkey)
  printf '%s\n' "$raw" | grep -q '^-----BEGIN .*PRIVATE KEY-----$' || { echo "the auth image did not make a key" >&2; exit 1; }
  pem=$(printf '%s\n' "$raw" | awk '{printf "%s\\n", $0}')
  set_value AUTH_JWT_PRIVATE_KEY_PEM "\"$pem\""
  created="$created AUTH_JWT_PRIVATE_KEY_PEM"
fi

if [ -n "$created" ]; then
  echo "app-secrets: wrote$created to compose/.env (gitignored); the admin sign-in is ADMIN_EMAIL and ADMIN_PASSWORD there"
else
  echo "app-secrets: compose/.env already has the auth secrets, nothing changed"
fi
