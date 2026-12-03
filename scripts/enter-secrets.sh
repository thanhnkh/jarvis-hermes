#!/usr/bin/env bash
# enter-secrets.sh — nhập secret cho stack Hermes (Bước 6). Anh Tom tự chạy trong cửa sổ SSH riêng.
# - Giá trị nhập bằng `read -rs` (không hiện), ghi bằng builtin printf (không lên argv / ps / history / log).
# - Mỗi biến ghi qua file tạm cùng thư mục + mv (nguyên tử); quyền 600; chủ theo bảng Bước 6.
# - Chạy lại được: biến đã có → hỏi ghi đè [y/N] (mặc định giữ). Biến tự sinh đã có → giữ nguyên.
#   LITELLM_SALT_KEY không bao giờ ghi đè (đổi = mất mọi credential LiteLLM lưu trong DB).
# - Không in giá trị secret, trừ mật khẩu dashboard MỚI SINH: hiện một lần nếu anh gõ y ở cuối.
set -euo pipefail
umask 077
set +o history 2>/dev/null || true

H=/opt/jarvis-hermes
LITELLM_ENV=$H/litellm/.env
PERSONAL_ENV=$H/personal/env      # mount :ro vào /opt/data/.env (Bước 9: agent không được sửa .env)
WORK_ENV=$H/work/env
HERMES_GID=10000
DB_HOST=litellm-db      # tên service Postgres trong compose LiteLLM (Bước 7 phải dùng đúng tên này)

[[ $EUID -eq 0 ]] || { echo "Cần chạy bằng root." >&2; exit 1; }
[[ -t 0 ]] || { echo "Cần chạy trong terminal tương tác." >&2; exit 1; }
command -v openssl >/dev/null || { echo "Thiếu openssl." >&2; exit 1; }

TMPFILES=()
cleanup() { local f; for f in "${TMPFILES[@]:-}"; do if [[ -n $f && -e $f ]]; then rm -f -- "$f"; fi; done; return 0; }
trap cleanup EXIT
trap 'echo; echo "Đã dừng. Các biến đã ghi trước đó vẫn được giữ."; exit 130' INT

owner_of() {  # file -> chủ sở hữu mong muốn
  case $1 in
    "$LITELLM_ENV") echo "0:0" ;;
    *) echo "0:$HERMES_GID" ;;      # root sở hữu, nhóm hermes chỉ đọc
  esac
}

mode_of() {  # file -> quyền mong muốn
  case $1 in
    "$LITELLM_ENV") echo 600 ;;
    *) echo 640 ;;
  esac
}

get_var() {  # file name -> in giá trị (rỗng nếu chưa có); chỉ dùng trong $(...)
  local f=$1 n=$2 line
  [[ -f $f ]] || return 0
  while IFS= read -r line || [[ -n $line ]]; do
    if [[ $line == "$n="* ]]; then printf '%s' "${line#"$n="}"; return 0; fi
  done < "$f"
}

set_var() {  # file name value — ghi nguyên tử, giữ các dòng khác
  local f=$1 n=$2 v=$3 tmp line
  tmp=$(mktemp "$f.tmp.XXXXXX"); TMPFILES+=("$tmp")
  {
    if [[ -f $f ]]; then
      while IFS= read -r line || [[ -n $line ]]; do
        [[ $line == "$n="* ]] && continue
        printf '%s\n' "$line"
      done < "$f"
    fi
    printf '%s=%s\n' "$n" "$v"
  } > "$tmp"
  chmod "$(mode_of "$f")" "$tmp"
  chown "$(owner_of "$f")" "$tmp"
  mv -f -- "$tmp" "$f"
}

