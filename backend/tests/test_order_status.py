import pytest

from app.models.order_status import ALLOWED_TRANSITIONS, OrderStatus, can_transition


@pytest.mark.parametrize(
    "current, target",
    [
        (OrderStatus.PENDING, OrderStatus.CONFIRMED),
        (OrderStatus.PENDING, OrderStatus.CANCELLED),
        (OrderStatus.PENDING, OrderStatus.REFUSED),
        (OrderStatus.CONFIRMED, OrderStatus.COMPLETED),
        (OrderStatus.COMPLETED, OrderStatus.RECEIVED),
    ],
)
def test_transitions_autorisees(current, target):
    assert can_transition(current, target)


@pytest.mark.parametrize(
    "current, target",
    [
        (OrderStatus.PENDING, OrderStatus.COMPLETED),
        (OrderStatus.CONFIRMED, OrderStatus.CANCELLED),
        (OrderStatus.CONFIRMED, OrderStatus.PENDING),
        (OrderStatus.COMPLETED, OrderStatus.CANCELLED),
        (OrderStatus.CANCELLED, OrderStatus.PENDING),
        (OrderStatus.CONFIRMED, OrderStatus.RECEIVED),
        (OrderStatus.RECEIVED, OrderStatus.COMPLETED),
        (OrderStatus.CONFIRMED, OrderStatus.REFUSED),
        (OrderStatus.REFUSED, OrderStatus.CONFIRMED),
    ],
)
def test_transitions_interdites(current, target):
    assert not can_transition(current, target)


@pytest.mark.parametrize("final", [OrderStatus.RECEIVED, OrderStatus.CANCELLED, OrderStatus.REFUSED])
def test_les_etats_finaux_n_ont_aucune_sortie(final):
    assert ALLOWED_TRANSITIONS[final] == set()


def test_chaque_statut_est_decrit():
    assert set(ALLOWED_TRANSITIONS) == set(OrderStatus)
