#!/usr/bin/env python3
from __future__ import annotations

from dataclasses import dataclass
from itertools import product
from math import cos, pi
from typing import Dict, Iterable, Optional, Tuple


def mm(x: float) -> float:
    return x * 1e-3


def mm2(x: float) -> float:
    return x * 1e-6


# ============================================================
# Patched analytical model with proportional enclosure
# ============================================================

T_INF_C = 40.0
G_SOLAR = 1000.0
ALPHA_SOLAR = 0.8
U_EXT = 10.0
H_CB = 3000.0

K_BOX = 205.0
K_SP = 205.0
KX_PCB = 33.0
KZ_PCB = 0.338

PCB_L = mm(167.55)
PCB_W = mm(111.15)
PCB_W_HALF = PCB_W / 2.0
T_PCB = mm(2.155)

Q_TOTAL = 30.4
Q_HALF = Q_TOTAL / 2.0
Q3_TOTAL = 16.0
Q3_HALF = Q3_TOTAL / 2.0

Q1 = 3.0
Q2 = 1.4
Q4 = 0.65
Q5 = 0.5
Q_PCB_TOTAL = 1.0
Q_PCB_HALF = Q_PCB_TOTAL / 2.0

TC_MAX = {
    "U1": 115.25,
    "U2": 81.06,
    "U3": 85.00,
    "U4": 123.21,
    "U5": 104.85,
}

U3_W = mm(50.5)
U3_L = mm(50.5)
U3_H = mm(12.5)

A_U1 = mm2(15.0 * 15.0)
A_U2 = mm2(8.15 * 8.15)
A_U4 = mm2(9.0 * 15.0)
A_U5 = mm2(12.0 * 12.0)

# Strip heights
Y1 = mm(35.68)   # U5
Y2 = mm(64.12)   # U3
Y3 = mm(24.19)   # U4
Y4 = mm(23.68)   # U1
Y5 = mm(19.98)   # U2
Y_H = Y1 + Y2 + Y3 + Y4 + Y5

# In-plane lateral cross sections
A1_LAT = Y1 * T_PCB
A3_LAT = Y3 * T_PCB
A4_LAT = Y4 * T_PCB
A5_LAT = Y5 * T_PCB

# Bottom-contact half-board areas
A1_VERT = Y1 * PCB_W_HALF
A3_VERT = Y3 * PCB_W_HALF
A4_VERT = Y4 * PCB_W_HALF
A5_VERT = Y5 * PCB_W_HALF

# Distributed PCB losses by strip
Q_PCB_1 = Q_PCB_HALF * (Y1 / Y_H)
Q_PCB_3 = Q_PCB_HALF * (Y3 / Y_H)
Q_PCB_4 = Q_PCB_HALF * (Y4 / Y_H)
Q_PCB_5 = Q_PCB_HALF * (Y5 / Y_H)

Q5A_STAR = Q5 + Q_PCB_1 / 2.0
Q5B_STAR = Q5 + Q_PCB_1 / 2.0
Q4A_STAR = Q4 + Q_PCB_3 / 2.0
Q4B_STAR = Q4 + Q_PCB_3 / 2.0
Q1_STAR = Q1 + Q_PCB_4
Q2_STAR = Q2 + Q_PCB_5

# Half-board x distances from prior model
ROW4_X0 = mm(13.89)
ROW4_DX = mm(27.79)
X_5A = ROW4_X0
X_5B = ROW4_X0 + ROW4_DX
X_4A = ROW4_X0
X_4B = ROW4_X0 + ROW4_DX
X_1 = mm(27.79)
X_2 = mm(27.79)

# Baseline enclosure proportions
L_ENV_0 = mm(190.0)
W_ENV_0 = mm(130.0)
H_ENV_0 = mm(30.0)


@dataclass(frozen=True)
class Design:
    s: float       # footprint scale
    r: float       # height scale
    t_box: float
    L_sp: float
    t_sp: float
    A_mount: float


def actual_dimensions(d: Design) -> Tuple[float, float, float]:
    L_env = d.s * L_ENV_0
    W_env = d.s * W_ENV_0
    H_env = d.r * H_ENV_0
    return L_env, W_env, H_env


