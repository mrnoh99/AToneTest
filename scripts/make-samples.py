#!/usr/bin/env python3
"""공개 음원에서 앱에 넣을 악기 샘플을 만든다 (numpy, ffmpeg, git, curl 필요).

    scripts/make-samples.py <원본을 둘 폴더> [악기…]

한 채널로 만들고, 앞 무음을 자르고, 평균율(A4 = 440Hz)에 맞게 음높이를 고친 뒤,
크기를 고르게 맞춰 AToneTest/Audio/Samples/<악기>-<MIDI>.flac 로 저장한다.
원본마다 옥타브 표기가 달라서, MIDI 번호는 파일 이름이 아니라 실제 소리를 재서 정한다.
"""
import pathlib, re, subprocess, sys, urllib.parse
import numpy as np

RATE, SECONDS = 44100, 3.05
LOW, HIGH = 42, 90      # 앱이 쓰는 음역 (43…89) 을 덮는 범위
PCS = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
VSCO = "https://github.com/sgossner/vsco-2-ce"   # CC0
VCSL = "https://github.com/sgossner/vcsl"        # CC0
SALAMANDER = "https://raw.githubusercontent.com/sfzinstruments/SalamanderGrandPiano/master/Samples/"  # CC BY 3.0

# 악기: [(저장소, 폴더, 파일 이름 규칙, 쓸 MIDI 범위)]
SOURCES = {
    # 바이올린은 여린 연주(p)가 비브라토가 작아 음높이가 더 또렷하다
    "violin": [(VSCO, "Strings/Solo Violin/Arco Vib", r"_([A-G]#?)(\d)_p\.wav$", 55, HIGH + 2),
               (VSCO, "Strings/Cello Section/susvib", r"_([A-G]#?)(\d)_v3_1\.wav$", LOW, 54)],
    "clarinet": [(VSCO, "Woodwinds/Clarinet/susLong", r"_([A-G]#?)(\d)_v2_rr1_sum\.wav$", 50, HIGH + 2),
                 (VSCO, "Woodwinds/Bassoon/sus", r"_([A-G]#?)(\d)_v1_1\.wav$", LOW - 1, 49)],
    "organ": [(VCSL, "Aerophones/Edge-blown Aerophones/Pipe Organ/Quiet", r"_([A-G]#?)(\d)_rr1\.wav$", LOW, HIGH)],
    "harp": [(VSCO, "Strings/Harp", r"_([A-G]#?)(\d)_mf\.wav$", LOW - 1, HIGH + 1)],
}
raw = pathlib.Path(sys.argv[1]).resolve(); raw.mkdir(parents=True, exist_ok=True)
out = pathlib.Path(__file__).resolve().parent.parent / "AToneTest/Audio/Samples"; out.mkdir(parents=True, exist_ok=True)


def fetch(url, folder, rule):
    repo = raw / url.rsplit("/", 1)[1]
    if not repo.exists():
        subprocess.check_call(["git", "clone", "-q", "--depth", "1", "--filter=blob:none", "--no-checkout", url, repo])
    names = subprocess.check_output(["git", "-C", repo, "-c", "core.quotepath=off", "ls-tree", "--name-only", "HEAD", folder + "/"], text=True).splitlines()
    names = [n for n in names if re.search(rule, n)]
    missing = [n for n in names if not (repo / n).exists()]
    if missing:
        subprocess.check_call(["git", "-C", repo, "checkout", "-q", "HEAD", "--", *missing])
    found = []
    for n in names:
        note, number = re.search(rule, n).groups()
        found.append((repo / n, PCS[note] + 12 * int(number) + 12))
    # 옥타브 표기는 폴더마다 다르지만 한 폴더 안에서는 같다 → 재어 본 값의 다수결로 정한다
    shifts = [octave(path, midi) - midi for path, midi in found]
    shift = max(set(shifts), key=shifts.count)
    print(f"{folder}: 옥타브 표기 보정 {shift:+d}, 일치 {shifts.count(shift)}/{len(shifts)}")
    return [(path, midi + shift) for path, midi in found]


def load(path):
    info = subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "stream=sample_rate", "-of", "csv=p=0", path])
    data = subprocess.check_output(["ffmpeg", "-v", "error", "-i", path, "-f", "f64le", "-map", "0:a", "-ac", "2", "-"])
    # 두 마이크를 섞으면 위상이 상쇄되므로 한쪽만 쓴다
    return np.frombuffer(data).reshape(-1, 2)[:, 0], int(info.split()[0])


def onset(x, level):
    return int(np.argmax(np.abs(x) > level * np.abs(x).max()))


def periodicity(frame, lags):
    """정규화한 자기상관. 1 에 가까울수록 그 간격으로 되풀이된다."""
    return np.array([2 * np.dot(frame[:-k], frame[k:]) / (np.dot(frame[:-k], frame[:-k]) + np.dot(frame[k:], frame[k:]) + 1e-20) for k in lags])


