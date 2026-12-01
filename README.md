# ntp-time-synchronizer-lib

A dependency-free shell library that compares a local system clock against an NTP server to calculate the time difference.

## Usage

```bash
source ntp_time_synchronizer_lib.sh

# Suppose you have a 48-byte NTP response as a hex string.
# The transmit timestamp is at bytes 40-43.
response="00000000000000000000000000000000000000000000000000000000000000000000000000000000E000000000000000"

local_unix=$(date +%s)
offset=$(ntp_time_synchronizer_lib_offset_from_ntp "$local_unix" "$response")
echo "Local clock offset: ${offset}s"
```

The exported functions are:

- `ntp_time_synchronizer_lib_ntp_to_unix <ntp_seconds>` — convert NTP seconds to Unix seconds.
- `ntp_time_synchronizer_lib_unix_to_ntp <unix_seconds>` — convert Unix seconds to NTP seconds.
- `ntp_time_synchronizer_lib_parse_ntp_response <hex_response>` — extract the transmit timestamp seconds from a 48-byte hex NTP packet.
- `ntp_time_synchronizer_lib_clock_offset <local_unix> <ntp_unix>` — offset = local minus NTP.
- `ntp_time_synchronizer_lib_offset_from_ntp <local_unix> <ntp_hex_response>` — parse and compute offset in one step.

## Why this exists

Fetching NTP time usually means pulling in a client library or shelling out to `ntpdate`. Both add dependencies that may not exist in a minimal container. This library keeps the arithmetic and packet parsing in pure bash so it can run anywhere bash and coreutils are present. The trade-off is that it does not perform network I/O itself: the caller supplies the NTP response bytes. That keeps the library testable and deterministic, and lets the caller choose how to fetch the packet.

## Edge cases

- Only the integer seconds field of the transmit timestamp is used. Fractional seconds are ignored, so offsets are accurate to one second. Sub-second precision would require floating-point arithmetic that bash does not provide portably.
- The NTP epoch offset is fixed at 2208988800 seconds. Leap seconds are not modelled, matching the NTP protocol's own timestamp representation.
- `ntp_time_synchronizer_lib_parse_ntp_response` rejects input shorter than 48 bytes (96 hex characters) with a non-zero exit status and a message on stderr.
- A positive offset means the local clock is ahead of the NTP server.
