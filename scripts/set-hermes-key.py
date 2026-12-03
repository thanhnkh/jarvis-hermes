#!/usr/bin/python3 -I
"""set-hermes-key.py test|own — ghi LITELLM_HERMES_KEY vào /opt/jarvis-hermes/{personal,work}/env
(mount :ro vào /opt/data/.env của container).

  test : cả hai container dùng key hermes-test (Pha 0: mọi chi phí nằm trong trần Test).
  own  : personal dùng key hermes-personal, work dùng key hermes-work (TRƯỚC Pha 1).

Nguồn: /opt/jarvis-hermes/litellm/virtual-keys.env (root 600). Không in giá trị key ra màn hình,
argv hay log; chỉ in tên key nguồn, độ dài và 8 ký tự đầu SHA-256 để đối chiếu.
Ghi nguyên tử (file tạm cùng thư mục → rename), giữ nguyên chủ và quyền của file cũ (root:10000 640);
các dòng khác giữ nguyên. Container phải restart mới nạp key mới.
"""
import hashlib
import os
import sys
import tempfile

SRC = "/opt/jarvis-hermes/litellm/virtual-keys.env"
TARGETS = {"personal": "/opt/jarvis-hermes/personal/env",
           "work": "/opt/jarvis-hermes/work/env"}
MAP = {"test": {"personal": "LITELLM_KEY_TEST", "work": "LITELLM_KEY_TEST"},
       "own": {"personal": "LITELLM_KEY_PERSONAL", "work": "LITELLM_KEY_WORK"}}
VAR = "LITELLM_HERMES_KEY"
NOTE = {"test": "# LITELLM_HERMES_KEY = key hermes-test (Pha 0). ĐỔI sang key riêng trước Pha 1: set-hermes-key.py own",
        "own": "# LITELLM_HERMES_KEY = key riêng của container (hermes-{p})"}


def load(path):
    out = {}
    with open(path) as f:
        for line in f:
            line = line.rstrip("\n")
            if "=" in line and not line.lstrip().startswith("#"):
                k, v = line.split("=", 1)
                out[k.strip()] = v.strip()
    return out


def fp(v):
    return hashlib.sha256(v.encode()).hexdigest()[:8]


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in MAP:
        sys.exit("usage: set-hermes-key.py test|own")
    mode = sys.argv[1]
    keys = load(SRC)
    for prof, path in TARGETS.items():
        src_name = MAP[mode][prof]
        value = keys.get(src_name, "")
        if not value:
            sys.exit(f"{src_name} trống/không có trong {SRC} — không ghi gì")
        st = os.stat(path)
        with open(path) as f:
            lines = [l.rstrip("\n") for l in f]
        kept = [l for l in lines
                if not l.startswith(VAR + "=") and not l.startswith("# " + VAR + " =")]
        kept += [NOTE[mode].format(p=prof), f"{VAR}={value}"]
        d = os.path.dirname(path)
        fd, tmp = tempfile.mkstemp(dir=d, prefix=".env.tmp.")
        try:
            with os.fdopen(fd, "w") as f:
                f.write("\n".join(kept) + "\n")
            os.chown(tmp, st.st_uid, st.st_gid)
            os.chmod(tmp, st.st_mode & 0o777)
            os.replace(tmp, path)
        except BaseException:
            if os.path.exists(tmp):
                os.unlink(tmp)
            raise
        check = load(path).get(VAR, "")
        ok = "khớp" if check == value else "KHÔNG KHỚP"
        print(f"{prof}: {VAR} ← {src_name} (len={len(value)}, sha256 {fp(value)}…) — đọc lại {ok}")


if __name__ == "__main__":
    main()