def octave(path, label):
    """음이름에 맞는 후보 가운데 실제 옥타브를 찾는다 (잘 맞는 가장 짧은 주기)."""
    x, rate = load(path)
    x = x[onset(x, 0.1) + int(0.2 * rate):]
    frame = x[:rate // 5]
    scores = {}
    for midi in range(label % 12 + 24, 110, 12):
        period = rate / (440 * 2 ** ((midi - 69) / 12))
        lags = np.arange(int(period * 0.965), int(np.ceil(period * 1.035)) + 1)
        scores[midi] = periodicity(frame, lags).max()
    good = [m for m, s in scores.items() if s > max(scores.values()) - 0.12]
    return max(good)


def pitch(x, rate, midi):
    """귀에 들리는 음높이. 짧은 구간마다 여러 주기의 자기상관으로 재서 평균한다 (비브라토는 가운데로 모인다)."""
    period = rate / (440 * 2 ** ((midi - 69) / 12))
    many = max(1, round(0.008 * rate / period))
    size, values = int(0.09 * rate), []
    for start in range(int(0.12 * rate), min(len(x), int(2.2 * rate)) - size, int(0.02 * rate)):
        frame = x[start:start + size]
        if np.abs(frame).max() < 0.003 * np.abs(x).max():
            continue
        # 먼저 한 주기를 대강 찾고, 그 배수 자리에서 자세히 잰다
        lags = np.arange(max(2, int(period * 0.95)), int(np.ceil(period * 1.05)) + 1)
        rough = lags[periodicity(frame, lags).argmax()]
        for n in ([max(2, many // 3), many] if many >= 6 else [many]):
            lags = np.arange(int(rough * n - period * 0.3), int(rough * n + period * 0.3) + 2)
            s = periodicity(frame, lags)
            k = int(np.clip(s.argmax(), 1, len(s) - 2))
            a, b, c = s[k - 1:k + 2]
            if a - 2 * b + c == 0:
                rough = np.nan
                break
            rough = (lags[k] + 0.5 * (a - c) / (a - 2 * b + c)) / n
        if s[k] > 0.7 and np.isfinite(rough):
            values.append(rate / rough)
    assert len(values) > 10, f"음높이를 잴 수 없음: {midi}"
    values = np.array(values)
    middle = values[np.abs(1200 * np.log2(values / np.median(values))) < 60]
    return float(np.mean(middle)), float(np.std(1200 * np.log2(middle / middle.mean())))


def resample(x, step, count, cutoff):
    """x 를 step 간격으로 읽는다 (창을 씌운 sinc 보간)."""
    taps = 48
    position = np.arange(count) * step
    base = np.floor(position).astype(int)
    result = np.zeros(count)
    padded = np.concatenate([np.zeros(taps), x, np.zeros(taps + 2 + max(0, int(count * step) + 2 - len(x)))])
    for k in range(-taps + 1, taps + 1):
        d = position - (base + k)
        window = 0.5 + 0.5 * np.cos(np.pi * np.clip(d / taps, -1, 1))
        result += padded[base + k + taps] * cutoff * np.sinc(cutoff * d) * window
    return result


def make(instrument, path, midi, low, high, level):
    if not low <= midi <= high:
        return None
    x, rate = load(path)
    x = x[max(0, onset(x, level) - int(0.008 * rate)):]
    # 이름이 반음 틀린 원본도 있어서 가장 가까운 음으로 바로잡는다
    midi = round(69 + 12 * np.log2(pitch(x, rate, midi)[0] / 440))
    target = 440 * 2 ** ((midi - 69) / 12)
    cents = lambda f: 1200 * np.log2(f / target)
    measured, _ = pitch(x, rate, midi)
    step = rate / RATE * target / measured
    seconds = min(SECONDS, len(x) / step / RATE)
    y = resample(x, step, int(RATE * seconds), 0.94 / max(step, 1))
    y[:220] *= np.linspace(0, 1, 220)
    y[-4410:] *= np.linspace(1, 0, 4410)
    y *= 0.07 / np.sqrt(np.mean(y[:RATE] ** 2))
    y *= min(1, 0.95 / np.abs(y).max())
    check, wobble = pitch(y, RATE, midi)
    print(f"{instrument:9}{midi:3} {path.name:36} 원본 {cents(measured):+6.1f}센트 → {cents(check):+5.2f}  흔들림 {wobble:4.1f}  {seconds:.2f}초  최대 {np.abs(y).max():.2f}", flush=True)
    assert abs(cents(check)) < 2
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-compression_level", "12",
                    str(out / f"{instrument}-{midi}.flac")], input=np.round(y * 32767).astype("<i2").tobytes(), check=True)
    return midi


for instrument in sys.argv[2:] or ["piano", *SOURCES]:
    for old in out.glob(instrument + "-*.flac"):
        old.unlink()
    made = []
    if instrument == "piano":
        (raw / "salamander").mkdir(exist_ok=True)
        names = {v: k for k, v in PCS.items()}
        for midi in range(LOW, HIGH + 1, 3):
            name = f"{names[midi % 12]}{midi // 12 - 1}v10.flac"
            path = raw / "salamander" / name
            if not path.exists():
                subprocess.check_call(["curl", "-sfL", "-o", path, SALAMANDER + urllib.parse.quote(name)])
            made.append(make(instrument, path, midi, LOW, HIGH, 0.02))
    else:
        for url, folder, rule, low, high in SOURCES[instrument]:
            for path, midi in fetch(url, folder, rule):
                made.append(make(instrument, path, midi, low, high, 0.02 if instrument == "harp" else 0.12))
    made = sorted(m for m in made if m)
    far = max(min(abs(m - r) for r in made) for m in range(43, 90))
    print(f"== {instrument}: {len(made)}개 {made}, 가장 멀리 옮기는 음 {far}반음")
    assert len(set(made)) == len(made) and far <= 3
