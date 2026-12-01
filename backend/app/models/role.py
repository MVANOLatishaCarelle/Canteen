from enum import Enum


class UserRole(str, Enum):
    EMPLOYEE = "EMPLOYEE"
    MEAL_MANAGER = "MEAL_MANAGER"
    ADMIN = "ADMIN"