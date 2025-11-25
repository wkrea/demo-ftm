#!/usr/bin/env python3
import pymqi

queue_manager = "QM1"
channel = "ACE.SVRCONN"
host = "localhost"
port = "1414"
conn_info = "%s(%s)" % (host, port)
queue_name = "OUT.MX"

qmgr = pymqi.connect(queue_manager, channel, conn_info)
queue = pymqi.Queue(qmgr, queue_name)
gmo = pymqi.GMO()
gmo.Options = pymqi.CMQC.MQGMO_WAIT | pymqi.CMQC.MQGMO_FAIL_IF_QUIESCING
gmo.WaitInterval = 5000

try:
    msg = queue.get(None, gmo)
    print("Mensaje recibido:")
    print(msg.decode('utf-8'))
except Exception as e:
    print("No hay mensaje o error:", str(e))
finally:
    queue.close()
    qmgr.disconnect()
