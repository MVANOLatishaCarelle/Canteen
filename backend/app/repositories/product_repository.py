from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.product import Product
from app.models.product_category import ProductCategory


def get_by_id(db: Session, product_id: str) -> Product | None:
    return db.get(Product, product_id)


def get_by_name(db: Session, name: str) -> Product | None:
    stmt = select(Product).where(Product.name == name)

    return db.execute(stmt).scalar_one_or_none()


def list_products(
    db: Session,
    category_id: str | None = None,
    is_available: bool | None = None,
    search: str | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[Product]:
    stmt = (
        select(Product)
        .join(ProductCategory)
        .order_by(ProductCategory.name, Product.name)
    )

    if category_id is not None:
        stmt = stmt.where(Product.category_id == category_id)

    if is_available is not None:
        stmt = stmt.where(Product.is_available.is_(is_available))

    if search:
        stmt = stmt.where(Product.name.ilike(f"%{search}%"))

    return list(db.execute(stmt.offset(skip).limit(limit)).scalars())


def create(db: Session, product: Product) -> Product:
    db.add(product)
    db.commit()
    db.refresh(product)

    return product


def save(db: Session, product: Product) -> Product:
    db.commit()
    db.refresh(product)

    return product


def delete(db: Session, product: Product) -> None:
    db.delete(product)
    db.commit()
