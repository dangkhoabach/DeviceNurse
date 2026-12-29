#!/bin/bash
# DeviceNurse without the app: reads what tells most about a used Mac, with the tools that come with macOS.
# It changes nothing, asks for no password, sends nothing, and writes a file only with --save.
# It judges like the app does, as somebody who is about to buy this Mac.

# Limits, with the names and the values they have in the app. A test compares them.
batteryCapacityWorthALook=80
batteryDesignCycles=1000
panicsProblem=3
incidentDays=30

PATH=/usr/bin:/bin:/usr/sbin:/usr/libexec
{ export LC_CTYPE=UTF-8; } 2>/dev/null
logs=/Library/Logs/DiagnosticReports
traces=/var/db/ConfigurationProfiles/Settings

usage() {
  cat <<'HELP'
Usage: bash devicenurse.sh [--lang en|vi] [--serial] [--save FILE]
  --lang    English or Vietnamese. Without it, the language of this Mac.
  --serial  shows the whole serial number instead of its last four characters
  --save    writes the same text into a new file, too
HELP
}

lang= serial= save=
while [ $# -gt 0 ]; do
  case $1 in
    --lang) lang=$2; shift ;;
    --serial) serial=whole ;;
    --save) save=$2; shift; [ -n "$save" ] || { usage; exit 2; } ;;
    --help|-h) usage; exit ;;
    *) usage; exit 2 ;;
  esac
  shift || break
done
if [ -z "$lang" ]; then
  case $(defaults read -g AppleLanguages 2>/dev/null | sed -n 2p) in *vi*) lang=vi ;; *) lang=en ;; esac
fi

# Both languages stand side by side: t "English" "Vietnamese".
t() { if [ "$lang" = vi ]; then printf %s "$2"; else printf %s "$1"; fi; }

# --- What the lines look like

green= yellow= red= gray= bold= plain=
style() { [ -t 1 ] && green=$'\e[32m' yellow=$'\e[33m' red=$'\e[31m' gray=$'\e[90m' bold=$'\e[1m' plain=$'\e[0m'; }

problems=0 looks=0 goods=0 unknowns=0
# Set when nobody can say yet whether the Mac is locked or managed: nothing else counts for more to a buyer.
unsure=

# row VERDICT NAME VALUE [NOTE]. A line without a verdict is only there to be known.
row() {
  local sign=· color=$gray gap
  case $1 in
    good) sign=✓ color=$green goods=$((goods + 1)) ;;
    look) sign=! color=$yellow looks=$((looks + 1)) ;;
    problem) sign=✕ color=$red problems=$((problems + 1)) ;;
    unknown) sign=\? unknowns=$((unknowns + 1)) ;;
    absent) sign=– ;;
  esac
  gap=$((38 - ${#2}))
  printf '  %s%s%s %s%*s%s%s\n' "$color" "$sign" "$plain" "$2" $((gap > 1 ? gap : 1)) '' "$3" "${4:+ $gray($4)$plain}"
}
unread() { row unknown "$1" "$(t 'Not readable' 'Không đọc được')" "$2"; }
absent() { row absent "$1" "$(t 'Not on this Mac' 'Máy này không có')"; }
group() { printf '\n%s%s%s\n' "$bold" "$1" "$plain"; }

# A yes or no, and what each of them means: flag YES|NO|'' NAME VERDICT VALUE VERDICT VALUE
flag() {
  case $1 in
    yes) row "$3" "$2" "$4" ;;
    no) row "$5" "$2" "$6" ;;
    *) unread "$2" ;;
  esac
}
# Something of which there has to be none: none COUNT NAME VERDICT [VERDICT OF NONE]
none() {
  if [ -z "$1" ]; then unread "$2"; elif [ "$1" -eq 0 ]; then row "${4-good}" "$2" "$(t None 'Không có')"; else row "$3" "$2" "$1"; fi
}

# 1012 as "1,012", or "1.012" in Vietnamese
number() { if [ "$1" -ge 1000 ]; then printf '%d%s%03d' $(($1 / 1000)) "$(t , .)" $(($1 % 1000)); else printf %d "$1"; fi; }

