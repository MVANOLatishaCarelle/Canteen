from datetime import date, datetime, timezone

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.budget_category import BudgetCategory
from app.models.consumption import Consumption
from app.models.consumption_status import ConsumptionStatus
from app.models.user import User
from app.repositories import (
    consumption_repository,
    daily_meal_repository,
    product_repository,
)
from app.schemas.consumption import ConsumptionCreateRequest, LunchConsumptionCreateRequest
from app.services import audit_service, budget_service, employee_service, settings_service


def get_consumption(db: Session, consumption_id: str) -> Consumption:
    consumption = consumption_repository.get_by_id(db, consumption_id)

    if consumption is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Consommation introuvable.",
        )

    return consumption


def list_consumptions(
    db: Session,
    employee_id: str | None = None,
    product_id: str | None = None,
    daily_meal_id: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    skip: int = 0,
    limit: int = 50,
    budget_category: BudgetCategory | None = None,
) -> list[Consumption]:
    return consumption_repository.list_consumptions(
        db,
        employee_id=employee_id,
        product_id=product_id,
        daily_meal_id=daily_meal_id,
        date_from=date_from,
        date_to=date_to,
        skip=skip,
        limit=limit,
        budget_category=budget_category,
    )


def summarize(
    db: Session,
    employee_id: str | None = None,
    product_id: str | None = None,
    daily_meal_id: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
) -> dict:
    count, total = consumption_repository.summarize(
        db,
        employee_id=employee_id,
        product_id=product_id,
        daily_meal_id=daily_meal_id,
        date_from=date_from,
        date_to=date_to,
    )

    return {"count": count, "total_amount": total}


def _identify(db: Session, payload: ConsumptionCreateRequest | LunchConsumptionCreateRequest):
    """L'employé qui se présente : par matricule interne, ou par empreinte.
    Renvoie aussi l'empreinte utilisée, pour la traçabilité."""
    if payload.fingerprint_code is not None:
        fingerprint = employee_service.identify(db, payload.fingerprint_code)
        return fingerprint.employee, fingerprint

    return employee_service.get_employee(db, payload.employee_id), None


def record_consumption(
    db: Session,
    payload: ConsumptionCreateRequest,
    recorded_by: User,
) -> Consumption:
    # 1. Identification : soit par matricule interne, soit par empreinte.
    employee, fingerprint = _identify(db, payload)

    # 2. Produit consommé.
    product = product_repository.get_by_id(db, payload.product_id)

    if product is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Produit introuvable.",
        )

    # Le déjeuner ne se facture pas produit par produit : l'employé reçoit
    # tout le menu au prix unique du déjeuner.
    if product.budget_category is BudgetCategory.LUNCH:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"« {product.name} » fait partie du déjeuner, qui se facture au prix "
                "unique du menu : enregistrez le déjeuner plutôt que ce produit."
            ),
        )

    # 3. Menu de rattachement, facultatif — mais s'il est fourni, le produit
    #    doit vraiment en faire partie.
    daily_meal = None

    if payload.daily_meal_id is not None:
        daily_meal = daily_meal_repository.get_by_id(db, payload.daily_meal_id)

        if daily_meal is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Repas introuvable.",
            )

        if product.id not in {item.id for item in daily_meal.products}:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=(
                    f"Le produit « {product.name} » ne fait pas partie "
                    f"du repas du {daily_meal.service_date}."
                ),
            )

    # 4. Plafonds mensuels : la dépense doit tenir dans le budget de l'employé.
    consumed_on = payload.consumed_on or date.today()
    amount = (
        payload.amount
        if payload.amount is not None
        else product.price * payload.quantity
    )

    budget_service.ensure_within_limits(
        db,
        employee=employee,
        category=product.budget_category,
        amount=amount,
        consumed_on=consumed_on,
    )

    consumption = Consumption(
        employee_id=employee.id,
        product_id=product.id,
        daily_meal_id=daily_meal.id if daily_meal is not None else None,
        consumed_on=consumed_on,
        # Figée ici : re-catégoriser le produit plus tard ne réécrira pas
        # l'historique budgétaire.
        budget_category=product.budget_category,
        quantity=payload.quantity,
        # Repas servi au comptoir : le montant est figé tout de suite (par
        # défaut, prix courant du produit × quantité).
        amount=amount,
        status=ConsumptionStatus.SERVED,
        served_at=datetime.now(timezone.utc),
        note=payload.note,
        recorded_by_id=recorded_by.id,
        fingerprint_id=fingerprint.id if fingerprint is not None else None,
    )

    consumption = consumption_repository.create(db, consumption)

    audit_service.log(
        db,
        recorded_by,
        "consumption.recorded",
        f"Consommation « {product.name} » enregistrée pour "
        f"{employee.first_name} {employee.last_name}",
        entity_type="consumption",
        entity_id=consumption.id,
    )

    return consumption


def record_lunch(
    db: Session,
    payload: LunchConsumptionCreateRequest,
    recorded_by: User,
) -> Consumption:
    """Un déjeuner servi : une seule ligne, pour tout le menu du jour, au prix
    unique du déjeuner. Un employé ne déjeune qu'une fois par jour."""
    employee, fingerprint = _identify(db, payload)
    consumed_on = payload.consumed_on or date.today()

    meal = daily_meal_repository.get_by_date(db, consumed_on)

    if meal is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=(
                f"Aucun menu n'est enregistré pour le {consumed_on} : créez le menu "
                "du jour avant d'enregistrer un déjeuner."
            ),
        )

    if consumption_repository.lunch_served_on(db, employee.id, consumed_on):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=(
                f"{employee.first_name} {employee.last_name} a déjà pris son "
                f"déjeuner le {consumed_on}."
            ),
        )

    amount = settings_service.require_lunch_price(db)

    budget_service.ensure_within_limits(
        db,
        employee=employee,
        category=BudgetCategory.LUNCH,
        amount=amount,
        consumed_on=consumed_on,
    )

    consumption = Consumption(
        employee_id=employee.id,
        product_id=None,
        daily_meal_id=meal.id,
        consumed_on=consumed_on,
        budget_category=BudgetCategory.LUNCH,
        quantity=1,
        # Figé au service : changer le prix du déjeuner plus tard ne réécrit
        # pas les déjeuners déjà servis.
        amount=amount,
        status=ConsumptionStatus.SERVED,
        served_at=datetime.now(timezone.utc),
        note=payload.note,
        recorded_by_id=recorded_by.id,
        fingerprint_id=fingerprint.id if fingerprint is not None else None,
    )

    consumption = consumption_repository.create(db, consumption)

    audit_service.log(
        db,
        recorded_by,
        "consumption.recorded",
        f"Déjeuner du {consumed_on} enregistré pour "
        f"{employee.first_name} {employee.last_name} ({amount})",
        entity_type="consumption",
        entity_id=consumption.id,
    )

    return consumption
