import { api } from "./client"
import type { Department } from "./types"

export async function listDepartments(): Promise<Department[]> {
  const { data } = await api.get<Department[]>("/departments")

  return data
}

export async function createDepartment(name: string): Promise<Department> {
  const { data } = await api.post<Department>("/departments", { name })

  return data
}
