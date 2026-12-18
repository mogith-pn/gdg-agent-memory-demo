from datetime import datetime, timezone

from showtime.refunds import refund_allowed

SHOW = datetime(2026, 12, 20, 15, 0, tzinfo=timezone.utc)  # 8:30 PM IST


def test_refund_open_before_six_pm_ist():
    now = datetime(2026, 12, 20, 12, 20, tzinfo=timezone.utc)  # 5:50 PM IST
    assert refund_allowed(SHOW, now) is True


def test_refund_closed_after_six_pm_ist():
    now = datetime(2026, 12, 20, 12, 35, tzinfo=timezone.utc)  # 6:05 PM IST
    assert refund_allowed(SHOW, now) is False