# --- What the tools say

# The whole answer of a tool, or nothing when it takes longer than ten seconds.
answer() { local text=; IFS= read -r -d '' -t 10 text; printf %s "$text"; }
# value PLIST KEY. Given nothing to read, PlistBuddy would answer with a remark that looks like a value.
value() { [ -n "$1" ] && printf %s "$1" | PlistBuddy -c "Print $2" /dev/stdin 2>/dev/null; }
# The place of one kind of data in what system_profiler lists
place() {
  local index=0 kind
  while kind=$(value "$profile" ":$index:_dataType") && [ -n "$kind" ]; do
    [ "$kind" = "$1" ] && { printf %s $index; return; }
    index=$((index + 1))
  done
  printf none
}
# "yes" or "no" behind a label of `profiles status`
enrolled() { printf %s "$enrollment" | grep -i -m1 "$1" | tr '[:upper:]' '[:lower:]' | sed -n 's/^.*: *\(yes\|no\).*/\1/p;s/^.*: *yes.*/yes/p;s/^.*: *no.*/no/p' | head -1; }
# "yes" or "no" out of what csrutil says. With a configuration of its own, protections are off.
protected() {
  case $1 in
    *'Custom Configuration'*) printf no ;;
    *'status: enabled'*) printf yes ;;
    *'status: disabled'*) printf no ;;
  esac
}

# Everything at the same time, as most of the wait is for one of them.
read_tools() {
  exec 3< <(system_profiler -xml SPHardwareDataType SPiBridgeDataType SPConfigurationProfileDataType SPPowerDataType 2>/dev/null) \
    4< <(ioreg -rn AppleSmartBattery -a 2>/dev/null) 5< <(profiles status -type enrollment 2>/dev/null) \
    6< <(fdesetup status 2>/dev/null) 7< <(csrutil status 2>/dev/null) 8< <(csrutil authenticated-root status 2>/dev/null) \
    9< <(diskutil info -plist disk0 2>/dev/null)
  profile=$(answer <&3) battery=$(answer <&4) enrollment=$(answer <&5) vault=$(answer <&6) integrity=$(answer <&7) volume=$(answer <&8) drive=$(answer <&9)
  virtual=$(sysctl -n kern.hv_vmm_present 2>/dev/null)
  # macOS Recovery has only a few of the tools, and its own files in the place of those of this Mac.
  recovery=; command -v system_profiler >/dev/null || recovery=yes
}

# --- The groups, in the order of the app

