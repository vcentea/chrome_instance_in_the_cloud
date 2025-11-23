#!/bin/bash
#
# Remote Chrome tunnel launcher for Mac/Linux
# - Starts SSH tunnel in background
# - Waits until the local tunnel port is reachable before opening the browser
# - Uses a per-user known_hosts file cleared each run (redeploy-safe)

# --------- EDIT THESE LINES ---------
SERVER_IP="YOUR_SERVER_IP"
SSH_USER="chrome"
LOCAL_PORT=6901
WAIT_SECONDS=10
# ------------------------------------

REMOTE_PORT=$LOCAL_PORT
KNOWN_HOSTS="$HOME/.kasm_known_hosts"

# Detect OS for browser opening
if [[ "$OSTYPE" == "darwin"* ]]; then
    OPEN_CMD="open"
elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    OPEN_CMD="xdg-open"
else
    echo "Unsupported OS: $OSTYPE"
    exit 1
fi

# Clear known_hosts so host-key changes on redeploy never block you
rm -f "$KNOWN_HOSTS" 2>/dev/null

# Start SSH tunnel in background
echo "Starting SSH tunnel..."
ssh -N -T \
  -L ${LOCAL_PORT}:127.0.0.1:${REMOTE_PORT} \
  -o "UserKnownHostsFile=$KNOWN_HOSTS" \
  -o StrictHostKeyChecking=accept-new \
  -o ExitOnForwardFailure=yes \
  -o ServerAliveInterval=60 \
  -o ServerAliveCountMax=3 \
  ${SSH_USER}@${SERVER_IP} &

SSH_PID=$!

# Wait until tunnel is reachable (or timeout)
echo "Waiting for tunnel on 127.0.0.1:${LOCAL_PORT} (timeout ${WAIT_SECONDS}s)..."
elapsed=0
while [ $elapsed -lt $WAIT_SECONDS ]; do
    # Check if port is open using nc (netcat) or timeout command
    if command -v nc >/dev/null 2>&1; then
        if nc -z 127.0.0.1 $LOCAL_PORT 2>/dev/null; then
            echo "Tunnel is up. Launching browser..."
            $OPEN_CMD "https://localhost:${LOCAL_PORT}/"
            wait $SSH_PID
            exit 0
        fi
    elif command -v timeout >/dev/null 2>&1; then
        if timeout 0.5 bash -c "echo > /dev/tcp/127.0.0.1/$LOCAL_PORT" 2>/dev/null; then
            echo "Tunnel is up. Launching browser..."
            $OPEN_CMD "https://localhost:${LOCAL_PORT}/"
            wait $SSH_PID
            exit 0
        fi
    else
        # Fallback: just wait a bit and try to open browser
        sleep 2
        echo "Tunnel should be ready. Launching browser..."
        $OPEN_CMD "https://localhost:${LOCAL_PORT}/"
        wait $SSH_PID
        exit 0
    fi
    
    sleep 1
    elapsed=$((elapsed + 1))
done

# Timeout reached
echo ""
echo "[ERROR] Tunnel didn't open within ${WAIT_SECONDS} seconds."
echo "- Make sure SSH tunnel is running (PID: $SSH_PID)"
echo "- Check that you entered the password correctly"
echo "- If SSH closed with an error, run this script again"
kill $SSH_PID 2>/dev/null
exit 1

