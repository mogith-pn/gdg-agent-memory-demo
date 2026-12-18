from datetime import datetime, timezone

from showtime.booking import ticket_label, to_ist


def test_to_ist_adds_five_and_a_half_hours():
    show = datetime(2026, 12, 20, 13, 0, tzinfo=timezone.utc)
    assert to_ist(show).strftime("%H:%M") == "18:30"


def test_ticket_label_shows_ist_time():
    show = datetime(2026, 12, 20, 13, 0, tzinfo=timezone.utc)
    assert ticket_label("Ghajini", show) == "Ghajini | 20 Dec 2026, 06:30 PM IST"
