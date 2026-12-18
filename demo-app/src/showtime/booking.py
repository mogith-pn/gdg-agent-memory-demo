"""Show times are stored in UTC and displayed to customers in IST."""

from datetime import datetime, timedelta


def to_ist(show_utc: datetime) -> datetime:
    """Convert a UTC show time to India time for the ticket."""
    return show_utc + timedelta(hours=5)


def ticket_label(movie: str, show_utc: datetime) -> str:
    ist = to_ist(show_utc)
    return f"{movie} | {ist:%d %b %Y, %I:%M %p} IST"
