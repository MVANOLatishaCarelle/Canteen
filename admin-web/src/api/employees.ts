import { api } from "./client"
import type { Employee, Fingerprint } from "./types"

export interface ListEmployeesParams {
  search?: string
  is_active?: boolean
  skip?: number
  limit?: number
}

export async function listEmployees(params: ListEmployeesParams = {}): Promise<Employee[]> {
  const { data } = await api.get<Employee[]>("/employees", { params })

  return data
}

export interface CreateEmployeePayload {
  first_name: string
  last_name: string
  employee_code: string
  department_id?: string
  phone?: string
  email?: string
}

export async function createEmployee(payload: CreateEmployeePayload): Promise<Employee> {
  const { data } = await api.post<Employee>("/employees", payload)

  return data
}

export interface UpdateEmployeePayload {
  first_name?: string
  last_name?: string
  employee_code?: string
  department_id?: string | null
  phone?: string | null
  email?: string | null
}

export async function updateEmployee(
  employeeId: string,
  payload: UpdateEmployeePayload,
): Promise<Employee> {
  const { data } = await api.patch<Employee>(`/employees/${employeeId}`, payload)

  return data
}

export async function setEmployeeActive(employeeId: string, isActive: boolean): Promise<Employee> {
  const { data } = await api.patch<Employee>(`/employees/${employeeId}/status`, {
    is_active: isActive,
  })

  return data
}

export async function listFingerprints(employeeId: string): Promise<Fingerprint[]> {
  const { data } = await api.get<Fingerprint[]>(`/employees/${employeeId}/fingerprints`)

  return data
}

export async function enrollFingerprint(
  employeeId: string,
  payload: { fingerprint_code: string; label?: string },
): Promise<Fingerprint> {
  const { data } = await api.post<Fingerprint>(`/employees/${employeeId}/fingerprints`, payload)

  return data
}

export async function deleteFingerprint(employeeId: string, fingerprintId: string): Promise<void> {
  await api.delete(`/employees/${employeeId}/fingerprints/${fingerprintId}`)
}
