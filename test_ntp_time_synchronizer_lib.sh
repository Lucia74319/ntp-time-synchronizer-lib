#!/usr/bin/env bash
# Tests for ntp-time-synchronizer-lib.
# Run with: bash test_ntp_time_synchronizer_lib.sh

set -euo pipefail

# Source the library under test.
# shellcheck source=ntp_time_synchronizer_lib.sh
source "$(dirname "$0")/ntp_time_synchronizer_lib.sh"

failures=0

# assert_eq <expected> <actual> <message>
assert_eq() {
  local expected="$1"
  local actual="$2"
  local message="$3"
  if [[ "$expected" == "$actual" ]]; then
    printf 'ok - %s\n' "$message"
  else
    printf 'not ok - %s\n' "$message"
    printf '  expected: %s\n' "$expected"
    printf '  actual:   %s\n' "$actual"
    failures=$((failures + 1))
  fi
}

# --- ntp_to_unix / unix_to_ntp round trip ---
assert_eq "0" "$(ntp_time_synchronizer_lib_ntp_to_unix 2208988800)" "ntp_to_unix epoch"
assert_eq "2208988800" "$(ntp_time_synchronizer_lib_unix_to_ntp 0)" "unix_to_ntp epoch"
assert_eq "1609459200" "$(ntp_time_synchronizer_lib_ntp_to_unix 3818448000)" "ntp_to_unix 2021-01-01"

# --- parse_ntp_response ---
# A minimal 48-byte NTP response with transmit timestamp 0xE0000000 (seconds field).
# 40 bytes of zeros, then 0xE0000000, then 4 bytes of zeros.
zero_packet=$(printf '00%.0s' {1..40})
tx_packet="${zero_packet}E0000000"
zero_tail=$(printf '00%.0s' {1..4})
full_packet="${tx_packet}${zero_tail}"
assert_eq "3758096384" "$(ntp_time_synchronizer_lib_parse_ntp_response "$full_packet")" "parse transmit timestamp"

# 0x prefix and whitespace should be tolerated.
assert_eq "3758096384" "$(ntp_time_synchronizer_lib_parse_ntp_response "0x${full_packet}")" "parse with 0x prefix"
assert_eq "3758096384" "$(ntp_time_synchronizer_lib_parse_ntp_response " ${full_packet} ")" "parse with surrounding whitespace"

# Too-short input must fail with a non-zero status.
if ntp_time_synchronizer_lib_parse_ntp_response "00" >/dev/null 2>&1; then
  printf 'not ok - parse too short should fail\n'
  failures=$((failures + 1))
else
  printf 'ok - parse too short fails\n'
fi

# --- clock_offset ---
assert_eq "0" "$(ntp_time_synchronizer_lib_clock_offset 100 100)" "offset equal clocks"
assert_eq "5" "$(ntp_time_synchronizer_lib_clock_offset 105 100)" "offset local ahead"
assert_eq "-5" "$(ntp_time_synchronizer_lib_clock_offset 95 100)" "offset local behind"

# --- offset_from_ntp ---
# Local clock 100, NTP transmit timestamp 0xE0000000 = 3758096384 NTP seconds.
# Unix equivalent: 3758096384 - 2208988800 = 1549107584.
# Offset: 100 - 1549107584 = -1549107484.
assert_eq "-1549107484" "$(ntp_time_synchronizer_lib_offset_from_ntp 100 "$full_packet")" "offset from ntp response"

# Bad response propagates failure.
if ntp_time_synchronizer_lib_offset_from_ntp 100 "00" >/dev/null 2>&1; then
  printf 'not ok - offset_from_ntp bad response should fail\n'
  failures=$((failures + 1))
else
  printf 'ok - offset_from_ntp bad response fails\n'
fi

if (( failures > 0 )); then
  printf '\n%d test(s) failed\n' "$failures"
  exit 1
fi

printf '\nall tests passed\n'
