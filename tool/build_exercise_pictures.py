"""Makes the exercise drawings in assets/exercises from RepDB's free pictures.

    git clone https://github.com/RepDB/exercise-dataset ../repdb
    python3 -I tool/build_exercise_pictures.py ../repdb

Needs numpy and Pillow. The drawings belong to RepDB, and
assets/exercises/README.md says what may be done with them. This script only
changes their colours, so that they fit PAL. Their licence does not allow
anything that feeds them to an image model.

Every drawing below was compared with PAL's own steps by eye, and a new one has
to be too. RepDB makes them with the help of AI, and some are wrong: a dead bug
with the arm and the leg on the same side, a bench press that ends at the neck,
a reverse fly with one arm. Of those only the right half is here, or nothing.
"""

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets/exercises'
LIBRARY = ROOT / 'assets/data/exercises.json'

# PAL's exercise, then RepDB's pictures in the order of PAL's steps.
PICTURES = '''
barbell_bench_press              wide-grip-bench-press-start
incline_barbell_bench_press      incline-bench-press-start incline-bench-press-peak
dumbbell_bench_press             db-bench-press-start db-bench-press-peak
machine_chest_press              chest-press-machine-start chest-press-machine-peak
smith_bench_press                smith-machine-bench-press-start smith-machine-bench-press-peak
push_up                          push-up-peak push-up-start
incline_push_up                  incline-push-ups-start incline-push-ups-peak
feet_elevated_push_up            decline-push-up-start decline-push-up-peak
pec_deck_fly                     pec-deck-start pec-deck-peak
dumbbell_fly                     db-fly-start db-fly-peak
chest_dip                        dips-start dips-peak
assisted_dip                     assisted-dips-start assisted-dips-peak
pull_up                          pull-up-start pull-up-peak
chin_up                          chin-ups-start chin-ups-peak
assisted_pull_up                 assisted-pull-ups-start assisted-pull-ups-peak
lat_pulldown                     lat-pulldown-start lat-pulldown-peak
close_grip_pulldown              v-bar-lat-pulldown-start v-bar-lat-pulldown-peak
seated_cable_row                 seated-cable-row-start seated-cable-row-peak
machine_row                      chest-supported-machine-row-start chest-supported-machine-row-peak
barbell_row                      barbell-row-start barbell-row-peak
one_arm_dumbbell_row             single-arm-db-row-start single-arm-db-row-peak
t_bar_row                        t-bar-row-start t-bar-row-peak
chest_supported_dumbbell_row     chest-supported-db-row-start chest-supported-db-row-peak
band_row                         banded-standing-row-start banded-standing-row-peak
inverted_row                     inverted-row-start inverted-row-peak
straight_arm_pulldown            straight-arm-pulldown-start straight-arm-pulldown-peak
back_extension                   back-extension-start back-extension-peak
superman                         superman-start superman-peak
deadlift                         deadlift-start deadlift-peak
trap_bar_deadlift                hex-bar-deadlift-start hex-bar-deadlift-peak
dumbbell_shrug                   db-shrug-start db-shrug-peak
barbell_shrug                    shrug-start shrug-peak
face_pull                        face-pull-start face-pull-peak
barbell_overhead_press           ohp-start ohp-peak
dumbbell_shoulder_press          dumbbell-shoulder-press-start dumbbell-shoulder-press-peak
machine_shoulder_press           machine-shoulder-press-start machine-shoulder-press-peak
pike_push_up                     pike-push-ups-start pike-push-ups-peak
dumbbell_lateral_raise           lateral-raise-start lateral-raise-peak
cable_lateral_raise              cable-lateral-raise-start cable-lateral-raise-peak
dumbbell_rear_delt_fly           dumbbell-reverse-fly-start dumbbell-reverse-fly-peak
reverse_pec_deck                 machine-reverse-fly-start
band_pull_apart                  band-pull-apart-peak
barbell_curl                     barbell-curl-start barbell-curl-peak
dumbbell_curl                    bicep-curl-start bicep-curl-peak
hammer_curl                      hammer-curl-start hammer-curl-peak
incline_dumbbell_curl            incline-db-curl-start incline-db-curl-peak
cable_curl                       cable-curl-start cable-curl-peak
preacher_curl                    preacher-curl-start preacher-curl-peak
machine_curl                     machine-preacher-curl-start machine-preacher-curl-peak
triceps_pushdown                 tricep-pushdown-start tricep-pushdown-peak
cable_overhead_triceps_extension cable-overhead-tricep-extension-start cable-overhead-tricep-extension-peak
dumbbell_overhead_triceps_extension overhead-tricep-extension-start overhead-tricep-extension-peak
skull_crusher                    skull-crusher-start skull-crusher-peak
close_grip_bench_press           close-grip-bench-press-peak close-grip-bench-press-start
machine_triceps_extension        machine-triceps-extension-start machine-triceps-extension-peak
diamond_push_up                  diamond-push-ups-start diamond-push-ups-peak
wrist_curl                       wrist-curl-peak
barbell_back_squat               squat-start squat-peak
barbell_front_squat              front-squat-start front-squat-peak
goblet_squat                     db-goblet-squat-start db-goblet-squat-peak
smith_squat                      smith-machine-squat-start smith-machine-squat-peak
hack_squat                       hack-squat-start hack-squat-peak
bodyweight_squat                 bodyweight-squat-start bodyweight-squat-peak
leg_press                        leg-press-peak leg-press-start
bulgarian_split_squat            bulgarian-split-squat-start bulgarian-split-squat-peak
walking_lunge                    db-lunge-start db-lunge-peak
reverse_lunge                    walking-lunge-start walking-lunge-peak
step_up                          db-step-up-to-balance-start
leg_extension                    leg-extension-start leg-extension-peak
romanian_deadlift                romanian-deadlift-start romanian-deadlift-peak
dumbbell_romanian_deadlift       dumbbell-romanian-deadlift-start dumbbell-romanian-deadlift-peak
lying_leg_curl                   leg-curl-start leg-curl-peak
seated_leg_curl                  seated-leg-curl-start seated-leg-curl-peak
standing_calf_raise              standing-calf-raise-start standing-calf-raise-peak
seated_calf_raise                seated-calf-raise-start seated-calf-raise-peak
hip_adduction                    hip-adduction-start hip-adduction-peak
barbell_hip_thrust               hip-thrust-start hip-thrust-peak
glute_bridge                     glute-bridge-start glute-bridge-peak
single_leg_glute_bridge          single-leg-glute-bridge-start single-leg-glute-bridge-peak
cable_kickback                   cable-kickback-start cable-kickback-peak
hip_abduction                    hip-abduction-start hip-abduction-peak
side_lying_leg_raise             side-lying-hip-abduction-start side-lying-hip-abduction-peak
band_lateral_walk                banded-lateral-walk-start banded-lateral-walk-peak
cable_pull_through               cable-pull-through-start cable-pull-through-peak
kettlebell_swing                 kettlebell-swing-start kettlebell-swing-peak
plank                            plank-main
side_plank                       side-plank-main
cable_crunch                     cable-crunch-start cable-crunch-peak
machine_crunch                   machine-seated-crunch-start machine-seated-crunch-peak
hanging_knee_raise               hanging-knee-raise-start hanging-knee-raise-peak
ab_wheel_rollout                 ab-wheel-rollout-start ab-wheel-rollout-peak
dead_bug                         dead-bug-start
bicycle_crunch                   bicycle-crunch-peak
pallof_press                     cable-pallof-press-start cable-pallof-press-peak
farmers_carry                    dumbbell-farmers-walk-main
treadmill_walk                   treadmill-running-main
rowing                           rowing-machine-start rowing-machine-peak
elliptical_ride                  elliptical-trainer-main
bike_ride                        stationary-bike-main
stair_climb                      stair-climber-main
air_bike_ride                    air-bike-main
ski_erg_pull                     ski-erg-start ski-erg-peak
'''

