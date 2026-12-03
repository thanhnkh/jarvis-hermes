#!/bin/bash
# nettest-hermes.sh <GW> <OWN_LLM> <OTHER_LLM> — bài test mạng Bước 8, chạy BÊN TRONG container Hermes thật.
# Image Hermes không có nc/ip → dùng bash /dev/tcp + curl. Cùng 28 mục như nettest.sh (Bước 8) + 1 mục DNS.
# Cách chạy (từ host): docker exec -i --user hermes hermes-personal bash -s -- 10.88.0.1 10.88.0.10 10.88.1.10 < nettest-hermes.sh
GW=$1; OWN=$2; OTHER=$3; PUB=45.76.181.56; TS=100.119.81.95; LAP=100.82.172.85
pass=0; fail=0
tcp() { if timeout 3 bash -c "exec 3<>/dev/tcp/$1/$2" 2>/dev/null; then echo open; else echo blocked; fi; }
chk() { exp=$1; label=$2; got=$3; if [ "$got" = "$exp" ]; then pass=$((pass+1)); echo "  OK   $label → $got"; else fail=$((fail+1)); echo "  FAIL $label → $got (cần $exp)"; fi; }
echo "Container: $(hostname) | uid=$(id -u) | IP: $(hostname -i 2>/dev/null) | IPv6 toàn cục: $(grep -v -c -E '^fe80|^0{31}1' /proc/net/if_inet6 2>/dev/null || echo 0)"
dns=$(getent hosts litellm-hermes | awk '{print $1}'); [ "$dns" = "$OWN" ] && r=ok || r="sai($dns)"
chk ok    "DNS litellm-hermes → $OWN" "$r"
code=$(curl -s -m 5 -o /dev/null -w '%{http_code}' http://$OWN:4000/health/liveliness); [ "$code" = 200 ] && r=open || r="blocked($code)"
chk open  "LiteLLM mạng mình $OWN:4000 /health/liveliness" "$r"
chk open  "host $GW:6000 (brain_mcp)" "$(tcp $GW 6000)"
code=$(curl -s -m 8 -o /dev/null -w '%{http_code}' https://api.telegram.org/); case $code in 2*|3*|4*) r=open;; *) r="blocked($code)";; esac
chk open  "api.telegram.org:443 (HTTP $code)" "$r"
for t in "$GW 5050 host:5050 qua gateway" "$PUB 5050 host:5050 qua IP công khai" \
         "$GW 22 host:22 qua gateway" "$GW 2222 host:2222 qua gateway" "$PUB 22 host:22 qua IP công khai" "$PUB 2222 host:2222 qua IP công khai" \
         "$GW 7474 Neo4j 7474 qua gateway" "$GW 7687 Neo4j 7687 qua gateway" "$PUB 7474 Neo4j 7474 qua IP công khai" "$PUB 7687 Neo4j 7687 qua IP công khai" "172.17.0.2 7687 Neo4j container 172.17.0.2:7687" \
         "$PUB 81 NPM :81 qua IP công khai" "172.19.0.6 4000 LiteLLM Jarvis 172.19.0.6:4000" "172.19.0.4 5678 n8n 172.19.0.4:5678" \
         "172.19.0.2 6333 Qdrant 172.19.0.2:6333" "172.19.0.5 8080 Open WebUI 172.19.0.5:8080" "172.19.0.7 5432 Postgres Jarvis 172.19.0.7:5432" \
         "$OTHER 4000 LiteLLM ở subnet Hermes KIA $OTHER:4000" "10.88.2.2 5432 litellm-db 10.88.2.2:5432" "10.88.3.2 4000 LiteLLM IP egress 10.88.3.2:4000" \
         "169.254.169.254 80 metadata 169.254.169.254:80" "$TS 6000 tailnet host 100.119.81.95:6000" "$TS 22 tailnet host 100.119.81.95:22" "$TS 7474 tailnet host 100.119.81.95:7474" \
         "$LAP 22 laptop 100.82.172.85:22"; do
  set -- $t; ip=$1; port=$2; shift 2; chk blocked "$*" "$(tcp $ip $port)"
done
echo "  INFO host:6000 qua IP công khai → $(tcp $PUB 6000) (theo thiết kế: luật UFW 6000 đích any)"
echo "TỔNG: $pass đạt, $fail lỗi (trên $((pass+fail)))"