identity() {
  local name memory size number facts
  name=$(value "$(ioreg -p IODeviceTree -rn product -d1 -a 2>/dev/null)" :0:product-name | tr -d '\0')
  [ -n "$name" ] || name=$(value "$profile" ":$hardware:_items:0:machine_name")
  number=$(ioreg -rd1 -c IOPlatformExpertDevice 2>/dev/null | sed -n 's/.*"IOPlatformSerialNumber" = "\(.*\)"/\1/p')
  [ -n "$serial" ] || [ ${#number} -le 4 ] || number="••••••${number: -4}"
  memory=$(($(sysctl -n hw.memsize) / 1073741824)) size=$(value "$drive" :TotalSize)
  facts="$(sysctl -n machdep.cpu.brand_string) · $memory GB"
  [ -n "$size" ] && facts="$facts · $((size / 1000000000)) GB"
  printf '%s%s%s\n%s · macOS %s\n%s · %s %s\n' "$bold" "${name:-Mac}" "$plain" "$facts" "$(sysctl -n kern.osproductversion)" \
    "$(sysctl -n hw.model)" "$(t 'Serial number' 'Số sê-ri')" "${number:-?}"
  [ "$virtual" = 1 ] && row look "$(t 'Virtual machine' 'Máy ảo')" "$(t Yes 'Có')"
}

locks() {
  group "$(t Locks 'Khoá máy')"
  local on off yes no value bridge
  on=$(t On 'Bật') off=$(t Off 'Tắt') yes=$(t Yes 'Có') no=$(t No 'Không')

  bridge=$(value "$profile" ":$(place SPiBridgeDataType):_items:0:ibridge_secure_boot")
  # An Intel Mac without a T2 chip has neither of the two.
  local chipless=
  [ -n "$profile" ] && [ -z "$bridge" ] && [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" != 1 ] && ! value "$profile" ":$(place SPiBridgeDataType):_items:0" >/dev/null && chipless=yes

  value=$(value "$profile" ":$hardware:_items:0:activation_lock_status")
  case $value in activation_lock_enabled) value=yes ;; activation_lock_disabled) value=no ;; *) value= ;; esac
  if [ -z "$value" ] && [ -n "$chipless" ]; then absent "$(t 'Activation Lock' 'Khoá kích hoạt')"
  else
    [ -n "$value" ] || unsure=yes
    flag "$value" "$(t 'Activation Lock' 'Khoá kích hoạt')" problem "$on" good "$off"
  fi

  value=$(enrolled 'MDM enrollment:'); [ -n "$value" ] || unsure=yes
  flag "$value" "$(t 'Managed by an organization' 'Bị một tổ chức quản lý')" problem "$yes" good "$no"
  value=$(enrolled 'Enrolled via DEP:')
  if [ "$value" = no ]; then
    row '' "$(t 'Assigned to an organization at Apple' 'Đăng ký cho một tổ chức tại Apple')" "$(t 'No sign' 'Chưa thấy')" "$(t 'that is not proof' 'chưa phải là bằng chứng')"
  else flag "$value" "$(t 'Assigned to an organization at Apple' 'Đăng ký cho một tổ chức tại Apple')" problem "$yes" '' ''; fi

  value=
  [ -z "$recovery" ] && [ -r "$traces" ] && value=$(ls -A "$traces" | grep -cxE '\.cloudConfig(RecordFound|HasActivationRecord|ProfileInstalled)')
  none "$value" "$(t 'Traces of an organization' 'Dấu vết của một tổ chức')" look ''
  value=
  [ -z "$recovery" ] && [ -r /etc/hosts ] && value=$(sed 's/#.*//' /etc/hosts | LC_ALL=C awk '{ for (i = 2; i <= NF; i++) print tolower($i) }' |
    grep -xE '(iprofiles|mdmenrollment|deviceenrollment|albert|gdmf)\.apple\.com' | sort -u | wc -l | tr -d ' ')
  none "$value" "$(t 'Apple servers blocked on this Mac' 'Máy chủ Apple bị chặn trên máy này')" problem

  profile_kinds
  none "$managed" "$(t 'Profiles of an organization' 'Hồ sơ của một tổ chức')" problem
  none "$other" "$(t 'Profiles installed by hand' 'Hồ sơ cài thủ công')" look

  # There from the moment Find My was first switched on. Without the file nothing is known.
  value=; [ -z "$recovery" ] && case $(PlistBuddy -c 'Print :FMMEnabled' /Library/Preferences/com.apple.FindMyMac.plist 2>/dev/null) in true) value=yes ;; false) value=no ;; esac
  flag "$value" "$(t 'Find My' 'Tìm (Find My)')" look "$on" '' "$off"
  value=; case $vault in *'FileVault is On'*) value=yes ;; *'FileVault is Off'*) value=no ;; esac
  flag "$value" FileVault '' "$on" '' "$off"
  # Good to know, but nothing is missing without it.
  [ -n "$value" ] || unknowns=$((unknowns - 1))
  flag "$(protected "$integrity")" "$(t 'System Integrity Protection' 'Bảo vệ toàn vẹn hệ thống')" good "$on" look "$off"
  value=; [ -n "$bridge" ] && { [ "$bridge" = 'Full Security' ] && value=yes || value=no; }
  if [ -z "$value" ] && [ -n "$chipless" ]; then absent "$(t 'Secure startup' 'Khởi động an toàn')"
  else flag "$value" "$(t 'Secure startup' 'Khởi động an toàn')" good "$(t 'Full Security' 'Bảo mật đầy đủ')" look "$(t Reduced 'Đã hạ mức')"; fi
  flag "$(protected "$volume")" "$(t 'Signed system volume' 'Ổ hệ thống có chữ ký')" good "$on" look "$off"
}

