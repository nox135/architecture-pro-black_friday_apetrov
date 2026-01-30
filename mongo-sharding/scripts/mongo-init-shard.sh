#!/bin/bash

###
# Инициализируем бд
###

set -euo pipefail

wait_for_mongos() {
	local max_wait=${1:-60}
	local i=0
	while [ $i -lt "$max_wait" ]; do
			# try compose first, then fallback to docker ps by name (handles different compose invocation modes)
			CID=$(docker compose ps -q mongos 2>/dev/null || true)
			if [ -z "$CID" ]; then
				CID=$(docker ps -q -f name=mongos 2>/dev/null || true)
			fi
		if [ -n "$CID" ]; then
			RUNNING=$(docker inspect -f '{{.State.Running}}' "$CID" 2>/dev/null || echo false)
			if [ "$RUNNING" = "true" ]; then
				echo "mongos is running (container $CID)"
				return 0
			fi
			STATUS=$(docker inspect -f '{{.State.Status}}' "$CID" 2>/dev/null || echo unknown)
			echo "mongos container exists but not running (status=$STATUS). waiting... ($i/$max_wait)"
		else
			echo "mongos container not found yet. waiting... ($i/$max_wait)"
		fi
		i=$((i+1))
		sleep 1
	done
	echo "timeout waiting for mongos after ${max_wait}s" >&2
	return 1
}

# Wait up to 60s for mongos to be running in this compose project
wait_for_mongos 60

# determine container id (prefer compose, fallback to docker ps)
CID=$(docker compose ps -q mongos 2>/dev/null || true)
if [ -z "$CID" ]; then
	CID=$(docker ps -q -f name=mongos 2>/dev/null || true)
fi
if [ -z "$CID" ]; then
	echo "cannot determine mongos container id" >&2
	exit 1
fi

docker exec -i "$CID" mongosh <<'EOF'
use somedb
for(var i = 0; i < 1000; i++) db.helloDoc.insertOne({age:i, name:"ly"+i})
EOF


docker exec -i "$CID" mongosh <<'EOF'
use somedb
db.helloDoc.countDocuments()
EOF