#!/bin/bash
# Speech fixtures for integration_test/features_e2e_test.dart, served on
# 127.0.0.1:8765 (store-shots.yml with -f serve=yes). The simulator has no
# microphone, so the acceptance test feeds these through the app's own
# recording/recovery path into the real bundled Whisper model.
#
# macOS `say` renders the speech; Python rewrites every file as the canonical
# 16 kHz mono PCM16 WAV the `record` plugin produces on a phone.
set -uo pipefail
SRV="$RUNNER_TEMP/srv"
mkdir -p "$SRV/echojot"
cd "$SRV/echojot"

EN_TEXT="Remind me to call the landlord tomorrow morning about the kitchen window."
ZH_TEXT="明天上午给房东打电话，说一下厨房窗户的事。"
PARA="The harbor was quiet that morning, and the boats rocked gently against the old wooden pier. Fishermen carried their nets along the stone path while gulls circled above the water."
LONG_TEXT="$PARA $PARA $PARA $PARA $PARA $PARA $PARA $PARA $PARA $PARA. Finally, the last word of this story is lighthouse."

ZH_VOICE=Tingting
say -v '?' | grep -q '^Tingting' || ZH_VOICE=$(say -v '?' | grep -E 'zh_CN' | head -1 | awk '{print $1}')
echo "zh voice: ${ZH_VOICE:-none}"

say -o en.aiff "$EN_TEXT"
say -v "${ZH_VOICE:-Tingting}" -o zh.aiff "$ZH_TEXT" || say -o zh.aiff "$EN_TEXT"
say -o long.aiff "$LONG_TEXT"
for n in en zh long; do
  afconvert -f WAVE -d LEI16@16000 -c 1 "$n.aiff" "$n.raw.wav"
done
python3 - <<'EOF'
import wave
for n in ['en', 'zh', 'long']:
    r = wave.open(f'{n}.raw.wav', 'rb')
    assert r.getnchannels() == 1 and r.getsampwidth() == 2 and r.getframerate() == 16000, (n, r.getparams())
    frames = r.readframes(r.getnframes())
    r.close()
    w = wave.open(f'speech-{n}.wav', 'wb')
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(16000)
    w.writeframes(frames)
    w.close()
    print(n, len(frames) / 32000.0, 'seconds')
EOF
ls -l "$SRV/echojot"
nohup python3 -m http.server 8765 --bind 127.0.0.1 --directory "$SRV" > "$RUNNER_TEMP/srv.log" 2>&1 &
sleep 2
curl -fsS -o /dev/null -w "speech-en %{http_code} %{size_download}\n" http://127.0.0.1:8765/echojot/speech-en.wav