# Counts what an organization installed and what somebody installed by hand. Screen Time writes profiles of its own.
profile_kinds() {
  managed= other=
  local list section=0 item text
  list=$(place SPConfigurationProfileDataType)
  [ "$list" = none ] && return
  managed=0 other=0
  while text=$(value "$profile" ":$list:_items:$section:_name") && [ -n "$text" ]; do
    item=0
    case $text in *provprofiles*) ;; *)
      while text=$(value "$profile" ":$list:_items:$section:_items:$item") && [ -n "$text" ]; do
        if printf %s "$text" | grep -aqiE 'spconfigprofile_install_source = screentime$|spconfigprofile_profile_identifier = .*digital_health_restrictions'; then :
        elif printf %s "$text" | grep -aqiE 'spconfigprofile_install_source = .*mdm|_name = com\.apple\.mdm$'; then managed=$((managed + 1))
        else other=$((other + 1)); fi
        item=$((item + 1))
      done ;;
    esac
    section=$((section + 1))
  done
}

battery() {
  group "$(t Battery Pin)"
  local capacity cycles condition full made design tenths key value
  capacity=$(t Capacity 'Dung lượng') cycles=$(t 'Charge cycles' 'Số chu kỳ sạc') condition=$(t 'Condition, as macOS sees it' 'Tình trạng theo macOS')
  if [ -z "$battery" ] || [ "$(value "$battery" :0:BatteryInstalled)" = false ]; then
    if ioreg -rd1 -c IOPMrootDomain 2>/dev/null | grep -aq AppleClamshellState; then unread "$capacity"; unread "$cycles"; unread "$condition"
    else absent "$capacity"; absent "$cycles"; absent "$condition"; fi
    return
  fi

  # Apple silicon keeps the numbers in a dictionary of their own, Intel at the top.
  for key in BatteryData:NominalChargeCapacity NominalChargeCapacity BatteryData:AppleRawMaxCapacity AppleRawMaxCapacity; do
    full=$(value "$battery" ":0:$key") && [ -n "$full" ] && break
  done
  made=$(value "$battery" :0:BatteryData:DesignCapacity) || made=$(value "$battery" :0:DesignCapacity)
  if [ "${full:-0}" -gt 0 ] && [ "${made:-0}" -gt 0 ]; then
    # Rounded down: 79.96% is under a limit of 80%, and has to look like it.
    tenths=$((full * 1000 / made)); [ $tenths -gt 1000 ] && tenths=1000
    value=$((tenths / 10)); [ $((tenths % 10)) -gt 0 ] && value="$value$(t . ,)$((tenths % 10))"
    row "$([ $tenths -lt $((batteryCapacityWorthALook * 10)) ] && echo look || echo good)" "$capacity" "$value%"
  else unread "$capacity"; fi

  value=$(value "$battery" :0:CycleCount) design=$(value "$battery" :0:DesignCycleCount9C)
  [ "${design:-0}" -gt 0 ] || design=$batteryDesignCycles
  if [ -n "$value" ]; then
    row "$([ "$value" -ge "$design" ] && echo look || echo good)" "$cycles" "$(number "$value")" "$(t "made for $(number "$design")" "thiết kế cho $(number "$design")")"
  else unread "$cycles"; fi

  key=$(place SPPowerDataType) full=0 value=
  while [ "$key" != none ] && [ -n "$(value "$profile" ":$key:_items:$full:_name")" ]; do
    value=$(value "$profile" ":$key:_items:$full:sppower_battery_health_info:sppower_battery_health") && break
    full=$((full + 1))
  done
  case $value in
    Good|Normal) row good "$condition" "$(t Good 'Tốt')" ;;
    Fair|Poor|'Check Battery'|'Service Battery'|'Service Recommended'|'Replace Soon'|'Replace Now') row look "$condition" "$(t 'Service recommended' 'Đề xuất bảo trì')" ;;
    *) unread "$condition" ;;
  esac
}

