from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.product import Product
from app.models.product_category import ProductCategory


def get_by_id(db: Session, category_id: str) -> ProductCategory | None:
    return db.get(ProductCategory, category_id)


def get_by_name(db: Session, name: str) -> ProductCategory | None:
    stmt = select(ProductCategory).where(ProductCategory.name == name)

    return db.execute(stmt).scalar_one_or_none()


def list_categories(db: Session) -> list[ProductCategory]:
    stmt = select(ProductCategory).order_by(ProductCategory.name)

    return list(db.execute(stmt).scalars())


def count_products(db: Session, category_id: str) -> int:
    stmt = select(func.count()).select_from(Product).where(
        Product.category_id == category_id
    )

    return db.execute(stmt).scalar_one()


def create(db: Session, category: ProductCategory) -> ProductCategory:
    db.add(category)
    db.commit()
    db.refresh(category)

    return category


def save(db: Session, category: ProductCategory) -> ProductCategory:
    db.commit()
    db.refresh(category)

    return category


def delete(db: Session, category: ProductCategory) -> None:
    db.delete(category)
    db.commit()
