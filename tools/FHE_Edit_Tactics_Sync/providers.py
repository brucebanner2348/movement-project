"""Online football data providers (ESPN Public JSON API + optional polite FotMob SSR check)."""

from __future__ import annotations

import hashlib
import json
import re
import time
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import requests
from rapidfuzz import fuzz, process
from unidecode import unidecode

USER_AGENT = "FHE-EditTacticsSync/1.0 (local PES/FL tactics sync tool)"

LEAGUE_GROUPS: Dict[str, List[str]] = {
    "top5": ["eng.1", "esp.1", "ita.1", "ger.1", "fra.1"],
    "euro": [
        "eng.1", "eng.2", "esp.1", "esp.2", "ita.1", "ita.2",
        "ger.1", "ger.2", "fra.1", "fra.2", "ned.1", "por.1",
        "bel.1", "sco.1", "tur.1", "gre.1", "aut.1", "sui.1",
    ],
    "all": [
        "eng.1", "eng.2", "esp.1", "esp.2", "ita.1", "ita.2",
        "ger.1", "ger.2", "fra.1", "fra.2", "ned.1", "por.1",
        "bel.1", "sco.1", "tur.1", "gre.1", "aut.1", "sui.1",
        "bra.1", "arg.1", "usa.1", "mex.1", "jpn.1",
    ],
}

ALIASES = {
    "psg": "paris saint germain",
    "man utd": "manchester united",
    "man city": "manchester city",
    "inter": "internazionale",
    "inter milan": "internazionale",
    "ac milan": "milan",
    "spurs": "tottenham hotspur",
    "wolves": "wolverhampton wanderers",
    "bayern": "bayern munich",
    "bayern munchen": "bayern munich",
    "athletic bilbao": "athletic club",
    "atletico": "atletico madrid",
    "sporting cp": "sporting lisbon",
    "rb leipzig": "leipzig",
    "leverkusen": "bayer leverkusen",
    "dortmund": "borussia dortmund",
    "gladbach": "borussia monchengladbach",
}

_STRIP_TOKENS = re.compile(
    r"\b(fc|cf|ac|as|rc|ss|fk|sk|sc|sd|ca|afc|se|rsc|sv|bk|us|ec|cd|csd|gd|"
    r"calcio|club|ud|kv|aa|cs|ogc|rcd|gnk|acp|de|cfc|sfc|if|ks|jk|vfb|bsc|"
    r"krc|deportivo|ssc|acf|lr|fsv|tsg|bv|srl)\b"
)


