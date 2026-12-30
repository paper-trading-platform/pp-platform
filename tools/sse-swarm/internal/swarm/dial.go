package swarm

import (
	"net"
	"time"
)

// dialer bounds the TCP connect, so a gateway that does not answer does not hold a ramp slot for ever.
var dialer = &net.Dialer{Timeout: 20 * time.Second, KeepAlive: 30 * time.Second}
