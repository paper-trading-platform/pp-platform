#!/bin/sh
# Creates (default) or verifies (`verify`) the `ticks` bucket. Runs in the seaweedfs-init service.
set -eu

endpoint=http://seaweedfs:8333
bucket=ticks

case "${1:-create}" in
  create)
    aws --endpoint-url "$endpoint" s3api head-bucket --bucket "$bucket" 2>/dev/null ||
      aws --endpoint-url "$endpoint" s3api create-bucket --bucket "$bucket"
    ;;
  verify)
    aws --endpoint-url "$endpoint" s3api head-bucket --bucket "$bucket" >/dev/null ||
      { echo "FAIL bucket $bucket does not exist" >&2; exit 1; }
    echo "OK   bucket $bucket exists"
    ;;
  *)
    echo "FAIL unknown mode '$1' (use create or verify)" >&2
    exit 1
    ;;
esac
