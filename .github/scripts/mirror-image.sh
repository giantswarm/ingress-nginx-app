#!/usr/bin/env bash
#
# Mirrors ${SOURCE_IMAGE}:${TAG} to ${DEST_IMAGE}:${TAG} using crane. The
# destination tag follows the source: Chainguard rebuilds images under the same
# tag, so when the destination holds a different digest it is overwritten.
# Consumers that need an exact image pin it by digest.
#
# Expects the following environment variables and an authenticated crane
# (source and destination logins performed by the calling workflow):
#   SOURCE_IMAGE - source repository, without tag
#   DEST_IMAGE   - destination repository, without tag
#   TAG          - tag to mirror
#
# Writes to ${GITHUB_OUTPUT}:
#   result          - `copied` (new tag), `updated` (tag moved) or `exists`
#   digest          - digest the destination tag points to afterwards
#   previous_digest - digest the destination tag pointed to before an update
set -euo pipefail

: "${SOURCE_IMAGE:?SOURCE_IMAGE must be set}"
: "${DEST_IMAGE:?DEST_IMAGE must be set}"
: "${TAG:?TAG must be set}"

src="${SOURCE_IMAGE}:${TAG}"
dst="${DEST_IMAGE}:${TAG}"

src_digest="$(crane digest "${src}")"
echo "Source ${src} -> ${src_digest}"
echo "digest=${src_digest}" >> "${GITHUB_OUTPUT}"

if dst_digest="$(crane digest "${dst}" 2>/dev/null)"; then
  echo "Destination ${dst} -> ${dst_digest}"
  if [ "${src_digest}" = "${dst_digest}" ]; then
    echo "Destination already holds this image, nothing to do."
    echo "- \`${dst}\` already mirrored @ \`${dst_digest}\`" >> "${GITHUB_STEP_SUMMARY}"
    echo "result=exists" >> "${GITHUB_OUTPUT}"
    exit 0
  fi
  result="updated"
  echo "previous_digest=${dst_digest}" >> "${GITHUB_OUTPUT}"
else
  result="copied"
fi

echo "Copying ${src} -> ${dst}"
crane copy "${src}" "${dst}"

if [ "${result}" = "updated" ]; then
  echo "- Updated \`${dst}\` from \`${dst_digest}\` to \`${src_digest}\`" >> "${GITHUB_STEP_SUMMARY}"
else
  echo "- Mirrored \`${src}\` -> \`${dst}\` @ \`${src_digest}\`" >> "${GITHUB_STEP_SUMMARY}"
fi
echo "result=${result}" >> "${GITHUB_OUTPUT}"