valid_value() {  # không khoảng trắng, nháy, #, $, \, ` (tránh lỗi parse .env / nội suy của compose)
  [[ -n $1 && $1 != *[[:space:]\'\"\#\$\\\`]* ]]
}

ask_overwrite() {  # name -> 0 nếu ghi đè
  local ans
  read -r -p "  $1 đã có giá trị. Ghi đè? [y/N] " ans </dev/tty
  [[ $ans == [yY] ]]
}

prompt_secret() {  # file name mô_tả [regex_cảnh_báo]
  local f=$1 n=$2 desc=$3 warn_re=${4:-} v ans
  if [[ -n $(get_var "$f" "$n") ]]; then ask_overwrite "$n" || { echo "  → giữ nguyên $n"; return 0; }; fi
  while :; do
    read -rs -p "  $n ($desc): " v </dev/tty; echo
    if ! valid_value "$v"; then echo "  ✗ Rỗng hoặc có ký tự không hợp lệ (khoảng trắng, nháy, #, \$, \\, \`). Nhập lại."; continue; fi
    if [[ -n $warn_re && ! $v =~ $warn_re ]]; then
      read -r -p "  ⚠ Định dạng không giống thường lệ. Vẫn dùng? [y/N] " ans </dev/tty
      [[ $ans == [yY] ]] || continue
    fi
    break
  done
  set_var "$f" "$n" "$v"; v=""
  echo "  ✓ đã ghi $n"
}

prompt_plain() {  # file name mô_tả regex_bắt_buộc — giá trị không bí mật, nhập hiện chữ
  local f=$1 n=$2 desc=$3 re=$4 v cur
  cur=$(get_var "$f" "$n")
  if [[ -n $cur ]]; then ask_overwrite "$n (hiện: $cur)" || { echo "  → giữ nguyên $n"; return 0; }; fi
  while :; do
    read -r -p "  $n ($desc): " v </dev/tty
    [[ $v =~ $re ]] && break
    echo "  ✗ Sai định dạng. Nhập lại."
  done
  set_var "$f" "$n" "$v"
  echo "  ✓ đã ghi $n"
}

GENERATED_NEW=()
gen_var() {  # file name số_byte_hex [tiền_tố]
  local f=$1 n=$2 bytes=$3 prefix=${4:-} v
  if [[ -n $(get_var "$f" "$n") ]]; then echo "  → $n đã có, giữ nguyên (không sinh lại)"; return 0; fi
  v="$prefix$(openssl rand -hex "$bytes")"
  set_var "$f" "$n" "$v"; v=""
  GENERATED_NEW+=("$f|$n")
  echo "  ✓ đã sinh $n"
}

fixed_var() {  # file name giá_trị_không_bí_mật
  [[ $(get_var "$1" "$2") == "$3" ]] || set_var "$1" "$2" "$3"
}

hermes_section() {  # file nhãn
  local f=$1 label=$2
  echo; echo "== $label: $f =="
  prompt_secret "$f" TELEGRAM_BOT_TOKEN "bot $label, từ @BotFather" '^[0-9]+:[A-Za-z0-9_-]{30,}$'
  prompt_plain  "$f" TELEGRAM_ALLOWED_USERS "user ID Telegram, nhiều ID cách nhau bằng dấu phẩy" '^[0-9]+(,[0-9]+)*$'
  prompt_plain  "$f" HERMES_DASHBOARD_BASIC_AUTH_USERNAME "tên đăng nhập dashboard" '^[A-Za-z0-9._-]{3,64}$'
  gen_var "$f" HERMES_DASHBOARD_BASIC_AUTH_PASSWORD 16
  gen_var "$f" HERMES_DASHBOARD_BASIC_AUTH_SECRET 32
}

echo "Nhập secret cho Hermes. Giá trị KHÔNG hiện khi gõ. Ctrl-C để dừng (biến đã ghi được giữ)."

# --- LiteLLM ---
echo; echo "== LiteLLM: $LITELLM_ENV =="
prompt_secret "$LITELLM_ENV" ANTHROPIC_API_KEY "Anthropic" '^sk-ant-'
prompt_secret "$LITELLM_ENV" OPENAI_API_KEY "OpenAI" '^sk-'
prompt_secret "$LITELLM_ENV" GEMINI_API_KEY "Google AI Studio" '^AIza'
gen_var "$LITELLM_ENV" LITELLM_MASTER_KEY 32 sk-
gen_var "$LITELLM_ENV" LITELLM_SALT_KEY 32 sk-      # KHÔNG BAO GIỜ ĐỔI
gen_var "$LITELLM_ENV" POSTGRES_PASSWORD 24
fixed_var "$LITELLM_ENV" POSTGRES_USER litellm
fixed_var "$LITELLM_ENV" POSTGRES_DB litellm
pg=$(get_var "$LITELLM_ENV" POSTGRES_PASSWORD)
want="postgresql://litellm:${pg}@${DB_HOST}:5432/litellm"
[[ $(get_var "$LITELLM_ENV" DATABASE_URL) == "$want" ]] || { set_var "$LITELLM_ENV" DATABASE_URL "$want"; echo "  ✓ đã ghép DATABASE_URL"; }
pg=""; want=""

# --- Hermes ---
hermes_section "$PERSONAL_ENV" "Cá nhân"
hermes_section "$WORK_ENV" "Công việc"

# Hai container không dùng chung bot
if [[ $(get_var "$PERSONAL_ENV" TELEGRAM_BOT_TOKEN) == "$(get_var "$WORK_ENV" TELEGRAM_BOT_TOKEN)" ]]; then
  echo; echo "⚠ CẢNH BÁO: bot Cá nhân và bot Công việc đang dùng CÙNG token. Chạy lại script và ghi đè một trong hai."
fi

# Mật khẩu dashboard mới sinh: hiện một lần nếu anh đồng ý
for item in "${GENERATED_NEW[@]:-}"; do
  [[ $item == *"|HERMES_DASHBOARD_BASIC_AUTH_PASSWORD" ]] || continue
  f=${item%%|*}
  case $f in "$PERSONAL_ENV") label="Cá nhân" ;; *) label="Công việc" ;; esac
  echo
  read -r -p "Hiện mật khẩu dashboard $label MỘT LẦN để lưu vào trình quản lý mật khẩu? [y/N] " ans </dev/tty
  if [[ $ans == [yY] ]]; then
    printf '  Dashboard %s — user: %s — mật khẩu: %s\n' "$label" "$(get_var "$f" HERMES_DASHBOARD_BASIC_AUTH_USERNAME)" "$(get_var "$f" HERMES_DASHBOARD_BASIC_AUTH_PASSWORD)"
    read -r -p "  Đã lưu xong? Nhấn Enter để xóa màn hình. " _ </dev/tty
    clear
  fi
done

echo; echo "Xong. Báo Claude kiểm tra (chỉ tên biến + độ dài)."
