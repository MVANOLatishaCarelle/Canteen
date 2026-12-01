from enum import Enum


class ConsumptionStatus(str, Enum):
    """Cycle de vie d'une consommation.

    Un repas saisi directement au comptoir naît « SERVED ». Un repas commandé
    à l'avance suit : ORDERED → CONFIRMED → SERVED, ou ORDERED → CANCELLED.
    Seules les consommations SERVED comptent pour les dettes et les rapports.
    Pour les plafonds, les commandes pas encore servies comptent en plus au
    moment de commander.
    """

    ORDERED = "ORDERED"
    CONFIRMED = "CONFIRMED"
    SERVED = "SERVED"
    CANCELLED = "CANCELLED"
