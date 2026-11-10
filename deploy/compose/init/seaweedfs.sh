#!/bin/sh
set -eu

config_dir=/tmp/seaweedfs
mkdir -p "$config_dir"
cat > "$config_dir/s3.json" <<EOF
{"identities":[{"name":"local-admin","credentials":[{"accessKey":"${S3_ACCESS_KEY}","secretKey":"${S3_SECRET_KEY}"}],"actions":["Admin","Read","Write","List","Tagging"]}]}
EOF

exec weed server -s3 -s3.port=8333 -s3.config="$config_dir/s3.json" -dir=/data