def normalize_name(name: str) -> str:
    s = unidecode(name or "").lower().replace("&", " and ")
    s = re.sub(r"[^a-z0-9]+", " ", s).strip()
    if s in ALIASES:
        s = ALIASES[s]
    s = _STRIP_TOKENS.sub(" ", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s


def _safe_float(val: object) -> Optional[float]:
    if val is None:
        return None
    try:
        return float(str(val).replace("%", "").strip())
    except ValueError:
        return None


class ESPNFootballProvider:
    """Fetches public ESPN soccer team lists, season schedules, and match boxscores."""

    BASE = "https://site.api.espn.com/apis/site/v2/sports/soccer"

    def __init__(self, cache_dir: Path, delay_sec: float = 0.18, timeout_sec: int = 18):
        self.cache_dir = cache_dir / "espn"
        self.cache_dir.mkdir(parents=True, exist_ok=True)
        self.delay_sec = delay_sec
        self.timeout_sec = timeout_sec
        self._last_req = 0.0
        self.session = requests.Session()
        self.session.headers.update({"User-Agent": USER_AGENT})

    def _get_json(self, url: str, ttl_hours: float = 24.0) -> Optional[Dict]:
        key = hashlib.sha1(url.encode("utf-8")).hexdigest()
        fp = self.cache_dir / f"{key}.json"
        if fp.exists() and (ttl_hours <= 0 or (time.time() - fp.stat().st_mtime) < ttl_hours * 3600):
            try:
                return json.loads(fp.read_text(encoding="utf-8"))
            except Exception:
                pass
        wait = self.delay_sec - (time.monotonic() - self._last_req)
        if wait > 0:
            time.sleep(wait)
        self._last_req = time.monotonic()
        try:
            r = self.session.get(url, timeout=self.timeout_sec)
            if r.status_code != 200:
                return None
            data = r.json()
            fp.write_text(json.dumps(data), encoding="utf-8")
            return data
        except Exception:
            return None

    def build_team_index(self, leagues: List[str]) -> Tuple[List[Dict], Dict[str, int]]:
        """Load team catalog across selected ESPN leagues."""
        teams: List[Dict] = []
        seen = set()
        for lg in leagues:
            j = self._get_json(f"{self.BASE}/{lg}/teams?limit=100", ttl_hours=72)
            if not j:
                continue
            for sp in j.get("sports", []):
                for lobj in sp.get("leagues", []):
                    for item in lobj.get("teams", []):
                        t = item.get("team") or {}
                        eid = str(t.get("id", ""))
                        if not eid or (lg, eid) in seen:
                            continue
                        seen.add((lg, eid))
                        disp = t.get("displayName") or t.get("name") or ""
                        teams.append({
                            "league": lg,
                            "espn_id": eid,
                            "name": disp,
                            "short": t.get("shortDisplayName") or "",
                            "norm": normalize_name(disp),
                        })
        norm_map = {t["norm"]: i for i, t in enumerate(teams) if t["norm"]}
        return teams, norm_map

    def match_team(self, edit_name: str, teams: List[Dict], norm_map: Dict[str, int], min_score: int = 86) -> Optional[Dict]:
        nk = normalize_name(edit_name)
        if not nk:
            return None
        if nk in norm_map:
            return teams[norm_map[nk]]
        # Compact no-space check (e.g. "stetienne" / "saintetienne")
        compact = nk.replace(" ", "")
        for i, t in enumerate(teams):
            if t["norm"].replace(" ", "") == compact:
                return t
        choices = {i: t["norm"] for i, t in enumerate(teams) if t["norm"]}
        hit = process.extractOne(nk, choices, scorer=fuzz.token_sort_ratio)
        if hit and hit[1] >= min_score:
            return teams[hit[2]]
        return None

    def fetch_team_matches(
        self,
        league: str,
        espn_id: str,
        season: int,
        since: Optional[str] = None,
        until: Optional[str] = None,
        max_matches: int = 12,
    ) -> List[Dict]:
        """Fetch finished match boxscores + formations for one team in a given season/window."""
        sched = self._get_json(f"{self.BASE}/{league}/teams/{espn_id}/schedule?season={season}", ttl_hours=12)
        if not sched:
            return []

        finished: List[Tuple[str, str]] = []
        for ev in sched.get("events", []):
            comp = (ev.get("competitions") or [{}])[0]
            st = (comp.get("status") or {}).get("type") or {}
            if not st.get("completed"):
                continue
            dt = str(ev.get("date") or "")[:10]
            if since and dt < since:
                continue
            if until and dt > until:
                continue
            finished.append((dt, str(ev.get("id"))))

        # Prefer most recent matches within the requested window
        finished.sort(key=lambda x: x[0], reverse=True)
        finished = finished[:max_matches]

        out: List[Dict] = []
        for dt, eid in finished:
            # Finished match summaries never change -> long cache TTL
            summ = self._get_json(f"{self.BASE}/{league}/summary?event={eid}", ttl_hours=24 * 365)
            if not summ:
                continue
            parsed = self._parse_summary(summ, espn_id, dt, eid)
            if parsed:
                out.append(parsed)
        return out

    @staticmethod
    def _parse_summary(summ: Dict, target_id: str, date_str: str, event_id: str) -> Optional[Dict]:
        box_teams = (summ.get("boxscore") or {}).get("teams") or []
        if len(box_teams) != 2:
            return None

        me, opp = None, None
        for bt in box_teams:
            tid = str((bt.get("team") or {}).get("id", ""))
            st = {x.get("name"): _safe_float(x.get("displayValue")) for x in (bt.get("statistics") or [])}
            if tid == str(target_id):
                me = st
            else:
                opp = st
        if me is None or opp is None:
            return None
        if me.get("possessionPct") is None or me.get("totalPasses") is None:
            return None

        formation = None
        for ro in (summ.get("rosters") or []):
            if str((ro.get("team") or {}).get("id", "")) == str(target_id):
                formation = ro.get("formation")
                break

        return {
            "event_id": event_id,
            "date": date_str,
            "formation": formation,
            "possession_pct": me.get("possessionPct"),
            "total_passes": me.get("totalPasses"),
            "pass_pct": me.get("passPct"),
            "total_long_balls": me.get("totalLongBalls"),
            "total_crosses": me.get("totalCrosses"),
            "total_shots": me.get("totalShots"),
            "opp_shots": opp.get("totalShots"),
            "total_tackles": me.get("totalTackles"),
            "interceptions": me.get("interceptions"),
            "fouls_committed": me.get("foulsCommitted"),
            "total_clearances": me.get("totalClearance"),
            "opp_passes": opp.get("totalPasses"),
            "opp_offsides": opp.get("offsides"),
        }


class FotMobOptionalSSR:
    """Optional polite reader for public FotMob team overview SSR HTML (__NEXT_DATA__).

    Never bypasses Turnstile/CAPTCHA/403; disables itself automatically if blocked.
    """

    def __init__(self, timeout_sec: int = 16):
        self.timeout_sec = timeout_sec
        self.blocked = False
        self.session = requests.Session()
        self.session.headers.update({"User-Agent": USER_AGENT})

    def fetch_recent_formation(self, fotmob_id: int, slug: str) -> Optional[str]:
        if self.blocked:
            return None
        url = f"https://www.fotmob.com/teams/{fotmob_id}/overview/{slug}"
        try:
            r = self.session.get(url, timeout=self.timeout_sec)
            if r.status_code in (403, 429):
                self.blocked = True
                return None
            if r.status_code != 200:
                return None
            m = re.search(rb'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', r.content, re.S)
            if not m:
                return None
            props = json.loads(m.group(1))["props"]["pageProps"]
            team = props.get("fallback", {}).get(f"team-{fotmob_id}", {})
            return ((team.get("overview") or {}).get("lastLineupStats") or {}).get("formation")
        except Exception:
            return None