def derive(d: Design) -> Dict[str, float]:
    L_env, W_env, H_env = actual_dimensions(d)

    L_int = L_env - 2.0 * d.t_box
    W_int = W_env - 2.0 * d.t_box
    H_int = H_env - 2.0 * d.t_box

    W_sp = W_int
    A_ext = 2.0 * (L_env * W_env + L_env * H_env + W_env * H_env)
    A_proj = L_env * W_env * cos(pi / 4.0)

    L_sp3 = max((W_sp - U3_W) / 2.0, 0.0)
    w_sp3 = d.L_sp

    max_mount = 2.0 * L_int * H_int

    return {
        "L_env": L_env,
        "W_env": W_env,
        "H_env": H_env,
        "L_int": L_int,
        "W_int": W_int,
        "H_int": H_int,
        "W_sp": W_sp,
        "A_ext": A_ext,
        "A_proj": A_proj,
        "L_sp3": L_sp3,
        "w_sp3": w_sp3,
        "max_mount": max_mount,
        "box_volume": L_env * W_env * H_env,
    }


def geometry_ok(d: Design, g: Dict[str, float]) -> bool:
    return all([
        g["L_int"] > 0.0,
        g["W_int"] > 0.0,
        g["H_int"] > 0.0,
        g["L_int"] >= PCB_L,
        g["W_int"] >= PCB_W,
        g["W_sp"] >= U3_W,
        d.L_sp <= g["L_int"],
        d.L_sp >= U3_L,
        g["H_int"] >= (U3_H + d.t_sp),
        d.A_mount > 0.0,
        d.A_mount <= g["max_mount"],
    ])


def parallel(r1: float, r2: float) -> float:
    return 1.0 / (1.0 / r1 + 1.0 / r2)


def compute_temperatures(d: Design) -> Optional[Dict[str, float]]:
    g = derive(d)
    if not geometry_ok(d, g):
        return None

    T_box = T_INF_C + (Q_TOTAL + G_SOLAR * ALPHA_SOLAR * g["A_proj"]) / (U_EXT * g["A_ext"])

    R_cond_box = d.t_box / (K_BOX * d.A_mount)
    T_m = T_box + Q_HALF * R_cond_box

    R_sp3 = g["L_sp3"] / (K_SP * d.t_sp * g["w_sp3"]) if d.t_sp > 0.0 and g["w_sp3"] > 0.0 else float("inf")
    T_c3 = T_m + Q3_HALF * R_sp3

    R_lat_5a = X_5A / (KX_PCB * A1_LAT)
    R_lat_5b = X_5B / (KX_PCB * A1_LAT)
    R_lat_4a = X_4A / (KX_PCB * A3_LAT)
    R_lat_4b = X_4B / (KX_PCB * A3_LAT)
    R_lat_1  = X_1  / (KX_PCB * A4_LAT)
    R_lat_2  = X_2  / (KX_PCB * A5_LAT)

    R_vert_1 = T_PCB / (KZ_PCB * A1_VERT)
    R_vert_3 = T_PCB / (KZ_PCB * A3_VERT)
    R_vert_4 = T_PCB / (KZ_PCB * A4_VERT)
    R_vert_5 = T_PCB / (KZ_PCB * A5_VERT)

    R_eq_5a = parallel(R_lat_5a, R_vert_1)
    R_eq_5b = parallel(R_lat_5b, R_vert_1)
    R_eq_4a = parallel(R_lat_4a, R_vert_3)
    R_eq_4b = parallel(R_lat_4b, R_vert_3)
    R_eq_1  = parallel(R_lat_1,  R_vert_4)
    R_eq_2  = parallel(R_lat_2,  R_vert_5)

    T_pcb_5a = T_m + Q5A_STAR * R_eq_5a
    T_pcb_5b = T_m + Q5B_STAR * R_eq_5b
    T_pcb_4a = T_m + Q4A_STAR * R_eq_4a
    T_pcb_4b = T_m + Q4B_STAR * R_eq_4b
    T_pcb_1  = T_m + Q1_STAR  * R_eq_1
    T_pcb_2  = T_m + Q2_STAR  * R_eq_2

    T_c5a = T_pcb_5a + Q5 / (H_CB * A_U5)
    T_c5b = T_pcb_5b + Q5 / (H_CB * A_U5)
    T_c4a = T_pcb_4a + Q4 / (H_CB * A_U4)
    T_c4b = T_pcb_4b + Q4 / (H_CB * A_U4)
    T_c1  = T_pcb_1  + Q1 / (H_CB * A_U1)
    T_c2  = T_pcb_2  + Q2 / (H_CB * A_U2)

    out = dict(g)
    out.update({
        "R_cond_box": R_cond_box,
        "T_box": T_box,
        "T_m": T_m,
        "R_sp3": R_sp3,
        "T_c3": T_c3,
        "R_eq_5a": R_eq_5a,
        "R_eq_5b": R_eq_5b,
        "R_eq_4a": R_eq_4a,
        "R_eq_4b": R_eq_4b,
        "R_eq_1": R_eq_1,
        "R_eq_2": R_eq_2,
        "T_c5a": T_c5a,
        "T_c5b": T_c5b,
        "T_c4a": T_c4a,
        "T_c4b": T_c4b,
        "T_c1": T_c1,
        "T_c2": T_c2,
    })
    return out


