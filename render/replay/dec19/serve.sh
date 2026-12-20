#!/bin/bash
# serve.sh <sha> <port>: start the portfolio built at <sha> (in $REPLAY_ROOT/<sha>, after `npm run build`) with
# the same throwaway setup as the portfolio's gate e2e: the sample studies in a temp store, a test password that
# only works outside Vercel, no network for Vimeo. For a throwaway machine, never the owner's own Mac.
# Stop it by its pid when done.
set -e
sha=$1; port=$2; d=${REPLAY_ROOT:-$HOME/replay}/$sha; root=${TMPDIR:-/tmp}/reach-replay-store-$sha
rm -rf $root; mkdir -p $root/content $root/media $root/drafts $root/dmedia
cp $d/content/case-studies/sample-*.json $root/content/
cd $d
PORT=$port EDIT_TEST_PASSWORD=probe-pass EDIT_SESSION_SECRET=probe-secret-0123456789abcdef-0123456789 EDIT_PASSWORD_HASH= VERCEL_ENV= STORE=fs \
STORE_FS_DRAFTS_DIR=$root/drafts STORE_FS_MEDIA_DIR=$root/dmedia STORE_FS_PUBLISHED_DIR=$root/content STORE_FS_PUBLIC_MEDIA_DIR=$root/media VIMEO_OEMBED_FAKE=1 \
nohup npx next start -p $port > ${TMPDIR:-/tmp}/reach-replay-serve-$sha.log 2>&1 &
echo started $sha on $port