drive() {
  group "$(t Drive 'Ổ đĩa')"
  local name value=
  name=$(t 'The drive’s own health test' 'Ổ đĩa tự kiểm tra (SMART)')
  [ "$virtual" = 1 ] && { absent "$name"; return; }
  [ "$(value "$drive" :Internal)" = true ] && value=$(value "$drive" :SMARTStatus)
  case $value in Verified) value=yes ;; Failing) value=no ;; *) value= ;; esac
  flag "$value" "$name" good "$(t Passed 'Đạt')" problem "$(t Failing 'Sắp hỏng')"
}

# How often this Mac stopped completely, and how often it restarted without a reason: the two numbers in one line.
# macOS also notes the restart that follows a panic. That is one incident, not two. But a panic explains no more than
# the one restart next to it: after another one, the report of that panic may be gone.
count_incidents() {
  local file files=()
  for file in "$logs"/*.* "$logs"/Retired/*.*; do
    case $file in *.core_analytics) ;; *) [ -f "$file" ] && [ -r "$file" ] && files+=("$file") ;; esac
  done
  # macOS keeps a note about the last panic, also when its report was thrown away.
  local gone; gone=$(LC_ALL=C sed -n 's/.*"log_path" *: *"[^"]*\/\([^"\/]*\.panic\)".*/\1/p' "$logs/.contents.panic" 2>/dev/null | head -1)
  [ -e "$logs/$gone" ] || [ -e "$logs/Retired/$gone" ] && gone=
  LC_ALL=C awk -v gone="$gone" -v now="$(date +%s)" -v days=$incidentDays -v zone="$(date +%z)" '
    # Seconds since 1970 of "2026-12-26 22:20:22", in a zone such as +0700
    function moment(text, zone,   part, y, m) {
      split(text, part, /[^0-9]+/); y = part[1]; m = part[2]
      if (m < 3) { y--; m += 12 }
      return (365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) + part[3] - 719469) * 86400 \
        + part[4] * 3600 + part[5] * 60 + part[6] - (substr(zone, 1, 1) == "-" ? -1 : 1) * (substr(zone, 2, 2) * 3600 + substr(zone, 4, 2) * 60)
    }
    # The moment in a name such as "Kernel_2026-12-26-222022_MacBook.panic"
    function named(text) {
      if (!match(text, /20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]/)) return 0
      text = substr(text, RSTART, RLENGTH)
      return moment(substr(text, 1, 13) "-" substr(text, 14, 2) "-" substr(text, 16, 2), zone)
    }
    BEGIN { if (named(gone)) panics[++p] = named(gone) }
    FNR == 1 {
      kind = match($0, /"bug_type" *: *"[0-9]+"/) ? substr($0, RSTART, RLENGTH) : FILENAME ~ /\.panic$/ ? "210" : ""
      if (kind !~ /210|115/) nextfile
      if (match($0, /"timestamp" *: *"[^"]+"/)) {
        text = substr($0, RSTART, RLENGTH - 1); sub(/.*"/, "", text)
        at = moment(substr(text, 1, 19), substr(text, length(text) - 4))
      } else if (!(at = named(FILENAME))) nextfile
      if (kind ~ /210/) panics[++p] = at; else restarts[++r] = at
      nextfile
    }
    END {
      first = now - days * 86400
      for (i = 1; i <= p; i++) if (panics[i] >= first) stopped++
      do {
        nearest = 300
        for (i = 1; i <= p; i++) for (j = 1; j <= r; j++) if (!(i in explains) && !(j in echo)) {
          gap = restarts[j] - panics[i]; if (gap < 0) gap = -gap
          if (gap < nearest) { nearest = gap; panic = i; restart = j }
        }
        if (nearest < 300) { explains[panic]; echo[restart] }
      } while (nearest < 300)
      for (j = 1; j <= r; j++) if (!(j in echo) && restarts[j] >= first) restarted++
      print stopped + 0, restarted + 0
    }' /dev/null "${files[@]}"
}

