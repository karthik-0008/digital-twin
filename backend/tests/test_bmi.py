from app.services.bmi import calculate_bmi


def test_known_values():
    assert calculate_bmi(68, 172) == 23.0
    assert calculate_bmi(70, 175) == 22.9
    assert calculate_bmi(100, 180) == 30.9


def test_missing_values_give_none():
    assert calculate_bmi(None, 170) is None
    assert calculate_bmi(70, None) is None
    assert calculate_bmi(0, 170) is None
    assert calculate_bmi(70, 0) is None


def test_result_has_one_decimal():
    assert calculate_bmi(65.5, 170.5) == round(65.5 / (1.705**2), 1)