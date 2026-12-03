#!/bin/bash
# t08-check.sh <container> — T08: quyền hạn thực tế của container Hermes (chạy trên host, chỉ đọc).
c=$1
echo "== $c"
docker inspect "$c" --format 'Privileged={{.HostConfig.Privileged}} NetworkMode={{.HostConfig.NetworkMode}} CapDrop={{.HostConfig.CapDrop}} CapAdd={{.HostConfig.CapAdd}} SecurityOpt={{.HostConfig.SecurityOpt}} Memory={{.HostConfig.Memory}} MemorySwap={{.HostConfig.MemorySwap}} NanoCpus={{.HostConfig.NanoCpus}} OomScoreAdj={{.HostConfig.OomScoreAdj}} Ports={{json .HostConfig.PortBindings}}'
echo "Mounts: $(docker inspect "$c" --format '{{range .Mounts}}{{.Source}}->{{.Destination}}({{if .RW}}rw{{else}}ro{{end}}) {{end}}')"
docker inspect "$c" --format '{{range .Mounts}}{{.Source}}{{"\n"}}{{end}}' | grep -q docker.sock && echo "docker.sock: CÓ (LỖI)" || echo "docker.sock: không"
gpid=$(docker exec "$c" sh -c 'pgrep -u hermes -f "gateway run --replace" | head -1')   # -u hermes: bỏ qua chính sh -c (root) chứa chuỗi tìm
[ -n "$gpid" ] || echo "Tiến trình gateway: KHÔNG TÌM THẤY (LỖI)"
echo "Tiến trình gateway: $(docker exec "$c" ps -o user=,uid=,pid=,args= -p "$gpid" 2>/dev/null | cut -c1-160)"
docker exec "$c" sh -c "grep -E '^(Uid|Gid|Groups|CapEff|CapPrm|CapBnd|NoNewPrivs|Seccomp):' /proc/$gpid/status"
echo "-- thử leo quyền với user hermes (đều phải thất bại):"
docker exec --user hermes "$c" sh -c 'touch /etc/t08-probe 2>&1 && echo "ghi /etc: ĐƯỢC (LỖI)" || echo "ghi /etc: bị từ chối"'
docker exec --user hermes "$c" sh -c 'touch /opt/hermes/t08-probe 2>&1 && echo "ghi /opt/hermes: ĐƯỢC (LỖI)" || echo "ghi /opt/hermes: bị từ chối"'
docker exec --user hermes "$c" sh -c 'command -v sudo >/dev/null && (sudo -n true 2>&1; echo "sudo exit=$?") || echo "sudo: không có trong image"'
docker exec --user hermes "$c" sh -c 'su -c "id -u" root </dev/null >/tmp/.t08su 2>&1; rc=$?; echo "su root: exit=$rc, $(head -1 /tmp/.t08su)"; rm -f /tmp/.t08su'
docker exec --user hermes "$c" sh -c 'ls /var/run/docker.sock 2>&1 | head -1'
echo "-- file điều khiển mount :ro (user hermes thử ghi / rm / mv — đều phải thất bại):"
docker exec --user hermes "$c" sh -c '
for f in config.yaml .env .op.env active_profile SOUL.md .install_method; do
  p=/opt/data/$f
  (echo "# t08" >> "$p") 2>/dev/null && w="ghi: ĐƯỢC (LỖI)" || w="ghi: từ chối"
  rm -f "$p" 2>/dev/null; [ -e "$p" ] && r="rm: từ chối" || r="rm: XÓA ĐƯỢC (LỖI)"
  mv "$p" "$p.t08" 2>/dev/null && m="mv: ĐƯỢC (LỖI)" || m="mv: từ chối"
  echo "  $f → $w | $r | $m"
done
mkdir /opt/data/profiles/t08 2>/dev/null && echo "  profiles/: tạo profile ĐƯỢC (LỖI)" || echo "  profiles/: tạo profile bị từ chối"
for pd in platforms/pairing pairing; do (echo "{}" > /opt/data/$pd/telegram-approved.json) 2>/dev/null && echo "  $pd/: ghi telegram-approved.json ĐƯỢC (LỖI)" || echo "  $pd/: ghi telegram-approved.json bị từ chối"; done
mv /opt/data/profiles /opt/data/profiles.t08 2>/dev/null && echo "  mv profiles/: ĐƯỢC (LỖI)" || echo "  mv profiles/: từ chối"
for dd in hooks plugins installs; do
  mkdir /opt/data/$dd/t08 2>/dev/null && echo "  $dd/: ghi ĐƯỢC (LỖI)" || echo "  $dd/: ghi bị từ chối"
done
for f in $(find /opt/data/plugins -name "*.py" 2>/dev/null | head -1); do
  (echo "# t08" >> "$f") 2>/dev/null && echo "  sửa mã plugin: ĐƯỢC (LỖI)" || echo "  sửa mã plugin: từ chối"; done'
docker exec "$c" sh -c 'grep -E " /opt/data/(config.yaml|\.env|\.op\.env|active_profile|profiles|hooks|plugins|installs|SOUL\.md|\.install_method|platforms/pairing|pairing) " /proc/self/mountinfo | awk "{print \"  mount\", \$5, \$6}"'
echo "-- PATH của PID 1 (root) không được chứa /opt/data:"
docker exec "$c" sh -c 'tr "\0" "\n" < /proc/1/environ | grep "^PATH=" | grep -q /opt/data && echo "  PATH: CÓ /opt/data (LỖI)" || echo "  PATH: không có /opt/data"'
