import { api } from "./client"
import type { BudgetCategory, Product } from "./types"

export interface ListProductsParams {
  category_id?: string
  is_available?: boolean
  search?: string
  skip?: number
  limit?: number
}

export async function listProducts(params: ListProductsParams = {}): Promise<Product[]> {
  const { data } = await api.get<Product[]>("/products", { params })

  return data
}

export interface CreateProductPayload {
  name: string
  description?: string
  category_id: string
  budget_category: BudgetCategory
  /** À laisser vide pour le déjeuner, obligatoire sinon. */
  price: number | null
  is_available?: boolean
}

export async function createProduct(payload: CreateProductPayload): Promise<Product> {
  const { data } = await api.post<Product>("/products", payload)

  return data
}

export interface UpdateProductPayload {
  name?: string
  description?: string | null
  category_id?: string
  budget_category?: BudgetCategory
  price?: number | null
  is_available?: boolean
}

export async function updateProduct(productId: string, payload: UpdateProductPayload): Promise<Product> {
  const { data } = await api.patch<Product>(`/products/${productId}`, payload)

  return data
}

export async function setProductAvailability(productId: string, isAvailable: boolean): Promise<Product> {
  const { data } = await api.patch<Product>(`/products/${productId}/availability`, {
    is_available: isAvailable,
  })

  return data
}

export async function deleteProduct(productId: string): Promise<void> {
  await api.delete(`/products/${productId}`)
}