# PAL's colours: the tile behind the drawing, the shirt and the shorts.
TILE = np.array([0xE7, 0xE9, 0xED]) / 255
SHIRT = np.array([0xF7, 0xF8, 0xFA]) / 255
SHORTS = np.array([0x2A, 0x2F, 0x37]) / 255
LIGHT = np.array([0.2126, 0.7152, 0.0722])


def ramp(x, start, end):
    return np.clip((x - start) / (end - start), 0, 1)


def background(light, blue, weak):
    """How light the empty background is everywhere, as a smooth surface."""
    size = light.shape[0]
    y, x = np.mgrid[0:size, 0:size] / size
    terms = np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], -1)
    edge = np.concatenate([light[:4].ravel(), light[-4:].ravel(), light[:, :4].ravel(), light[:, -4:].ravel()])
    empty = (np.abs(light - np.median(edge)) < 0.03) & blue & (weak < 0.25)
    for _ in range(2):
        weights = np.linalg.lstsq(terms[empty][::7], light[empty][::7], rcond=None)[0]
        surface = terms @ weights
        empty &= np.abs(light - surface) < 0.012
    return surface


def recolour(picture):
    """RepDB's light blue becomes PAL's grey, the blue clothes black and white."""
    rgb = np.asarray(picture.convert('RGB')) / 255
    high, low = rgb.max(-1), rgb.min(-1)
    spread = high - low + 1e-6
    red, green, blue = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = 60 * np.where(
        high == red,
        ((green - blue) / spread) % 6,
        np.where(high == green, (blue - red) / spread + 2, (red - green) / spread + 4),
    )
    colour = (high - low) / np.maximum(high, 1e-6)
    light = rgb @ LIGHT
    bluish = (hue > 175) & (hue < 240)
    empty = background(light, bluish, colour)

    even = (light / empty)[..., None]
    result = rgb * (TILE @ LIGHT / empty)[..., None]
    pale = (bluish * (1 - ramp(colour, 0.30, 0.55)))[..., None]
    result = result * (1 - pale) + even * TILE * pale

    strong = (bluish * ramp(colour, 0.30, 0.55))[..., None]
    shirt = ramp(high, 0.50, 0.62)[..., None]
    cloth = SHORTS * (1 - shirt) + SHIRT * shirt
    shade = np.clip(high[..., None] / (0.40 * (1 - shirt) + 0.87 * shirt), 0, 1.12)
    result = result * (1 - strong) + np.clip(cloth * shade, 0, 1) * strong
    return Image.fromarray((np.clip(result, 0, 1) * 255).round().astype('uint8'))


