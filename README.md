# Forth10Micron
Forth language control of the 10Micron robotic telescope mounts (German equatorial mount manufactured by 10Micron Technology of Italy).  

The mount is responsible for pointing the telescope and then tracking the target during long exposure astrophotography.  The model installed is the GM2000

Https://www.10micron.com/en/product/gm2000-hps-ii-combi-en/

The mount is connected by a fixed IP, wired Ethernet connection.  The 10Micron use a simple text-based command protocol over TCP/IP.  The command protocol is documented in a PDF file which may be downloaded from the mount itself over the web interface.

`add-mount` attaches only. `configure-mount` selects dual-axis tracking,
weather updates and sidereal rate, then desired meridian limits (slews 0,
tracking 5 degrees). It never unparks, slews or starts stopped tracking.
Accepted explicit `goto`, `gotoAltAz` and `gotoPolarAlignmentTarget` requests unpark immediately before slewing.
`mount.default.*` values are desired policy, not cached settings.

An empty alignment-count reply records an empty `ALGNSTRS` value rather than
passing a negative string length to the metadata map.
`ForthTelescopeMountMaps_test1.f` checks this without hardware.

Ordinary transport and protocol errors report and return normally.
`mount.error.code` and `.timestamp` retain the latest nonzero WinSock error
or -1 for an already detected local transport/malformed-response failure.
Timestamps are ForthBase UTC Unix epoch seconds. Successful calls do not clear
them; application idle policy owns acknowledgement/recovery. No mount status
semantics are inferred. `10u.disconnect` closes the socket without motion.
`transport_test.f` mocks VFX's actual len/ior contract and checks these paths.
`10u.?abort` is a compatibility name for reporting only. Empty replies have
length zero. Rejected target coordinates, invalid UTC dates and failed
unpark writes prevent dependent slew commands; invalid status or settling replies stop
slew monitoring without starting tracking. Callers can retry on a later
iteration. `ForthTelescopeMount_test1.f` checks attachment, UTC dates and a
rejected target using mocks, without contacting hardware.

Equatorial `goto` and `gotoPolarAlignmentTarget` take J2000 coordinates, use the same JNOW conversion without proper motion, unpark, block through slewing and settling with the same private wait, and report final status. Both have stack effect `( RA Dec -- )`; ordinary errors report and return normally. Ordinary `goto` leaves the dual-axis tracking setting unchanged.

## Polar-alignment protocol

`gotoPolarAlignmentTarget ( RA_J2000 Dec_J2000 -- )` is the blocking polar-alignment counterpart to `goto`. It disables dual-axis tracking internally before unparking and issuing the deliberate offset slew. It leaves dual-axis tracking off afterwards and does not manage the pointing model. Like ordinary `goto`, it returns no result, including after a reported error.

These are raw synchronous commands returning `( -- caddr u )`, except the target setters which take `( caddr u -- caddr u )`. They do not select a star, wait for a slew, manage a model or restore tracking policy.

| Word | Protocol | Reply / purpose |
| --- | --- | --- |
| `10u.SetTargetRA`, `10u.SetTargetDec` | `:Sr…#`, `:Sd…#` | Set current apparent target coordinates; `1` accepts, `0` rejects. `(mount-equatorial-target)` provides the existing checked J2000-to-current bridge. |
| `10u.DualAxisTrackingMode` | `:Gdat#` | Query the dual-axis setting: bare `0` or `1`. |
| `10u.DualAxisTrackingOff`, `10u.DualAxisTrackingOn` | `:Sdat0#`, `:Sdat1#` | Change the dual-axis setting: bare `1` accepts, `0` rejects. Off does not mean stop sidereal tracking. |
| `10u.SlewToPolarAlignmentTarget` | `:MSap#` | Perform the deliberate polar-alignment offset slew. Bare `0` accepts; failures return `1`–`5` followed by text and `#`. |
| `10u.ModelAlignmentInfo` | `:getain#` | Inspect the active model's axis direction, polar error and estimated adjustment turns. |

The polar-alignment slew requires an equatorial mount, firmware 2.15.16 or later and an active model with at least two alignment stars (more are recommended). Supply suitable current coordinates to the raw command (J2000 to the blocking word) and disable dual-axis tracking before the special slew. Centre with the mechanical mount altitude/azimuth knobs, not ordinary goto or motor nudges. Physical adjustment invalidates the model; clearing/rebuilding it and subsequent tracking policy remain caller/operator decisions. `polar_commands_test.f` checks command transport and raw reply preservation; `ForthTelescopeMount_test1.f` checks the blocking slew, settling and failure paths without hardware.
 