def margins(t: Dict[str, float]) -> Dict[str, float]:
    return {
        "U3": TC_MAX["U3"] - t["T_c3"],
        "U1": TC_MAX["U1"] - t["T_c1"],
        "U2": TC_MAX["U2"] - t["T_c2"],
        "U4a": TC_MAX["U4"] - t["T_c4a"],
        "U4b": TC_MAX["U4"] - t["T_c4b"],
        "U5a": TC_MAX["U5"] - t["T_c5a"],
        "U5b": TC_MAX["U5"] - t["T_c5b"],
    }


def worst_margin(t: Dict[str, float]) -> float:
    return min(margins(t).values())


def search_best(ranges: Dict[str, Iterable[float]]) -> Tuple[Design, Dict[str, float]]:
    keys = list(ranges.keys())
    best_design = None
    best_temps = None
    best_value = -1e99

    for combo in product(*(ranges[k] for k in keys)):
        d = Design(**dict(zip(keys, combo)))
        t = compute_temperatures(d)
        if t is None:
            continue
        w = worst_margin(t)
        if w > best_value:
            best_value = w
            best_design = d
            best_temps = t

    return best_design, best_temps


if __name__ == "__main__":
    ranges = {
        "s": [0.95, 1.00, 1.10, 1.20, 1.30, 1.40, 1.60, 1.80, 2.00],
        "r": [0.8, 1.0, 1.2, 1.5, 2.0, 2.5, 3.0],
        "t_box": [mm(v) for v in (1.0, 1.5, 2.0, 3.0)],
        "L_sp": [mm(v) for v in (60, 80, 100, 120, 140, 160, 180)],
        "t_sp": [mm(v) for v in (1.0, 1.5, 2.0, 3.0, 4.0, 5.0)],
        "A_mount": [v * 1e-4 for v in (5, 10, 20, 40, 60, 80, 100, 120, 150, 180, 220)],
    }

    d, t = search_best(ranges)
    print("Best proportional design found")
    print(d)

    print("\nActual enclosure dimensions [mm]")
    for key in ["L_env", "W_env", "H_env", "L_int", "W_int", "H_int"]:
        print(f"{key}: {t[key]*1e3:.3f}")

    print("\nTemperatures [degC]")
    for key in ["T_box", "T_m", "T_c3", "T_c1", "T_c2", "T_c4a", "T_c4b", "T_c5a", "T_c5b"]:
        print(f"{key}: {t[key]:.3f}")

    print("\nMargins [degC]")
    for key, value in margins(t).items():
        print(f"{key}: {value:.3f}")

    print("\nChosen spreader / mount parameters")
    print(f"L_sp [mm]: {d.L_sp*1e3:.3f}")
    print(f"t_sp [mm]: {d.t_sp*1e3:.3f}")
    print(f"A_mount [m^2]: {d.A_mount:.6f}")

    print("\nDerived parameters")
    for key in ["A_ext", "A_proj", "L_sp3", "R_cond_box", "R_sp3"]:
        print(f"{key}: {t[key]:.6g}")

    print("\nEquivalent strip resistances [K/W]")
    for key in ["R_eq_5a", "R_eq_5b", "R_eq_4a", "R_eq_4b", "R_eq_1", "R_eq_2"]:
        print(f"{key}: {t[key]:.6g}")