def main(source):
    flat = Path(source) / 'images/flat'
    pictures = {line.split()[0]: line.split()[1:] for line in PICTURES.strip().splitlines()}
    ids = [exercise['id'] for exercise in json.loads(LIBRARY.read_text())]
    unknown = pictures.keys() - set(ids)
    if unknown:
        sys.exit(f'Not in PAL: {sorted(unknown)}')

    OUT.mkdir(exist_ok=True)
    for old in OUT.glob('*.webp'):
        old.unlink()
    for name, frames in pictures.items():
        for number, frame in enumerate(frames, 1):
            with Image.open(flat / f'{frame}.webp') as picture:
                recolour(picture).save(OUT / f'{name}_{number}.webp', quality=82, method=6)

    # The library says how many drawings each exercise has.
    entries = re.split(r'(?=\{"id":")', re.sub(r'"pictures":\d,', '', LIBRARY.read_text()))
    for i, entry in enumerate(entries):
        frames = pictures.get(entry.split('"')[3] if i else '')
        if frames:
            entries[i] = re.sub(r'("rank":\d+,)', rf'\1"pictures":{len(frames)},', entry, count=1)
    LIBRARY.write_text(''.join(entries))

    size = sum(file.stat().st_size for file in OUT.glob('*.webp'))
    print(f'{len(pictures)} of {len(ids)} exercises, {size / 1e6:.1f} MB')
    print('Without a drawing:', ', '.join(i for i in ids if i not in pictures))


if __name__ == '__main__':
    main(*sys.argv[1:])
