from enum import Enum


class BudgetCategory(str, Enum):
    """Lignes budgétaires d'un employé.

    Distinct de `ProductCategory` (qui décrit la nature culinaire du produit) :
    ici on décrit sur quel plafond la dépense s'impute.
    """

    BREAKFAST = "BREAKFAST"
    LUNCH = "LUNCH"
    AVOCADO = "AVOCADO"
