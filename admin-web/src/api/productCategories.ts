import { api } from "./client"
import type { ProductCategory } from "./types"

export async function listProductCategories(): Promise<ProductCategory[]> {
  const { data } = await api.get<ProductCategory[]>("/product-categories")

  return data
}

export async function createProductCategory(name: string): Promise<ProductCategory> {
  const { data } = await api.post<ProductCategory>("/product-categories", { name })

  return data
}

export async function updateProductCategory(
  categoryId: string,
  name: string,
): Promise<ProductCategory> {
  const { data } = await api.patch<ProductCategory>(`/product-categories/${categoryId}`, { name })

  return data
}

export async function deleteProductCategory(categoryId: string): Promise<void> {
  await api.delete(`/product-categories/${categoryId}`)
}
