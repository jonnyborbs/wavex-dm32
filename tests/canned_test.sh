#!/bin/sh
# Your canned APRS messages (GitHub #280) in the APRS app (needs build/sim): P1 / P2 under Messages. "aprscomp" prints the
# message being written, "to:text". SIM_CANNED: the sector as the PC writes it.
sim=${SIM:-build/sim}; fails=0; n=0
tmp=$(mktemp -d); trap 'rm -r "$tmp"' EXIT
python3 - "$tmp/c.bin" <<'PY'
import sys
l = [('OTA', 'CQ'), ('EMAIL-2', 'me@example.com hi'), ('', 'QRT, 73'), ('', ' QTH '), ('', 'x' * 67)]
b = bytearray(b'\xFF' * 4096); b[0:16] = b'WXQT' + bytes([len(l), 1, 80]) + bytes(9)
for i, (to, t) in enumerate(l): b[16 + 80 * i:96 + 80 * i] = to.encode().ljust(10, b'\0') + t.encode().ljust(70, b'\0')
open(sys.argv[1], 'wb').write(b)
PY
M="quiet mycall open:207 t:300 1 t:200"		# APRS, Messages
run() { SIM_FLASH=/nonexistent SIM_CANNED="$C" "$sim" "$M $1" "$tmp/s" | tr -d '\n'; }
check() { n=$((n+1)); if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1"; echo "  got  $2"; echo "  want $3"; fails=$((fails+1)); fi; }
C=/nonexistent
check "no list: WaveX's own, P2 forwards, P1 back" "$(run "p2 aprscomp p2 aprscomp p1 aprscomp p1 aprscomp")" ":QSL|:73|:QSL|:ALL GOOD|"
check "P1 first: the last one" "$(run "p1 aprscomp")" ":ALL GOOD|"
C="$tmp/c.bin"
check "yours: the recipient is filled in with the text" "$(run "p2 aprscomp p2 aprscomp")" "OTA:CQ|EMAIL-2:me@example.com hi|"
check "one without a recipient after one with: not to the last one's" "$(run "p2 p2 p2 aprscomp")" ":QRT, 73|"
TO="* 2 ok"					# the recipient typed: A
check "who was chosen before comes back" "$(run "$TO p2 aprscomp p2 p2 aprscomp")" "OTA:CQ|A:QRT, 73|"
check "a recipient typed after a canned one stays" "$(run "p2 p2 * # # # # # # # 2 ok p2 aprscomp")" "A:QRT, 73|"
check "round the end, and the longest" "$(run "p1 aprscomp p2 aprscomp")" ":$(printf 'x%.0s' $(seq 67))|OTA:CQ|"
check "it can be changed before sending" "$(run "p2 p2 p2 # # 2 aprscomp")" ":QRT, A|"
check "spaces at its start and end are kept, typing goes on after them" "$(run "p1 p1 aprscomp 2 aprscomp")" ": QTH |: QTH A|"
# * pressed: who to write to; held 0.8 s: a position beacon (one FM transmission), what is typed stays
check "* held: one beacon, still in Messages with the text" "$(run "gps p2 fmtx hold:* t:300 fmtx aprscomp t:6000 2 aprscomp")" "0|1|OTA:CQ|OTA:CQA|"
check "* pressed: the recipient, no beacon" "$(run "gps p2 tap:* t:200 # # # 2 ok fmtx aprscomp")" "0|A:CQ|"
check "* held without a GPS fix: nothing sent" "$(run "p2 hold:* t:300 fmtx aprscomp")" "0|OTA:CQ|"
check "* held twice: two" "$(run "gps hold:* t:6000 hold:* t:300 fmtx")" "2|"
O="p2 # # 2 ok t:300"				# a message (A) sent to OTA
check "a beacon sent is in the list" "$(run "gps $O hold:* t:6000 aprslist")" "A,@|"
check "one that couldn't go isn't" "$(run "$O hold:* t:6000 aprslist")" "A|"
check "the last three are kept, the message stays" "$(run "gps $O hold:* t:6000 hold:* t:6000 hold:* t:6000 hold:* t:6000 aprslist")" "A,@,@,@|"
check "Up / Down (who to) pass over a beacon" "$(run "gps $O hold:* t:6000 tap:* t:100 # # # ok down aprscomp")" "OTA:|"
echo "canned_test: $n checks, $fails failed"; exit $((fails > 0))
