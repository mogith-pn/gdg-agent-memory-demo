"""Refunds close at 6:00 PM IST on the day of the show."""

from datetime import datetime, time, timedelta

IST_OFFSET = timedelta(hours=5)
REFUND_CUTOFF = time(18, 0)


def refund_allowed(show_utc: datetime, now_utc: datetime) -> bool:
    show_day_ist = (show_utc + IST_OFFSET).date()
    now_ist = now_utc + IST_OFFSET
    if now_ist.date() < show_day_ist:
        return True
    return now_ist.date() == show_day_ist and now_ist.time() < REFUND_CUTOFF
