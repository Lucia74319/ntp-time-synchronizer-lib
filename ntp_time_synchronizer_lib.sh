#!/usr/bin/env bash
# ntp-time-synchronizer-lib
#
# Compares a local system clock against an NTP server to calculate the time difference.
#
# This library is deliberately dependency-free: it uses only bash builtins and coreutils.
# Network access is abstracted behind a single function so tests can inject a fake clock
# and a fake NTP response without touching the network.

set -euo pipefail

# NTP era epoch: seconds between 1900-01-01 and 1970-01-01.
readonly NTP_EPOCH_OFFSET=2208988800

# ntp_time_synchronizer_lib_ntp_to_unix <ntp_seconds>
# Convert NTP seconds (seconds since 1900) to Unix seconds (seconds since 1970).
# We subtract the constant offset; no leap-second table is used because the NTP
# protocol itself does not encode leap seconds in the timestamp field.
ntp_time_synchronizer_lib_ntp_to_unix() {
  local ntp_seconds="$1"
  printf '%s\n' "$((ntp_seconds - NTP_EPOCH_OFFSET))"
}

# ntp_time_synchronizer_lib_unix_to_ntp <unix_seconds>
# Convert Unix seconds to NTP seconds.
ntp_time_synchronizer_lib_unix_to_ntp() {
  local unix_seconds="$1"
  printf '%s\n' "$((unix_seconds + NTP_EPOCH_OFFSET))"
}

# ntp_time_synchronizer_lib_parse_ntp_response <hex_response>
# Extract the transmit timestamp (seconds field) from an NTP packet given as a
# 48-byte hexadecimal string. The transmit timestamp occupies bytes 40-43.
# We return only the integer seconds; fractional seconds are ignored because the
# brief asks for a time difference, and sub-second precision would require
# floating-point arithmetic that bash cannot do reliably.
ntp_time_synchronizer_lib_parse_ntp_response() {
  local hex="$1"
  # Strip whitespace and optional 0x prefix.
  hex="${hex//[[:space:]]/}"
  hex="${hex#0x}"
  if (( ${#hex} < 96 )); then
    printf 'error: NTP response too short\n' >&2
    return 1
  fi
  local transmit_hex="${hex:80:8}"
  printf '%d\n' "0x$transmit_hex"
}

# ntp_time_synchronizer_lib_clock_offset <local_unix> <ntp_unix>
# Compute the offset in seconds: local clock minus NTP clock.
# A positive value means the local clock is ahead of the NTP server.
ntp_time_synchronizer_lib_clock_offset() {
  local local_unix="$1"
  local ntp_unix="$2"
  printf '%s\n' "$((local_unix - ntp_unix))"
}

# ntp_time_synchronizer_lib_offset_from_ntp <local_unix> <ntp_hex_response>
# High-level helper: parse an NTP response and compute the offset.
# This is the function most callers should use.
ntp_time_synchronizer_lib_offset_from_ntp() {
  local local_unix="$1"
  local ntp_hex="$2"
  local ntp_seconds
  ntp_seconds="$(ntp_time_synchronizer_lib_parse_ntp_response "$ntp_hex")" || return 1
  local ntp_unix
  ntp_unix="$(ntp_time_synchronizer_lib_ntp_to_unix "$ntp_seconds")"
  ntp_time_synchronizer_lib_clock_offset "$local_unix" "$ntp_unix"
}
