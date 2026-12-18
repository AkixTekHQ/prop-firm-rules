#!/usr/bin/env python3
"""Dollar limits of a prop firm program and the lot size that fits the room left today.

Simplified on purpose: the daily limit is a percentage of the initial balance, subtracted
from the balance at the daily reset. Some firms measure from equity or from the higher of
the two. Check your firm's page (see "source") before relying on the result."""
import argparse
import json
import math
import pathlib

DATA = pathlib.Path(__file__).resolve().parent.parent / "data" / "prop-firm-rules.json"


def limits(rule, balance, day_start, equity, peak=None):
    """Return (daily floor, max loss floor, room left) in account currency."""
    daily = day_start - balance * rule["daily_loss_pct"] / 100
    top = balance if rule["max_loss_type"] in ("static", "not stated") else max(balance, peak or day_start)
    floor = top - balance * rule["max_loss_pct"] / 100
    if "locks at initial balance" in rule["max_loss_type"]:
        floor = min(floor, balance)
    return daily, floor, max(0.0, equity - max(daily, floor))


def lots(room, stop_points, point_value, use_pct=100, step=0.01):
    """Largest lot size whose loss at the stop stays within use_pct of the room (no slippage or fees)."""
    raw = room * use_pct / 100 / (stop_points * point_value)
    return math.floor(raw / step + 1e-9) * step


def main():
    rules = {r["id"]: r for r in json.loads(DATA.read_text(encoding="utf-8"))["programs"]}
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("program", choices=sorted(rules))
    a.add_argument("--balance", type=float, required=True, help="initial account balance")
    a.add_argument("--day-start", type=float, help="balance at today's reset (default: initial balance)")
    a.add_argument("--equity", type=float, help="equity now (default: day start)")
    a.add_argument("--peak", type=float, help="highest balance the firm trails from (trailing programs)")
    a.add_argument("--stop-points", type=float, help="stop loss distance in points")
    a.add_argument("--point-value", type=float, help="value of one point for 1.00 lot, in account currency")
    a.add_argument("--use-pct", type=float, default=25, help="share of the remaining room to risk (default 25)")
    o = a.parse_args()
    r = rules[o.program]
    start = o.day_start if o.day_start is not None else o.balance
    equity = o.equity if o.equity is not None else start
    daily, floor, room = limits(r, o.balance, start, equity, o.peak)
    print(f"{r['program']}  (last verified {r['last_verified']}, {r['status']})")
    print(f"Daily loss floor : {daily:,.2f}")
    print(f"Max loss floor   : {floor:,.2f}  [{r['max_loss_type']}]")
    print(f"Room left now    : {room:,.2f}")
    if o.stop_points and o.point_value:
        print(f"Max lot size     : {lots(room, o.stop_points, o.point_value, o.use_pct):.2f}  (risking {o.use_pct:g}% of the room)")
    if r.get("note"):
        print("Note             :", r["note"])
    print("Source           :", r["source"])


if __name__ == "__main__":
    main()
