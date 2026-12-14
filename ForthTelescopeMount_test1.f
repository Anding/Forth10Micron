\ Hardware-free attachment, target and blocking slew checks.
\ Both equatorial goto words unpark and wait through slewing and settling.
\ Ordinary goto preserves dual-axis tracking; the polar goto disables it.
\ Neither returns a flag, even after reporting a failed command.
NEED Forth10Micron
NEED simple-tester
' 10u.SetMeridianLimitSlews constant test.slew-command
' 10u.SetMeridianLimitTracking constant test.tracking-command

0 value test.high-precision
0 value test.target-accepted \ Select a rejected or accepted horizon target.
0 value test.slews \ Count accepted simulated slew commands.
0 value test.tracking \ Count explicit tracking starts after horizon slews.
0 value test.unparks
0 value test.policy
0 value test.polar-mode
0 value test.polar-slews
0 value test.equatorial-slews
0 value test.polar-writes
0 value test.polar-polls
0 value test.status-reads
0 value test.dual-changes
false value test.dual-axis
s" " $value test.polar.commands
create test.polar-moving 127 c, '#' c,

: 10u.connect ( -- )
\ Replace the transport connection; no equipment is contacted.
    1 -> 10Micron.socket
;

: (10u.tell) ( caddr u -- sent? )
\ Record unpark and private settling queries without sending anything.
    2dup s" :D#" compare 0= if
        2drop s" D;" $+> test.polar.commands
        test.polar-writes 1+ -> test.polar-writes
        test.polar-mode 8 <> exit
    then
    2dup s" :PO#" compare 0= if
        2drop s" PO;" $+> test.polar.commands
        test.unparks 1+ -> test.unparks
        test.polar-mode 11 <> exit
    then
    2drop -1 -> test.high-precision -1
;

: 10u.ask ( -- caddr u )
\ Simulate a settling interval, malformed/empty replies, then readiness.
\ The D write and read are separate so a failed write cannot poll a reply.
    test.polar-polls 1+ -> test.polar-polls
    test.polar-mode 6 = if s" bad" exit then
    test.polar-mode 7 = if s" " exit then
    test.polar-mode 9 = if s" x#" exit then
    test.polar-polls 1 = if test.polar-moving 2 else s" #" then
;

: ms ( milliseconds -- )
\ Keep simulated blocking slews fast without changing their polling logic.
    drop
;

: 10u.MountModel ( -- caddr u )
\ Supply a terminated model reply for the attachment announcement.
    s" Test#"
;

: 10u.status ( -- caddr u )
\ Supply the tracking status for the attachment announcement.
    s" STATUS;" $+> test.polar.commands
    test.status-reads 1+ -> test.status-reads
    s" 0#"
;

: 10u.utcdatetime ( -- caddr u )
\ Supply a date whose day exceeds 12 to expose month/day transposition.
    s" DATE;" $+> test.polar.commands
    test.polar-mode 3 = if s" bad" exit then
    s" 10/24/26,12:27:23#"
;

: 10u.SetTargetAz ( caddr u -- caddr u )
\ Select target rejection or acceptance without contacting equipment.
    2drop test.target-accepted if s" 1" else s" E#" then ;
: 10u.SetTargetAlt ( caddr u -- caddr u ) 2drop s" 1" ;
: 10u.SetTargetRA ( caddr u -- caddr u )
\ Reject RA in mode two, preserving the ordinary target setter's contract.
    2drop s" RA;" $+> test.polar.commands
    test.polar-mode 2 = if s" 0" else s" 1" then ;
: 10u.SetTargetDec ( caddr u -- caddr u )
\ Reject Dec in mode one, before RA or any dependent slew can run.
    2drop s" DEC;" $+> test.polar.commands
    test.polar-mode 1 = if s" 0" else s" 1" then ;
: 10u.SlewToHorizonTarget ( -- caddr u )
\ Simulate an accepted slew so reporting and wait cleanup can run offline.
    test.slews 1+ -> test.slews s" 0" ;
: test.slew-reply ( -- caddr u )
\ Supply the same acceptance/rejection/missing response for either goto.
    test.polar-mode 4 = if s" 4Parked#" exit then
    test.polar-mode 5 = if s" " exit then
    s" 0" ;
: 10u.SlewToEquatorialTarget ( -- caddr u )
\ Record ordinary equatorial motion separately from the polar request.
    test.slews 1+ -> test.slews
    test.equatorial-slews 1+ -> test.equatorial-slews
    s" MS;" $+> test.polar.commands test.slew-reply ;
: 10u.SlewToPolarAlignmentTarget ( -- caddr u )
\ Supply acceptance, rejection or no reply at the raw special-slew boundary.
    test.polar-slews 1+ -> test.polar-slews
    s" MSap;" $+> test.polar.commands
    test.slew-reply ;
: 10u.StartTracking ( -- )
\ Record tracking policy without issuing a transport command.
    test.tracking 1+ -> test.tracking ;
