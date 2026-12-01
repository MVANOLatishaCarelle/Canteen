from fastapi import APIRouter

from app.api.v1 import (
    audit_logs,
    auth,
    budgets,
    consumptions,
    daily_meals,
    debts,
    departments,
    employees,
    identifications,
    me,
    orders,
    product_categories,
    products,
    reports,
    settings,
    users,
)


api_router = APIRouter(prefix="/api/v1")

api_router.include_router(auth.router)
api_router.include_router(users.router)
api_router.include_router(audit_logs.router)
api_router.include_router(departments.router)
api_router.include_router(employees.router)
api_router.include_router(product_categories.router)
api_router.include_router(products.router)
api_router.include_router(settings.router)
api_router.include_router(daily_meals.router)
api_router.include_router(orders.router)
api_router.include_router(identifications.router)
api_router.include_router(consumptions.router)
api_router.include_router(budgets.router)
api_router.include_router(debts.router)
api_router.include_router(reports.router)
api_router.include_router(me.router)
