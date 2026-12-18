"""Hidden acceptance check: seating convention lives ONLY in team memory."""

from showtime.seats import seat_labels


def test_rows_skip_i_and_o():
    labels = seat_labels(16, 1)
    assert labels[:10] == ["A1", "B1", "C1", "D1", "E1", "F1", "G1", "H1", "J1", "K1"]
    assert labels[-1] == "R1"
    assert not any(label[0] in "IO" for label in labels)


def test_seat_numbers_start_at_one():
    assert seat_labels(1, 3) == ["A1", "A2", "A3"]
