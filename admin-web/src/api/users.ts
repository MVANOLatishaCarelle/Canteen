import { api } from "./client"
import type { User, UserRole } from "./types"

export interface ListUsersParams {
  role?: UserRole
  is_active?: boolean
  search?: string
  skip?: number
  limit?: number
}

export async function listUsers(params: ListUsersParams = {}): Promise<User[]> {
  const { data } = await api.get<User[]>("/users", { params })

  return data
}

export interface CreateUserPayload {
  email: string
  password: string
  role: UserRole
}

export async function createUser(payload: CreateUserPayload): Promise<User> {
  const { data } = await api.post<User>("/users", payload)

  return data
}

export interface UpdateUserPayload {
  email?: string
  role?: UserRole
}

export async function updateUser(userId: string, payload: UpdateUserPayload): Promise<User> {
  const { data } = await api.patch<User>(`/users/${userId}`, payload)

  return data
}

export async function setUserActive(userId: string, isActive: boolean): Promise<User> {
  const { data } = await api.patch<User>(`/users/${userId}/status`, { is_active: isActive })

  return data
}
