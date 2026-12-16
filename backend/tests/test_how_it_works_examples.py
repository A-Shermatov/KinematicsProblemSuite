"""Примеры со страницы «Как это работает» (frontend/packages/shared/src/content/howItWorks.ts, раздел «answer»).

Если тест упал, поменялась автопроверка — поправьте текст страницы на всех трёх языках.
"""

import pytest

from app.modules.solutions.checker import check_answer


def number(student: str, expected: str, unit: str | None, tolerance: float = 0.01) -> bool:
    return check_answer(student, expected=expected, answer_type="number", unit=unit, tolerance=tolerance).correct


@pytest.mark.parametrize("student", ["12.5", "12,5"])
def test_decimal_point_or_comma(student: str) -> None:
    assert number(student, "12.5", None)


@pytest.mark.parametrize("student", ["1,2·10^3", "1.2*10^3", "1.2x10^3", "1.2e3"])
def test_powers_of_ten(student: str) -> None:
    assert number(student, "1200", None)


def test_power_of_ten_needs_multiplication_sign() -> None:
    assert not number("1,2 10^3", "1200", None)


def test_simple_fraction() -> None:
    assert number("3/4", "0.75", None)


@pytest.mark.parametrize("student", ["20", "20 м/с", "72 км/ч", "2000 см/с", "20 m/s", "72 km/h", "2000 cm/s"])
def test_units_are_converted(student: str) -> None:
    assert number(student, "20", "м/с")


def test_one_percent_by_default() -> None:
    assert number("20.19", "20", "м/с")
    assert not number("20.3", "20", "м/с")


@pytest.mark.parametrize(
    ("student", "unit"), [("2 м/с^2", "м/с²"), ("2 м/с²", "м/с^2"), ("3 Н·м", "Н*м"), ("3 Н*м", "Н·м")]
)
def test_powers_and_products_in_units(student: str, unit: str) -> None:
    assert number(student, student.split()[0], unit)


@pytest.mark.parametrize(
    ("student", "expected", "unit"),
    [
        ("1 км", "1000", "м"),
        ("10 дм", "1", "м"),
        ("100 см", "1", "м"),
        ("1000 мм", "1", "м"),
        ("1000 г", "1", "кг"),
        ("1 т", "1000", "кг"),
        ("1000 мс", "1", "с"),
        ("1 мин", "60", "с"),
        ("1 ч", "3600", "с"),
        ("1000 Дж", "1", "кДж"),
        ("1000 Вт", "1", "кВт"),
        ("5 Гц", "5", "Гц"),
        ("1 рад", "1", "рад"),
        ("5 Н", "5", "Н"),
    ],
)
def test_listed_units_are_understood(student: str, expected: str, unit: str) -> None:
    assert number(student, expected, unit)


def test_unknown_units_only_as_written_in_task() -> None:
    assert number("100 Па", "100", "Па")
    assert not number("100 кПа", "100000", "Па")
    # Таджикское «соат» не переводится — на странице это сказано.
    assert not number("72 км/соат", "20", "м/с")


def test_wrong_dimension_message() -> None:
    result = check_answer("20 м", expected="20", answer_type="number", unit="м/с", tolerance=0.01)
    assert not result.correct
    assert result.feedback == "Неверная размерность ответа"


def test_text_answers_ignore_case_and_yo() -> None:
    assert check_answer("ВВЕРХ", expected="вверх", answer_type="text", unit=None, tolerance=0.01).correct
    assert check_answer("ёж", expected="еж", answer_type="text", unit=None, tolerance=0.01).correct
    assert check_answer("up", expected="вверх | up", answer_type="text", unit=None, tolerance=0.01).correct
