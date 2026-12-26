# The 122.88 MHz Debian image is built by scripts/debian.sh, which already
# deploys all *_122_88 projects. scripts/debian-122_88.sh has been retired;
# this helper is kept for compatibility and delegates to build-debian.sh.

exec bash "$(dirname "$0")/build-debian.sh" "$@"
