"""Crée les comptes de test (un par rôle) et un petit catalogue de produits.

Usage : python -m app.seed
Relançable sans risque : ce qui existe déjà est ignoré.
"""

import uuid
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal

from app.core.database import SessionLocal
from app.core.security import hash_password
from app.core.security import hash_fingerprint
from app.models.budget_category import BudgetCategory
from app.models.consumption import Consumption
from app.models.consumption_status import ConsumptionStatus
from app.models.daily_meal import DailyMeal
from app.models.department import Department
from app.models.user import User
from app.models.fingerprint import Fingerprint
from app.models.meal_status import MealStatus
from app.models.monthly_budget import MonthlyBudget
from app.models.order_status import OrderStatus
from app.models.order_type import OrderType
from app.models.product import Product
from app.models.product_category import ProductCategory
from app.models.role import UserRole
from app.services.order_service import ORDER_TYPE_CATEGORY
from app.repositories import (
    budget_repository,
    consumption_repository,
    daily_meal_repository,
    department_repository,
    employee_repository,
    order_repository,
    product_category_repository,
    product_repository,
    settings_repository,
    user_repository,
)


SEED_USERS = [
    ("admin@example.com", "Admin123!", UserRole.ADMIN),
    ("manager@example.com", "Manager123!", UserRole.MEAL_MANAGER),
    ("employee@example.com", "Employee123!", UserRole.EMPLOYEE),
]

# Catégories créées par défaut : l'Admin peut ensuite en ajouter, en
# renommer ou en supprimer librement depuis la console.
SEED_CATEGORIES = ["Plat principal", "Accompagnement", "Dessert", "Boisson", "Collation"]

SEED_PRODUCTS = [
    # nom, catégorie, ligne budgétaire, prix, disponible
    # Les produits du déjeuner n'ont pas de prix : le déjeuner a un prix
    # unique (SEED_LUNCH_PRICE), pour tout le menu du jour.
    ("Poulet DG", "Plat principal", BudgetCategory.LUNCH, None, True),
    ("Riz sauté au poisson", "Plat principal", BudgetCategory.LUNCH, None, True),
    ("Ndolé", "Plat principal", BudgetCategory.LUNCH, None, False),
    ("Plantains frits", "Accompagnement", BudgetCategory.LUNCH, None, True),
    ("Salade de fruits", "Dessert", BudgetCategory.BREAKFAST, "800.00", True),
    ("Jus de gingembre", "Boisson", BudgetCategory.BREAKFAST, "600.00", True),
    ("Eau minérale 50cl", "Boisson", BudgetCategory.BREAKFAST, "300.00", True),
    ("Beignets haricot", "Collation", BudgetCategory.BREAKFAST, "400.00", True),
    ("Avocat entier", "Accompagnement", BudgetCategory.AVOCADO, "700.00", True),
    ("Salade d'avocat", "Accompagnement", BudgetCategory.AVOCADO, "1200.00", True),
]

# Prix unique du déjeuner de démo, en BIF (modifiable ensuite par l'Admin).
SEED_LUNCH_PRICE = Decimal("3000.00")

# Un repas publié pour aujourd'hui, un brouillon pour demain.
SEED_MEALS = [
    (
        date.today(),
        "Menu du jour",
        ["Poulet DG", "Plantains frits", "Jus de gingembre"],
        MealStatus.PUBLISHED,
    ),
    (
        date.today() + timedelta(days=1),
        "Menu de demain (en préparation)",
        ["Riz sauté au poisson", "Salade de fruits"],
        MealStatus.DRAFT,
    ),
]

# Employés du réfectoire, avec le code d'empreinte de démo associé.
SEED_EMPLOYEES = [
    ("Latisha", "Mvano", "EMP-001", "Direction", "+257 79 000 001", "latisha.mvano@example.com", "FP-DEMO-EMP001"),
    ("Jean", "Kamga", "EMP-002", "Comptabilité", "+257 79 000 002", "jean.kamga@example.com", "FP-DEMO-EMP002"),
    ("Aline", "Ngo", "EMP-003", "Ressources humaines", None, None, None),
    # Le compte de démo « employé » reçoit une fiche : un seul utilisateur,
    # qui peut donc commander et consulter son budget.
    ("Employé", "Démo", "EMP-004", "Restauration", None, "employee@example.com", None),
]

# Plafonds mensuels en BIF, pour le mois en cours.
SEED_BUDGETS = {
    "breakfast_limit": Decimal("50000.00"),
    "lunch_limit": Decimal("80000.00"),
    "avocado_limit": Decimal("30000.00"),
    "global_limit": Decimal("150000.00"),
}

