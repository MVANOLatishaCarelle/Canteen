import { api } from "./client"
import type { LunchPrice } from "./types"

export async function getLunchPrice(): Promise<LunchPrice> {
  const { data } = await api.get<LunchPrice>("/settings/lunch-price")

  return data
}

export async function updateLunchPrice(lunchPrice: number): Promise<LunchPrice> {
  const { data } = await api.put<LunchPrice>("/settings/lunch-price", { lunch_price: lunchPrice })

  return data
}
