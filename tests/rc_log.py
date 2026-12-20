# Logs each change of the simulated vehicle's channels 9 and 10, and each override it is sent.
import time
from pymavlink import mavutil

link = mavutil.mavlink_connection("tcp:127.0.0.1:5762", retries=60, autoreconnect=True, source_system=200)
link.wait_heartbeat()
print("heartbeat", flush=True)
link.mav.command_long_send(link.target_system, 1, mavutil.mavlink.MAV_CMD_SET_MESSAGE_INTERVAL, 0, 65, 50000, 0, 0, 0, 0, 0)
last = None
while True:
    message = link.recv_match(type=["RC_CHANNELS", "STATUSTEXT"], blocking=True, timeout=5)
    now = time.strftime("%H:%M:%S") + ".%03d" % (time.time() % 1 * 1000)
    if message is None:
        print(now, "nothing heard", flush=True)
    elif message.get_type() == "STATUSTEXT":
        print(now, message.text, flush=True)
    elif (message.chan9_raw, message.chan10_raw) != last:
        last = (message.chan9_raw, message.chan10_raw)
        print(now, "ch9", last[0], "ch10", last[1], flush=True)