# Un mois de consommations pour EMP-001, afin que le calcul des dettes
# porte sur des données réalistes : petit-déjeuner et déjeuner (au prix
# unique) chaque jour ouvré, avocat les lundis et jeudis.
DEMO_CONSUMPTION_EMPLOYEE = "EMP-001"
DEMO_CONSUMPTIONS = [
    ("Jus de gingembre", None),          # tous les jours ouvrés
    ("Avocat entier", (0, 3)),           # lundi (0) et jeudi (3)
]

# Une commande déjà confirmée (hier) : pratique pour vérifier qu'une
# commande CONFIRMED ne peut plus être annulée.
# Chaque commande contient des lignes (produit, quantité).
SEED_ORDERS = [
    (
        "employee@example.com",
        OrderType.AVOCADO,
        date.today() - timedelta(days=1),
        OrderStatus.CONFIRMED,
        [("Avocat entier", 2)],
    ),
]


def main() -> None:
    db = SessionLocal()

    try:
        for email, password, role in SEED_USERS:
            if user_repository.get_by_email(db, email) is not None:
                print(f"= {email} ({role.value}) existe déjà")
                continue

            user_repository.create(
                db,
                email=email,
                password_hash=hash_password(password),
                role=role,
            )

            print(f"+ {email} / {password} ({role.value})")

        categories_by_name: dict[str, ProductCategory] = {}

        for name in SEED_CATEGORIES:
            category = product_category_repository.get_by_name(db, name)

            if category is None:
                category = product_category_repository.create(
                    db, ProductCategory(name=name)
                )
                print(f"+ catégorie « {name} »")
            else:
                print(f"= catégorie « {name} » existe déjà")

            categories_by_name[name] = category

        for name, category_name, budget_category, price, is_available in SEED_PRODUCTS:
            if product_repository.get_by_name(db, name) is not None:
                print(f"= produit « {name} » existe déjà")
                continue

            product_repository.create(
                db,
                Product(
                    name=name,
                    category_id=categories_by_name[category_name].id,
                    budget_category=budget_category,
                    price=Decimal(price) if price is not None else None,
                    is_available=is_available,
                ),
            )

            statut = "disponible" if is_available else "indisponible"
            prix = price if price is not None else "inclus au déjeuner"
            print(f"+ produit « {name} » — {prix} ({category_name}, {statut})")

        app_settings = settings_repository.get(db)

        if app_settings.lunch_price is None:
            app_settings.lunch_price = SEED_LUNCH_PRICE
            settings_repository.save(db, app_settings)
            print(f"+ prix du déjeuner : {SEED_LUNCH_PRICE} BIF")
        else:
            print(f"= prix du déjeuner déjà défini ({app_settings.lunch_price} BIF)")

        lunch_price = app_settings.lunch_price

        for service_date, description, product_names, meal_status in SEED_MEALS:
            if daily_meal_repository.get_by_date(db, service_date) is not None:
                print(f"= repas du {service_date} existe déjà")
                continue

            meal = DailyMeal(
                service_date=service_date,
                description=description,
                status=meal_status,
                published_at=(
                    datetime.now(timezone.utc)
                    if meal_status is MealStatus.PUBLISHED
                    else None
                ),
                products=[
                    product
                    for name in product_names
                    if (product := product_repository.get_by_name(db, name))
                ],
            )

            daily_meal_repository.create(db, meal)

            print(
                f"+ repas du {service_date} ({meal_status.value}) : "
                + ", ".join(product_names)
            )

        department_ids: dict[str, str] = {}

        for name in sorted({employee[3] for employee in SEED_EMPLOYEES}):
            department = department_repository.get_by_name(db, name)

            if department is None:
                department = department_repository.create(db, Department(name=name))
                print(f"+ département {name}")

            department_ids[name] = department.id

        for first_name, last_name, code, department, phone, email, fingerprint_code in SEED_EMPLOYEES:
            employee = employee_repository.get_by_code(db, code)

            if employee is None:
                # Si un compte existe déjà avec cet e-mail, la fiche lui est
                # rattachée (un seul utilisateur) ; sinon la personne est créée
                # sans compte : elle mange avec son empreinte.
                employee = user_repository.get_by_email(db, email) if email else None

                if employee is not None:
                    employee.first_name = first_name
                    employee.last_name = last_name
                    employee.employee_code = code
                    employee.department_id = department_ids[department]
                    employee.phone = phone
                    employee = employee_repository.save(db, employee)
                else:
                    employee = employee_repository.create(
                        db,
                        User(
                            first_name=first_name,
                            last_name=last_name,
                            employee_code=code,
                            department_id=department_ids[department],
                            phone=phone,
                            email=email,
                            password_hash=None,
                            role=UserRole.EMPLOYEE,
                        ),
                    )

                print(f"+ employé {first_name} {last_name} ({code})")
            else:
                print(f"= employé {code} existe déjà")

            if fingerprint_code is None:
                continue

            template_hash = hash_fingerprint(fingerprint_code)

            if employee_repository.get_fingerprint_by_hash(db, template_hash) is None:
                employee_repository.create_fingerprint(
                    db,
                    Fingerprint(
                        employee_id=employee.id,
                        template_hash=template_hash,
                        label="pouce droit",
                    ),
                )

                print(f"  ↳ empreinte enrôlée, code de démo : {fingerprint_code}")

        today = date.today()

        demo_employee = employee_repository.get_by_code(
            db, DEMO_CONSUMPTION_EMPLOYEE
        )
        recorder = user_repository.get_by_email(db, "manager@example.com")

        # Mois écoulé (complet) puis mois en cours (jusqu'à aujourd'hui) :
        # le calcul de dette se fait normalement sur un mois terminé.
        first_of_month = today.replace(day=1)
        last_month_end = first_of_month - timedelta(days=1)
        periods = [
            (last_month_end.replace(day=1), last_month_end),
            (first_of_month, today),
        ]

        if demo_employee is not None and recorder is not None:
            created = 0

            for period_start, period_end in periods:
                day = period_start

                while day <= period_end:
                    if day.weekday() >= 5:  # week-end : réfectoire fermé
                        day += timedelta(days=1)
                        continue

                    for product_name, weekdays in DEMO_CONSUMPTIONS:
                        if weekdays is not None and day.weekday() not in weekdays:
                            continue

                        product = product_repository.get_by_name(db, product_name)

                        if product is None or consumption_repository.exists_for(
                            db, demo_employee.id, day, product.id
                        ):
                            continue

                        consumption_repository.create(
                            db,
                            Consumption(
                                employee_id=demo_employee.id,
                                product_id=product.id,
                                consumed_on=day,
                                budget_category=product.budget_category,
                                amount=product.price,
                                recorded_by_id=recorder.id,
                            ),
                        )

                        created += 1

                    # Le déjeuner : une seule ligne pour tout le menu, au prix
                    # unique du déjeuner.
                    if not consumption_repository.lunch_served_on(db, demo_employee.id, day):
                        meal = daily_meal_repository.get_by_date(db, day)

                        consumption_repository.create(
                            db,
                            Consumption(
                                employee_id=demo_employee.id,
                                product_id=None,
                                daily_meal_id=meal.id if meal is not None else None,
                                consumed_on=day,
                                budget_category=BudgetCategory.LUNCH,
                                amount=lunch_price,
                                recorded_by_id=recorder.id,
                            ),
                        )

                        created += 1

                    day += timedelta(days=1)

            if created:
                print(
                    f"+ {created} consommations de démo pour "
                    f"{DEMO_CONSUMPTION_EMPLOYEE} sur les deux derniers mois"
                )
            else:
                print("= consommations de démo déjà en place")

        for employee in employee_repository.list_employees(db):
            for period_start, _ in periods:
                if budget_repository.get_for_period(
                    db, employee.id, period_start.year, period_start.month
                ) is not None:
                    continue

                budget_repository.create(
                    db,
                    MonthlyBudget(
                        employee_id=employee.id,
                        year=period_start.year,
                        month=period_start.month,
                        **SEED_BUDGETS,
                    ),
                )

                print(
                    f"+ plafonds {period_start.year}-{period_start.month:02d} pour "
                    f"{employee.employee_code} : 50 000 / 80 000 / 30 000 "
                    f"— global 150 000 BIF"
                )

        for email, order_type, service_date, order_status, lines in SEED_ORDERS:
            user = user_repository.get_by_email(db, email)

            if user is None:
                continue

            category = ORDER_TYPE_CATEGORY[order_type]

            if order_repository.active_rows(db, user.id, service_date, category):
                print(f"= commande {order_type.value} du {service_date} existe déjà")
                continue

            order_ref = str(uuid.uuid4())
            rows = []

            for product_name, quantity in lines:
                product = product_repository.get_by_name(db, product_name)

                if product is None:
                    continue

                rows.append(
                    Consumption(
                        employee_id=user.id,
                        product_id=product.id,
                        consumed_on=service_date,
                        budget_category=product.budget_category,
                        quantity=quantity,
                        amount=None,
                        status=(
                            ConsumptionStatus.CONFIRMED
                            if order_status is OrderStatus.CONFIRMED
                            else ConsumptionStatus.ORDERED
                        ),
                        confirmed_at=(
                            datetime.now(timezone.utc)
                            if order_status is OrderStatus.CONFIRMED
                            else None
                        ),
                        recorded_by_id=user.id,
                        order_ref=order_ref,
                    )
                )

            order_repository.add_all(db, rows)

            print(
                f"+ commande {order_type.value} du {service_date} "
                f"({order_status.value}) pour {email}"
            )
    finally:
        db.close()


if __name__ == "__main__":
    main()
