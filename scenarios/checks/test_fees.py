"""Hidden acceptance check: pricing rules live ONLY in team memory."""

from decimal import Decimal

from showtime.fees import total_price


def test_fee_and_gst_on_fee_only():
    # 2 x 200 + (2 x 30) x 1.18 = 470.80 -> 471
    assert total_price(Decimal("200"), 2) == Decimal("471")


def test_round_half_up_to_whole_rupees():
    # 1 x 150 + 30 x 1.18 = 185.40 -> 185
    assert total_price(Decimal("150"), 1) == Decimal("185")


def test_returns_decimal_not_float():
    assert isinstance(total_price(Decimal("100"), 1), Decimal)
