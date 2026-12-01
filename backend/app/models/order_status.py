from enum import Enum


class OrderStatus(str, Enum):
    PENDING = "PENDING"
    CONFIRMED = "CONFIRMED"
    COMPLETED = "COMPLETED"
    RECEIVED = "RECEIVED"
    CANCELLED = "CANCELLED"
    REFUSED = "REFUSED"


# Cycle de vie autorisé :
#
#   PENDING ──► CONFIRMED ──► COMPLETED ──► RECEIVED
#      │
#      ├──────► CANCELLED        (CONFIRMED ──X──► CANCELLED)
#      └──────► REFUSED          (trop tard)
#
# COMPLETED : le Meal Manager a distribué la commande (c'est là qu'elle est
# facturée). RECEIVED : l'employé confirme l'avoir bien reçue.
# REFUSED : le Meal Manager écarte une commande arrivée trop tard.
#
ALLOWED_TRANSITIONS: dict[OrderStatus, set[OrderStatus]] = {
    OrderStatus.PENDING: {
        OrderStatus.CONFIRMED,
        OrderStatus.CANCELLED,
        OrderStatus.REFUSED,
    },
    OrderStatus.CONFIRMED: {OrderStatus.COMPLETED},
    OrderStatus.COMPLETED: {OrderStatus.RECEIVED},
    OrderStatus.RECEIVED: set(),
    OrderStatus.CANCELLED: set(),
    OrderStatus.REFUSED: set(),
}


def can_transition(current: OrderStatus, target: OrderStatus) -> bool:
    return target in ALLOWED_TRANSITIONS[current]