: 10u.DualAxisTrackingOn ( -- caddr u )
\ Record configuration order and expose any unwanted change by ordinary goto.
    test.dual-changes 1+ -> test.dual-changes true -> test.dual-axis
    1 -> test.policy s" 1" ;
: 10u.DualAxisTrackingOff ( -- caddr u )
\ Record the polar goto's policy before unpark; mode ten rejects the change.
    test.dual-changes 1+ -> test.dual-changes
    s" DUAL-OFF;" $+> test.polar.commands
    test.polar-mode 10 = if s" 0" exit then
    false -> test.dual-axis s" 1" ;
: 10u.WeatherUpdatesOn ( -- caddr u )
\ Record weather policy after dual-axis selection.
    test.policy 10 * 2 + -> test.policy s" 1" ;
: 10u.TrackSiderealRate ( -- )
\ Select the rate, never start stopped tracking.
    test.policy 10 * 3 + -> test.policy ;
: 10u.SetMeridianLimitSlews ( caddr u -- caddr u )
\ Require the zero-degree slew limit.
    s" 00" compare if 1 Tfailures +! then
    test.policy 10 * 4 + -> test.policy s" 1" ;
: 10u.SetMeridianLimitTracking ( caddr u -- caddr u )
\ Require the five-degree tracking limit.
    s" 05" compare if 1 Tfailures +! then
    test.policy 10 * 5 + -> test.policy s" 1" ;

include "%idir%\ForthTelescopeMount.f"

: test.polar-reset ( -- )
\ Reset per-goto observations, retaining the current dual-axis setting and
\ cumulative counters so each command's policy and side effects stay visible.
    0 -> test.polar-mode
    0 -> test.polar-slews 0 -> test.equatorial-slews
    0 -> test.polar-writes 0 -> test.polar-polls
    0 -> test.status-reads 0 -> test.dual-changes
    s" " $-> test.polar.commands
;

: test.goto-failures? { xt | unparks tracking -- flag }
\ Every rejected target, rejected/missing slew and failed settling exchange
\ must return normally with no result, no final-status report and no open
\ progress display. Mode ten applies only to the polar dual-axis command.
    test.unparks to unparks test.tracking to tracking
    12 1 do
        i 10 = xt ['] goto = and 0= if
            test.polar-reset i -> test.polar-mode
            22 30 00 RA 00 00 00 Dec xt execute
            vt.status-active test.status-reads or if false unloop exit then
            i 4 < i 10 >= or if
                test.polar-slews test.equatorial-slews or if false unloop exit then
            then
            i 6 < i 10 >= or if
                test.polar-writes if false unloop exit then
            then
            i 8 = if test.polar-polls if false unloop exit then then
            xt ['] goto = if
                test.dual-changes if false unloop exit then
            else
                test.dual-changes i 4 < if 0 else 1 then <> if false unloop exit then
            then
        then
    loop
    test.unparks unparks 7 + = test.tracking tracking = and
;

Tstart
T{ test.slew-command >body count s" 00" compose-command
   s" :Slms00#" compare }T 0 ==
T{ test.tracking-command >body count s" 05" compose-command
   s" :Slmt05#" compare }T 0 ==
T{ add-mount test.high-precision }T -1 ==
T{ configure-mount test.policy test.unparks test.slews test.tracking }T 12345 0 0 0 ==
T{ mount_utcDate }T 2026 10 24 ~ ==
T{ 123 10 20 gotoAltAz }T 123 ==
T{ test.slews test.tracking test.unparks }T 0 0 0 ==
-1 -> test.target-accepted
T{ 123 45 00 00 Alt 180 00 00 Az gotoAltAz }T 123 ==
T{ test.slews test.tracking test.unparks vt.status-active }T 1 1 1 0 ==
test.polar-reset
false -> test.dual-axis
T{ 123 22 30 00 RA 00 00 00 Dec goto }T 123 ==
T{ test.slews test.tracking test.unparks vt.status-active }T 2 1 2 0 ==
T{ test.dual-changes test.dual-axis test.polar-polls }T 0 false 2 ==
T{ test.polar.commands s" DATE;DEC;RA;PO;MS;D;D;STATUS;" compare }T 0 ==
\ Both commands leave the stack unchanged and use the same settling query.
\ Only the polar command disables dual-axis tracking, before unparking.
test.polar-reset
true -> test.dual-axis
T{ 123 22 30 00 RA 00 00 00 Dec gotoPolarAlignmentTarget }T 123 ==
T{ test.polar-slews test.polar-polls vt.status-active }T 1 2 0 ==
T{ test.polar.commands s" DATE;DEC;RA;DUAL-OFF;PO;MSap;D;D;STATUS;" compare }T 0 ==
T{ test.unparks test.tracking test.dual-changes test.dual-axis }T 3 1 1 false ==
T{ 123 ' goto test.goto-failures? }T 123 true ==
T{ 123 ' gotoPolarAlignmentTarget test.goto-failures? }T 123 true ==
Tend
