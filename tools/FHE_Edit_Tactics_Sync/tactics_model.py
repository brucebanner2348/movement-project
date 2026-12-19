"""Convert aggregated match statistics into PES 2021 / FL27 GamePlan sliders."""

from __future__ import annotations

from collections import Counter
from typing import Dict, List, Tuple


def _clamp(v: float, lo: int, hi: int) -> int:
    return max(lo, min(hi, int(round(v))))


def aggregate_match_stats(matches: List[Dict]) -> Dict:
    """Aggregate normalized per-match team stat dicts into season/window averages."""
    n = len(matches)
    if n == 0:
        return {}

    def avg(key: str, default: float = 0.0) -> float:
        vals = [m[key] for m in matches if m.get(key) is not None]
        return sum(vals) / len(vals) if vals else default

    formations = Counter(m["formation"] for m in matches if m.get("formation"))
    return {
        "matches": n,
        "date_min": min(m["date"] for m in matches if m.get("date")),
        "date_max": max(m["date"] for m in matches if m.get("date")),
        "possession_pct": round(avg("possession_pct", 50.0), 1),
        "total_passes": round(avg("total_passes", 420.0), 1),
        "pass_pct": round(avg("pass_pct", 0.80), 3),
        "long_balls": round(avg("total_long_balls", 45.0), 1),
        "crosses": round(avg("total_crosses", 16.0), 1),
        "shots_for": round(avg("total_shots", 12.0), 1),
        "shots_against": round(avg("opp_shots", 12.0), 1),
        "tackles": round(avg("total_tackles", 14.0), 1),
        "interceptions": round(avg("interceptions", 8.0), 1),
        "fouls": round(avg("fouls_committed", 11.0), 1),
        "clearances": round(avg("total_clearances", 18.0), 1),
        "opp_passes": round(avg("opp_passes", 420.0), 1),
        "opp_offsides": round(avg("opp_offsides", 1.8), 2),
        "formations": dict(formations.most_common(4)),
        "primary_formation": formations.most_common(1)[0][0] if formations else None,
        "secondary_formation": formations.most_common(2)[1][0] if len(formations) >= 2 else None,
    }


def compute_sliders(agg: Dict) -> Tuple[Dict[str, int], int, str]:
    """Map aggregated match stats -> (PES sliders, FHE ProfileID 1..6, explanation string).

    All thresholds reflect real-match football distributions across 2018-2027 top-flight data:
      - atk_style: 1=Possession (>=51.5% poss OR high pass volume + low long-ball ratio), 0=Counter
      - atk_area:  1=Center (low cross rate per pass), 0=Wide (high cross rate)
      - def_style: 0=Frontline Pressure (high poss / low clearances / high opp_offsides / low opp_passes per action),
                   1=All-Out Defence
      - pressing:  0=Aggressive (low PPDA proxy & high defensive activity), 1=Conservative
      - support_range (1..10): shorter for high-possession/high-accuracy sides, longer for direct/counter sides
      - def_line (1..10): higher with possession dominance, shot dominance, opp_offsides, lower clearances
      - compactness (1..10): tighter for structured defensive/mid-block or top pressing sides
    """
    pos = agg["possession_pct"]
    passes = max(agg["total_passes"], 100.0)
    opp_passes = max(agg["opp_passes"], 100.0)
    lb_ratio = agg["long_balls"] / passes          # typical: 0.06 (City/Barca) .. 0.18 (direct)
    cross_ratio = agg["crosses"] / passes          # typical: 0.020 (central) .. 0.055 (wide)
    shot_diff = agg["shots_for"] - agg["shots_against"]
    def_actions = max(agg["tackles"] + agg["interceptions"] + agg["fouls"] * 0.45, 1.0)
    ppda_proxy = opp_passes / def_actions          # lower = more intense press (typical: 9 .. 24)
    clearances = agg["clearances"]                 # lower = higher block / less box defending
    opp_off = agg["opp_offsides"]

    # Binary team instructions (PES polarity verified against FHE & EDIT00000000)
    atk_style = 1 if (pos >= 52.0 or (pos >= 49.0 and lb_ratio < 0.095)) else 0
    atk_area = 1 if cross_ratio < 0.036 else 0

    frontline_score = (
        (pos - 50.0) * 0.14
        + (20.0 - clearances) * 0.08
        + (opp_off - 1.5) * 0.45
        + (16.5 - ppda_proxy) * 0.12
    )
    def_style = 0 if frontline_score >= 0.0 else 1

    # Aggressive pressing if opponent passes per defensive action are low or foul+tackle intensity is high
    pressing = 0 if (ppda_proxy <= 16.8 or (agg["tackles"] + agg["interceptions"]) >= 23.0) else 1

    # Numeric sliders (1..10)
    support_raw = 5.5 - (pos - 50.0) * 0.12 + (lb_ratio - 0.10) * 28.0 - (agg["pass_pct"] - 0.80) * 8.0
    support_range = _clamp(support_raw, 2, 9)

    def_line_raw = (
        5.5
        + (pos - 50.0) * 0.16
        + (18.0 - clearances) * 0.10
        + shot_diff * 0.12
        + (opp_off - 1.5) * 0.45
        + (0.5 if def_style == 0 else -0.6)
    )
    def_line = _clamp(def_line_raw, 2, 10)

    # Compactness: teams defending deep or pressing tightly stay compact
    compact_raw = (
        6.2
        + (17.0 - ppda_proxy) * 0.14
        + (0.7 if def_style == 1 and clearances >= 19.0 else 0.0)
        + (0.6 if pos >= 56.0 else 0.0)
        - (lb_ratio - 0.11) * 10.0
    )
    compactness = _clamp(compact_raw, 4, 9)

    # Map to FHE ProfileID (1..6) for optional teams.txt export
    if atk_style == 1 and def_style == 0 and def_line >= 8:
        profile_id = 1  # High-line possession
    elif atk_style == 1 and def_style == 0:
        profile_id = 2  # Balanced possession press
    elif atk_style == 0 and def_style == 0:
        profile_id = 4  # Direct/counter high press
    elif def_style == 1 and def_line <= 4:
        profile_id = 6  # Deep low block counter
    elif def_style == 1:
        profile_id = 5  # Mid-block counter
    else:
        profile_id = 3  # Balanced

    sliders = {
        "atk_style": atk_style,
        "atk_area": atk_area,
        "def_style": def_style,
        "pressing": pressing,
        "support_range": support_range,
        "def_line": def_line,
        "compactness": compactness,
    }
    why = (
        f"n={agg['matches']} pos={pos:.1f}% lb={lb_ratio*100:.1f}% cr={cross_ratio*100:.1f}% "
        f"ppda~{ppda_proxy:.1f} clr={clearances:.1f} off={opp_off:.1f} sdiff={shot_diff:+.1f} -> "
        f"{'Poss' if atk_style else 'Cntr'}/{'Ctr' if atk_area else 'Wide'}/"
        f"{'FLP' if def_style==0 else 'AOD'}/{'Aggr' if pressing==0 else 'Cons'} "
        f"SR={support_range} DL={def_line} CM={compactness}"
    )
    return sliders, profile_id, why
