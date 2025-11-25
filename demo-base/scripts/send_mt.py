#!/usr/bin/env python3
import sys
try:
    import pymqi
except Exception:
    print('pymqi not installed; pip install pymqi')
    raise

queue_manager = "QM1"
channel = "ACE.SVRCONN"
host = "localhost"
port = "1414"
conn_info = "%s(%s)" % (host, port)
queue_name = "IN.MT"

message = None
if len(sys.argv) > 1:
    with open(sys.argv[1], 'r') as f:
        message = f.read()
else:
    message = """{1:F01BANKBEBBAXXX0000000000}{2:I103BANKDEFFXXXXN}{4:
:20:REF-103-0001
:32A:230101EUR1000,00
:50A:/12345678
:59:/ES1234567890123456789012
:71A:SHA
-}"""

qmgr = pymqi.connect(queue_manager, channel, conn_info)
queue = pymqi.Queue(qmgr, queue_name)
put_opts = pymqi.PMO()
queue.put(message, put_opts)
print("Mensaje enviado a", queue_name)
queue.close()
qmgr.disconnect()