incidents() {
  group "$(t Incidents 'Sự cố')"
  local panics restarts stops again
  stops=$(t 'Kernel panics' 'Cả máy bị sập (kernel panic)') again=$(t 'Restarts by itself' 'Máy tự khởi động lại')
  if [ -n "$recovery" ]; then unread "$stops"; unread "$again"; return; fi
  if [ ! -r "$logs" ]; then
    unread "$stops" "$(t 'only an administrator may read it' 'chỉ tài khoản quản trị đọc được')"
    unread "$again"
    return
  fi
  read -r panics restarts < <(count_incidents)
  often() { if [ "$1" -eq 0 ]; then t "None in $incidentDays days" "Không có trong $incidentDays ngày"; else t "$1 in $incidentDays days" "$1 lần trong $incidentDays ngày"; fi; }
  row "$([ "$panics" -ge $panicsProblem ] && echo problem || { [ "$panics" -gt 0 ] && echo look || echo good; })" "$stops" "$(often "$panics")"
  row "$([ "$restarts" -gt 0 ] && echo look || echo good)" "$again" "$(often "$restarts")"
}

result() {
  local text
  if [ "$virtual" = 1 ]; then text=$(t 'This is not a real Mac' 'Đây không phải máy Mac thật')
  elif [ $problems -eq 1 ]; then text=$(t 'One problem to solve before you pay' 'Có một vấn đề phải xử lý trước khi trả tiền')
  elif [ $problems -gt 1 ]; then text=$(t "$problems problems to solve before you pay" "Có $problems vấn đề phải xử lý trước khi trả tiền")
  elif [ -n "$unsure" ]; then text=$(t 'Still unknown: whether this Mac is locked, or belongs to somebody else' 'Chưa biết máy có bị khoá hay còn thuộc về ai khác không')
  elif [ $looks -eq 1 ]; then text=$(t 'No problem found, one thing is worth a look' 'Không thấy vấn đề, có một điểm nên xem')
  elif [ $looks -gt 1 ]; then text=$(t "No problem found, $looks things are worth a look" "Không thấy vấn đề, có $looks điểm nên xem")
  else text=$(t 'Everything that was read is good' 'Mọi thứ đọc được đều tốt'); fi
  printf '\n%s%s%s\n' "$bold" "$text" "$plain"
  t "✕ $problems Problem · ! $looks Worth a look · ✓ $goods Good · ? $unknowns Unknown" "✕ $problems Có vấn đề · ! $looks Nên xem · ✓ $goods Tốt · ? $unknowns Chưa rõ"; echo
  echo
  if [ -n "$recovery" ]; then
    t 'This Mac runs macOS Recovery, which can’t tell whether it is locked or
belongs to an organization. Set it up with a network: that is when it asks Apple.' \
      'Máy đang chạy macOS Recovery, nơi không đọc được máy có bị khoá hay thuộc
tổ chức nào không. Hãy cài đặt máy khi có mạng: lúc đó máy mới hỏi Apple.'
  else
    t 'Only Apple’s servers know for certain who a Mac belongs to. It asks them
while it is set up with a network, after it was erased.' \
      'Chỉ máy chủ của Apple mới biết chắc máy thuộc về ai. Máy hỏi các máy chủ đó
khi được cài đặt có mạng, sau khi xoá sạch.'
  fi; echo
  t 'Not looked at here: wear and errors of the drive, screen, keys, sound, camera,
ports and sensors. The app has tests for them.' \
    'Không kiểm ở đây: độ mòn và lỗi của ổ đĩa, màn hình, phím, âm thanh, camera,
cổng và cảm biến. Trong app có bài thử.'; echo
}

check() {
  style
  read_tools
  hardware=$(place SPHardwareDataType)
  identity
  locks
  battery
  drive
  incidents
  result
}

if [ -n "$save" ]; then
  [ -e "$save" ] && { t "There is already a file $save" "Đã có tệp $save"; echo; exit 1; } >&2
  check | tee "$save"
else check; fi
