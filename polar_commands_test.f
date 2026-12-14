\ Offline checks of the real command-defining words and protocol table.
\ Replace socket I/O before loading the SDK and command bindings; the real
\ send/receive and defining words execute without any network operations.
include "%idir%\..\ForthBase\libraries\libraries.f"
NEED ForthBase
NEED network
NEED simple-tester

s" " $value polar.command.sent
s" 0" $value polar.command.reply
true value polar.command.send-ok
0 value polar.command.reads
create polar.command.busy 127 c, '#' c,

: writesock { caddr length socket -- sent ior }
\ Capture the protocol string; a simulated failed write must prevent receive.
    caddr length $-> polar.command.sent
    polar.command.send-ok if length 0 else -1 10054 then
;

: pollsock ( socket -- count )
\ Supply immediate simulated response readiness without calling WinSock.
    drop 1
;

: readsock { caddr capacity socket -- length ior }
\ Return raw reply bytes through the real SDK's shared response buffer.
    polar.command.reads 1+ -> polar.command.reads
    polar.command.reply caddr swap move
    polar.command.reply nip 0
;

: ms ( milliseconds -- )
\ Eliminate the SDK's transport polling delay in this offline rehearsal.
    drop
;

NEED Forth10Micron
42 -> 10Micron.socket \ Nonzero simulated handle, never passed to real socket I/O.

PLAIN-PRESENTATION
Tstart
\ A bare success byte must not acquire a terminator or be parsed as a boolean.
T{ 10u.SlewToPolarAlignmentTarget s" 0" compare }T 0 ==
T{ polar.command.sent s" :MSap#" compare }T 0 ==
s" 4Parked#" $-> polar.command.reply
T{ 10u.SlewToPolarAlignmentTarget s" 4Parked#" compare }T 0 ==
polar.command.busy 2 $-> polar.command.reply
T{ 10u.SlewProgress polar.command.busy 2 compare }T 0 ==
T{ polar.command.sent s" :D#" compare }T 0 ==
s" #" $-> polar.command.reply
T{ 10u.SlewProgress s" #" compare }T 0 ==
\ Reuse the existing dual-axis commands, rather than inventing a second API.
s" 1" $-> polar.command.reply
T{ 10u.DualAxisTrackingOff s" 1" compare }T 0 ==
T{ polar.command.sent s" :Sdat0#" compare }T 0 ==
T{ 10u.DualAxisTrackingOn s" 1" compare }T 0 ==
T{ polar.command.sent s" :Sdat1#" compare }T 0 ==
s" 0" $-> polar.command.reply
T{ 10u.DualAxisTrackingMode s" 0" compare }T 0 ==
T{ polar.command.sent s" :Gdat#" compare }T 0 ==
\ These existing setters share the same protocol machinery used by MSap.
s" 1" $-> polar.command.reply
T{ s" 06:00:00" 10u.SetTargetRA s" 1" compare }T 0 ==
T{ polar.command.sent s" :Sr06:00:00#" compare }T 0 ==
T{ s" -20*00:00" 10u.SetTargetDec s" 1" compare }T 0 ==
T{ polar.command.sent s" :Sd-20*00:00#" compare }T 0 ==
\ A failed send must not attempt a receive; missing replies remain empty.
false -> polar.command.send-ok
0 -> polar.command.reads
T{ 10u.SlewToPolarAlignmentTarget nip polar.command.reads }T 0 0 ==
true -> polar.command.send-ok
s" " $-> polar.command.reply
T{ 10u.SlewProgress nip }T 0 ==
AUTO-PRESENTATION
Tend
